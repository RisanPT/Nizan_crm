import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/models/trial.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/providers/trial_provider.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/bookings/controllers/my_works_provider.dart';
import 'package:nizan_crm/features/bookings/controllers/next_work_provider.dart';
import 'package:nizan_crm/features/bookings/data/booking.dart';
import 'package:nizan_crm/features/bookings/data/my_works.dart';
import 'package:nizan_crm/features/bookings/data/next_work_hint.dart';
import 'package:nizan_crm/features/bookings/presentation/widgets/my_works_agenda.dart';
import 'package:nizan_crm/features/bookings/services/booking_service.dart';
import 'package:nizan_crm/presentation/screens/artist_works_screen.dart';

// The artist's My Works reads like a diary: the coming days in order (not the newest-entered first), a heading per day, a three-day
// wedding once per day, a day that is over in Completed — and the figures above it without the two grey boxes.

const _today = '2026-12-07'; // a Monday

class _Capture implements HttpClientAdapter {
  RequestOptions? last;
  final Object body;
  _Capture(this.body);

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    last = options;
    return ResponseBody.fromString(jsonEncode(body), 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

Booking _booking(String id, String client, {String status = 'confirmed', double price = 30000}) => Booking(
      id: id,
      customerName: client,
      phone: '9895499872',
      service: 'Bridal Makeup',
      status: status,
      bookingDate: DateTime(2026, 12, 1, 6),
      serviceStart: DateTime(2026, 12, 1, 6),
      serviceEnd: DateTime(2026, 12, 1, 10),
      totalPrice: price,
      advanceAmount: 5000,
      createdAt: DateTime(2026, 11, 1),
    );

MyWorkRow _row(Booking b, String day, String start, {String end = '', int i = 1, int n = 1, bool autoDone = false}) =>
    MyWorkRow(booking: b, day: day, start: start, end: end, dayIndex: i, dayCount: n, autoDone: autoDone);

final _wedding = _booking('w', 'Three Day Bride', price: 200000);
final _upcoming = <MyWorkRow>[
  _row(_wedding, '2026-12-07', '06:00', end: '10:00', i: 2, n: 3),
  _row(_booking('t', 'Today Bride'), '2026-12-07', '14:30', end: '17:00'),
  _row(_booking('e', 'Tomorrow Early'), '2026-12-08', '04:30'),
  _row(_wedding, '2026-12-08', '06:00', end: '10:00', i: 3, n: 3),
  _row(_booking('f', 'Far Away', price: 100000), '2026-12-20', ''),
];
const _upSummary = MyWorksSummary(nextDay: '2026-12-07', nextStart: '06:00', today: 2, tomorrow: 2, thisWeek: 4, thisMonth: 5, total: 5, bookingValue: 691500);

final _completed = <MyWorkRow>[
  _row(_wedding, '2026-12-06', '06:00', i: 1, n: 3, autoDone: true),
  _row(_booking('d', 'Done Bride', status: 'completed'), '2026-12-03', '07:00'),
];

final _asked = <MyWorksQuery>[];

Future<void> _open(WidgetTester t, {Size size = const Size(1000, 2400), int total = 5, List<MyWorkRow>? upcoming, NextWorkHints hints = NextWorkHints.empty}) async {
  _asked.clear();
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    overrides: [
      authSessionProvider.overrideWithValue(const AuthSession(token: 't', userId: 'u', name: 'Anu', email: 'a@x', role: 'artist', employeeId: 'e1')),
      artistTrialsProvider.overrideWith((ref) async => <Trial>[]),
      nextWorkHintsProvider.overrideWith((ref, key) async => hints),
      myWorksProvider.overrideWith((ref, q) async {
        _asked.add(q);
        if (q.isCompleted) {
          return MyWorksPage(items: _completed, totalItems: 2, today: _today, summary: const MyWorksSummary(done: 2, autoDone: 1, bookingValue: 230000));
        }
        final rows = upcoming ?? _upcoming;
        return MyWorksPage(items: rows.take(q.limit).toList(), totalItems: total, limit: q.limit, today: _today, summary: _upSummary);
      }),
    ],
    child: MaterialApp(theme: AppTheme.lightTheme, home: const ArtistWorksScreen()),
  ));
  await t.pumpAndSettle();
}

double _y(WidgetTester t, Finder f) => t.getTopLeft(f).dy;

void main() {
  // 5 AM on the test's "today": none of today's works has begun yet
  setUp(() => myWorksClock = () => DateTime(2026, 12, 7, 5));
  tearDown(() => myWorksClock = DateTime.now);

  group('reading the list', () {
    test('a page: rows with their day, hours, "day 2 of 3", a day over flagged; the figures', () {
      final p = MyWorksPage.fromJson({
        'items': [
          {
            'booking': {'_id': 'b1', 'customerName': 'Asha', 'phone': '1', 'service': 'Bridal', 'serviceStart': '2026-12-07T00:30:00.000Z', 'serviceEnd': '2026-12-07T04:30:00.000Z', 'bookingDate': '2026-12-07T00:30:00.000Z', 'createdAt': '2026-11-01T00:00:00.000Z'},
            'day': '2026-12-08',
            'dayIndex': 2,
            'dayCount': 3,
            'start': '06:00',
            'end': '10:00',
            'autoDone': false,
          },
        ],
        'page': 1,
        'limit': 30,
        'totalItems': 41,
        'totalPages': 2,
        'today': '2026-12-07',
        'summary': {'next': {'day': '2026-12-08', 'start': '06:00', 'bookingId': 'b1'}, 'today': 0, 'tomorrow': 1, 'thisWeek': 3, 'thisMonth': 9, 'total': 41, 'bookingValue': 691500},
      });
      final r = p.items.single;
      expect((r.booking.customerName, r.day, r.dayIndex, r.dayCount, r.isMultiDay, r.timeRange), ('Asha', '2026-12-08', 2, 3, true, '6:00 AM – 10:00 AM'));
      expect((p.today, p.totalItems, p.hasMore), ('2026-12-07', 41, true));
      expect((p.summary.nextDay, p.summary.nextStart, p.summary.thisWeek, p.summary.total, p.summary.bookingValue), ('2026-12-08', '06:00', 3, 41, 691500.0));
    });

    test('a sparse payload never throws; no time is no time', () {
      final p = MyWorksPage.fromJson({});
      expect((p.items.length, p.totalItems, p.summary.nextDay), (0, 0, ''));
      expect(MyWorkRow.fromJson({'booking': {}, 'day': '2026-12-08'}).timeRange, '');
      expect(hhmmLabel('00:15'), '12:15 AM');
      expect(hhmmLabel('12:00'), '12:00 PM');
      expect(hhmmLabel('18:45'), '6:45 PM');
      expect(hhmmLabel('soon'), '');
    });

    test('GET /bookings/my-works with the view, the month (Completed) and the limit', () async {
      final cap = _Capture({'items': [], 'totalItems': 0, 'today': _today});
      final svc = BookingService(Dio()..httpClientAdapter = cap);
      await svc.getMyWorks(const MyWorksQuery());
      expect(cap.last!.path, '/bookings/my-works');
      expect(cap.last!.queryParameters, {'view': 'upcoming', 'limit': 30});
      await svc.getMyWorks(const MyWorksQuery(view: 'completed', month: '2026-11', limit: 60));
      expect(cap.last!.queryParameters, {'view': 'completed', 'month': '2026-11', 'limit': 60});
    });
  });

  group('the wording', () {
    test('day headings count from the server\'s today: Today, Tomorrow, in N days, N days ago; the year only when it differs', () {
      expect(dayHeading('2026-12-07', _today), ('TODAY · MON 7 DEC', ''));
      expect(dayHeading('2026-12-08', _today), ('TOMORROW · TUE 8 DEC', ''));
      expect(dayHeading('2026-12-20', _today), ('SUN 20 DEC', 'in 13 days'));
      expect(dayHeading('2026-12-06', _today), ('YESTERDAY · SUN 6 DEC', ''));
      expect(dayHeading('2026-12-03', _today), ('THU 3 DEC', '4 days ago'));
      expect(dayHeading('2027-01-02', _today), ('SAT 2 JAN 2027', 'in 26 days'));
    });

    test('the next work: Today / Tomorrow / weekday this week / the date later, with its time when there is one', () {
      expect(nextWorkText(const MyWorksSummary(nextDay: '2026-12-07', nextStart: '06:00'), _today), 'Today · 6:00 AM');
      expect(nextWorkText(const MyWorksSummary(nextDay: '2026-12-08', nextStart: '16:30'), _today), 'Tomorrow · 4:30 PM');
      expect(nextWorkText(const MyWorksSummary(nextDay: '2026-12-11', nextStart: '05:30'), _today), 'Fri 11 Dec · 5:30 AM');
      expect(nextWorkText(const MyWorksSummary(nextDay: '2026-12-28'), _today), '28 Dec');
      expect(nextWorkText(const MyWorksSummary(), _today), '');
    });
  });

  group('Upcoming', () {
    testWidgets('the days in order with their headings; within a day by start time; a three-day work once per day', (t) async {
      await _open(t);
      expect(_asked.where((q) => !q.isCompleted).first, const MyWorksQuery());
      final days = ['2026-12-07', '2026-12-08', '2026-12-20'].map((d) => find.byKey(Key('myWorksDay_$d'))).toList();
      for (final d in days) {
        expect(d, findsOneWidget);
      }
      expect(_y(t, days[0]) < _y(t, days[1]) && _y(t, days[1]) < _y(t, days[2]), isTrue, reason: 'soonest day first');
      expect(find.text('TODAY · MON 7 DEC'), findsOneWidget);
      expect(find.text('TOMORROW · TUE 8 DEC'), findsOneWidget);
      expect(find.text('in 13 days'), findsOneWidget);

      final early = find.byKey(const ValueKey('myWork_e|2026-12-08'));
      final weddingTomorrow = find.byKey(const ValueKey('myWork_w|2026-12-08'));
      expect(_y(t, early) < _y(t, weddingTomorrow), isTrue, reason: '4:30 AM before 6:00 AM');
      expect(_y(t, days[1]) < _y(t, early), isTrue, reason: 'under its own day');

      expect(find.text('Three Day Bride'), findsNWidgets(2), reason: 'today and tomorrow are both its days');
      expect(find.text('DAY 2 OF 3'), findsOneWidget);
      expect(find.text('DAY 3 OF 3'), findsOneWidget);
      expect(find.text('Time\nnot set'), findsOneWidget, reason: 'the far work has no time yet');
    });

    test('the next work is the first not yet begun: today\'s started works are skipped, a work with no time is not', () {
      final rows = _upcoming;
      expect(nextNotStarted(rows, _today, DateTime(2026, 12, 7, 5))!.key, 'w|2026-12-07');
      expect(nextNotStarted(rows, _today, DateTime(2026, 12, 7, 9))!.key, 't|2026-12-07', reason: 'the 6:00 work has begun');
      expect(nextNotStarted(rows, _today, DateTime(2026, 12, 7, 15))!.key, 'e|2026-12-08', reason: 'both of today\'s have begun');
      expect(nextNotStarted([_row(_booking('x', 'X'), _today, '')], _today, DateTime(2026, 12, 7, 23)), isNotNull, reason: 'no time set');
      expect(nextNotStarted(const [], _today, DateTime(2026, 12, 7)), isNull);
    });

    testWidgets('once today\'s first work has begun, Next moves to the one after (the figures agree)', (t) async {
      myWorksClock = () => DateTime(2026, 12, 7, 9);
      await _open(t);
      final second = find.byKey(const ValueKey('myWork_t|2026-12-07'));
      expect(find.descendant(of: second, matching: find.byKey(const Key('myWorkNextBadge'))), findsOneWidget);
      expect(find.byKey(const Key('myWorkNextBadge')), findsOneWidget);
      expect(t.widget<Text>(find.byKey(const Key('myWorksNext'))).data, 'Today · 2:30 PM');
    });

    testWidgets('only the first work is marked Next; the old date row is gone (the heading carries the date)', (t) async {
      await _open(t);
      expect(find.byKey(const Key('myWorkNextBadge')), findsOneWidget);
      final first = find.byKey(const ValueKey('myWork_w|2026-12-07'));
      expect(find.descendant(of: first, matching: find.byKey(const Key('myWorkNextBadge'))), findsOneWidget);
      expect(find.byIcon(Icons.calendar_today_rounded), findsNothing);
    });

    testWidgets('the figures: next work with no client name, today, week, month, booking value with Indian commas; real 1-px dividers', (t) async {
      await _open(t);
      expect(find.byKey(const Key('myWorksNext')), findsOneWidget);
      expect(t.widget<Text>(find.byKey(const Key('myWorksNext'))).data, 'Today · 6:00 AM');
      expect(find.text('₹6,91,500'), findsOneWidget);
      expect(find.text('Earnings'), findsNothing);
      expect(find.text('Booking value'), findsOneWidget);
      final dividers = find.byKey(const Key('myWorksStripDivider'));
      expect(dividers, findsWidgets);
      final lines = find.descendant(of: dividers, matching: find.byType(ColoredBox));
      expect(lines, findsNWidgets(dividers.evaluate().length));
      for (final e in lines.evaluate()) {
        expect((e.renderObject! as RenderBox).size.width, 1, reason: 'a line, not a grey box');
      }
    });

    testWidgets('Show more asks for 30 more and keeps the list on screen meanwhile', (t) async {
      final many = [for (var i = 0; i < 30; i++) _row(_booking('b$i', 'Bride $i'), '2026-12-${(10 + i ~/ 3).toString().padLeft(2, '0')}', '06:00')];
      await _open(t, total: 45, upcoming: many);
      expect(find.text('Show more (15 more)'), findsOneWidget);
      await t.ensureVisible(find.byKey(const Key('myWorksShowMore')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('myWorksShowMore')));
      await t.pumpAndSettle();
      expect(_asked.map((q) => q.limit), contains(60));
    });

    testWidgets('nothing coming up: a plain empty state, and the figures say so', (t) async {
      await _open(t, upcoming: const [], total: 0);
      expect(find.byKey(const Key('myWorksEmpty')), findsOneWidget);
      expect(find.text('No works coming up'), findsOneWidget);
    });
  });

  group('the travel strip on a multi-day work', () {
    Map<String, dynamic> hint(String day, int pos, int total, [String? next]) => {
          'dayKey': day,
          'position': pos,
          'total': total,
          'next': next == null ? null : {'bookingId': 'x', 'customerName': next, 'serviceStart': '2026-12-08T09:30:00.000Z', 'km': 12, 'durationMin': 25},
        };

    testWidgets('each day of the wedding shows ITS day: 1 of 2 today, 2 of 3 tomorrow (counted with the other works that day)', (t) async {
      await _open(t,
          hints: NextWorkHints.fromJson({
            'distanceReady': true,
            'hints': {'w': hint('2026-12-06', 1, 1)},
            'dayHints': {
              'w': {'2026-12-07': hint('2026-12-07', 1, 2, 'Today Bride'), '2026-12-08': hint('2026-12-08', 2, 3, 'Late Bride')},
              't': {'2026-12-07': hint('2026-12-07', 2, 2)},
              'e': {'2026-12-08': hint('2026-12-08', 1, 3, 'Three Day Bride')},
            },
          }));
      final today = find.byKey(const ValueKey('myWork_w|2026-12-07'));
      final tomorrow = find.byKey(const ValueKey('myWork_w|2026-12-08'));
      expect(find.descendant(of: today, matching: find.text('WORK 1 OF 2 TODAY')), findsOneWidget);
      expect(find.descendant(of: tomorrow, matching: find.text('WORK 2 OF 3 ON 08 DEC 2026')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('myWork_e|2026-12-08')), matching: find.text('WORK 1 OF 3 ON 08 DEC 2026')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('myWork_t|2026-12-07')), matching: find.text('Last work of the day')), findsOneWidget);
    });

    testWidgets('a server with only one hint per work: a multi-day work\'s days get no strip rather than another day\'s', (t) async {
      await _open(t,
          hints: NextWorkHints.fromJson({
            'distanceReady': true,
            'hints': {'w': hint('2026-12-06', 1, 2, 'Someone'), 't': hint('d', 1, 2, 'Far Away')},
          }));
      expect(find.descendant(of: find.byKey(const ValueKey('myWork_w|2026-12-07')), matching: find.byKey(const Key('nextWorkStrip'))), findsNothing);
      expect(find.descendant(of: find.byKey(const ValueKey('myWork_w|2026-12-08')), matching: find.byKey(const Key('nextWorkStrip'))), findsNothing);
      expect(find.descendant(of: find.byKey(const ValueKey('myWork_t|2026-12-07')), matching: find.byKey(const Key('nextWorkStrip'))), findsOneWidget,
          reason: 'a one-day work keeps its hint');
    });
  });

  group('Completed', () {
    testWidgets('a day that is over is there, marked Completed, with "timer not finished"; newest day first', (t) async {
      await _open(t);
      await t.tap(find.text('Completed'));
      await t.pumpAndSettle();
      final q = _asked.firstWhere((q) => q.isCompleted);
      expect(q.month, matches(RegExp(r'^\d{4}-\d{2}$')));
      final over = find.byKey(const ValueKey('myWork_w|2026-12-06'));
      expect(over, findsOneWidget);
      expect(find.descendant(of: over, matching: find.text('COMPLETED')), findsOneWidget, reason: 'the day is over');
      expect(find.descendant(of: over, matching: find.text('TIMER NOT FINISHED')), findsOneWidget);
      expect(find.byKey(const Key('myWorkNextBadge')), findsNothing);
      expect(_y(t, find.byKey(const Key('myWorksDay_2026-12-06'))) < _y(t, find.byKey(const Key('myWorksDay_2026-12-03'))), isTrue);
      expect(find.text('Days done'), findsOneWidget);
      expect(find.text('₹2,30,000'), findsOneWidget);
    });
  });

  group('fits', () {
    testWidgets('a phone shows the whole day heading (not cut off)', (t) async {
      await _open(t, size: const Size(390, 1600));
      final today = find.descendant(of: find.text('TODAY · MON 7 DEC'), matching: find.byType(RichText));
      expect(t.renderObject<RenderParagraph>(today).didExceedMaxLines, isFalse, reason: 'not ellipsized');
      // the old row gave the day's name only half the width (the rule took the other half); the test font is far wider than the app's
      final tomorrow = find.descendant(of: find.text('TOMORROW · TUE 8 DEC'), matching: find.byType(RichText));
      final row = t.getSize(find.byKey(const Key('myWorksDay_2026-12-08'))).width;
      expect(t.getSize(tomorrow).width, greaterThan(row * 0.6));
    });

    for (final (name, size) in [('a phone (390)', const Size(390, 1600)), ('a desktop (1440)', const Size(1440, 1200))]) {
      testWidgets('$name: no overflow on Upcoming or Completed', (t) async {
        await _open(t, size: size);
        expect(t.takeException(), isNull);
        await t.tap(find.text('Completed'));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('a desktop list is no wider than 1000 px', (t) async {
      await _open(t, size: const Size(1440, 1200));
      final row = find.byKey(const ValueKey('myWork_t|2026-12-07'));
      expect(t.getSize(row).width, lessThanOrEqualTo(kMyWorksMaxWidth));
    });
  });
}
