// Phase 2, audit row 8: on a phone the artist's My Works call / WhatsApp circles were ~29 px and the MAP chip ~20 px tall. They
// look the same now, but each tap area is at least 44 x 44. (Desktop: test/goldens "artist works" is unchanged.)
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/presentation/screens/artist_works_screen.dart';

import '../layout_overflow/fixtures.dart';
import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

PhoneScreen _screen() => PhoneScreen(
  name: 'artist works',
  file: 'lib/presentation/screens/artist_works_screen.dart',
  route: '/works',
  session: session('artist'),
  api: fakeApi,
  build: (_) => const ArtistWorksScreen(),
);

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [phone360, phone360Large]) {
    testWidgets(
      '${config.label}: call, WhatsApp and MAP each take a 44 px tap',
      (t) async {
        final sizes = <String, Size>{};
        final run = await pumpPhoneScreen(
          t,
          _screen(),
          config,
          inspect: (t) {
            Size tapArea(Finder inside, Type type) => t.getSize(
              find.ancestor(of: inside, matching: find.byType(type)).first,
            );
            sizes['call'] = tapArea(
              find.byIcon(Icons.call_rounded).first,
              InkWell,
            );
            sizes['WhatsApp'] = tapArea(
              find.byIcon(Icons.chat_outlined).first,
              InkWell,
            );
            sizes['MAP'] = tapArea(find.text('MAP').first, GestureDetector);
          },
        );
        expect(run.summaries, isEmpty);
        for (final e in sizes.entries) {
          expect(
            e.value.width,
            greaterThanOrEqualTo(44),
            reason: '${e.key} ${e.value}',
          );
          expect(
            e.value.height,
            greaterThanOrEqualTo(44),
            reason: '${e.key} ${e.value}',
          );
        }
      },
    );
  }
}
