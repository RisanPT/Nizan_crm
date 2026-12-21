// Audit row 60: the Accounts dashboard's headline figures (fixed 104 px cards) overflowed 4 px at the bottom at 1.3× text.
// On phones the cards are at least 104 px and grow with the text. Desktop: golden 'accounts dashboard'.
import 'package:flutter_test/flutter_test.dart';

import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [phone360, phone360Large]) {
    testWidgets('${config.label}: the headline figure cards hold their text', (
      t,
    ) async {
      final screen = phoneScreens().firstWhere(
        (s) => s.name == 'accounts dashboard',
      );
      final run = await pumpPhoneScreen(t, screen, config);
      expect(run.summaries, isEmpty, reason: 'no overflow');
    });
  }
}
