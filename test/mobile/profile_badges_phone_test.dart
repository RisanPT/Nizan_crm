// Audit row 45: Profile's role + specialty badges overflowed 33 px at 360 px (118 px at 1.3× text) with a long specialty.
// On phones they now wrap, centred, onto a second line. Desktop: same-day golden 'profile'.
import 'package:flutter_test/flutter_test.dart';

import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [phone360, phone360Large]) {
    testWidgets(
      '${config.label}: the role and a long specialty badge both fit, on two lines',
      (t) async {
        final screen = phoneScreens().firstWhere((s) => s.name == 'profile');
        final run = await pumpPhoneScreen(
          t,
          screen,
          config,
          inspect: (t) {
            final role = t.getRect(find.text('ARTIST'));
            final specialty = t.getRect(
              find.text('SENIOR BRIDAL MUA & HAIRSTYLIST (AIRBRUSH, HD)'),
            );
            for (final r in [role, specialty]) {
              expect(r.left, greaterThanOrEqualTo(0));
              expect(r.right, lessThanOrEqualTo(360));
            }
            expect(
              specialty.top,
              greaterThan(role.bottom),
              reason: 'the long one on its own line',
            );
          },
        );
        expect(run.summaries, isEmpty, reason: 'no overflow');
      },
    );
  }
}
