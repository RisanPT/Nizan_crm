// Phase 2, audit row 1: on a phone the Artist Head dashboard's title had ~10 px beside four buttons and wrapped one letter per
// line. Now the title has the full width and the buttons wrap under it. (Desktop: test/goldens "artist head dashboard".)
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/presentation/screens/artist_head_dashboard_screen.dart';

import '../goldens/fakes/ops_fakes.dart';
import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

PhoneScreen _screen() => PhoneScreen(
  name: 'artist head dashboard',
  file: 'lib/presentation/screens/artist_head_dashboard_screen.dart',
  route: '/artist-head',
  session: session('artist_head'),
  overrides: artistHeadOverrides(),
  build: (_) => const ArtistHeadDashboardScreen(),
);

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [phone360, phone360Large]) {
    testWidgets(
      '${config.label}: the title keeps the width of the page; the buttons sit under it',
      (t) async {
        late Rect title, calendar, reviews;
        final run = await pumpPhoneScreen(
          t,
          _screen(),
          config,
          inspect: (t) {
            title = t.getRect(find.textContaining('Artist Head Dashboard'));
            calendar = t.getRect(find.widgetWithText(FilledButton, 'Calendar'));
            reviews = t.getRect(
              find.byKey(const Key('artist_head_reviews_button')),
            );
          },
        );
        expect(run.summaries, isEmpty);
        expect(
          title.width,
          greaterThan(200),
          reason: 'was ~10 px: one letter a line',
        );
        expect(
          title.height,
          lessThan(110),
          reason: 'at most 3 lines (was ~20)',
        );
        expect(
          calendar.top,
          greaterThan(title.bottom),
          reason: 'the buttons are under the title',
        );
        expect(
          reviews.right,
          lessThanOrEqualTo(config.size.width),
          reason: 'every button on screen',
        );
      },
    );
  }
}
