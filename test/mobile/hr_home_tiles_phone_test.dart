// Known phone overflow: HR Home's tiles (grid cells shaped 1.25:1) overflowed 16 px at the bottom at 1.3× text. On phones
// the cells now get taller with the text size (the same shape at normal text). Desktop: golden 'hr home'. This also
// fixes audit row 38 (3 columns at 480–599 px, 1.3× text). On a 320 px phone (text 1.16×, PhoneFrame's cap there) a two-line
// title ("Orientation & Training") ran 6 px over the tile: a tile is never shorter than its content (audit row 76).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nizan_crm/core/widgets/phone_frame.dart';

import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

void main() {
  setUpAll(loadRealFonts);

  // audit row 38: 3 columns from 460 px, so the wide phones (480–599) at 1.3× too
  for (final config in [
    phone360,
    phone360Large,
    const PhoneConfig('480x800 @1.3x', Size(480, 800), 1.3),
    const PhoneConfig('560x800 @1.3x', Size(560, 800), 1.3),
    // the smallest phones, at the most text PhoneFrame lets through there
    PhoneConfig('320x640 @max', const Size(320, 640), PhoneFrame.maxTextScaleFor(320)),
    PhoneConfig('340x720 @max', const Size(340, 720), PhoneFrame.maxTextScaleFor(340)),
  ]) {
    testWidgets('${config.label}: the HR tiles hold their text', (t) async {
      final screen = phoneScreens().firstWhere((s) => s.name == 'HR home');
      final run = await pumpPhoneScreen(t, screen, config);
      expect(run.summaries, isEmpty, reason: 'no overflow');
    });
  }
}
