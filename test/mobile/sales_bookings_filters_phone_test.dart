// Audit row 34: the sales Bookings list's filters ran off a 360 px phone: the FY + date-basis group (106 px over, 195 px at
// 1.3× text), the district dropdown (17 / 90 px) and the package dropdown (34 px). On phones the FY and date basis wrap, and
// the district and package dropdowns fill the row with long names ending in "…". Desktop: same-day golden 'sales bookings'.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [phone360, phone360Large]) {
    testWidgets('${config.label}: every filter dropdown fits the screen', (
      t,
    ) async {
      final screen = phoneScreens().firstWhere(
        (s) => s.name == 'bookings list',
      );
      final run = await pumpPhoneScreen(
        t,
        screen,
        config,
        inspect: (t) async {
          final dropdowns = find.byType(
            DropdownButton<String>,
            skipOffstage: false,
          );
          expect(dropdowns, findsAtLeastNWidgets(4));
          final n = dropdowns.evaluate().length;
          for (var i = 0; i < n; i++) {
            final f = dropdowns.at(i);
            await t.ensureVisible(f);
            await t.pump();
            final r = t.getRect(f);
            expect(r.left, greaterThanOrEqualTo(0), reason: 'dropdown $i');
            expect(r.right, lessThanOrEqualTo(360), reason: 'dropdown $i');
          }
        },
      );
      expect(run.summaries, isEmpty, reason: 'no overflow');
    });
  }
}
