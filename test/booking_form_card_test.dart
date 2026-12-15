import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/bookings/data/booking_form.dart';
import 'package:nizan_crm/features/bookings/presentation/widgets/booking_form_card.dart';
import 'package:nizan_crm/features/sales/data/lead.dart';
import 'package:nizan_crm/features/sales/presentation/widgets/convert_to_booking_sheet.dart';

// The client's booking confirmation form in the app: "Convert to booking" offers the link (only once her quote is saved on
// the lead) or "Fill booking myself"; Copy link puts her one-time link on the clipboard; a submission shows the pending
// booking it made (or why it could not, with "try again"); the booking's card shows what she confirmed, her advance with the
// screenshot, and what to check — and nothing on a booking not made from a form.

class _FakeService extends BookingFormService {
  _FakeService({this.lead, this.booking}) : super(Dio());
  BookingForm? lead;
  BookingForm? booking;
  int linkCalls = 0;
  int retryCalls = 0;

  @override
  Future<BookingForm?> forLead(String leadId) async => lead;

  @override
  Future<BookingForm?> forBooking(String bookingId) async => booking;

  @override
  Future<BookingForm> link(String leadId) async {
    linkCalls++;
    return BookingForm.fromJson({..._pending(), 'linkCopyCount': 1});
  }

  @override
  Future<BookingForm> retryBooking(String leadId) async {
    retryCalls++;
    return BookingForm.fromJson(_submitted(bookingId: 'b9'));
  }
}

Map<String, dynamic> _quote() => {
      'no': 'TNM-261208-101',
      'savedByName': 'Sales Exec',
      'options': [
        {
          'key': 'p1',
          'label': 'Team N Royal',
          'recommended': true,
          'lines': [
            {'packageId': 'p1', 'service': 'Team N Royal', 'event': 'Wedding', 'date': '2027-01-12', 'amount': 50000},
          ],
          'travel': 2000,
          'total': 52000,
          'advance': 10000,
        },
        {'key': 'p2', 'label': 'Airbrush', 'lines': [], 'total': 36000, 'advance': 5000},
      ],
    };

Map<String, dynamic> _pending() => {
      'id': 'f1',
      'leadId': 'l1',
      'url': 'https://api.example.com/api/booking-form/abcDEF123',
      'status': 'pending',
      'quote': _quote(),
    };

Map<String, dynamic> _submitted({String bookingId = 'b1', String error = '', bool mismatch = false}) => {
      ..._pending(),
      'status': 'submitted',
      'bookingId': bookingId,
      'bookingNumber': bookingId.isEmpty ? '' : 'B-500',
      'bookingError': error,
      'answers': {
        'brideName': 'Akshara Nair',
        'optionKey': 'p1',
        'events': [
          {'date': '2027-01-12', 'readyTime': '07:30', 'place': 'Grand Hall, Kochi', 'mapUrl': 'https://maps.app.goo.gl/a'},
        ],
        'advancePaid': mismatch ? 8000 : 10000,
        'advanceProofUrl': 'https://res.cloudinary.com/x/image/upload/p.jpg',
        'packageConfirmed': true,
        'confirmedSummary': {
          'optionLabel': 'Team N Royal',
          'packages': [
            {'label': 'Team N Royal', 'detail': 'Wedding · Tue, 12 Jan 2027', 'amount': 50000},
          ],
          'addons': [
            {'label': 'Travel', 'detail': '', 'amount': 2000},
          ],
          'discount': 0,
          'finalAmount': 52000,
          'advance': 10000,
          'balance': mismatch ? 44000 : 42000,
        },
        'extraContact': '9847012345',
        'pincode': '682016',
        'email': 'akshara@gmail.com',
        'accepted': true,
        'submittedAt': '2026-12-08T09:00:00.000Z',
      },
      'check': {
        'status': mismatch ? 'mismatch' : 'match',
        'items': [
          {
            'key': 'advance',
            'label': 'Advance paid',
            'client': mismatch ? '₹8,000' : '₹10,000',
            'expected': '₹10,000',
            'result': mismatch ? 'mismatch' : 'ok',
          },
        ],
      },
    };

final _lead = Lead(
  id: 'l1',
  name: 'Akshara',
  phone: '9876543210',
  source: 'Instagram',
  location: 'Kochi',
  leadType: 'Bridal',
  leadDate: DateTime(2026, 12, 1),
  enquiryDate: DateTime(2026, 12, 1),
  status: 'New',
  reason: '',
  remarks: '',
  createdAt: DateTime(2026, 12, 1),
  updatedAt: DateTime(2026, 12, 1),
);

Future<_FakeService> _pump(WidgetTester t, _FakeService svc, Widget child) async {
  final router = GoRouter(initialLocation: '/b', routes: [
    GoRoute(path: '/b', builder: (_, _) => Scaffold(body: SingleChildScrollView(child: child))),
    GoRoute(path: '/booking/manage/:id', builder: (_, s) => Text('booking ${s.pathParameters['id']}')),
  ]);
  t.view.physicalSize = const Size(1200, 2400);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    overrides: [bookingFormServiceProvider.overrideWithValue(svc)],
    child: MaterialApp.router(theme: AppTheme.lightTheme, routerConfig: router),
  ));
  await t.pumpAndSettle();
  return svc;
}

Widget _sheet({VoidCallback? onFill}) => ConvertToBookingSheet(lead: _lead, onFillMyself: onFill ?? () {});

void main() {
  testWidgets('convert: without a saved quote the link is not offered; Fill booking myself still works', (t) async {
    var filled = 0;
    await _pump(t, _FakeService(), _sheet(onFill: () => filled++));
    expect(find.textContaining('No quote saved for this lead'), findsOneWidget);
    expect(find.byKey(const Key('copyFormLink')), findsNothing);
    await t.tap(find.byKey(const Key('fillMyself')));
    expect(filled, 1);
  });

  testWidgets('convert: with her quote, Copy link puts the one-time link on the clipboard', (t) async {
    String? copied;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));

    final svc = await _pump(t, _FakeService(lead: BookingForm.fromJson(_pending())), _sheet());
    expect(find.textContaining('Team N Royal (recommended)'), findsOneWidget);
    expect(find.textContaining('She picks one of these'), findsOneWidget);
    expect(find.text('Not sent yet'), findsOneWidget);
    await t.tap(find.byKey(const Key('copyFormLink')));
    await t.pumpAndSettle();
    expect(svc.linkCalls, 1);
    expect(copied, 'https://api.example.com/api/booking-form/abcDEF123');
  });

  testWidgets('convert: a submission shows the pending booking it made', (t) async {
    await _pump(t, _FakeService(lead: BookingForm.fromJson(_submitted())), _sheet());
    expect(find.textContaining('Pending booking #B-500 created'), findsOneWidget);
    expect(find.text('Open booking'), findsOneWidget);
    expect(find.byKey(const Key('copyFormLink')), findsNothing);
  });

  testWidgets('convert: when the booking could not be made, the reason shows and staff can try again', (t) async {
    final svc = await _pump(
      t,
      _FakeService(
          lead: BookingForm.fromJson(
              _submitted(bookingId: '', error: 'A booking for this number on the same date already exists.'))),
      _sheet(),
    );
    expect(find.text('Booking not created'), findsOneWidget);
    expect(find.textContaining('already exists'), findsOneWidget);
    await t.tap(find.text('Create pending booking'));
    await t.pumpAndSettle();
    expect(svc.retryCalls, 1);
  });

  testWidgets('booking card: what she confirmed, her advance with the screenshot, and what to check', (t) async {
    await _pump(
        t, _FakeService(booking: BookingForm.fromJson(_submitted(mismatch: true))), const BookingFormCard(bookingId: 'b1'));
    expect(find.textContaining('Please check'), findsOneWidget);
    expect(find.textContaining('Advance paid: she gave ₹8,000; expected ₹10,000'), findsOneWidget);
    expect(find.textContaining('PACKAGE SHE CONFIRMED'), findsOneWidget);
    expect(find.text('₹52,000'), findsOneWidget);
    expect(find.text('₹8,000'), findsOneWidget);
    expect(find.text('Screenshot'), findsOneWidget);
    expect(find.text('Akshara Nair'), findsOneWidget);
    expect(find.text('7:30 AM'), findsOneWidget);
  });

  testWidgets('booking card: nothing on a booking not made from a form', (t) async {
    await _pump(t, _FakeService(), const BookingFormCard(bookingId: 'b1'));
    expect(find.byKey(const Key('bookingFormCard')), findsNothing);
  });
  testWidgets('booking card: a coupon shows the old package price struck through and the coupon line', (t) async {
    final json = _submitted();
    final answers = Map<String, dynamic>.from(json['answers'] as Map);
    answers['confirmedSummary'] = {
      ...(answers['confirmedSummary'] as Map),
      'packages': [
        {'label': 'Team N Royal', 'detail': 'Wedding', 'amount': 45000, 'was': 50000},
      ],
      'coupon': {'code': 'TEAMN10', 'percent': 10, 'amount': 5000},
      'finalAmount': 47000,
    };
    await _pump(t, _FakeService(booking: BookingForm.fromJson({...json, 'answers': answers})),
        const BookingFormCard(bookingId: 'b1'));
    final old = t.widget<Text>(find.text('₹50,000'));
    expect(old.style?.decoration, TextDecoration.lineThrough);
    expect(find.text('₹45,000'), findsOneWidget);
    expect(find.text('Coupon TEAMN10 (10% off the package)'), findsOneWidget);
    expect(find.text('-₹5,000'), findsOneWidget);
  });

  testWidgets('quote model: coupon and the price before it travel to the lead', (t) async {
    const o = QuoteOption(
      key: 'p1',
      label: 'Royal',
      lines: [QuoteLine(service: 'Royal', amount: 45000, listAmount: 50000)],
      coupon: QuoteCoupon(code: 'TEAMN10', percent: 10, amount: 5000),
      total: 45000,
    );
    final j = o.toJson();
    expect(j['coupon'], {'code': 'TEAMN10', 'percent': 10.0, 'amount': 5000.0});
    expect((j['lines'] as List).first['listAmount'], 50000);
    final back = QuoteOption.fromJson(j);
    expect(back.coupon!.percentText, '10%');
    expect(back.lines.first.listAmount, 50000);
    // no coupon → no listAmount sent
    expect(const QuoteLine(amount: 50000).toJson().containsKey('listAmount'), isFalse);
  });
}
