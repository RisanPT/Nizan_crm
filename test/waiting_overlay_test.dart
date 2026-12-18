// A video waiting for the Creative Director, as its artist sees it: at "90%", not played till approved (the user, 2026-12-16).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nizan_crm/features/portfolio/presentation/feed_tile.dart';

void main() {
  // a grid tile on a wide screen, one on a phone, the work sheet's, the sheet's own picture, a very small one
  for (final w in const [300.0, 128.0, 110.0, 96.0, 60.0]) {
    testWidgets('a ${w.toInt()} px tile: 90% in a ring, the words where they fit, no ▷, no tap through, nothing overflows', (t) async {
      var taps = 0;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: w,
                child: FeedTile(picture: '', video: true, pending: true, onTap: () => taps++),
              ),
            ),
          ),
        ),
      );
      expect(find.byKey(const Key('feed_waiting')), findsOneWidget);
      expect(find.text('90%'), findsOneWidget);
      expect(find.byKey(const Key('feed_play')), findsNothing);
      expect(find.text('Waiting for CD'), findsOneWidget, reason: 'a tile is tall enough for the words');
      final ring = t.widget<CircularProgressIndicator>(find.byType(CircularProgressIndicator));
      expect(ring.value, 0.9, reason: 'a still ring, not a spinner');
      // the tile still opens its sheet (the overlay lets the tap through to it)
      await t.tap(find.byKey(const Key('feed_waiting')));
      expect(taps, 1);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('not waiting: no ring', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: SizedBox(width: 128, child: FeedTile(picture: '', video: true)),
      ),
    );
    expect(find.byKey(const Key('feed_waiting')), findsNothing);
    expect(find.byKey(const Key('feed_play')), findsOneWidget);
  });
}
