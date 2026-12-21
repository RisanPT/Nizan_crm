// Audit row 61: the Marketing dashboard's quick-link cards (fixed 120 px grid cells) overflowed 4 px at the bottom at 1.3×
// text, 16 times. On phones the cells now get taller with the text size (120 px at normal text). Desktop: golden
// 'marketing dashboard'.
import 'package:flutter_test/flutter_test.dart';

import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [phone360, phone360Large]) {
    testWidgets('${config.label}: the quick-link cards hold their text', (
      t,
    ) async {
      final screen = phoneScreens().firstWhere(
        (s) => s.name == 'marketing dashboard',
      );
      final run = await pumpPhoneScreen(t, screen, config);
      expect(run.summaries, isEmpty, reason: 'no overflow');
    });
  }
}
