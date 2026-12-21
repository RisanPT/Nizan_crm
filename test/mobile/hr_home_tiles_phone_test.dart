// Known phone overflow: HR Home's tiles (grid cells shaped 1.25:1) overflowed 16 px at the bottom at 1.3× text. On phones
// the cells now get taller with the text size (the same shape at normal text). Desktop: golden 'hr home'. This also
// fixes audit row 38 (3 columns at 480–599 px, 1.3× text).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

void main() {
  setUpAll(loadRealFonts);

  // audit row 38: 3 columns from 460 px, so the wide phones (480–599) at 1.3× too
  for (final config in const [
    phone360,
    phone360Large,
    PhoneConfig('480x800 @1.3x', Size(480, 800), 1.3),
    PhoneConfig('560x800 @1.3x', Size(560, 800), 1.3),
  ]) {
    testWidgets('${config.label}: the HR tiles hold their text', (t) async {
      final screen = phoneScreens().firstWhere((s) => s.name == 'HR home');
      final run = await pumpPhoneScreen(t, screen, config);
      expect(run.summaries, isEmpty, reason: 'no overflow');
    });
  }
}
