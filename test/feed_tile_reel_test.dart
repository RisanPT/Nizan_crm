import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/features/portfolio/presentation/feed_tile.dart';

// 2026-12-04: "the portfolio screen grid card need exact like the instagram reel feed card" — the tile is drawn as Instagram draws a
// reel on a profile's Reels tab: 9:16, square, Instagram's outline play mark with the views at the bottom left, nothing in the
// corner but a pin-style tag when there is something to do.

Future<void> _pump(WidgetTester t, Widget tile) async {
  await t.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: 129, child: tile),
        ),
      ),
    ),
  );
  await t.pump();
}

void main() {
  testWidgets('a reel: 9:16, the play mark then the views at the bottom left — and no name, as on Instagram', (t) async {
    await _pump(t, const FeedTile(key: Key('tile'), picture: '', video: true, views: 5000, byline: 'Amina K'));
    final size = t.getSize(find.byKey(const Key('tile')));
    expect(size.height / size.width, closeTo(16 / 9, 0.01), reason: 'Instagram\'s reel shape');

    final play = t.getRect(find.byKey(const Key('feed_play')));
    final views = t.getRect(find.byKey(const Key('feed_views')));
    expect(find.text('5K'), findsOneWidget);
    expect(play.left, lessThan(views.left), reason: '▷ 5K');
    expect(find.text('Amina K'), findsNothing, reason: '2026-12-04: only the views on the tile');
    expect(t.getSemantics(find.byKey(const Key('tile'))).label, contains('Amina K'));
    expect(play.bottom, greaterThan(size.height - 24), reason: 'at the bottom');
    expect(play.left, lessThan(12), reason: 'at the left');

    // not the old look: no eye, no round play button in the corner
    expect(find.byIcon(Icons.visibility_outlined), findsNothing);
    expect(find.byIcon(Icons.play_circle_fill_rounded), findsNothing);
  });

  testWidgets('a Dropbox reel has no count: only the play mark', (t) async {
    await _pump(t, const FeedTile(picture: '', video: true, byline: 'Ashna'));
    expect(find.byKey(const Key('feed_play')), findsOneWidget);
    expect(find.byKey(const Key('feed_views')), findsNothing);
    expect(find.text('Ashna'), findsNothing);
  });

  testWidgets('a photo has no play mark and nothing written on it', (t) async {
    await _pump(t, const FeedTile(picture: '', caption: 'Fida'));
    expect(find.byKey(const Key('feed_play')), findsNothing);
    expect(find.text('Fida'), findsNothing);
  });

  testWidgets('showName writes the name (a work\'s own files, outside the grid)', (t) async {
    await _pump(t, const FeedTile(picture: '', video: true, caption: 'Full film', showName: true));
    expect(find.text('Full film'), findsOneWidget);
  });

  testWidgets('"Photos due" sits top right as a small dark tag, where Instagram pins', (t) async {
    await _pump(t, const FeedTile(key: Key('tile'), picture: '', video: true, byline: 'Amina K', badge: 'Photos due'));
    final tile = t.getRect(find.byKey(const Key('tile')));
    final badge = t.getRect(find.byKey(const Key('feed_badge')));
    expect(find.text('Photos due'), findsOneWidget);
    expect(tile.right - badge.right, lessThan(10));
    expect(badge.top - tile.top, lessThan(10));
    expect(find.byKey(const Key('feed_play')), findsOneWidget, reason: 'still a reel');
    expect(t.takeException(), isNull);
  });
}
