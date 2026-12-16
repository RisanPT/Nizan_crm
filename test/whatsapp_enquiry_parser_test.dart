import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/features/sales/utils/whatsapp_enquiry_parser.dart';

// The quote builder's "Paste from WhatsApp": the executive pastes the whole
// message (our template included) and only the client's details come out.
const _districts = [
  DistrictRef('tvm', 'Thiruvananthapuram'),
  DistrictRef('klm', 'Kollam'),
  DistrictRef('ekm', 'Ernakulam'),
  DistrictRef('tcr', 'Thrissur'),
  DistrictRef('clt', 'Kozhikode'),
  DistrictRef('mlp', 'Malappuram'),
  DistrictRef('knr', 'Kannur'),
  DistrictRef('ktm', 'Kottayam'),
];

final _today = DateTime(2026, 12, 7);

ParsedEnquiry _p(String s) => parseWhatsappEnquiry(s, _districts, today: _today);

const _template = '''Hi dear, thank you for your enquiry with Team N Makeovers.

To check our availability for your date, please reply with these details:

NAME:
DISTRICT:
PHONE:
DATE:

And tap below to tell us where you found us

_Team N Makeovers_

↩ *[ Instagram ]*
↩ *[ Friends or family ]*
↩ *[ Others ]*''';

void main() {
  test('client filled our template and sent it back', () {
    final r = _p('''Hi dear, thank you for your enquiry with Team N Makeovers.

To check our availability for your date, please reply with these details:

NAME: Ayesha Rahman
DISTRICT: Ernakulam
PHONE: +91 98765 43210
DATE: 12/01/2027

And tap below to tell us where you found us

_Team N Makeovers_

↩ *[ Instagram ]*
↩ *[ Friends or family ]*
↩ *[ Others ]*''');
    expect(r.name, 'Ayesha Rahman');
    expect(r.district?.id, 'ekm');
    expect(r.phone, '9876543210');
    expect(r.dates, [DateTime(2027, 1, 12)]);
  });

  test('our empty template alone fills nothing', () {
    expect(_p(_template).isEmpty, isTrue);
  });

  test('template + client reply without labels', () {
    final r = _p('$_template\n\nfathima\nCalicut\n9947 123 456\n25th January 2027\nInstagram');
    expect(r.name, 'Fathima');
    expect(r.district?.id, 'clt');
    expect(r.phone, '9947123456');
    expect(r.dates, [DateTime(2027, 1, 25)]);
  });

  test('WhatsApp copy prefixes and timestamps are not dates', () {
    final r = _p('''[07/12/26, 10:15 am] Team N: Hi dear, thank you for your enquiry with Team N Makeovers.
[07/12/26, 10:20 am] Anjali: NAME: ANJALI MENON
DISTRICT: trichur
PHONE: 8086000111
DATE: 3 feb''');
    expect(r.name, 'Anjali Menon');
    expect(r.district?.id, 'tcr');
    expect(r.phone, '8086000111');
    expect(r.dates, [DateTime(2027, 2, 3)]);
  });

  test('value on the next line, other separators and typos', () {
    final r = _p('Name -\nSneha\nDistrict = Ernakulum\nMobile no : 0 9895 112233\nWedding date: Jan 18th, 2027 reception');
    expect(r.name, 'Sneha');
    expect(r.district?.id, 'ekm');
    expect(r.phone, '9895112233');
    expect(r.dates, [DateTime(2027, 1, 18)]);
    expect(r.event, 'Reception');
  });

  test('several dates for a multi-day programme', () {
    final r = _p('NAME: Riya\nDISTRICT: Kannur\nPHONE: 9000011111\nDATE: 14 & 15 feb 2027');
    expect(r.dates, [DateTime(2027, 2, 14), DateTime(2027, 2, 15)]);
    final r2 = _p('DATE: 10/04/2027, 12/04/2027');
    expect(r2.dates, [DateTime(2027, 4, 10), DateTime(2027, 4, 12)]);
  });

  test('all on one line with commas', () {
    final r = _p('Meera, Kottayam, 9744556677, 05-03-27');
    expect(r.name, 'Meera');
    expect(r.district?.id, 'ktm');
    expect(r.phone, '9744556677');
    expect(r.dates, [DateTime(2027, 3, 5)]);
  });

  test('a district not in the list is kept as text, not matched', () {
    final r = _p('NAME: Lakshmi\nDISTRICT: Mumbai\nPHONE: 9876500000');
    expect(r.district, isNull);
    expect(r.districtText, 'Mumbai');
  });

  test('a time is not a date and a date is not a phone', () {
    final r = _p('NAME: Diya\nDATE: 12-01-2027 at 10.30 am');
    expect(r.dates, [DateTime(2027, 1, 12)]);
    expect(r.phone, '');
  });

  test('day with no year is its next occurrence', () {
    expect(_p('DATE: 20/12').dates, [DateTime(2026, 12, 20)]);
    expect(_p('DATE: 1/12').dates, [DateTime(2027, 12, 1)]);
  });

  test('a name like Mariya is not read as a month', () {
    final r = _p('NAME: Mariya\nDISTRICT: Kollam\nDATE: 2 May 2027');
    expect(r.name, 'Mariya');
    expect(r.dates, [DateTime(2027, 5, 2)]);
  });
}
