// Autoplay previews in the Artist Gallery and the portfolios (lib/features/portfolio/presentation/tile_preview.dart): a Dropbox video's
// tile plays a short muted, looping preview — on to begin with, each person's own switch; only tiles on the screen in front; at most three
// at once; only the first eight seconds. Instagram posts and photos never make a player.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/auth/access_control.dart';
import 'package:nizan_crm/core/auth/app_role.dart';
import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/core/routing/route_changes.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/marketing/presentation/media/card_preview.dart' show kMaxCardPreviews, kPreviewLength;
import 'package:nizan_crm/features/marketing/presentation/media/clip_player.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/artist_gallery_screen.dart';
import 'package:nizan_crm/features/portfolio/presentation/feed_tile.dart';
import 'package:nizan_crm/features/portfolio/presentation/tile_preview.dart';
import 'package:nizan_crm/features/portfolio/presentation/work_detail_sheet.dart' show portfolioLinkOpenerProvider;
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _post(String id, {String source = 'dropbox', String media = 'video'}) => {
      'id': id,
      'contentType': source == 'dropbox' ? media : 'reel',
      'mediaType': media,
      'picture': '',
      'permalink': source == 'dropbox' ? 'https://www.dropbox.com/scl/fi/x/$id.mp4?rlkey=k' : 'https://www.instagram.com/reel/$id/',
      'publishedDay': '2026-11-20',
      'likes': 0,
      'views': 0,
      'tags': ['bridal'],
      'artists': [
        {'id': 'e1', 'name': 'Nihala'},
      ],
      'myReviews': [],
      'source': source,
      'fileName': '$id.mp4',
      'bookingId': 'b-$id',
      'title': '',
      'workDay': '2026-11-20',
    };

class _Fake extends PortfolioService {
  _Fake(this.posts) : super(Dio(BaseOptions(baseUrl: 'https://api.test/api')));
  final List<Map<String, dynamic>> posts;
  final media = <String>[];

  /// works whose file the server cannot give (Dropbox refused it)
  final refused = <String>{};

  @override
  Future<OthersPage> others(OthersQuery q) async {
    final list = q.work.isEmpty ? posts : posts.where((p) => p['bookingId'] == q.work).toList();
    return OthersPage.fromJson({'page': 1, 'pageSize': 24, 'total': list.length, 'posts': list});
  }

  @override
  Future<PortfolioFilters> filters() async => PortfolioFilters.fromJson({'looks': [], 'districts': [], 'months': []});
  @override
  Future<List<PortfolioArtist>> artists() async => const [];

  @override
  Future<GalleryMedia> itemMedia(String id) async {
    media.add(id);
    if (refused.contains(id)) throw Exception('Dropbox refused the file');
    final p = posts.firstWhere((p) => p['id'] == id);
    return GalleryMedia.fromJson({'id': id, 'mediaType': p['mediaType'], 'fileName': '$id.mp4', 'stream': '/marketing/media/stream/T-$id', 'direct': {'url': 'https://dl.dropboxusercontent.com/$id.mp4'}});
  }
}

/// A stand-in player that remembers what was asked of it.
class _Clip extends ClipPlayer {
  _Clip(this.url);
  final String url;
  static final made = <_Clip>[];
  static Iterable<_Clip> get live => made.where((c) => !c.disposed);
  bool ready = false, playing = false, muted = false, looping = false, disposed = false;
  Duration pos = Duration.zero;
  final seeks = <Duration>[];

  @override
  Future<void> initialize() async => ready = true;
  @override
  bool get isReady => ready;
  @override
  bool get isPlaying => playing;
  @override
  bool get isMuted => muted;
  @override
  Duration get position => pos;
  @override
  Duration get duration => const Duration(minutes: 30);
  @override
  double get aspectRatio => 9 / 16;
  @override
  String? get errorText => null;
  @override
  Future<void> play() async {
    playing = true;
    notifyListeners();
  }

  @override
  Future<void> pause() async => playing = false;
  @override
  Future<void> setMuted(bool m) async => muted = m;
  @override
  Future<void> setLooping(bool l) async => looping = l;
  @override
  Future<void> seekTo(Duration to) async {
    seeks.add(to);
    pos = to;
  }

  @override
  Widget buildView() => const ColoredBox(color: Colors.black);
  @override
  void dispose() {
    disposed = true;
    super.dispose();
  }
}

List<Override> _overrides(_Fake f) => [
      portfolioServiceProvider.overrideWithValue(f),
      effectiveAccessProvider.overrideWithValue(Access(AppRole.fromString('marketing_admin'), const {}, roleKey: 'marketing_admin')),
      portfolioLinkOpenerProvider.overrideWithValue((u) async => true),
      clipPlayerFactoryProvider.overrideWithValue((uri) {
        final c = _Clip(uri.toString());
        _Clip.made.add(c);
        return c;
      }),
    ];

Future<_Fake> _pumpGallery(WidgetTester t, List<Map<String, dynamic>> posts, {Size size = const Size(1440, 1400)}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final f = _Fake(posts);
  await t.pumpWidget(ProviderScope(overrides: _overrides(f), child: MaterialApp(theme: AppTheme.lightTheme, home: const Scaffold(body: ArtistGalleryScreen()))));
  await t.pumpAndSettle();
  return f;
}

Finder _previews() => find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('tile_preview_'));

void main() {
  setUp(() {
    _Clip.made.clear();
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('on to begin with: a Dropbox video plays a muted, looping preview on its tile; an Instagram post and a photo never make a player', (t) async {
    final f = await _pumpGallery(t, [_post('ig1', source: 'instagram'), _post('ph1', media: 'image'), _post('v1')]);
    expect(find.text('Autoplay on'), findsOneWidget);
    expect(find.byKey(const Key('tile_preview_v1')), findsOneWidget);
    expect(_previews(), findsOneWidget);
    expect(f.media, ['v1'], reason: 'only the Dropbox video asks where it plays from');
    final c = _Clip.live.single;
    expect(c.url, 'https://dl.dropboxusercontent.com/v1.mp4', reason: 'straight from Dropbox first, so browsing puts no video through the server');
    expect([c.muted, c.looping, c.playing], [true, true, true]);
  });

  testWidgets('at most three play at once; switching Autoplay off stops them all and is remembered on this device', (t) async {
    await _pumpGallery(t, [for (var i = 1; i <= 5; i++) _post('v$i')]);
    expect(_previews(), findsNWidgets(kMaxCardPreviews));
    expect(_Clip.live, hasLength(kMaxCardPreviews));

    await t.tap(find.byKey(const Key('portfolio_autoplay')));
    await t.pumpAndSettle();
    expect(find.text('Autoplay off'), findsOneWidget);
    expect(_previews(), findsNothing);
    expect(_Clip.live, isEmpty, reason: 'every player let go');
    expect((await SharedPreferences.getInstance()).getBool('portfolio.autoplay'), isFalse);

    await t.tap(find.byKey(const Key('portfolio_autoplay')));
    await t.pumpAndSettle();
    expect(_previews(), findsNWidgets(kMaxCardPreviews));
  });

  testWidgets('a person who switched it off finds it off when the gallery opens', (t) async {
    SharedPreferences.setMockInitialValues({'portfolio.autoplay': false});
    await _pumpGallery(t, [_post('v1')]);
    expect(find.text('Autoplay off'), findsOneWidget);
    expect(_previews(), findsNothing);
    expect(_Clip.made, isEmpty);
  });

  testWidgets('a preview only loops the first eight seconds of the video', (t) async {
    await _pumpGallery(t, [_post('v1')]);
    final c = _Clip.live.single;
    c.pos = kPreviewLength + const Duration(milliseconds: 200);
    c.notifyListeners();
    await t.pump();
    expect(c.seeks, [Duration.zero]);
  });

  testWidgets('one tap plays the whole video with sound: the previews behind stop, and start again when it closes', (t) async {
    await _pumpGallery(t, [for (var i = 1; i <= 4; i++) _post('v$i')]);
    expect(_Clip.live, hasLength(3));
    await t.tap(find.byKey(const Key('gallery_post_v4')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('video_player')), findsOneWidget);
    expect(_Clip.live, hasLength(1), reason: 'only the video in front plays');
    expect(_Clip.live.single.url, contains('v4'));
    expect([_Clip.live.single.muted, _Clip.live.single.playing, _Clip.live.single.looping], [false, true, false]);
    expect(find.text('4 / 4'), findsOneWidget, reason: 'the page\'s videos, one after another');
    await t.tap(find.byKey(const Key('player_prev')));
    await t.pumpAndSettle();
    expect(_Clip.live.single.url, contains('v3'));
    await t.tap(find.byKey(const Key('player_close')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('video_player')), findsNothing);
    expect(_Clip.live, hasLength(3), reason: 'the previews play again');
    expect(t.takeException(), isNull);
  });

  testWidgets('a dialog over the gallery stops its previews (the work in the dialog previews instead); closing it starts them again', (t) async {
    await _pumpGallery(t, [for (var i = 1; i <= 4; i++) _post('v$i')]);
    await t.longPress(find.byKey(const Key('gallery_post_v4'))); // a long press opens the tile's menu
    await t.pumpAndSettle();
    await t.tap(find.text('Details'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('gallery_work_dialog')), findsOneWidget);
    expect(_Clip.live, hasLength(1), reason: 'only the work in front plays');
    expect(_Clip.live.single.url, contains('v4'));
    await t.tap(find.text('Close'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('gallery_work_dialog')), findsNothing);
    expect(_Clip.live, hasLength(3));
    expect(t.takeException(), isNull);
  });

  testWidgets('in the app, screens sit in a nested navigator: the player and dialogs open on the root one and still stop the previews', (t) async {
    t.view.physicalSize = const Size(1440, 1400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final f = _Fake([for (var i = 1; i <= 4; i++) _post('v$i')]);
    final watch = RootRouteWatch();
    addTearDown(watch.dispose);
    await t.pumpWidget(ProviderScope(
      overrides: [..._overrides(f), rootRouteWatchProvider.overrideWithValue(watch)],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        navigatorObservers: [watch],
        // like the app's ShellRoute: the screen lives in a navigator of its own
        home: Navigator(onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => const Scaffold(body: ArtistGalleryScreen()))),
      ),
    ));
    await t.pumpAndSettle();
    expect(_Clip.live, hasLength(3));

    await t.tap(find.byKey(const Key('gallery_post_v4')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('video_player')), findsOneWidget);
    expect(_Clip.live, hasLength(1), reason: 'the previews behind the player stop');
    await t.tap(find.byKey(const Key('player_close')));
    await t.pumpAndSettle();
    expect(_Clip.live, hasLength(3), reason: 'and play again once it closes');

    await t.longPress(find.byKey(const Key('gallery_post_v4')));
    await t.pumpAndSettle();
    await t.tap(find.text('Details'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('gallery_work_dialog')), findsOneWidget);
    expect(_Clip.live, hasLength(1), reason: 'only the work in the dialog previews');
    expect(_Clip.live.single.url, contains('v4'));
    await t.tap(find.text('Close'));
    await t.pumpAndSettle();
    expect(_Clip.live, hasLength(3));
    expect(t.takeException(), isNull);
  });

  testWidgets('a preview shows only once it moves — the picture stays until then (no black box)', (t) async {
    await _pumpGallery(t, [_post('v1')]);
    double opacity() => t.widget<AnimatedOpacity>(find.byKey(const Key('tile_preview_v1'))).opacity;
    expect(opacity(), lessThan(0.05));
    final c = _Clip.live.single;
    c.pos = const Duration(milliseconds: 300);
    c.notifyListeners();
    await t.pumpAndSettle();
    expect(opacity(), 1);
  });

  testWidgets('a video the server cannot give stays a picture and hands its place to the next', (t) async {
    final posts = [for (var i = 1; i <= 4; i++) _post('v$i')];
    t.view.physicalSize = const Size(1440, 1400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final f = _Fake(posts)..refused.add('v1');
    await t.pumpWidget(ProviderScope(overrides: _overrides(f), child: MaterialApp(theme: AppTheme.lightTheme, home: const Scaffold(body: ArtistGalleryScreen()))));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('tile_preview_v1')), findsNothing);
    for (final id in ['v2', 'v3', 'v4']) {
      expect(find.byKey(Key('tile_preview_$id')), findsOneWidget, reason: id);
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('only a tile on screen plays: scrolled out of view it lets go, scrolled back it plays again', (t) async {
    final f = _Fake([_post('v1')]);
    t.view.physicalSize = const Size(400, 600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: _overrides(f),
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: ListView(children: [
            const SizedBox(key: Key('spacer'), height: 1200),
            SizedBox(width: 200, child: FeedTile(key: const Key('tile'), picture: '', caption: 'Nihala', video: true, previewId: 'v1')),
          ]),
        ),
      ),
    ));
    await t.pumpAndSettle();
    expect(_Clip.made, isEmpty, reason: 'below the fold');
    await t.drag(find.byType(ListView), const Offset(0, -1300));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('tile_preview_v1')), findsOneWidget);
    await t.drag(find.byType(ListView), const Offset(0, 1300));
    await t.pumpAndSettle();
    expect(_Clip.live, isEmpty);
    await t.drag(find.byType(ListView), const Offset(0, -1300));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('tile_preview_v1')), findsOneWidget);
    expect(f.media, ['v1'], reason: 'where it plays from was asked once and kept');
  });

  testWidgets('phone: the gallery with previews playing and the switch lays out', (t) async {
    await _pumpGallery(t, [for (var i = 1; i <= 4; i++) _post('v$i')], size: const Size(390, 900));
    expect(find.byKey(const Key('portfolio_autoplay')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  test('which posts preview: a Dropbox video only', () {
    expect(OthersPost.fromJson(_post('v1')).previewId, 'v1');
    expect(OthersPost.fromJson(_post('ph1', media: 'image')).previewId, '');
    expect(OthersPost.fromJson(_post('ig1', source: 'instagram')).previewId, '', reason: 'an Instagram reel has no file the app can play');
    expect(MyPost.fromJson(_post('v2')).previewId, 'v2');
    expect(MyPost.fromJson(_post('ph2', media: 'image')).previewId, '');
  });

  group('where a video plays from (asked once, kept twenty minutes)', () {
    test('asked once while kept; asked again after; a photo has none; a failed ask is not kept', () async {
      var now = DateTime(2026, 12, 3, 10);
      final f = _Fake([_post('v1'), _post('ph1', media: 'image'), _post('v2')])..refused.add('v2');
      final s = PreviewSources(f, now: () => now);
      expect(await s.of('v1'), ['https://dl.dropboxusercontent.com/v1.mp4', 'https://api.test/api/marketing/media/stream/T-v1']);
      await s.of('v1');
      expect(f.media, ['v1']);
      now = now.add(kPreviewSourcesKeep);
      await s.of('v1');
      expect(f.media, ['v1', 'v1'], reason: 'kept only twenty minutes');

      expect(await s.of('ph1'), isEmpty);

      await expectLater(s.of('v2'), throwsException);
      await Future<void>.delayed(Duration.zero);
      f.refused.clear();
      expect(await s.of('v2'), hasLength(2), reason: 'a failed ask is asked again');
    });
  });
}
