// The portfolio audit of 2026-12-15, app side: a sent-back reel with a long note no longer traps the swipe on a phone (it never scrolls;
// "See all" opens everything), and a full-size photo carries the viewer's name and is covered while the screen is recorded, as the
// videos are. (The work sheet showing what she just sent: portfolio_training_test.dart; a rejected video on the gallery grid:
// artist_gallery_test.dart.) The smaller ones: "Open in Dropbox" says why when this login has no link (it did nothing), and the player's
// outside-link button names where it opens.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nizan_crm/core/security/media_protection.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/artist_gallery_screen.dart' show galleryPlayItem;
import 'package:nizan_crm/features/portfolio/presentation/locked_reel.dart';
import 'package:nizan_crm/features/portfolio/presentation/post_consent_widgets.dart' show openWorkOutside;
import 'package:nizan_crm/features/portfolio/presentation/protected_photo.dart';
import 'package:nizan_crm/features/portfolio/presentation/video_player_view.dart' show PlayItem;
import 'package:nizan_crm/features/portfolio/presentation/work_detail_sheet.dart' show portfolioLinkOpenerProvider;

SendBack _long({int pins = 8, String note = ''}) => SendBack.fromJson({
  'kind': 'reedit',
  'reasons': [
    {'key': 'editing', 'label': 'Editing / cut'},
    {'key': 'audio', 'label': 'Music / sound'},
    {'key': 'colour', 'label': 'Colour'},
  ],
  'note': note,
  'marks': [
    for (var i = 0; i < pins; i++) {'at': 2 + i * 3, 'note': 'Pin note ${i + 1}: the light changes here, cut it'},
  ],
  'byName': 'Fida CD',
  'at': '2026-12-06T09:30:00Z',
});

final _note = List.filled(12, 'The opening is too slow and the music drowns her voice.').join(' ');

void main() {
  for (final size in const [Size(390, 844), Size(360, 640), Size(1440, 900)]) {
    testWidgets(
      'a long send-back at ${size.width.toInt()}×${size.height.toInt()}: the cover never scrolls, so a swipe still moves to the next reel',
      (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final pages = PageController();
        addTearDown(pages.dispose);
        Duration? watchedAt;
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              backgroundColor: Colors.black,
              body: PageView(
                controller: pages,
                scrollDirection: Axis.vertical,
                children: [
                  LockedCover(
                    picture: '',
                    sentBack: _long(note: _note),
                    version: 2,
                    title: 'Reel',
                    onNewVersion: () {},
                    onWatch: () {},
                    onWatchAt: (at) => watchedAt = at,
                  ),
                  const ColoredBox(key: Key('next_reel'), color: Colors.black),
                ],
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'no overflow');
        expect(
          find.descendant(of: find.byType(LockedCover), matching: find.byType(Scrollable)),
          findsNothing,
          reason: 'nothing on the reel scrolls',
        );
        expect(find.byKey(const Key('locked_pin_2')), findsOneWidget);
        expect(find.byKey(const Key('locked_pin_3')), findsNothing, reason: 'three pins on the reel; the rest under See all');
        expect(find.byKey(const Key('locked_new_version')), findsOneWidget, reason: 'the buttons stay on the screen');
        expect(t.getRect(find.byKey(const Key('locked_new_version'))).bottom, lessThanOrEqualTo(size.height));

        // everything, on a sheet of its own; a pin there plays the video from that moment
        await t.tap(find.byKey(const Key('locked_all')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('locked_all_sheet')), findsOneWidget);
        expect(find.byKey(const Key('send_back_pin_7')), findsOneWidget, reason: 'all 8 there');
        expect(find.byKey(const Key('send_back_note')), findsOneWidget);
        await t.ensureVisible(find.byKey(const Key('send_back_pin_7')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('send_back_pin_7')));
        await t.pumpAndSettle();
        expect(watchedAt, const Duration(seconds: 23));
        expect(find.byKey(const Key('locked_all_sheet')), findsNothing, reason: 'the sheet closes to play it');

        // the swipe up goes to the player's pages, not to the cover
        await t.fling(find.byType(LockedCover), const Offset(0, -400), 1200);
        await t.pumpAndSettle();
        expect(pages.page, 1.0);
        expect(find.byKey(const Key('next_reel')), findsOneWidget);
      },
    );
  }

  testWidgets('a short send-back: no "See all"', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LockedCover(
            picture: '',
            sentBack: _long(pins: 2, note: 'Cut the first 10 seconds'),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('locked_all')), findsNothing);
    expect(find.byKey(const Key('locked_pin_1')), findsOneWidget);
  });

  group('a full-size photo', () {
    Future<void> pump(WidgetTester t, {required String mark, bool captured = false}) async {
      final container = ProviderContainer(
        overrides: [viewerWatermarkProvider.overrideWithValue(mark), mediaProtectedProvider.overrideWithValue(mark.isNotEmpty)],
      );
      addTearDown(container.dispose);
      if (captured) container.read(screenCapturedProvider.notifier).debugSet(true);
      await t.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(
              body: ProtectedPhoto(child: SizedBox(key: Key('the_photo'), width: 300, height: 400)),
            ),
          ),
        ),
      );
      await t.pump();
    }

    testWidgets('an artist / reviewer: her name over it; covered while the screen is recorded (iPhone)', (t) async {
      await pump(t, mark: 'Nihala P T · 4f9a21 · 15 Dec 2026');
      expect(find.byKey(const Key('photo_watermark')), findsOneWidget);
      expect(find.text('Nihala P T · 4f9a21 · 15 Dec 2026'), findsOneWidget);
      expect(find.byKey(const Key('secure_cover')), findsNothing);
      await pump(t, mark: 'Nihala P T · 4f9a21 · 15 Dec 2026', captured: true);
      expect(find.byKey(const Key('secure_cover')), findsOneWidget);
    });

    testWidgets('the Creative Director, admin, Marketing, leadership: the photo as it is', (t) async {
      await pump(t, mark: '');
      expect(find.byKey(const Key('the_photo')), findsOneWidget);
      expect(find.byKey(const Key('photo_watermark')), findsNothing);
    });
  });

  group('opening a work outside the app', () {
    Future<List<Uri>> pump(WidgetTester t, String link) async {
      final opened = <Uri>[];
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            portfolioLinkOpenerProvider.overrideWithValue((u) async {
              opened.add(u);
              return true;
            }),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) =>
                    TextButton(onPressed: () => openWorkOutside(context, ref, link), child: const Text('Open in Dropbox')),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('Open in Dropbox'));
      await t.pumpAndSettle();
      return opened;
    }

    testWidgets('no link for this login (an artist, the Artist Head, HR): it says the work opens only in the app — not nothing', (t) async {
      final opened = await pump(t, '');
      expect(opened, isEmpty);
      expect(find.text('This work opens only inside the app.'), findsOneWidget);
    });

    testWidgets('with a link: it opens', (t) async {
      final opened = await pump(t, 'https://www.dropbox.com/scl/fi/x/a.mp4?rlkey=k');
      expect(opened.single.host, 'www.dropbox.com');
      expect(find.text('This work opens only inside the app.'), findsNothing);
    });
  });

  test('the player\'s outside button names where it opens: Dropbox, or Instagram for a post there', () {
    Map<String, dynamic> post(String source) => {
      'id': 'p1',
      'mediaType': 'video',
      'source': source,
      'permalink': source == 'dropbox' ? 'https://www.dropbox.com/scl/fi/x/a.mp4?rlkey=k' : 'https://www.instagram.com/reel/X1/',
      'tags': ['bridal'],
      'publishedDay': '2026-12-01',
      'artists': [],
    };
    Future<bool> opener(Uri u) async => true;
    expect(galleryPlayItem(OthersPost.fromJson(post('dropbox')), opener: opener).outsideLabel, 'Dropbox');
    expect(galleryPlayItem(OthersPost.fromJson(post('instagram')), opener: opener).outsideLabel, 'Instagram');
    const it = PlayItem(title: 'x', outsideLabel: 'Instagram');
    expect(it.copy().outsideLabel, 'Instagram', reason: 'kept when copied');
    expect(it.unlocked().outsideLabel, 'Instagram');
  });
}
