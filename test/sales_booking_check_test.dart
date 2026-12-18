// The Sales Dashboard's "Bookings made" and Sales → Monthly Bookings count the same bookings for the same days (one rule:
// sales_rules.dart saleBucketOf, the server's utils/salesBookingCheck.js), and the dashboard shows the bookings behind its figure.
//   flutter test test/sales_booking_check_test.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nizan_crm/core/config/sales_rules.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/bookings/controllers/booking_provider.dart';
import 'package:nizan_crm/features/bookings/data/booking.dart';
import 'package:nizan_crm/features/sales/data/sales_overview.dart';
import 'package:nizan_crm/features/sales/presentation/screens/monthly_bookings_screen.dart';
import 'package:nizan_crm/features/sales/presentation/screens/sales_dashboard_screen.dart';
import 'package:nizan_crm/features/sales/services/sales_overview_service.dart';

final _now = DateTime(2026, 12, 17, 15);

SalesOverview _overview() => SalesOverview.fromJson({
      'range': {'from': '2026-12-01', 'to': '2026-12-17', 'prevFrom': '2026-11-01', 'prevTo': '2026-11-17'},
      'kpis': {'bookings': 2, 'orderValue': 123500, 'avgOrderValue': 61750, 'advance': 20000, 'leads': 159, 'conversion': 1.3},
      'previous': {'bookings': 8, 'orderValue': 400000, 'leads': 120},
      'check': {'total': 6, 'counted': 2, 'waiting': 2, 'cancelled': 1, 'notCounted': 1},
    });

BookingCheckList _list() => BookingCheckList.fromJson({
      'range': {'from': '2026-12-01', 'to': '2026-12-17'},
      'check': {'total': 6, 'counted': 2, 'waiting': 2, 'cancelled': 1, 'notCounted': 1},
      'bookings': [
        {'id': 'b1', 'bookingNumber': 'BK-101', 'customerName': 'Anu', 'status': 'confirmed', 'bucket': 'counted', 'bookedOn': '2026-12-15', 'eventOn': '2027-01-20', 'orderValue': 73500, 'advance': 15000, 'salesperson': 'Safana'},
        {'id': 'b2', 'bookingNumber': 'BK-102', 'customerName': 'Beena', 'status': 'completed', 'bucket': 'counted', 'bookedOn': '2026-12-02', 'eventOn': '2026-12-10', 'orderValue': 50000, 'advance': 5000},
        {'id': 'b3', 'customerName': 'Web request', 'status': 'pending', 'bucket': 'waiting', 'bookedOn': '2026-12-16', 'eventOn': '2027-02-01', 'orderValue': 40000},
        {'id': 'b4', 'customerName': 'Draft', 'status': 'pending', 'bucket': 'waiting', 'bookedOn': '2026-12-12', 'orderValue': 30000},
        {'id': 'b5', 'bookingNumber': 'BK-103', 'customerName': 'Called off', 'status': 'cancelled', 'bucket': 'cancelled', 'bookedOn': '2026-12-05', 'eventOn': '2026-12-28', 'orderValue': 60000},
        {'id': 'b6', 'bookingNumber': 'BK-104', 'customerName': 'Owner entry', 'status': 'confirmed', 'bucket': 'not_counted', 'bookedOn': '2026-12-03', 'eventOn': '2026-12-24', 'orderValue': 20000},
      ],
      'truncated': false,
    });

Booking _booking(String id, {required String status, required DateTime booked, required DateTime event, double total = 10000, double advance = 0, bool counts = true}) =>
    Booking.fromJson({
      '_id': id,
      'customerName': 'Client $id',
      'phone': '9000000000',
      'service': 'Bridal Makeup',
      'bookingNumber': 'BK-$id',
      'status': status,
      'bookingDate': event.toIso8601String(),
      'selectedDates': [event.toIso8601String()],
      'createdAt': booked.toUtc().toIso8601String(),
      'totalPrice': total,
      'advanceAmount': advance,
      'countsTowardSales': counts,
    });

class _Bookings extends BookingNotifier {
  _Bookings(this.items);
  final List<Booking> items;
  @override
  FutureOr<List<Booking>> build() => items;
}

void main() {
  group('one rule', () {
    test('which bookings count, as the server decides it', () {
      expect(saleBucketOf('confirmed', counts: true), SaleBucket.counted);
      expect(saleBucketOf('', counts: true), SaleBucket.counted, reason: 'an old booking with no status is a sale');
      expect(saleBucketOf('Completed', counts: true), SaleBucket.counted);
      expect(saleBucketOf('pending', counts: true), SaleBucket.waiting);
      expect(saleBucketOf('draft', counts: false), SaleBucket.waiting);
      for (final s in ['cancelled', 'Canceled', 'rejected', 'lost']) {
        expect(saleBucketOf(s, counts: true), SaleBucket.cancelled, reason: s);
      }
      expect(saleBucketOf('confirmed', counts: false), SaleBucket.notCounted);
    });

    test('"vs …" compares a month so far with the same days of the month before', () {
      expect(comparisonWindow('2026-12-01', '2026-12-17'), (from: '2026-11-01', to: '2026-11-17'));
      expect(comparisonWindow('2026-03-01', '2026-03-31'), (from: '2026-02-01', to: '2026-02-28'), reason: 'a whole month: the whole month before');
      expect(comparisonWindow('2026-03-01', '2026-03-30'), (from: '2026-02-01', to: '2026-02-28'), reason: 'clamped to its length');
      expect(comparisonWindow('2026-01-01', '2026-01-17'), (from: '2025-12-01', to: '2025-12-17'));
      expect(comparisonWindow('2026-12-14', '2026-12-17'), (from: '2026-12-07', to: '2026-12-10'), reason: 'a week so far (Monday on)');
      expect(comparisonWindow('2026-12-17', '2026-12-17'), isNull, reason: 'one day: the day before, from the server');
      expect(comparisonWindow('2026-12-03', '2026-12-20'), isNull, reason: 'a custom range: the equal window before');
    });
  });

  group('Sales Dashboard', () {
    Future<void> pump(WidgetTester tester, Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          salesOverviewProvider.overrideWith((ref, q) async => _overview()),
          salesBookingCheckProvider.overrideWith((ref, q) async => _list()),
        ],
        child: MaterialApp(
          theme: ThemeData(extensions: [AppTheme.crmThemeExtension]),
          home: Scaffold(body: SalesDashboardScreen(now: _now)),
        ),
      ));
      await tester.pumpAndSettle();
    }

    for (final size in const [Size(390, 2600), Size(1440, 2200)]) {
      testWidgets('${size.width.toInt()}px: "Bookings made" says what it compares with and what it leaves out, and lists them', (tester) async {
        await pump(tester, size);
        expect(find.textContaining('bookings by the day they were made'), findsOneWidget);
        expect(find.text('Bookings made'), findsOneWidget);
        expect(find.text('−6 vs 1 – 17 Nov'), findsOneWidget, reason: 'not "previous period" (which was the 17 days before)');
        expect(find.text('Not counted: 2 waiting · 1 cancelled · 1 not in sales totals'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('kpi-bookings')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('sales-bookings-check')), findsOneWidget);
        expect(tester.takeException(), isNull);
        expect(find.text('Bookings made 1 – 17 Dec 2026'), findsOneWidget);
        expect(find.text('Counted: 2'), findsOneWidget);
        expect(find.text('Waiting to be confirmed: 2'), findsOneWidget);
        expect(find.text('Cancelled, rejected or lost: 1'), findsOneWidget);
        expect(find.text('Not in sales totals: 1'), findsOneWidget);
        expect(find.text('Counted · 2'), findsOneWidget);
        expect(find.text('₹1,23,500'), findsOneWidget, reason: 'the counted rows add up to the order value');
        expect(find.text('BK-101 · Anu'), findsOneWidget);
        expect(find.textContaining('Booked 15 Dec 2026 · Event 20 Jan 2027 · Safana'), findsOneWidget);
        expect(find.byKey(const ValueKey('check-row-b6')), findsOneWidget);
        expect(find.byKey(const ValueKey('sales-bookings-check-monthly')), findsNothing, reason: 'no access to Monthly Bookings here');
        await tester.tap(find.text('Close').last);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('sales-bookings-check')), findsNothing);
      });
    }

    testWidgets('an older server (no breakdown) still reads', (tester) async {
      tester.view.physicalSize = const Size(1440, 2200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          salesOverviewProvider.overrideWith((ref, q) async => SalesOverview.fromJson({
                'range': {'from': '2026-12-01', 'to': '2026-12-17'},
                'kpis': {'bookings': 2},
                'previous': {'bookings': 8},
              })),
        ],
        child: MaterialApp(
          theme: ThemeData(extensions: [AppTheme.crmThemeExtension]),
          home: Scaffold(body: SalesDashboardScreen(now: _now)),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('−6 vs previous period'), findsOneWidget);
      expect(find.textContaining('Not counted'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('Monthly Bookings', () {
    // Made in December: 2 sales, 1 request waiting, 1 cancelled, 1 by a user out of sales totals; 1 made in November (event in Dec).
    final items = [
      _booking('1', status: 'confirmed', booked: DateTime(2026, 12, 15, 11), event: DateTime(2027, 1, 20), total: 73500, advance: 15000),
      _booking('2', status: 'completed', booked: DateTime(2026, 12, 2, 10), event: DateTime(2026, 12, 10), total: 50000, advance: 5000),
      _booking('3', status: 'pending', booked: DateTime(2026, 12, 16, 9), event: DateTime(2027, 2, 1), total: 40000),
      _booking('4', status: 'cancelled', booked: DateTime(2026, 12, 5, 9), event: DateTime(2026, 12, 28), total: 60000),
      _booking('5', status: 'confirmed', booked: DateTime(2026, 12, 3, 9), event: DateTime(2026, 12, 24), total: 20000, advance: 2000, counts: false),
      _booking('6', status: 'confirmed', booked: DateTime(2026, 11, 20, 9), event: DateTime(2026, 12, 12), total: 90000, advance: 9000),
    ];

    Future<void> pump(WidgetTester tester, Widget screen, {Size size = const Size(1400, 1600)}) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          bookingProvider.overrideWith(() => _Bookings(items)),
          salesExcludedCreatorsProvider.overrideWith((ref) async => <String>{}),
        ],
        child: MaterialApp(theme: ThemeData(extensions: [AppTheme.crmThemeExtension]), home: screen),
      ));
      await tester.pump();
      await tester.pump();
    }

    // a stat tile: its label, and its figure beside it
    Finder tile(String label, String value) => find.ancestor(
          of: find.text(label),
          matching: find.byWidgetPredicate(
            (w) => w is Column && w.children.any((c) => c is FittedBox && c.child is Text && (c.child! as Text).data == value),
          ),
        );

    for (final size in const [Size(1400, 1600), Size(400, 1600)]) {
      testWidgets('${size.width.toInt()}px: opened from the dashboard — the same days by booking date, the same Bookings figure', (tester) async {
        await pump(
          tester,
          MonthlyBookingsScreen(initialBasis: 'booked', initialFrom: DateTime(2026, 12, 1), initialTo: DateTime(2026, 12, 17)),
          size: size,
        );
        expect(tester.takeException(), isNull);
        expect(find.text('1 – 17 Dec 2026'), findsOneWidget);
        expect(find.text('By booking (created) date'), findsOneWidget);
        expect(find.text('5 shown'), findsOneWidget, reason: 'every booking made is listed');
        expect(tile('Bookings', '2'), findsOneWidget, reason: '= the dashboard\'s "Bookings made" (2)');
        expect(tile('Revenue', '₹1,23,500'), findsOneWidget, reason: '= its order value');
        expect(tile('Advance', '₹20,000'), findsOneWidget, reason: '= its advance');
        expect(tile('Waiting to confirm', '1'), findsOneWidget);
        expect(tile('Cancelled', '1'), findsOneWidget);
        expect(tile('Not in sales totals', '1'), findsOneWidget);
        expect(find.byKey(const Key('monthly_totals_note')), findsOneWidget);
      });
    }

    testWidgets('opened on its own: this month by event date, totals by the same rule', (tester) async {
      await pump(tester, const MonthlyBookingsScreen());
      expect(find.text('By event date'), findsOneWidget);
    });
  });
}
