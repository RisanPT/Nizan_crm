// No-income works (2026-12-17): influencer collaborations, marketing shoots and complimentary works — booked like any work, charged
// nothing, left out of sales (their own group in the dashboard's booking check and in Monthly Bookings), their costs marketing cost
// (Work Profit "Marketing work", Marketing Revenue "Free works"). Mirrors the backend's utils/workType.js.
//   flutter test test/no_income_works_test.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:nizan_crm/core/config/sales_rules.dart';
import 'package:nizan_crm/core/config/work_type.dart';
import 'package:nizan_crm/core/models/addon_service.dart';
import 'package:nizan_crm/core/models/service_package.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/accounts/data/work_profit.dart';
import 'package:nizan_crm/features/accounts/presentation/widgets/work_profit_card.dart';
import 'package:nizan_crm/features/bookings/controllers/booking_provider.dart';
import 'package:nizan_crm/features/bookings/data/booking.dart';
import 'package:nizan_crm/features/bookings/presentation/screens/add_booking_screen.dart';
import 'package:nizan_crm/features/marketing/data/marketing_revenue_models.dart';
import 'package:nizan_crm/features/sales/data/sales_overview.dart';
import 'package:nizan_crm/features/sales/presentation/screens/monthly_bookings_screen.dart';
import 'package:nizan_crm/features/sales/presentation/screens/sales_dashboard_screen.dart';
import 'package:nizan_crm/features/sales/services/sales_overview_service.dart';
import 'package:nizan_crm/services/addon_service_service.dart';
import 'package:nizan_crm/services/district_service.dart';
import 'package:nizan_crm/services/package_service.dart';

Booking _booking(String id, {String status = 'confirmed', String workType = 'client', double total = 45000, double valueGiven = 0, bool counts = true}) =>
    Booking.fromJson({
      '_id': id,
      'customerName': 'Client $id',
      'phone': '9000000000',
      'service': 'Bridal Makeup',
      'bookingNumber': 'BK-$id',
      'status': status,
      'bookingDate': DateTime(2026, 12, 20).toIso8601String(),
      'selectedDates': [DateTime(2026, 12, 20).toIso8601String()],
      'createdAt': DateTime(2026, 12, 10, 11).toUtc().toIso8601String(),
      'totalPrice': total,
      'workType': workType,
      'valueGiven': valueGiven,
      'countsTowardSales': counts,
    });

class _Bookings extends BookingNotifier {
  _Bookings(this.items);
  final List<Booking> items;
  @override
  FutureOr<List<Booking>> build() => items;
}

final _now = DateTime(2026, 12, 17, 15);

void main() {
  group('the rule', () {
    test('work types: client is a sale; the other three bring no income', () {
      expect(kWorkTypes, ['client', 'influencer', 'marketing_shoot', 'complimentary']);
      expect(workTypeOf(null), 'client', reason: 'an old booking has none');
      expect(workTypeOf('freebie'), 'client', reason: 'an unknown type is never free');
      expect(isNonPayingWorkType('influencer'), isTrue);
      expect(isNonPayingWorkType('Marketing_Shoot'), isTrue);
      expect(isNonPayingWorkType('client'), isFalse);
      expect(workTypeLabel('complimentary'), 'Complimentary');
      expect(workTypeTag('influencer'), 'Influencer · free');
      expect(workTypeTag('client'), '');
    });

    test('a live free work is its own group — before "not in sales totals"; cancelled / waiting first', () {
      expect(saleBucketOf('confirmed', counts: false, workType: 'influencer'), SaleBucket.nonPaying);
      expect(saleBucketOf('cancelled', counts: false, workType: 'influencer'), SaleBucket.cancelled);
      expect(saleBucketOf('pending', counts: false, workType: 'marketing_shoot'), SaleBucket.waiting);
      expect(saleBucketOf('confirmed', counts: false), SaleBucket.notCounted);
      expect(saleBucketOf('confirmed', counts: true, workType: 'client'), SaleBucket.counted);
    });

    test('a booking carries its work type, value given and influencer handle (and sends them back)', () {
      final b = Booking.fromJson({
        '_id': 'x',
        'customerName': 'Riya',
        'bookingDate': '2026-12-20',
        'workType': 'influencer',
        'valueGiven': 45000,
        'influencerHandle': 'riya.glam',
        'totalPrice': 0,
      });
      expect([b.workType, b.valueGiven, b.influencerHandle, b.isNonPaying, b.isInfluencerWork], ['influencer', 45000, 'riya.glam', true, true]);
      final json = b.toJson();
      expect([json['workType'], json['influencerHandle']], ['influencer', 'riya.glam']);
      final old = Booking.fromJson({'_id': 'y', 'customerName': 'Old', 'bookingDate': '2026-12-20'});
      expect([old.workType, old.valueGiven, old.isNonPaying], ['client', 0, false]);
    });

    test('the check counts free works apart, with the value given', () {
      final c = BookingCheck.fromJson({'total': 5, 'counted': 2, 'waiting': 1, 'cancelled': 0, 'nonPaying': 2, 'notCounted': 0, 'valueGiven': 75000});
      expect([c.nonPaying, c.valueGiven, c.leftOut], [2, 75000, 3]);
      expect(c.leftOutLabel, '1 waiting · 2 free works');
      expect(const BookingCheck(nonPaying: 1).leftOutLabel, '1 free work');
    });

    test('Work Profit and Marketing Revenue read the free works', () {
      final w = WorkProfit.fromJson({'bookingId': 'b1', 'flags': ['marketing'], 'workType': 'influencer', 'valueGiven': 45000, 'profit': -3000});
      expect([w.isMarketing, w.isLoss, w.workType, w.valueGiven], [true, false, 'influencer', 45000]);
      final t = WorkProfitTotals.fromJson({
        'profit': 17000,
        'count': {'works': 2, 'marketing': 1},
        'marketing': {'works': 1, 'cost': 3000, 'valueGiven': 45000, 'paidWorksProfit': 20000},
      });
      expect([t.marketingWorks, t.marketingCost, t.valueGiven, t.paidWorksProfit], [1, 3000, 45000, 20000]);
      final c = RevenueCosts.fromJson({'adSpend': 1000, 'freeWorks': 3000, 'freeWorksCount': 1, 'valueGiven': 45000, 'total': 4000});
      expect([c.freeWorks, c.freeWorksCount, c.valueGiven, c.total], [3000, 1, 45000, 4000]);
    });
  });

  group('the Add Booking form', () {
    Future<void> open(WidgetTester t, Size size) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final router = GoRouter(routes: [GoRoute(path: '/', builder: (_, _) => const Scaffold(body: AddBookingScreen()))]);
      await t.pumpWidget(ProviderScope(
        overrides: <Override>[
          packagesProvider.overrideWith((ref) async => <ServicePackage>[]),
          districtsProvider.overrideWith((ref) async => const []),
          addonServicesProvider.overrideWith((ref) async => <AddonService>[]),
        ],
        child: MaterialApp.router(theme: AppTheme.lightTheme, routerConfig: router),
      ));
      await t.pumpAndSettle();
    }

    Future<void> pick(WidgetTester t, String label) async {
      final field = find.byKey(const Key('ab_work_type'));
      await t.ensureVisible(field);
      await t.tap(field);
      await t.pumpAndSettle();
      await t.tap(find.text(label).last);
      await t.pumpAndSettle();
    }

    for (final size in const [Size(390, 2600), Size(1200, 2600)]) {
      testWidgets('${size.width.toInt()}px: a client work by default; a free work shows its value given, charges ₹0 and takes no discount', (t) async {
        await open(t, size);
        expect(find.text('Client (paid)'), findsOneWidget);
        expect(find.text('Discount'), findsOneWidget);
        expect(find.text('Balance'), findsOneWidget);
        expect(find.byKey(const Key('ab_influencer_work')), findsOneWidget, reason: 'a paid influencer keeps the calendar tick');

        await pick(t, 'Influencer collaboration');
        expect(t.takeException(), isNull);
        expect(find.byKey(const Key('ab_work_type_note')), findsOneWidget);
        expect(find.textContaining('Charged nothing — not a sale'), findsOneWidget);
        expect(find.byKey(const Key('ab_influencer_handle')), findsOneWidget);
        expect(find.byKey(const Key('ab_influencer_work')), findsNothing, reason: 'an influencer collaboration takes the colour itself');
        expect(find.text('Discount'), findsNothing, reason: 'a free work takes no discount');
        expect(find.text('Value given'), findsOneWidget);
        expect(find.text('Charged'), findsOneWidget);
        expect(find.text('Balance'), findsNothing);

        // (a Marketing shoot is not offered here — it is made in Marketing → Shoot Planner)
        await pick(t, 'Complimentary');
        expect(find.byKey(const Key('ab_influencer_handle')), findsNothing);
        expect(find.text('Value given'), findsOneWidget);

        await pick(t, 'Client (paid)');
        expect(find.text('Discount'), findsOneWidget);
        expect(find.byKey(const Key('ab_work_type_note')), findsNothing);
      });
    }
  });

  group('Sales', () {
    BookingCheckList list() => BookingCheckList.fromJson({
          'range': {'from': '2026-12-01', 'to': '2026-12-17'},
          'check': {'total': 3, 'counted': 2, 'waiting': 0, 'cancelled': 0, 'nonPaying': 1, 'notCounted': 0, 'valueGiven': 45000},
          'bookings': [
            {'id': 'b1', 'bookingNumber': 'BK-101', 'customerName': 'Anu', 'status': 'confirmed', 'bucket': 'counted', 'bookedOn': '2026-12-15', 'orderValue': 73500},
            {'id': 'b2', 'bookingNumber': 'BK-102', 'customerName': 'Beena', 'status': 'confirmed', 'bucket': 'counted', 'bookedOn': '2026-12-02', 'orderValue': 50000},
            {'id': 'b3', 'bookingNumber': 'BK-103', 'customerName': 'Riya (collab)', 'status': 'confirmed', 'bucket': 'non_paying', 'workType': 'influencer', 'valueGiven': 45000, 'bookedOn': '2026-12-10', 'orderValue': 0},
          ],
        });
    SalesOverview overview() => SalesOverview.fromJson({
          'range': {'from': '2026-12-01', 'to': '2026-12-17', 'prevFrom': '2026-11-01', 'prevTo': '2026-11-17'},
          'kpis': {'bookings': 2, 'orderValue': 123500, 'avgOrderValue': 61750, 'advance': 20000, 'leads': 100, 'conversion': 2},
          'previous': {'bookings': 2, 'orderValue': 100000, 'leads': 90},
          'check': {'total': 3, 'counted': 2, 'nonPaying': 1, 'valueGiven': 45000},
        });

    for (final size in const [Size(390, 2600), Size(1440, 2200)]) {
      testWidgets('${size.width.toInt()}px: the dashboard says a free work is not counted and lists it with its value given', (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1.0;
        addTearDown(t.view.reset);
        await t.pumpWidget(ProviderScope(
          overrides: [
            salesOverviewProvider.overrideWith((ref, q) async => overview()),
            salesBookingCheckProvider.overrideWith((ref, q) async => list()),
          ],
          child: MaterialApp(theme: ThemeData(extensions: [AppTheme.crmThemeExtension]), home: Scaffold(body: SalesDashboardScreen(now: _now))),
        ));
        await t.pumpAndSettle();
        expect(find.text('Not counted: 1 free work'), findsOneWidget);
        await t.tap(find.byKey(const ValueKey('kpi-bookings')));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        expect(find.text('Free works (not sales): 1'), findsOneWidget);
        expect(find.text('Free works (not sales) · 1'), findsOneWidget);
        expect(find.textContaining('Confirmed · Influencer collaboration'), findsOneWidget, reason: 'the row says what kind of free work');
        expect(find.text('value given'), findsOneWidget);
        expect(find.text('₹45,000'), findsWidgets);
      });
    }

    testWidgets('Monthly Bookings: a free work is out of the totals, in its own tile with the value given, and its card shows ₹0 charged', (t) async {
      t.view.physicalSize = const Size(1400, 1800);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);
      final items = [
        _booking('1', total: 73500),
        _booking('2', workType: 'influencer', total: 0, valueGiven: 45000, counts: false),
      ];
      await t.pumpWidget(ProviderScope(
        overrides: [
          bookingProvider.overrideWith(() => _Bookings(items)),
          salesExcludedCreatorsProvider.overrideWith((ref) async => <String>{}),
        ],
        child: MaterialApp(
          theme: ThemeData(extensions: [AppTheme.crmThemeExtension]),
          home: MonthlyBookingsScreen(initialBasis: 'booked', initialFrom: DateTime(2026, 12, 1), initialTo: DateTime(2026, 12, 17)),
        ),
      ));
      await t.pump();
      expect(t.takeException(), isNull);
      expect(find.text('Free works · value ₹45,000'), findsOneWidget);
      expect(find.byKey(const Key('monthly_totals_note')), findsOneWidget);
      expect(find.byKey(const ValueKey('monthly_free_2')), findsOneWidget);
      expect(find.text('Charged ₹0'), findsOneWidget);
      expect(find.text('Influencer · free'), findsOneWidget);
    });
  });

  testWidgets('Work Profit: a free work is a "Marketing work", never a loss', (t) async {
    final w = WorkProfit.fromJson({
      'bookingId': 'b1',
      'customerName': 'Riya (collab)',
      'flags': ['marketing'],
      'workType': 'influencer',
      'valueGiven': 45000,
      'profit': -3000,
      'costs': {'total': 3000, 'freelance': {'total': 3000, 'byCategory': {'payout': 3000}}},
    });
    await t.pumpWidget(MaterialApp(
      theme: ThemeData(extensions: [AppTheme.crmThemeExtension]),
      home: Scaffold(body: SingleChildScrollView(child: WorkProfitCard(work: w, thinMarginPct: 20))),
    ));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.text('Marketing work'), findsOneWidget);
    expect(find.textContaining('Free work — its cost is marketing cost'), findsOneWidget);
    expect(find.textContaining('Loss'), findsNothing);
  });
}
