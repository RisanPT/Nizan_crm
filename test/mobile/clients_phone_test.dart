// Phase 2, audit row 16: on a phone the Clients page had no side margin ("Clients" at x = 0), its six stat cards took three
// rows (about 350 px) before the search and the first client, and at 1.3x text each card's fixed 108 px overflowed by 7–8 px.
// Phones now get the 16 px margin, the cards sit in one row that is swiped sideways ("Swipe for more →"), and a card grows
// with its text. (Desktop: test/goldens "clients directory (same day)" compared before and after on 21 Dec 2026.)
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/widgets/side_scroll_hint.dart';

import '../layout_overflow/fixtures.dart';
import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

PhoneScreen get _screen =>
    phoneScreens().firstWhere((s) => s.name == 'clients list');

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [phone360, phone360Large]) {
    testWidgets(
      '${config.label}: side margin, stat cards in one swiped row, no overflow',
      (t) async {
        final out = <String, double>{};
        var hint = 0;
        final run = await pumpPhoneScreen(
          t,
          _screen,
          config,
          inspect: (t) async {
            out['titleLeft'] = t.getRect(find.text('Clients').first).left;
            out['firstCardTop'] = t
                .getRect(find.text('Total Clients').first)
                .top;
            out['lastCardTop'] = t
                .getRect(find.text('Added This Month').first)
                .top;
            out['firstClientTop'] = t
                .getRect(find.text(clientNames[0], skipOffstage: false).first)
                .top;
            hint = find.text(SideScrollHint.hintText).evaluate().length;
          },
        );
        expect(run.summaries, isEmpty, reason: 'no overflow');
        expect(out['titleLeft'], greaterThanOrEqualTo(16));
        expect(
          out['lastCardTop'],
          closeTo(out['firstCardTop']!, 1),
          reason: 'all six cards in one row',
        );
        expect(hint, 1, reason: 'the row says it scrolls');
        if (config == phone360) {
          // Three rows of cards put the first client near 1,080 px; one row brings it about 220 px up. (The filters, about
          // 490 px, still come first: folding them away on phones is a Phase 4 suggestion, not part of this fix.)
          expect(
            out['firstClientTop'],
            lessThan(900),
            reason: 'the list starts higher',
          );
        }
      },
    );
  }
}
