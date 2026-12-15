import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

/// The bride's one-time "Booking confirmation form" (backend: /api/booking-form).
/// Sales save her quote on the lead (Quotes → "Save quote to lead"), send the
/// link from "Convert to booking", and her submission becomes a PENDING
/// booking with her advance screenshot. Her answers are read-only proof.

double? _num(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');
double _amt(Object? v) => _num(v) ?? 0;
String _s(Object? v) => (v ?? '').toString();
DateTime? _date(Object? v) => DateTime.tryParse('${v ?? ''}')?.toLocal();
List<T> _list<T>(Object? v, T Function(Map<String, dynamic>) f) =>
    ((v as List?) ?? const []).whereType<Map>().map((e) => f(e.cast<String, dynamic>())).toList();

class QuoteLine {
  final String packageId, service, event, date;

  /// What she pays for it (after any coupon).
  final double amount;

  /// The price before the coupon (null = no coupon on it).
  final double? listAmount;
  const QuoteLine({
    this.packageId = '',
    this.service = '',
    this.event = '',
    this.date = '',
    this.amount = 0,
    this.listAmount,
  });

  factory QuoteLine.fromJson(Map<String, dynamic> j) => QuoteLine(
        packageId: _s(j['packageId']),
        service: _s(j['service']),
        event: _s(j['event']),
        date: _s(j['date']),
        amount: _amt(j['amount']),
        listAmount: _num(j['listAmount']),
      );

  Map<String, dynamic> toJson() => {
        'packageId': packageId,
        'service': service,
        'event': event,
        'date': date,
        'amount': amount,
        if (listAmount != null && listAmount! > amount) 'listAmount': listAmount,
      };
}

/// A coupon applied in Quotes: [percent] % off the package price; [amount] = ₹ off.
class QuoteCoupon {
  final String code;
  final double percent, amount;
  const QuoteCoupon({required this.code, required this.percent, this.amount = 0});

  static QuoteCoupon? fromJson(Object? v) {
    if (v is! Map) return null;
    final code = _s(v['code']);
    final percent = _amt(v['percent']);
    if (code.isEmpty || percent <= 0) return null;
    return QuoteCoupon(code: code, percent: percent, amount: _amt(v['amount']));
  }

  /// "10%" / "12.5%"
  String get percentText => '${percent == percent.roundToDouble() ? percent.round() : percent}%';

  Map<String, dynamic> toJson() => {'code': code, 'percent': percent, 'amount': amount};
}

class QuoteAddon {
  final String addonServiceId, service;
  final double amount;
  final int persons;
  const QuoteAddon({this.addonServiceId = '', this.service = '', this.amount = 0, this.persons = 1});

  factory QuoteAddon.fromJson(Map<String, dynamic> j) => QuoteAddon(
        addonServiceId: _s(j['addonServiceId']),
        service: _s(j['service']),
        amount: _amt(j['amount']),
        persons: (_num(j['persons']) ?? 1).round(),
      );

  Map<String, dynamic> toJson() =>
      {'addonServiceId': addonServiceId, 'service': service, 'amount': amount, 'persons': persons};
}

/// One way she can book: a package, the whole programme, or add-ons only.
class QuoteOption {
  final String key, label;
  final bool recommended;
  final List<QuoteLine> lines;
  final List<QuoteAddon> addons;
  final double travel, discount, total, advance;
  final QuoteCoupon? coupon;

  const QuoteOption({
    required this.key,
    required this.label,
    this.recommended = false,
    this.lines = const [],
    this.addons = const [],
    this.travel = 0,
    this.discount = 0,
    required this.total,
    this.advance = 0,
    this.coupon,
  });

  factory QuoteOption.fromJson(Map<String, dynamic> j) => QuoteOption(
        key: _s(j['key']),
        label: _s(j['label']),
        recommended: j['recommended'] == true,
        lines: _list(j['lines'], QuoteLine.fromJson),
        addons: _list(j['addons'], QuoteAddon.fromJson),
        travel: _amt(j['travel']),
        discount: _amt(j['discount']),
        total: _amt(j['total']),
        advance: _amt(j['advance']),
        coupon: QuoteCoupon.fromJson(j['coupon']),
      );

  Map<String, dynamic> toJson() => {
        'key': key,
        'label': label,
        'recommended': recommended,
        'lines': [for (final l in lines) l.toJson()],
        'addons': [for (final a in addons) a.toJson()],
        'travel': travel,
        'discount': discount,
        'total': total,
        'advance': advance,
        if (coupon != null) 'coupon': coupon!.toJson(),
      };
}

/// The quote saved on the lead for her form.
class BookingFormQuote {
  final String no, districtId, district, venue;
  final bool multi;
  final List<QuoteOption> options;
  final DateTime? savedAt;
  final String savedByName;

  const BookingFormQuote({
    this.no = '',
    this.districtId = '',
    this.district = '',
    this.venue = '',
    this.multi = false,
    this.options = const [],
    this.savedAt,
    this.savedByName = '',
  });

  factory BookingFormQuote.fromJson(Map<String, dynamic> j) => BookingFormQuote(
        no: _s(j['no']),
        districtId: _s(j['districtId']),
        district: _s(j['district']),
        venue: _s(j['venue']),
        multi: j['multi'] == true,
        options: _list(j['options'], QuoteOption.fromJson),
        savedAt: _date(j['savedAt']),
        savedByName: _s(j['savedByName']),
      );

  Map<String, dynamic> toJson() => {
        'no': no,
        'districtId': districtId,
        'district': district,
        'venue': venue,
        'multi': multi,
        'options': [for (final o in options) o.toJson()],
      };
}

class BookingFormEvent {
  final String date; // 'YYYY-MM-DD'
  final String readyTime; // 'HH:mm'
  final String place;
  final String mapUrl;

  const BookingFormEvent({this.date = '', this.readyTime = '', this.place = '', this.mapUrl = ''});

  factory BookingFormEvent.fromJson(Map<String, dynamic> j) => BookingFormEvent(
        date: _s(j['date']),
        readyTime: _s(j['readyTime']),
        place: _s(j['place']),
        mapUrl: _s(j['mapUrl']),
      );
}

/// One line of the package summary she was shown.
class BookingFormSummaryLine {
  final String label;
  final String detail;
  final double? amount;

  /// The price before the coupon, shown struck through (null = none).
  final double? was;

  const BookingFormSummaryLine(this.label, this.detail, this.amount, [this.was]);

  factory BookingFormSummaryLine.fromJson(Map<String, dynamic> j) =>
      BookingFormSummaryLine(_s(j['label']), _s(j['detail']), _num(j['amount']), _num(j['was']));
}

/// The package and amounts exactly as shown to her when she ticked "correct"
/// — a saved copy, so it stays proof even if the booking changes.
class BookingFormSummary {
  final String optionLabel;
  final List<BookingFormSummaryLine> packages;
  final List<BookingFormSummaryLine> addons;
  final double discount;
  final QuoteCoupon? coupon;
  final double finalAmount;

  /// Advance asked for in the quote.
  final double advance;

  /// Final amount minus the advance she paid.
  final double balance;

  const BookingFormSummary({
    this.optionLabel = '',
    this.packages = const [],
    this.addons = const [],
    this.discount = 0,
    this.coupon,
    this.finalAmount = 0,
    this.advance = 0,
    this.balance = 0,
  });

  factory BookingFormSummary.fromJson(Map<String, dynamic> j) => BookingFormSummary(
        optionLabel: _s(j['optionLabel']),
        packages: _list(j['packages'], BookingFormSummaryLine.fromJson),
        addons: _list(j['addons'], BookingFormSummaryLine.fromJson),
        discount: _amt(j['discount']),
        coupon: QuoteCoupon.fromJson(j['coupon']),
        finalAmount: _amt(j['finalAmount']),
        advance: _amt(j['advance']),
        balance: _amt(j['balance']),
      );
}

class BookingFormAnswers {
  final String brideName;
  final List<BookingFormEvent> events;
  final String optionKey;
  final String outfit;
  final String extraContact;
  final String pincode;
  final String email;
  final double advancePaid;
  final String advanceProofUrl;
  final bool packageConfirmed;
  final BookingFormSummary? confirmedSummary;
  final bool accepted;
  final DateTime? submittedAt;

  const BookingFormAnswers({
    this.brideName = '',
    this.events = const [],
    this.optionKey = '',
    this.outfit = '',
    this.extraContact = '',
    this.pincode = '',
    this.email = '',
    this.advancePaid = 0,
    this.advanceProofUrl = '',
    this.packageConfirmed = false,
    this.confirmedSummary,
    this.accepted = false,
    this.submittedAt,
  });

  factory BookingFormAnswers.fromJson(Map<String, dynamic> j) => BookingFormAnswers(
        brideName: _s(j['brideName']),
        events: _list(j['events'], BookingFormEvent.fromJson),
        optionKey: _s(j['optionKey']),
        outfit: _s(j['outfit']),
        extraContact: _s(j['extraContact']),
        pincode: _s(j['pincode']),
        email: _s(j['email']),
        advancePaid: _amt(j['advancePaid']),
        advanceProofUrl: _s(j['advanceProofUrl']),
        packageConfirmed: j['packageConfirmed'] == true,
        confirmedSummary: j['confirmedSummary'] is Map
            ? BookingFormSummary.fromJson((j['confirmedSummary'] as Map).cast<String, dynamic>())
            : null,
        accepted: j['accepted'] == true,
        submittedAt: _date(j['submittedAt']),
      );
}

/// One thing Sales should look at: what she gave against the quote / booking.
class BookingFormCheckItem {
  final String key; // dates | advance | amount
  final String label;
  final String client;
  final String expected;

  /// ok | mismatch
  final String result;

  const BookingFormCheckItem(this.key, this.label, this.client, this.expected, this.result);

  factory BookingFormCheckItem.fromJson(Map<String, dynamic> j) => BookingFormCheckItem(
        _s(j['key']),
        _s(j['label']),
        _s(j['client']),
        _s(j['expected']),
        j['result'] == null ? 'ok' : _s(j['result']),
      );
}

class BookingForm {
  final String id;
  final String leadId;
  final String leadName;
  final String url;

  /// pending | submitted
  final String status;
  final BookingFormQuote? quote;
  final DateTime? linkCopiedAt;
  final int linkCopyCount;
  final DateTime? openedAt;
  final int openCount;
  final BookingFormAnswers? answers;

  /// match | mismatch | '' (not submitted)
  final String checkStatus;
  final List<BookingFormCheckItem> checkItems;

  /// The pending booking her submission made ('' = none yet).
  final String bookingId;
  final String bookingNumber;

  /// Why the booking could not be made ('' = no problem).
  final String bookingError;

  const BookingForm({
    required this.id,
    this.leadId = '',
    this.leadName = '',
    required this.url,
    required this.status,
    this.quote,
    this.linkCopiedAt,
    this.linkCopyCount = 0,
    this.openedAt,
    this.openCount = 0,
    this.answers,
    this.checkStatus = '',
    this.checkItems = const [],
    this.bookingId = '',
    this.bookingNumber = '',
    this.bookingError = '',
  });

  bool get submitted => status == 'submitted' && answers != null;
  bool get hasQuote => (quote?.options ?? const []).isNotEmpty;

  factory BookingForm.fromJson(Map<String, dynamic> j) {
    final check = (j['check'] as Map?)?.cast<String, dynamic>();
    return BookingForm(
      id: _s(j['id']),
      leadId: _s(j['leadId']),
      leadName: _s(j['leadName']),
      url: _s(j['url']),
      status: j['status'] == null ? 'pending' : _s(j['status']),
      quote: j['quote'] is Map ? BookingFormQuote.fromJson((j['quote'] as Map).cast<String, dynamic>()) : null,
      linkCopiedAt: _date(j['linkCopiedAt']),
      linkCopyCount: (j['linkCopyCount'] as num?)?.toInt() ?? 0,
      openedAt: _date(j['openedAt']),
      openCount: (j['openCount'] as num?)?.toInt() ?? 0,
      answers: j['answers'] is Map ? BookingFormAnswers.fromJson((j['answers'] as Map).cast<String, dynamic>()) : null,
      checkStatus: _s(check?['status']),
      checkItems: _list(check?['items'], BookingFormCheckItem.fromJson),
      bookingId: _s(j['bookingId']),
      bookingNumber: _s(j['bookingNumber']),
      bookingError: _s(j['bookingError']),
    );
  }
}

BookingForm? _formOf(Object? data) {
  final f = data is Map ? data['form'] : null;
  return f is Map ? BookingForm.fromJson(f.cast<String, dynamic>()) : null;
}

class BookingFormService {
  final Dio _dio;
  BookingFormService(this._dio);

  /// The lead's form (null = no quote saved yet).
  Future<BookingForm?> forLead(String leadId) async {
    try {
      final res = await _dio.get('/booking-form/lead/$leadId');
      return _formOf(res.data);
    } catch (e) {
      throw AppException(e, action: 'load the booking form');
    }
  }

  /// The form behind a booking (null = the booking was not made from one).
  Future<BookingForm?> forBooking(String bookingId) async {
    try {
      final res = await _dio.get('/booking-form/booking/$bookingId');
      return _formOf(res.data);
    } catch (e) {
      throw AppException(e, action: 'load the booking form');
    }
  }

  /// The link to send her (counted as copied).
  Future<BookingForm> link(String leadId) async {
    try {
      final res = await _dio.post('/booking-form/lead/$leadId/link');
      return _formOf(res.data)!;
    } catch (e) {
      throw AppException(e, action: 'get the form link');
    }
  }

  /// Her form was submitted but the booking could not be made: try again.
  Future<BookingForm> retryBooking(String leadId) async {
    try {
      final res = await _dio.post('/booking-form/lead/$leadId/create-booking');
      return _formOf(res.data)!;
    } catch (e) {
      throw AppException(e, action: 'create the booking');
    }
  }

  /// Saves [quote] on the lead with this [phone]; returns the lead's name.
  /// Saves the quote on the lead with this number. When that lead carries a
  /// different client's name, nothing is saved and [SaveQuoteResult.otherLead]
  /// says whose lead it is; call again with that [leadId] to save it there.
  Future<SaveQuoteResult> saveQuote(String phone, BookingFormQuote quote, {String name = '', String? leadId}) async {
    try {
      final res = await _dio.post('/booking-form/quote', data: {
        'phone': phone,
        'name': name,
        'leadId': ?leadId,
        'quote': quote.toJson(),
      });
      return SaveQuoteResult(leadName: _s((res.data as Map)['leadName']));
    } on DioException catch (e) {
      final data = e.response?.data;
      if (e.response?.statusCode == 409 && data is Map && data['code'] == 'LEAD_NAME_MISMATCH') {
        return SaveQuoteResult(otherLeadId: _s(data['leadId']), otherLeadName: _s(data['leadName']));
      }
      throw AppException(e, action: 'save the quote to the lead');
    } catch (e) {
      throw AppException(e, action: 'save the quote to the lead');
    }
  }
}

/// What "Save quote to lead" did: saved on [leadName]'s lead, or nothing saved
/// because the number is on [otherLeadName]'s lead (a different name).
class SaveQuoteResult {
  const SaveQuoteResult({this.leadName = '', this.otherLeadId, this.otherLeadName = ''});
  final String leadName;
  final String? otherLeadId;
  final String otherLeadName;
  bool get saved => otherLeadId == null;
}

final bookingFormServiceProvider = Provider<BookingFormService>((ref) => BookingFormService(ref.watch(dioProvider)));

final leadBookingFormProvider = FutureProvider.autoDispose.family<BookingForm?, String>(
  (ref, leadId) => ref.watch(bookingFormServiceProvider).forLead(leadId),
);

final bookingFormProvider = FutureProvider.autoDispose.family<BookingForm?, String>(
  (ref, bookingId) => ref.watch(bookingFormServiceProvider).forBooking(bookingId),
);
