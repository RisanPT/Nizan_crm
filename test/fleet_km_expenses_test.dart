import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/fleet/controllers/fleet_controller.dart';
import 'package:nizan_crm/features/fleet/data/km_report.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/fleet_km_report_screen.dart';

// The Km Report's expense totals (backend GET /fleet/manager/km-report → totals.expenses, vehicles[].expenses, drivers[].expenses):
// approved bills in the total, bills still waiting said apart, the kinds of bill with their share, and the export menu.

final _json = <String, dynamic>{
  'totals': {
    'km': 200,
    'trips': 2,
    'untrackedTrips': 0,
    'avgKmPerTrip': 100,
    'expenses': {
      'total': 9600,
      'count': 4,
      'perKm': 48,
      'byCategory': [
        {'category': 'service', 'label': 'Service & repairs', 'amount': 5000, 'count': 1, 'pct': 52.1},
        {'category': 'fuel', 'label': 'Fuel', 'amount': 3000, 'count': 1, 'pct': 31.3},
        {'category': 'outsource_salary', 'label': 'Outsource driver pay', 'amount': 1200, 'count': 1, 'pct': 12.5},
        {'category': 'toll', 'label': 'Toll', 'amount': 400, 'count': 1, 'pct': 4.2},
      ],
      'pending': {'amount': 1500, 'count': 1},
    },
  },
  'drivers': [
    {'driverId': 'd1', 'name': 'Ravi', 'trips': 2, 'km': 200, 'expenses': 3400},
    {'driverId': 'd2', 'name': 'Outsource Shaji', 'trips': 0, 'km': 0, 'expenses': 1200},
  ],
  'vehicles': [
    {'vehicleId': 'v1', 'name': 'Innova', 'registrationNumber': 'KL 57 Y 6100', 'trips': 2, 'km': 200, 'fuelSpend': 3000, 'costPerKm': 15, 'expenses': 3400},
    {'vehicleId': 'v2', 'name': 'Tempo', 'registrationNumber': 'KL 01 ZZ 0001', 'trips': 0, 'km': 0, 'fuelSpend': 0, 'costPerKm': null, 'expenses': 5000},
  ],
  'trips': [
    {'bookingNumber': 'BK-1', 'customerName': 'Client 1', 'driverName': 'Ravi', 'vehicleName': 'Innova', 'registrationNumber': 'KL 57 Y 6100', 'startKm': 1000, 'endKm': 1100, 'km': 100, 'completedAt': '2026-10-22T05:30:00Z'},
    {'bookingNumber': 'BK-2', 'customerName': 'Client 2', 'driverName': 'Ravi', 'vehicleName': 'Innova', 'registrationNumber': 'KL 57 Y 6100', 'startKm': 2000, 'endKm': 2100, 'km': 100, 'completedAt': '2026-10-23T05:30:00Z'},
  ],
};

Future<void> _pump(WidgetTester t, Map<String, dynamic> json, Size size) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    key: UniqueKey(), // a new report → a new scope (its overrides are fixed once made)
    overrides: [kmReportProvider.overrideWith((ref, range) async => KmReport.fromJson(json))],
    child: MaterialApp(theme: AppTheme.lightTheme, home: const Scaffold(body: FleetKmReportScreen())),
  ));
  await t.pumpAndSettle();
}

void main() {
  test('the model reads the expense totals, the waiting bills and the per-row bills', () {
    final r = KmReport.fromJson(_json);
    expect(r.expenses.total, 9600);
    expect(r.expenses.perKm, 48);
    expect(r.expenses.pendingAmount, 1500);
    expect(r.expenses.byCategory.map((c) => c.category), ['service', 'fuel', 'outsource_salary', 'toll']);
    expect(r.vehicles.last.expenses, 5000);
    expect(r.drivers.last.expenses, 1200);
    final old = KmReport.fromJson({'totals': {'km': 10}, 'drivers': [], 'vehicles': [], 'trips': []});
    expect(old.expenses.total, 0, reason: 'a server without the expense totals still reads');
    expect(old.expenses.byCategory, isEmpty);
  });

  for (final size in const [Size(1440, 1000), Size(390, 1600)]) {
    testWidgets('the expenses tile, the section and the rows at ${size.width.toInt()} wide', (t) async {
      await _pump(t, _json, size);
      expect(t.takeException(), isNull);
      expect(find.text('Expenses'), findsWidgets);
      expect(find.text('₹48.0 per km · ₹1,500 waiting'), findsOneWidget);
      expect(find.byKey(const Key('km_expenses_total')), findsOneWidget);
      expect(t.widget<Text>(find.byKey(const Key('km_expenses_total'))).data, '₹9,600');
      expect(find.text('₹1,500 in 1 bill is still waiting for approval — not in the total.'), findsOneWidget);
      expect(find.text('Service & repairs · 1 bill'), findsOneWidget);
      expect(find.text('₹5,000  ·  52.1%'), findsOneWidget);
      expect(find.text('0 trips · bills ₹1,200'), findsOneWidget, reason: 'an outsourced driver with pay but no trip');
      expect(find.text('2 trips · fuel ₹3,000 · ₹15.0/km · all bills ₹3,400'), findsOneWidget);
      expect(find.text('0 trips · all bills ₹5,000'), findsOneWidget, reason: 'a vehicle with a service bill but no trip');
      expect(find.text('avg 100 km a trip'), findsOneWidget);
    });
  }

  testWidgets('export: trips or expenses; with no bills the section says so', (t) async {
    await _pump(t, _json, const Size(1440, 1000));
    await t.tap(find.byKey(const Key('km_export')));
    await t.pumpAndSettle();
    expect(find.text('Trips'), findsOneWidget);
    expect(find.text('Expenses by vehicle & driver'), findsOneWidget);
    await t.tap(find.text('Expenses by vehicle & driver'));
    await t.pumpAndSettle();
    expect(find.textContaining('Fleet Expenses'), findsWidgets);

    final none = {
      'totals': {'km': 0, 'trips': 0, 'untrackedTrips': 0, 'avgKmPerTrip': 0, 'expenses': {'total': 0, 'count': 0, 'perKm': null, 'byCategory': [], 'pending': {'amount': 0, 'count': 0}}},
      'drivers': [],
      'vehicles': [],
      'trips': [],
    };
    await _pump(t, none, const Size(1440, 1000));
    expect(find.text('No approved bills in these dates.'), findsOneWidget);
    expect(find.text('approved bills'), findsOneWidget);
  });
}
