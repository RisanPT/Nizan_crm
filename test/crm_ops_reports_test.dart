import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/crm_report/presentation/crm_ops_reports.dart';
import 'package:nizan_crm/features/fleet/controllers/fleet_controller.dart';
import 'package:nizan_crm/features/fleet/data/km_report.dart';
import 'package:nizan_crm/features/fleet/presentation/widgets/km_report_exports.dart';
import 'package:nizan_crm/features/fleet/services/fleet_service.dart';
import 'package:nizan_crm/presentation/common_widgets/export_report_dialog.dart';

// The CRM Head's "Fleet & Inventory" downloads on the CRM Dashboard (2026-12-14): the fleet Km Report's trips / expenses and the
// inventory Stock / Kit Assigned reports — shown to the CRM Head and admin only.

final _report = <String, dynamic>{
  'totals': {
    'km': 42,
    'trips': 1,
    'expenses': {'total': 900, 'count': 1},
  },
  'drivers': [
    {'driverId': 'd1', 'name': 'Dev', 'trips': 1, 'km': 42, 'expenses': 900},
  ],
  'vehicles': [
    {'vehicleId': 'v1', 'name': 'Innova', 'registrationNumber': 'KL 57 Y 6100', 'trips': 1, 'km': 42, 'fuelSpend': 900, 'expenses': 900},
  ],
  'trips': [
    {
      'bookingNumber': 'OPS-1',
      'customerName': 'Lakshmi',
      'driverName': 'Dev',
      'vehicleName': 'Innova',
      'registrationNumber': 'KL 57 Y 6100',
      'startKm': 1000,
      'endKm': 1042,
      'km': 42,
      'completedAt': '2026-12-10T10:00:00.000Z',
    },
  ],
};

class _FakeFleet extends FleetService {
  _FakeFleet(this.json) : super(Dio());
  final Map<String, dynamic> json;
  final calls = <(DateTime, DateTime)>[];

  @override
  Future<KmReport> getKmReport({required DateTime from, required DateTime to}) async {
    calls.add((from, to));
    return KmReport.fromJson(json);
  }
}

AuthSession _session(String role, {bool head = false}) =>
    AuthSession(token: 't', userId: 'u', name: 'U', email: 'u@x', role: role, isDepartmentHead: head);

Future<_FakeFleet> _open(WidgetTester t, AuthSession session, {Map<String, dynamic>? report, Size size = const Size(1280, 900)}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final fleet = _FakeFleet(report ?? _report);
  await t.pumpWidget(
    ProviderScope(
      overrides: <Override>[authSessionProvider.overrideWithValue(session), fleetServiceProvider.overrideWithValue(fleet)],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: const Scaffold(
          body: Center(
            child: ColoredBox(
              color: Color(0xFF601A29),
              child: Padding(padding: EdgeInsets.all(12), child: CrmOpsReportsButton()),
            ),
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
  return fleet;
}

Future<void> _pick(WidgetTester t, String key) async {
  await t.tap(find.byKey(const Key('crm_ops_reports')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('the CRM Head, a CRM department head and admin see it; a CRM member does not', (t) async {
    await _open(t, _session('crm_manager'));
    expect(find.text('Fleet & Inventory'), findsOneWidget);
    await _open(t, _session('crm', head: true));
    expect(find.text('Fleet & Inventory'), findsOneWidget);
    await _open(t, _session('admin'));
    expect(find.text('Fleet & Inventory'), findsOneWidget);
    await _open(t, _session('crm'));
    expect(find.byKey(const Key('crm_ops_reports')), findsNothing);
  });

  testWidgets('the menu: fleet trips and expenses, inventory stock and kits', (t) async {
    await _open(t, _session('crm_manager'));
    await t.tap(find.byKey(const Key('crm_ops_reports')));
    await t.pumpAndSettle();
    for (final k in ['crm_ops_fleet_trips', 'crm_ops_fleet_expenses', 'crm_ops_inv_stock', 'crm_ops_inv_kits']) {
      expect(find.byKey(Key(k)), findsOneWidget, reason: k);
    }
    expect(find.text('FLEET'), findsOneWidget);
    expect(find.text('INVENTORY'), findsOneWidget);
  });

  testWidgets('Fleet trips: pick the dates → the Km Report for them → the trips download', (t) async {
    final fleet = await _open(t, _session('crm_manager'));
    await _pick(t, 'crm_ops_fleet_trips');
    expect(find.text('Fleet trips & km'), findsOneWidget);
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();
    expect(fleet.calls, hasLength(1));
    final now = DateTime.now();
    expect(fleet.calls.single.$1, DateTime(now.year, now.month, 1), reason: 'this month by default');
    final dialog = t.widget<ExportReportDialog<KmTrip>>(find.byType(ExportReportDialog<KmTrip>));
    expect(dialog.title, startsWith('Km Report '));
    expect(dialog.items.single.bookingNumber, 'OPS-1');
    expect(dialog.buildRow(dialog.items.single).last, '42.0');
  });

  testWidgets('Fleet expenses: the vehicles, the drivers and a total line', (t) async {
    await _open(t, _session('crm_manager'));
    await _pick(t, 'crm_ops_fleet_expenses');
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();
    final dialog = t.widget<ExportReportDialog<KmExpenseLine>>(find.byType(ExportReportDialog<KmExpenseLine>));
    expect(dialog.title, startsWith('Fleet Expenses '));
    expect(dialog.items.map((l) => '${l.type} ${l.name}'), ['Vehicle Innova KL 57 Y 6100', 'Driver Dev', 'Total All approved bills']);
  });

  testWidgets('no trips in the days → said so, no empty file', (t) async {
    await _open(t, _session('crm_manager'), report: const {'totals': <String, dynamic>{}, 'drivers': [], 'vehicles': [], 'trips': []});
    await _pick(t, 'crm_ops_fleet_trips');
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();
    expect(find.byType(ExportReportDialog<KmTrip>), findsNothing);
    expect(find.text('No trips completed in these days.'), findsOneWidget);
  });

  testWidgets('Inventory stock and kits open their own date pickers (the inventory team\'s reports)', (t) async {
    await _open(t, _session('crm_manager'));
    await _pick(t, 'crm_ops_inv_stock');
    expect(find.text('Inventory Stock Report'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    await _pick(t, 'crm_ops_inv_kits');
    expect(find.text('Kit Assigned Report'), findsOneWidget);
  });

  testWidgets('fits on a phone', (t) async {
    await _open(t, _session('crm_manager'), size: const Size(390, 844));
    expect(t.takeException(), isNull);
    await t.tap(find.byKey(const Key('crm_ops_reports')));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.byKey(const Key('crm_ops_inv_kits')), findsOneWidget);
  });
}
