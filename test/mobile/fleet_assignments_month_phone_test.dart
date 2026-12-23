// Audit row 55: on phones Fleet Assignments' month arrows were 40×40 (a 40 px tap area in a 40 px bar). They are now
// 48×48 in a 48 px bar. This bar is the phone layout only; the desktop's month navigator is a separate widget (desktop
// golden 'fleet assignments' unchanged). The "> 520 → 2 columns" grid of the audit row is in the tablet/desktop layout
// only (phones show a list), so it is left as it is.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [phone360, phone360Large]) {
    testWidgets('${config.label}: the month arrows have a 48 px tap area', (t) async {
      final sizes = <IconData, Size>{};
      final run = await pumpPhoneScreen(
        t,
        phoneScreens().firstWhere((s) => s.name == 'fleet assignments'),
        config,
        inspect: (t) async {
          for (final icon in const [Icons.chevron_left, Icons.chevron_right]) {
            final arrow = find.widgetWithIcon(IconButton, icon).first;
            await t.ensureVisible(arrow);
            await t.pump();
            sizes[icon] = t.getSize(arrow);
          }
        },
      );
      expect(run.summaries, isEmpty);
      for (final e in sizes.entries) {
        expect(e.value.width, greaterThanOrEqualTo(48), reason: '${e.key}');
        expect(e.value.height, greaterThanOrEqualTo(48), reason: '${e.key}');
      }
    });
  }
}
