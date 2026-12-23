// Audit row 56: on phones the fleet stat labels were cut with "…" — "Outsour…", "Runn…" (the pills on Vehicles, Drivers…),
// "Pending ap…", "Highest-sp…", "no vehicle c…" (Fleet Expenses' KPI tiles). On phones a pill's one-word label now shrinks
// just enough to show whole (a word can't wrap) and the pills share one height; a KPI tile's label may take up to 3 lines
// and its caption 2, the tiles of a row sharing one height. Wider screens are unchanged (desktop goldens).
// The row's "Under Service chip touches the card edge" was the vehicle card's tag row, fixed as #64 — checked here too.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/fleet_drivers_screen.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/fleet_mobile_ui.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/fleet_vehicles_screen.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/fuel_expenses_screen.dart';
import 'package:nizan_crm/features/fleet/presentation/widgets/fleet_report_widgets.dart';

import '../layout_overflow/fixtures.dart' show fakeApi, page, vehicles;
import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart' show session;

PhoneScreen _screen(String name, String route, Widget Function() build) => PhoneScreen(
  name: name,
  file: 'lib/features/fleet/presentation/screens/fleet_mobile_ui.dart',
  route: route,
  session: session('fleet_manager'),
  api: fakeApi,
  build: (_) => build(),
);

final _screens = [
  _screen('fleet vehicles', '/fleet/vehicles', () => const FleetVehiclesScreen()),
  _screen('fleet drivers', '/fleet/drivers', () => const FleetDriversScreen()),
  _screen('fleet expenses', '/fleet/fuel', () => const FuelExpensesScreen()),
];

/// Every text in [of] that was cut with "…".
List<String> _cut(WidgetTester t, Finder of) => [
  for (final e in find.descendant(of: of, matching: find.byType(RichText)).evaluate())
    if ((e.renderObject! as RenderParagraph).didExceedMaxLines) (e.widget as RichText).text.toPlainText(),
];

/// The baseline's case: a rented 12-seater tempo traveller under service.
Object? _underService(RequestOptions r) {
  if (r.path == '/vehicles') {
    final list = [
      {
        ...vehicles().first,
        '_id': 'v9',
        'name': 'Force Traveller 12-seater',
        'category': 'tempo_traveller',
        'seats': 12,
        'status': 'under_service',
        'ownershipType': 'rented',
      },
    ];
    return r.queryParameters.containsKey('page') ? page(list) : list;
  }
  return fakeApi(r);
}

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [phone360, phone360Large]) {
    testWidgets('${config.label}: an "Under Service" status stays clear of the card edge (#64)', (t) async {
      Rect? status;
      final run = await pumpPhoneScreen(
        t,
        PhoneScreen(
          name: 'fleet vehicles',
          file: 'lib/features/fleet/presentation/screens/fleet_vehicles_screen.dart',
          route: '/fleet/vehicles',
          session: session('fleet_manager'),
          api: _underService,
          build: (_) => const FleetVehiclesScreen(),
        ),
        config,
        inspect: (t) async {
          final f = find.text('Under Service');
          if (f.evaluate().isEmpty) return;
          await t.ensureVisible(f.first);
          await t.pump();
          status = t.getRect(f.first);
        },
      );
      expect(run.summaries, isEmpty);
      expect(status, isNotNull, reason: 'the vehicle is listed');
      expect(status!.right, lessThanOrEqualTo(360 - 16 - 12), reason: 'status $status');
    });
  }

  for (final config in const [phone360, phone360Large]) {
    for (final screen in _screens) {
      testWidgets('${config.label}: ${screen.name} — no stat label is cut; a strip\'s pills share one height', (t) async {
        final cut = <String>[];
        final pillHeights = <double>{};
        var stats = 0;
        final run = await pumpPhoneScreen(
          t,
          screen,
          config,
          inspect: (t) async {
            for (final of in [find.byType(FleetStatStrip), find.byType(FleetKpiGrid)]) {
              for (final e in of.evaluate()) {
                stats++;
                cut.addAll(_cut(t, find.byWidget(e.widget)));
              }
            }
            final strip = find.byType(FleetStatStrip);
            if (strip.evaluate().isNotEmpty) {
              for (final e in find.descendant(of: strip.first, matching: find.byType(AnimatedContainer)).evaluate()) {
                pillHeights.add((e.renderObject! as RenderBox).size.height.roundToDouble());
              }
            }
          },
        );
        expect(run.summaries, isEmpty);
        expect(stats, greaterThan(0), reason: 'the screen shows its stats');
        expect(cut, isEmpty, reason: 'cut with "…"');
        expect(pillHeights.length, lessThanOrEqualTo(1), reason: 'pill heights $pillHeights');
      });
    }
  }
}
