// Found while fixing audit row 44 (added to the audit as row 64): on a phone, a Fleet Vehicles card's tag row (RENTED /
// fuel / category / efficiency, then the status) ran 45 px past a 360 px screen. The tags now wrap left of the status. The
// card is built on phones only.
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/fleet_vehicles_screen.dart';

import '../layout_overflow/fixtures.dart' show fakeApi;
import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart' show session;

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [phone360, phone360Large]) {
    testWidgets('${config.label}: the vehicle cards fit', (t) async {
      final run = await pumpPhoneScreen(
        t,
        PhoneScreen(
          name: 'fleet vehicles',
          file:
              'lib/features/fleet/presentation/screens/fleet_vehicles_screen.dart',
          route: '/fleet/vehicles',
          title: 'Fleet Vehicles',
          session: session('fleet_manager'),
          api: fakeApi,
          build: (_) => const FleetVehiclesScreen(),
        ),
        config,
      );
      expect(run.summaries, isEmpty, reason: 'no overflow');
    });
  }
}
