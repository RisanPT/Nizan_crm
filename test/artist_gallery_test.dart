// The Artist Gallery (lib/features/portfolio/presentation/artist_gallery_screen.dart): every artist's finished work with its source
// (Instagram or Dropbox), and its two ways in for the Creative Director / admin — From Instagram (Meta) and Dropbox links.
// Marketing and the Artist Head see the gallery but do not add to it.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:nizan_crm/core/auth/access_control.dart';
import 'package:nizan_crm/core/auth/app_role.dart';
import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/core/routing/app_router.dart' show isRouteAllowed;
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/marketing/presentation/media/clip_player.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/artist_gallery_screen.dart';
import 'package:nizan_crm/features/portfolio/presentation/feed_tile.dart' show FeedTile;
import 'package:nizan_crm/features/portfolio/presentation/work_detail_sheet.dart' show portfolioLinkOpenerProvider;
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';

Access _a(String role, {bool cd = false}) => Access(AppRole.fromString(role), const {}, creativeDirector: cd, roleKey: role);

Map<String, dynamic> _post(String id, {String source = 'instagram', String media = 'video', String file = '', String booking = '', String title = '', String day = '', String client = ''}) => {
      'id': id,
      'contentType': source == 'dropbox' ? media : 'reel',
      'mediaType': media,
      'picture': '',
      'permalink': source == 'dropbox' ? 'https://www.dropbox.com/scl/fi/x/$file?rlkey=k' : 'https://www.instagram.com/reel/$id/',
      'publishedDay': '2026-11-20',
      'likes': 40,
      'views': 900,
      'tags': ['bridal', 'kozhikode'],
      'artists': [
        {'id': 'e1', 'name': 'Nihala'},
      ],
      'myReviews': [],
      'source': source,
      'fileName': file,
      'bookingId': booking,
      'title': title,
      'workDay': day,
      'client': client,
    };

// the work finder's rows: Amina's two events (the 20th: Nihala + Asna; the 22nd: Fida) and a work nobody is on yet
Map<String, dynamic> _work(String booking, String day, {String client = 'Amina K', List<Map<String, String>> artists = const [], int dayIndex = 1, int dayCount = 1, List<String> otherDays = const [], Map<String, dynamic> gallery = const {}}) => {
      'bookingId': booking,
      'day': day,
      'bookingNumber': 'BK-${booking.substring(1)}',
      'client': client,
      'packages': ['Bridal'],
      'district': 'Kozhikode',
      'dayIndex': dayIndex,
      'dayCount': dayCount,
      'otherDays': otherDays,
      'artists': artists,
      'gallery': gallery,
    };
final _works = [
  _work('b1', '2026-11-22', artists: [{'id': 'e3', 'name': 'Fida', 'role': 'Lead Artist'}], dayIndex: 2, dayCount: 2, otherDays: ['2026-11-20']),
  _work('b1', '2026-11-20', artists: [{'id': 'e1', 'name': 'Nihala', 'role': 'Lead Artist'}, {'id': 'e2', 'name': 'Asna', 'role': 'Assistant'}], dayCount: 2, otherDays: ['2026-11-22'], gallery: {
    'videos': 1,
    'photos': 0,
    'instagram': 1,
    'files': [
      {'id': 'd2', 'fileName': 'reel.mp4', 'title': 'Full film', 'mediaType': 'video'},
    ],
  }),
  _work('bx', '2026-11-19', client: 'Nobody Yet'),
];

/// "Client OK to post" the server puts on a work (post id → its answer) — only for those who may take works out of the app.
final _consents = <String, Map<String, dynamic>>{};

/// More works on the page, for one test (cleared after it).
final _extra = <Map<String, dynamic>>[];

class _Fake extends PortfolioService {
  _Fake() : super(Dio(BaseOptions(baseUrl: 'https://api.test/api')));
  final calls = <String>[];
  final opened = <Uri>[];

  @override
  Future<OthersPage> others(OthersQuery q) async {
    calls.add('others:${q.source}${q.gallery ? ':gallery' : ''}${q.work.isEmpty ? '' : ':work=${q.work}'}${q.part.isEmpty ? '' : ':part=${q.part}'}');
    final all = [
      _post('p1', booking: 'b1', client: 'Amina K'),
      _post('d1', source: 'dropbox', media: 'image', file: 'Amina.jpg'),
      _post('d2', source: 'dropbox', file: 'reel.mp4', booking: 'b1', title: 'Full film', day: '2026-11-20', client: 'Amina K'),
      if (q.work.isNotEmpty) _post('d3', source: 'dropbox', file: 'reel-short.mp4', booking: 'b1', title: 'Reel', day: '2026-11-20', client: 'Amina K'),
      ..._extra,
    ];
    final posts = [
      for (final p in all.where((p) => (q.source.isEmpty || p['source'] == q.source) && (q.work.isEmpty || p['bookingId'] == q.work)))
        if (_consents.containsKey(p['id'])) {...p, 'consent': _consents[p['id']]} else p,
    ];
    return OthersPage.fromJson({'page': 1, 'pageSize': 24, 'total': posts.length, 'posts': posts});
  }

  final workQueries = <GalleryWorkQuery>[];
  @override
  Future<GalleryWorkPage> galleryWorks(GalleryWorkQuery q) async {
    workQueries.add(q);
    return GalleryWorkPage.fromJson({'page': 1, 'pageSize': 30, 'total': _works.length, 'from': '2026-10-08', 'to': '2026-11-21', 'works': _works});
  }

  @override
  Future<PortfolioFilters> filters() async => PortfolioFilters.fromJson({
        'looks': [
          {'value': 'bridal', 'posts': 3},
        ],
        'districts': [],
        'months': [
          {'value': '2026-11', 'posts': 3},
        ],
        'skills': [
          {'value': 'makeup', 'posts': 3},
          {'value': 'draping', 'posts': 1},
        ],
      });

  @override
  Future<List<PortfolioArtist>> artists() async => [const PortfolioArtist(id: 'e1', name: 'Nihala', posts: 3), const PortfolioArtist(id: 'e3', name: 'Fida', skills: ['hair'])];

  final savedCredits = <String, List<Credit>>{};
  @override
  Future<List<Credit>> setItemCredits(String id, List<Credit> credits) async {
    calls.add('credits:$id');
    savedCredits[id] = credits;
    return credits;
  }

  @override
  Future<IgPickPage> instagramPosts({String q = '', bool uncredited = false, int page = 1}) async {
    calls.add('ig:$q:$uncredited:$page');
    return IgPickPage.fromJson({
      'page': 1,
      'pageSize': 24,
      'total': 1,
      'posts': [
        {'id': 'ig1', 'picture': '', 'mediaType': 'video', 'permalink': 'https://www.instagram.com/reel/IG1/', 'publishedDay': '2026-11-21', 'caption': 'Bride day glow', 'artists': []},
      ],
    });
  }

  @override
  Future<void> creditInstagram(String postId, String bookingId, {String day = '', List<Credit>? credits}) async {
    calls.add('credit:$postId:$bookingId:$day');
    sentCredits = credits;
  }

  List<Credit>? sentCredits;

  final sentLinks = <({String link, String title})>[];
  @override
  Future<DropboxAddResult> addDropbox(String bookingId, List<({String link, String title})> links, {String day = '', String title = '', ItemOutcome outcome = ItemOutcome.approved, List<Credit>? credits}) async {
    calls.add('dropbox:$bookingId:$day:${links.length}');
    sentCredits = credits;
    sentLinks.addAll(links);
    return DropboxAddResult.fromJson({
      'work': '#BK-1 · Amina K',
      'day': day,
      'artists': ['Nihala', 'Asna'],
      'added': [
        {'id': 'n1', 'fileName': 'second-film.mp4', 'mediaType': 'video', 'title': 'Highlights'},
      ],
      'skipped': [
        {'link': 'https://www.dropbox.com/scl/fo/f/x', 'reason': 'That is a Dropbox folder — share each photo or video itself.'},
      ],
    });
  }

  @override
  Future<void> removeDropboxWork(String id) async => calls.add('remove:$id');

  @override
  Future<GalleryMedia> itemMedia(String id) async {
    calls.add('media:$id');
    return GalleryMedia.fromJson({'id': id, 'mediaType': id == 'd2' ? 'video' : 'image', 'fileName': 'reel.mp4', 'link': 'https://www.dropbox.com/scl/fi/x/reel.mp4?rlkey=k', 'stream': '/marketing/media/stream/TOKEN'});
  }
}

class _Clip extends ClipPlayer {
  static final opened = <String>[];
  bool _ready = false;
  @override
  Future<void> initialize() async => _ready = true;
  @override
  bool get isReady => _ready;
  @override
  bool get isPlaying => false;
  @override
  bool get isMuted => false;
  @override
  Duration get position => Duration.zero;
  @override
  Duration get duration => const Duration(seconds: 10);
  @override
  double get aspectRatio => 9 / 16;
  @override
  String? get errorText => null;
  @override
  Future<void> play() async {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> setMuted(bool muted) async {}
  @override
  Future<void> seekTo(Duration to) async {}
  @override
  Widget buildView() => const ColoredBox(key: Key('clip_view'), color: Colors.black);
}

Future<_Fake> _pump(WidgetTester t, {Access? access, Size size = const Size(1440, 1400)}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final f = _Fake();
  await t.pumpWidget(ProviderScope(
    overrides: [
      portfolioServiceProvider.overrideWithValue(f),
      effectiveAccessProvider.overrideWithValue(access ?? _a('artist', cd: true)), // the Creative Director
      portfolioLinkOpenerProvider.overrideWithValue((u) async {
        f.opened.add(u);
        return true;
      }),
      clipPlayerFactoryProvider.overrideWithValue((url) {
        _Clip.opened.add(url.toString());
        return _Clip();
      }),
    ],
    child: MaterialApp(theme: AppTheme.lightTheme, home: const Scaffold(body: ArtistGalleryScreen())),
  ));
  await t.pumpAndSettle();
  return f;
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  test('who sees the Artist Gallery and who adds to it', () {
    expect(_a('artist', cd: true).canManageArtistGallery, isTrue, reason: 'the Creative Director');
    expect(_a('admin').canManageArtistGallery, isTrue);
    expect(_a('manager').canManageArtistGallery, isTrue);
    for (final m in ['marketing_admin', 'marketing_manager']) {
      expect(_a(m).canManageArtistGallery, isFalse, reason: '$m sees the gallery but does not add to it');
      expect(_a(m).canSeeArtistGallery, isTrue, reason: m);
    }
    expect(_a('artist', cd: true).canSeeArtistGallery, isTrue);
    expect(_a('artist_head').canManageArtistGallery, isFalse, reason: 'the Artist Head reviews, she does not add');
    expect(_a('artist_head').canSeeArtistGallery, isTrue);
    expect(_a('artist').canSeeArtistGallery, isFalse, reason: 'an artist has her own portfolio');
    expect(_a('sales').canSeeArtistGallery, isFalse);
    expect(isRouteAllowed('/artist-gallery', _a('marketing_admin')), isTrue);
    expect(isRouteAllowed('/artist-gallery', _a('artist', cd: true)), isTrue);
    expect(isRouteAllowed('/artist-gallery', _a('sales')), isFalse);
  });

  testWidgets('every work with where it came from; the source filter asks the server for Instagram or Dropbox only', (t) async {
    final f = await _pump(t);
    expect(find.byKey(const Key('gallery_post_p1')), findsOneWidget);
    expect(find.text('Dropbox'), findsWidgets, reason: 'the Dropbox works carry a badge');
    await _tap(t, find.byKey(const Key('gallery_source_dropbox')));
    expect(f.calls.last, 'others:dropbox:gallery');
    expect(find.byKey(const Key('gallery_post_p1')), findsNothing);
    expect(find.byKey(const Key('gallery_post_d2')), findsOneWidget);
  });

  // 2026-12-04: "remove the name keep only views like instagram" — the bride is no longer written on the tile; it is in the player and the work
  testWidgets('a tile shows no name, only Instagram\'s views — a screen reader still hears the bride', (t) async {
    await _pump(t);
    for (final id in ['p1', 'd2']) {
      final tile = find.byKey(Key('gallery_post_$id'));
      expect(find.descendant(of: tile, matching: find.text('Amina K')), findsNothing, reason: id);
      expect(t.getSemantics(tile).label, contains('Amina K'), reason: id);
    }
    expect(find.descendant(of: find.byKey(const Key('gallery_post_d1')), matching: find.byKey(const Key('feed_byline'))), findsNothing);
  });

  testWidgets('a Dropbox video plays in ONE tap, through the server, with its name and bride; Details opens the work; the Creative Director can take one out', (t) async {
    final f = await _pump(t);
    await _tap(t, find.byKey(const Key('gallery_post_d2')));
    expect(find.byKey(const Key('video_player')), findsOneWidget);
    expect(f.calls, contains('media:d2'));
    expect(_Clip.opened.last, 'https://api.test/api/marketing/media/stream/TOKEN');
    expect(find.byKey(const Key('clip_view')), findsOneWidget);
    expect(t.widget<Text>(find.byKey(const Key('player_title'))).data, 'Full film');
    expect(t.widget<Text>(find.byKey(const Key('player_byline'))).data, 'Amina K');
    await _tap(t, find.byKey(const Key('player_details')));
    expect(find.byKey(const Key('video_player')), findsNothing);
    expect(find.text('From Dropbox · reel.mp4'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('gallery_work_dialog')), matching: find.text('Amina K')), findsOneWidget, reason: 'the bride in the work too');
    await _tap(t, find.byKey(const Key('gallery_remove')));
    await _tap(t, find.byKey(const Key('gallery_remove_yes')));
    expect(f.calls, contains('remove:d2'));
  });

  // the 2026-12-15 audit: a video kept out as Rejected — for training autoplayed on the grid and a tap opened the player
  testWidgets('a rejected video (heads only) is marked, never previewed, and a tap opens the work with why — not the player', (t) async {
    _extra.add({
      ..._post('r1', source: 'dropbox', file: 'retake.mp4', booking: 'b1', title: 'Retake', day: '2026-11-20', client: 'Amina K'),
      'rejected': true,
      'status': 'rejected',
      'rejection': {'reasons': [{'key': 'editing', 'label': 'Editing (colour, cuts, music)'}], 'note': '', 'byName': 'Hasna Head', 'at': '2026-12-06T05:00:00.000Z'},
    });
    addTearDown(_extra.clear);
    await _pump(t);
    final tile = find.byKey(const Key('gallery_post_r1'));
    expect(find.descendant(of: tile, matching: find.text('Rejected')), findsOneWidget);
    expect(t.widget<FeedTile>(tile).previewId, '', reason: 'no autoplay preview');
    expect(t.widget<FeedTile>(find.byKey(const Key('gallery_post_d2'))).previewId, 'd2', reason: 'the others still preview');
    await _tap(t, tile);
    expect(find.byKey(const Key('video_player')), findsNothing);
    expect(find.byKey(const Key('gallery_work_dialog')), findsOneWidget);
  });

  testWidgets('Client OK to post (2026-12-10): without her yes the tile and the work say so, and Open in Dropbox asks first', (t) async {
    _consents
      ..['d2'] = {'state': 'no', 'source': 'review', 'at': '2026-12-06T10:00:00Z'}
      ..['d1'] = {'state': 'yes', 'source': 'staff', 'byName': 'Riya', 'at': '2026-12-07T10:00:00Z'};
    addTearDown(_consents.clear);
    final f = await _pump(t);
    // the tile: a tag where she has not said yes — never on her yes
    final badges = find.descendant(of: find.byKey(const Key('gallery_post_d2')), matching: find.byKey(const Key('feed_badge')));
    expect(find.descendant(of: badges, matching: find.text('Not OK to post')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('gallery_post_d1')), matching: find.byKey(const Key('feed_badge'))), findsNothing);
    // the player says so too, and Dropbox asks
    await _tap(t, find.byKey(const Key('gallery_post_d2')));
    expect(t.widget<Text>(find.byKey(const Key('player_consent'))).data, 'Client: not OK to post');
    await _tap(t, find.byKey(const Key('player_open_outside')));
    expect(find.text("She hasn't agreed to posting. Open anyway?"), findsOneWidget);
    expect(t.widget<Text>(find.byKey(const Key('consent_warning_why'))).data, contains('In her review form'));
    await _tap(t, find.byKey(const Key('consent_cancel')));
    expect(f.opened, isEmpty, reason: 'not opened without a yes');
    await _tap(t, find.byKey(const Key('player_open_outside')));
    await _tap(t, find.byKey(const Key('consent_open_anyway')));
    expect(f.opened.single.toString(), contains('dropbox.com'));
    await _tap(t, find.byKey(const Key('player_details')));
    // the work: her answer, where it came from — and its Open in Dropbox asks too
    expect(find.byKey(const Key('consent_chip_no')), findsOneWidget);
    expect(find.textContaining('In her review form'), findsOneWidget);
    await _tap(t, find.text('Open in Dropbox'));
    expect(find.byKey(const Key('consent_warning')), findsOneWidget);
    await _tap(t, find.byKey(const Key('consent_cancel')));
    expect(f.opened.length, 1);
    await _tap(t, find.text('Close'));
    // her yes: opens at once
    await _tap(t, find.byKey(const Key('gallery_post_d1')));
    expect(find.byKey(const Key('consent_chip_yes')), findsOneWidget);
    await _tap(t, find.text('Open in Dropbox'));
    expect(find.byKey(const Key('consent_warning')), findsNothing);
    expect(f.opened.length, 2);
    expect(t.takeException(), isNull);
  });

  testWidgets('an Instagram post opens on Instagram; nobody can take it out here', (t) async {
    final f = await _pump(t);
    await _tap(t, find.byKey(const Key('gallery_post_p1')));
    expect(find.text('From Instagram'), findsOneWidget);
    expect(find.byKey(const Key('gallery_remove')), findsNothing);
    await _tap(t, find.text('Open on Instagram'));
    expect(f.opened.single.toString(), 'https://www.instagram.com/reel/p1/');
  });

  testWidgets('Add work → From Instagram (Meta): the posts not credited yet; credit one to a work', (t) async {
    final f = await _pump(t);
    await _tap(t, find.byKey(const Key('gallery_add')));
    expect(find.byKey(const Key('gallery_add_chooser')), findsOneWidget);
    await _tap(t, find.byKey(const Key('gallery_add_instagram')));
    expect(f.calls, contains('ig::true:1'), reason: 'only posts not credited yet, to begin with');
    expect(find.text('Bride day glow'), findsOneWidget);
    expect(find.textContaining('Not credited yet'), findsOneWidget);
    await _tap(t, find.byKey(const Key('ig_credit_ig1')));
    expect(find.byKey(const Key('work_finder')), findsOneWidget, reason: 'the work finder, not the old booking list');
    await _tap(t, find.byKey(const Key('work_row_b1_2026-11-22')));
    // who did what: the wedding day's people (Fida), her part to say
    expect(find.byKey(const Key('credits_dialog')), findsOneWidget);
    expect(find.byKey(const Key('credit_row_e3')), findsOneWidget);
    expect(find.byKey(const Key('credit_row_e1')), findsNothing, reason: 'not the engagement\'s artists');
    expect(find.byKey(const Key('credit_unset_e3')), findsOneWidget);
    await _tap(t, find.byKey(const Key('credit_e3_makeup')));
    await _tap(t, find.byKey(const Key('credits_save')));
    expect(f.calls, contains('credit:ig1:b1:2026-11-22'), reason: 'the wedding day: Fida is credited, not the engagement\'s artists');
    expect(f.sentCredits, [(id: 'e3', name: 'Fida', part: 'makeup')]);
    expect(find.text('Credited to Amina K · #BK-1 · 22 Nov (Makeup · Fida)'), findsOneWidget);
  });

  testWidgets('Add work → Dropbox link: the work day (who gets it, what is there), then one row per video — paste several, add, remove — each with a name', (t) async {
    final f = await _pump(t);
    String linkOf(int i) => t.widget<TextField>(find.byKey(Key('dbx_link_$i'))).controller!.text;
    await _tap(t, find.byKey(const Key('gallery_add')));
    await _tap(t, find.byKey(const Key('gallery_add_dropbox')));
    final add = find.byKey(const Key('dbx_add'));
    expect(t.widget<ButtonStyleButton>(add).onPressed, isNull, reason: 'no work, no links yet');
    await _tap(t, find.byKey(const Key('dbx_pick_work')));
    await _tap(t, find.byKey(const Key('work_row_b1_2026-11-20')));
    // who did what: the engagement day's people, each part to say (nothing typed on the booking says it here)
    expect(find.byKey(const Key('credit_row_e1')), findsOneWidget, reason: 'the engagement day\'s artists');
    expect(find.byKey(const Key('credit_row_e2')), findsOneWidget);
    expect(find.byKey(const Key('credit_row_e3')), findsNothing, reason: 'not the wedding\'s');
    await _tap(t, find.byKey(const Key('credit_e1_makeup')));
    await _tap(t, find.byKey(const Key('credit_e2_draping')));
    expect(find.byKey(const Key('credit_unset_e2')), findsNothing);
    expect(find.textContaining('Her other day (22 Nov) is a separate work'), findsOneWidget);
    expect(find.text('Already here: Full film (video), 1 Instagram post'), findsOneWidget, reason: 'so the second video is not the first again');
    // several links pasted into one row → one row each (and an empty one for the next)
    await t.enterText(
      find.byKey(const Key('dbx_link_0')),
      'https://www.dropbox.com/scl/fi/a/second-film.mp4?rlkey=1\nhttps://www.dropbox.com/scl/fi/b/bride.jpg?rlkey=2 https://www.dropbox.com/scl/fo/f/x',
    );
    await t.pumpAndSettle();
    expect([linkOf(0), linkOf(1), linkOf(2), linkOf(3)], [
      'https://www.dropbox.com/scl/fi/a/second-film.mp4?rlkey=1',
      'https://www.dropbox.com/scl/fi/b/bride.jpg?rlkey=2',
      'https://www.dropbox.com/scl/fo/f/x',
      '',
    ]);
    expect(find.text('second-film.mp4 · video'), findsOneWidget);
    expect(find.text('A folder — share each video or photo itself'), findsOneWidget);
    expect(t.widget<TextField>(find.byKey(const Key('dbx_name_2'))).enabled, isFalse, reason: 'a folder gets no name');
    expect(find.text('1 video · 1 photo · 1 can\'t be added'), findsOneWidget);
    // + Add another video, then ✕ takes it away
    await _tap(t, find.byKey(const Key('dbx_add_row')));
    expect(find.byKey(const Key('dbx_link_4')), findsOneWidget);
    await _tap(t, find.byKey(const Key('dbx_remove_4')));
    expect(find.byKey(const Key('dbx_link_4')), findsNothing);
    // Enter after a link → the next row
    await t.enterText(find.byKey(const Key('dbx_link_3')), 'https://www.dropbox.com/scl/fi/c/reel.MOV?rlkey=3\n');
    await t.pumpAndSettle();
    expect([linkOf(3), linkOf(4)], ['https://www.dropbox.com/scl/fi/c/reel.MOV?rlkey=3', '']);
    // the same link twice goes once
    await t.enterText(find.byKey(const Key('dbx_link_4')), 'https://www.dropbox.com/scl/fi/a/second-film.mp4?rlkey=1');
    await t.pumpAndSettle();
    expect(find.text('second-film.mp4 — the same link as row 1'), findsOneWidget);
    await t.enterText(find.byKey(const Key('dbx_name_0')), 'Highlights');
    await t.enterText(find.byKey(const Key('dbx_name_3')), 'Reel');
    await t.pumpAndSettle();
    expect(find.text('Add 4 to the gallery'), findsOneWidget);
    // nobody credited: it cannot be added
    await _tap(t, find.byKey(const Key('credit_on_e1')));
    await _tap(t, find.byKey(const Key('credit_on_e2')));
    expect(find.byKey(const Key('credit_none')), findsOneWidget);
    expect(t.widget<ButtonStyleButton>(add).onPressed, isNull, reason: 'credit at least one person');
    await _tap(t, find.byKey(const Key('credit_on_e1')));
    await _tap(t, find.byKey(const Key('credit_on_e2')));
    await _tap(t, add);
    expect(f.calls, contains('dropbox:b1:2026-11-20:4'));
    expect(f.sentCredits, [(id: 'e1', name: 'Nihala', part: 'makeup'), (id: 'e2', name: 'Asna', part: 'draping')], reason: 'the parts kept through switching off and on');
    expect(f.sentLinks.map((l) => l.title), ['Highlights', '', '', 'Reel']);
    expect(find.text('Added 1 to Amina K · #BK-1 · 20 Nov'), findsOneWidget);
    expect(find.text('In the gallery and in the portfolios of Nihala, Asna.'), findsOneWidget);
    expect(find.text('Highlights'), findsOneWidget);
    expect(find.textContaining('Dropbox folder'), findsOneWidget);
    // more for the same work: one empty row again, and it remembers what was just added
    await _tap(t, find.byKey(const Key('dbx_more')));
    expect([linkOf(0), find.byKey(const Key('dbx_link_1')).evaluate().isEmpty], ['', true]);
    expect(find.text('Already here: Full film (video), Highlights (video), 1 Instagram post'), findsOneWidget);
  });

  testWidgets('the work finder: the bride / phone / booking search, an artist, dates, "nothing yet"; a day nobody is on cannot be picked', (t) async {
    final f = await _pump(t);
    await _tap(t, find.byKey(const Key('gallery_add')));
    await _tap(t, find.byKey(const Key('gallery_add_dropbox')));
    await _tap(t, find.byKey(const Key('dbx_pick_work')));
    expect(f.workQueries.last.query, {'page': 1}, reason: 'nothing asked: the server\'s last 45 days');
    expect(find.text('Last 45 days'), findsOneWidget);
    expect(find.text('3 work days · 8 Oct – 21 Nov'), findsOneWidget);
    expect(find.text('Day 2 of 2 (also 20 Nov)'), findsNothing);
    expect(find.text('Bridal · Kozhikode · Day 2 of 2 (also 20 Nov)'), findsOneWidget);
    expect(find.text('Nihala (lead), Asna'), findsOneWidget);
    expect(find.text('1 video · 1 Instagram'), findsOneWidget);
    expect(find.text('Sun, 22 Nov 2026'), findsOneWidget, reason: 'a header per day');
    // the bride's name (or phone / booking number) — any date
    await t.enterText(find.byKey(const Key('work_search')), 'amina');
    await t.pump(const Duration(milliseconds: 400));
    await t.pumpAndSettle();
    expect(f.workQueries.last.query, {'q': 'amina', 'page': 1});
    expect(find.text('Any date'), findsOneWidget);
    // an artist
    await _tap(t, find.byKey(const Key('work_artist')));
    await _tap(t, find.text('Fida').last);
    expect(f.workQueries.last.query, {'q': 'amina', 'artist': 'e3', 'page': 1});
    // the last 7 days
    await _tap(t, find.byKey(const Key('work_dates')));
    await _tap(t, find.byKey(const Key('work_dates_7')));
    final ymd = DateFormat('yyyy-MM-dd');
    final now = DateTime.now();
    expect(f.workQueries.last.query, {'q': 'amina', 'artist': 'e3', 'from': ymd.format(now.subtract(const Duration(days: 6))), 'to': ymd.format(now), 'page': 1});
    // only the works with nothing in the gallery yet
    await _tap(t, find.byKey(const Key('work_empty')));
    expect(f.workQueries.last.empty, isTrue);
    await _tap(t, find.byKey(const Key('work_clear')));
    expect(f.workQueries.last.query, {'page': 1});
    // nobody on it: shown, greyed, not pickable
    expect(find.text('Nobody on this day yet — add the artists to the booking first.'), findsOneWidget);
    await _tap(t, find.byKey(const Key('work_row_bx_2026-11-19')));
    expect(find.byKey(const Key('work_finder')), findsOneWidget, reason: 'still open');
  });

  testWidgets('a work with two videos: each plays by its own name, and "More from this work" opens the other', (t) async {
    final f = await _pump(t);
    expect(f.calls.first, 'others::gallery', reason: 'the gallery\'s own view (everyone\'s work, with the work it shows)');
    await _tap(t, find.byKey(const Key('gallery_post_d2')));
    expect(t.widget<Text>(find.byKey(const Key('player_title'))).data, 'Full film', reason: 'the player shows the video\'s name');
    await _tap(t, find.byKey(const Key('player_details')));
    expect(find.byKey(const Key('gallery_work_title')), findsOneWidget);
    expect(f.calls, contains('others::gallery:work=b1'));
    expect(find.text('More from this work (2)'), findsOneWidget);
    expect(find.text('Reel'), findsOneWidget);
    expect(find.text('Instagram post'), findsOneWidget);
    await _tap(t, find.byKey(const Key('gallery_more_d3')));
    expect(t.widget<Text>(find.byKey(const Key('gallery_work_title'))).data, 'Reel');
    expect(find.text('From Dropbox · reel-short.mp4'), findsOneWidget);
    // Play: the work's two videos, one after the other
    await _tap(t, find.byKey(const Key('gallery_show')));
    expect(t.widget<Text>(find.byKey(const Key('player_title'))).data, 'Reel');
    expect(t.widget<Text>(find.byKey(const Key('player_count'))).data, '2 / 2');
    expect(find.byKey(const Key('player_details')), findsNothing, reason: 'opened from the work itself');
    await _tap(t, find.byKey(const Key('player_prev')));
    expect(t.widget<Text>(find.byKey(const Key('player_title'))).data, 'Full film');
  });

  testWidgets('the Artist Head sees the gallery but has no Add work', (t) async {
    await _pump(t, access: _a('artist_head'));
    expect(find.byKey(const Key('gallery_post_p1')), findsOneWidget);
    expect(find.byKey(const Key('gallery_add')), findsNothing);
  });

  testWidgets('Marketing sees every work and can play a Dropbox video, but has no Add work and cannot take one out', (t) async {
    final f = await _pump(t, access: _a('marketing_admin'));
    expect(find.byKey(const Key('gallery_post_p1')), findsOneWidget);
    expect(find.byKey(const Key('gallery_post_d2')), findsOneWidget);
    expect(find.byKey(const Key('gallery_add')), findsNothing);
    await _tap(t, find.byKey(const Key('gallery_post_d2')));
    expect(f.calls, contains('media:d2'));
    expect(find.byKey(const Key('clip_view')), findsOneWidget);
    await _tap(t, find.byKey(const Key('player_details')));
    expect(find.byKey(const Key('gallery_work_dialog')), findsOneWidget);
    expect(find.byKey(const Key('gallery_remove')), findsNothing);
  });

  for (final leader in ['ceo', 'executive_director']) {
    testWidgets('$leader: sees every work and plays a Dropbox video — no Add work, cannot take one out (2026-12-04)', (t) async {
      final f = await _pump(t, access: _a(leader));
      expect(find.byKey(const Key('gallery_post_p1')), findsOneWidget);
      expect(find.byKey(const Key('gallery_post_d2')), findsOneWidget);
      expect(find.byKey(const Key('gallery_add')), findsNothing);
      await _tap(t, find.byKey(const Key('gallery_post_d2')));
      expect(f.calls, contains('media:d2'));
      expect(find.byKey(const Key('clip_view')), findsOneWidget);
      await _tap(t, find.byKey(const Key('player_details')));
      expect(find.byKey(const Key('gallery_work_dialog')), findsOneWidget);
      expect(find.byKey(const Key('gallery_remove')), findsNothing);
    });
  }

  testWidgets('phone: the gallery and both Add work dialogs lay out', (t) async {
    await _pump(t, size: const Size(390, 900));
    expect(t.takeException(), isNull);
    await _tap(t, find.byKey(const Key('gallery_add')));
    await _tap(t, find.byKey(const Key('gallery_add_dropbox')));
    expect(find.byKey(const Key('dbx_add_dialog')), findsOneWidget);
    expect(t.takeException(), isNull);
    await _tap(t, find.byKey(const Key('dbx_pick_work')));
    expect(find.byKey(const Key('work_finder')), findsOneWidget);
    expect(t.takeException(), isNull);
    await _tap(t, find.byKey(const Key('work_row_b1_2026-11-20')));
    await t.enterText(
      find.byKey(const Key('dbx_link_0')),
      'https://www.dropbox.com/scl/fi/a/a-very-long-file-name-for-the-full-wedding-film.mp4?rlkey=1\nhttps://www.dropbox.com/scl/fi/b/reel.mp4?rlkey=2',
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('dbx_work')), findsOneWidget);
    expect(find.byKey(const Key('dbx_link_2')), findsOneWidget, reason: 'two rows and an empty one');
    expect(t.takeException(), isNull);
    await t.ensureVisible(find.byKey(const Key('dbx_add_row')));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });

  testWidgets('who did which part: the player and the work say it; the Creative Director edits it (someone else too); the Skill filter', (t) async {
    final f = await _pump(t);
    // the Skill filter: the parts with works, asked of the server
    await _tap(t, find.byKey(const Key('gallery_skill')));
    await _tap(t, find.text('Saree draping · 1').last);
    expect(f.calls, contains('others::gallery:part=draping'));
    // a Dropbox video's work: Edit credits — Nihala on it; Fida (not on the booking) added for the hair
    await _tap(t, find.byKey(const Key('gallery_post_d1')));
    await _tap(t, find.byKey(const Key('gallery_edit_credits')));
    expect(find.byKey(const Key('credits_dialog')), findsOneWidget);
    expect(find.byKey(const Key('credit_unset_e1')), findsOneWidget, reason: 'her part not set yet');
    await _tap(t, find.byKey(const Key('credit_e1_makeup')));
    await _tap(t, find.byKey(const Key('credit_add_someone')));
    expect(find.byKey(const Key('credit_person_e1')), findsNothing, reason: 'already on it');
    await _tap(t, find.byKey(const Key('credit_person_e3')));
    expect(find.byKey(const Key('credit_unset_e3')), findsNothing, reason: 'her one skill (Hair) is her part');
    await _tap(t, find.byKey(const Key('credits_save')));
    expect(f.savedCredits['d1'], [(id: 'e1', name: 'Nihala', part: 'makeup'), (id: 'e3', name: 'Fida', part: 'hair')]);
    expect(find.text('Credits saved — Makeup · Nihala   Hair · Fida'), findsOneWidget);
  });

  testWidgets('Marketing sees the credits but cannot change them', (t) async {
    await _pump(t, access: _a('marketing_admin'));
    await _tap(t, find.byKey(const Key('gallery_post_d1')));
    expect(find.byKey(const Key('gallery_edit_credits')), findsNothing);
  });

  testWidgets('the Stories tab (2026-12-11): the Creative Director\'s "Stories" pill shows every story instead of the works; Marketing has none', (t) async {
    await _pump(t);
    expect(find.byKey(const Key('story_library')), findsNothing);
    await _tap(t, find.byKey(const Key('gallery_source_stories')));
    expect(find.byKey(const Key('story_library')), findsOneWidget);
    expect(find.byKey(const Key('gallery_artist')), findsNothing, reason: 'the works\' filters are not the stories\'');
    expect(find.byKey(const Key('gallery_post_d1')), findsNothing);
    await _tap(t, find.byKey(const Key('gallery_source_all')));
    expect(find.byKey(const Key('story_library')), findsNothing);
    expect(find.byKey(const Key('gallery_post_d1')), findsOneWidget);
    await _pump(t, access: _a('marketing_admin'));
    expect(find.byKey(const Key('gallery_source_stories')), findsNothing);
  });
}
