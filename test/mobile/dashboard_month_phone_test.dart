// Audit row 30: the admin Dashboard's month dropdown overflowed 22 px at 360 px (81 px at 1.3× text): its label had no room
// to shrink. On phones it now ends in "…" inside the dropdown. Desktop: same-day golden 'admin dashboard'.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [phone360, phone360Large]) {
    testWidgets('${config.label}: the month label fits its dropdown', (
      t,
    ) async {
      final screen = phoneScreens().firstWhere(
        (s) => s.name == 'admin dashboard',
      );
      final run = await pumpPhoneScreen(
        t,
        screen,
        config,
        inspect: (t) {
          final dropdown = find.byType(DropdownButton<DateTime>);
          expect(dropdown, findsOneWidget);
          final box = t.getRect(dropdown);
          final label = find
              .descendant(of: dropdown, matching: find.byType(Text))
              .first;
          expect(t.getRect(label).right, lessThanOrEqualTo(box.right));
        },
      );
      expect(run.summaries, isEmpty, reason: 'no overflow');
    });
  }
}
