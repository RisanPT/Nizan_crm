// Audit row 33: on Sales home the "End of Day (EOD) Report" title ran 62 px off its card at 360 px (130 px at 1.3× text). On
// phones it now wraps inside the card, with its PDF tag and the Download button whole. Desktop: same-day golden 'sales home'.
import 'package:flutter_test/flutter_test.dart';

import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [phone360, phone360Large]) {
    testWidgets(
      '${config.label}: the EOD title, its PDF tag and Download stay on the card',
      (t) async {
        final screen = phoneScreens().firstWhere((s) => s.name == 'sales home');
        final run = await pumpPhoneScreen(
          t,
          screen,
          config,
          inspect: (t) async {
            final title = find.text('End of Day (EOD) Report');
            await t.ensureVisible(title);
            await t.pump();
            for (final f in [title, find.text('PDF'), find.text('Download')]) {
              expect(
                t.getRect(f.first).right,
                lessThanOrEqualTo(360),
                reason: '$f',
              );
            }
          },
        );
        expect(run.summaries, isEmpty, reason: 'no overflow');
      },
    );
  }
}
