// The artists' portfolio screens (lib/features/portfolio/) and Marketing's credit section on a post — against stand-in services.
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nizan_crm/core/auth/access_control.dart';
import 'package:nizan_crm/core/auth/app_role.dart';
import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/core/routing/app_router.dart' show isRouteAllowed;
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/marketing/data/footage_models.dart';
import 'package:nizan_crm/features/marketing/presentation/media/clip_player.dart';
import 'package:nizan_crm/features/marketing/presentation/socials/post_credit_section.dart';
import 'package:nizan_crm/features/marketing/services/footage_service.dart';
import 'package:nizan_crm/features/marketing/services/post_credit_service.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/feed_tile.dart';
import 'package:nizan_crm/features/portfolio/presentation/reel_style.dart';
import 'package:nizan_crm/features/portfolio/presentation/head_reviews_screen.dart';
import 'package:nizan_crm/features/portfolio/presentation/portfolio_screen.dart';
import 'package:nizan_crm/features/portfolio/presentation/work_detail_sheet.dart';
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';

Access _a(String role, {bool cd = false, bool head = false}) => Access(AppRole.fromString(role), const {}, creativeDirector: cd, artistHead: head, roleKey: role);

final _today = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
String _day(int add) {
  final d = _today.add(Duration(days: add));
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

Map<String, dynamic> _review(String kind, int overall, {String by = 'Hasna Head', String well = 'Great skin prep'}) => {
      'id': 'r-$kind',
      'kind': kind,
      'byName': by,
      'ratings': {'overall': overall, 'lips': 3},
      'wentWell': well,
      'improve': '',
      'work': {'client': 'Amina K', 'day': _day(-1), 'services': ['Bridal Makeup']},
    };

Map<String, dynamic> _me({List<Map<String, dynamic>>? works}) => {
      'employeeId': 'e1',
      'name': 'Nihala P T',
      'photo': '',
      'instagram': 'nihala.makeover',
      'artistRole': 'artist',
      'month': _day(0).substring(0, 7),
      'today': _day(0),
      'dropbox': true,
      'totals': {'works': 12, 'posts': 3, 'clientReviews': 1, 'avgClientScore': 4.8},
      'works': works ??
          [
            {
              'bookingId': 'b1',
              'client': 'Amina K',
              'services': ['Bridal Makeup', 'Reception Look'],
              'place': 'Kozhikode',
              'status': 'confirmed',
              'days': [
                {'day': _day(-1), 'folderName': 'x', 'state': 'waiting', 'photosDue': true, 'files': 0, 'links': 0},
              ],
              'team': [
                {'id': 'e1', 'name': 'Nihala P T', 'role': 'Lead Artist'},
                {'id': 'e2', 'name': 'Anu', 'role': 'Team member'},
              ],
              'posts': [
                {'id': 'p1', 'title': 'Amina reel', 'contentType': 'reel', 'mediaType': 'video', 'picture': '', 'permalink': 'https://www.instagram.com/reel/abc/', 'publishedDay': _day(0), 'likes': 1200, 'views': 5000},
              ],
              'clientReview': {'status': 'submitted', 'score': 5, 'testimonial': 'Loved my look', 'areas': []},
              'headReview': _review('head', 4),
            },
          ],
    };

class _FakePortfolio extends PortfolioService {
  _FakePortfolio() : super(Dio());
  Map<String, dynamic> meJson = _me();
  final uploads = <(String, String, int)>[];
  final asked = <String>[];
  final peer = <(String, String, Map<String, dynamic>)>[];
  final head = <(String, String, Map<String, dynamic>)>[];

  @override
  Future<PortfolioMe> me(String month) async {
    asked.add(month);
    return PortfolioMe.fromJson(meJson);
  }
  @override
  Future<RawFiles> raw(String bookingId, String day) async => RawFiles.fromJson({
        'day': day,
        'dropbox': true,
        'files': [
          {'name': 'clip.mp4', 'kind': 'video', 'size': 1000, 'url': 'https://dl.dropboxusercontent.com/temp/clip.mp4'},
        ],
        'links': [],
      });
  @override
  Future<PortfolioFilters> filters() async => PortfolioFilters.fromJson({
        'looks': [{'value': 'party', 'posts': 1}],
        'districts': [{'value': 'malappuram', 'posts': 1}],
        'months': [{'value': '2026-11', 'posts': 1}],
      });
  final opened = <Uri>[];
  @override
  Future<int> uploadPhotos(String bookingId, String day, List<({String name, Uint8List bytes})> photos) async {
    uploads.add((bookingId, day, photos.length));
    return photos.length;
  }

  final queries = <OthersQuery>[];
  @override
  Future<GalleryMedia> itemMedia(String id) async => GalleryMedia.fromJson({'id': id, 'mediaType': 'video', 'fileName': '$id.mp4', 'stream': '/marketing/media/stream/T-$id'});

  @override
  Future<OthersPage> others(OthersQuery q) async {
    queries.add(q);
    return _othersPage();
  }

  /// More colleagues' posts for Other Artists.
  final extraOthers = <Map<String, dynamic>>[];

  OthersPage _othersPage() => OthersPage.fromJson({
        'page': 1,
        'pageSize': 24,
        'total': 1 + extraOthers.length,
        'posts': [
          ...extraOthers,
          {'id': 'p9', 'contentType': 'reel', 'mediaType': 'video', 'picture': '', 'permalink': '', 'publishedDay': _day(-3), 'likes': 40, 'views': 900, 'tags': ['party', 'malappuram'], 'artists': [{'id': 'e4', 'name': 'Fida'}], 'myReviews': []},
        ],
      });
  @override
  Future<List<PortfolioArtist>> artists() async => [const PortfolioArtist(id: 'e4', name: 'Fida', posts: 2)];
  @override
  Future<ArtistReviews> myReviews() async => ArtistReviews.fromJson({
        'client': [
          {'bookingId': 'b1', 'client': 'Amina K', 'day': _day(-1), 'score': 5, 'review': {'status': 'submitted', 'score': 5, 'testimonial': 'Loved my look'}},
        ],
        'head': [_review('head', 4)],
        'averages': {'client': 5, 'head': {'overall': 4, 'lips': 3}},
      });
  @override
  Future<void> savePeerReview(String postId, String artistId, Map<String, dynamic> body) async => peer.add((postId, artistId, body));
  @override
  Future<void> saveHeadReview(String bookingId, String artistId, Map<String, dynamic> body) async => head.add((bookingId, artistId, body));
  @override
  Future<List<HeadQueueItem>> headQueue() async => [
        HeadQueueItem.fromJson({
          'bookingId': 'b1',
          'client': 'Amina K',
          'services': ['Bridal Makeup'],
          'place': 'Kozhikode',
          'days': [_day(-1)],
          'rawOwed': [_day(-1)],
          'posts': 1,
          'artists': [
            {'id': 'e1', 'name': 'Nihala P T', 'role': 'Lead Artist', 'headReview': null, 'selfReview': _review('self', 5)},
            {'id': 'e2', 'name': 'Anu', 'role': 'Team member', 'headReview': null, 'selfReview': null},
          ],
        }),
      ];
  @override
  Future<ArtistReviews> headArtist(String employeeId) async => ArtistReviews.fromJson({
        'artist': {'name': 'Nihala P T'},
        'client': [],
        'head': [],
        'self': [],
        'peer': [_review('peer', 3, by: 'Fida', well: 'Blend the contour')],
        'averages': {'client': null, 'head': {}, 'self': {}, 'peer': {'overall': 3}},
      });
}

class _NoFootage extends FootageService {
  _NoFootage() : super(Dio());
  @override
  Future<BookingFootage> booking(String bookingId) async => throw Exception('no footage in this test');
}

/// A stand-in video player: opens (or refuses to), plays and pauses.
class _FakeClip extends ClipPlayer {
  _FakeClip({this.fails = false});
  final bool fails;
  bool _ready = false, _playing = false, _muted = false;
  @override
  Future<void> initialize() async {
    if (fails) throw Exception('MEDIA_ERR_SRC_NOT_SUPPORTED');
    _ready = true;
  }

  @override
  bool get isReady => _ready;
  @override
  bool get isPlaying => _playing;
  @override
  bool get isMuted => _muted;
  @override
  Duration get position => const Duration(seconds: 3);
  @override
  Duration get duration => const Duration(seconds: 30);
  @override
  double get aspectRatio => 9 / 16;
  @override
  String? get errorText => null;
  @override
  Future<void> play() async {
    _playing = true;
    notifyListeners();
  }

  @override
  Future<void> pause() async {
    _playing = false;
    notifyListeners();
  }

  @override
  Future<void> setMuted(bool muted) async => _muted = muted;
  @override
  Future<void> seekTo(Duration to) async {}
  @override
  Widget buildView() => const ColoredBox(key: Key('fake_clip_view'), color: Colors.black);
}

Future<_FakePortfolio> _pump(WidgetTester tester, Widget child, {Size size = const Size(1440, 1800), Access? access, List<({String name, Uint8List bytes})>? photos, bool clipFails = false, _FakePortfolio? service}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final fake = service ?? _FakePortfolio();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      portfolioServiceProvider.overrideWithValue(fake),
      footageServiceProvider.overrideWithValue(_NoFootage()),
      effectiveAccessProvider.overrideWithValue(access ?? _a('artist')),
      portfolioPhotoPickerProvider.overrideWithValue(() async => photos ?? [(name: 'IMG_1.jpg', bytes: Uint8List.fromList([0xff, 0xd8, 0xff, 0xe0]))]),
      portfolioLinkOpenerProvider.overrideWithValue((u) async {
        fake.opened.add(u);
        return true;
      }),
      clipPlayerFactoryProvider.overrideWithValue((_) => _FakeClip(fails: clipFails)),
    ],
    child: MaterialApp(theme: AppTheme.lightTheme, home: Scaffold(body: child)),
  ));
  await tester.pumpAndSettle();
  return fake;
}

// a bride's two Dropbox videos (one with its picture made, one still being made) and a work with nothing yet
_FakePortfolio _twoVideosAndOneToAdd() => _FakePortfolio()
  ..meJson = _me(works: [
    {
      'bookingId': 'b7',
      'client': 'Ashna',
      'services': ['Airbrush'],
      'place': 'Wayanad',
      'status': 'completed',
      'days': [
        {'day': _day(-2), 'folderName': 'x', 'state': 'uploaded', 'photosDue': false, 'files': 3, 'links': 0},
      ],
      'team': [],
      'posts': [
        {'id': 'v1', 'title': 'Makeup Final Transition', 'contentType': 'video', 'mediaType': 'video', 'picture': 'https://res.cloudinary.com/test/dbx_v1.jpg', 'permalink': 'https://www.dropbox.com/scl/fi/a/IMG_0355.MOV?rlkey=k', 'publishedDay': _day(-2), 'source': 'dropbox', 'fileName': 'IMG_0355.MOV'},
        {'id': 'v2', 'title': 'Reel', 'contentType': 'video', 'mediaType': 'video', 'picture': '', 'permalink': 'https://www.dropbox.com/scl/fi/b/IMG_0377.MOV?rlkey=k', 'publishedDay': _day(-2), 'source': 'dropbox', 'fileName': 'IMG_0377.MOV', 'myParts': ['hair', 'draping']},
      ],
    },
    {
      'bookingId': 'b8',
      'client': 'Aarron Zera Sebastian',
      'services': ['Airbrush'],
      'place': 'Wayanad',
      'status': 'completed',
      'days': [
        {'day': _day(-1), 'folderName': 'x', 'state': 'waiting', 'photosDue': true, 'files': 0, 'links': 0},
      ],
      'team': [],
      'posts': [],
    },
  ]);

void main() {
  group('the portfolio', () {
    testWidgets('All (the first view): one grid of hers and her colleagues\' — each tile only the views (as on Instagram), and what is due; her profile behind her avatar', (tester) async {
      await _pump(tester, const ArtistPortfolioScreen());
      // Instagram's Explore: the search, the pills, the grid — nothing above it
      expect(find.byKey(const Key('portfolio_search')), findsOneWidget);
      expect(find.text('Search client, location, or artist…'), findsOneWidget);
      expect(tester.widget<ReelPill>(find.byKey(const Key('portfolio_tab_all'))).selected, isTrue);
      expect(tester.widget<ReelPill>(find.byKey(const Key('portfolio_tab_all'))).label, 'All (2)', reason: 'her post and her colleague\'s');
      expect(find.byKey(const Key('portfolio_name')), findsNothing, reason: 'her profile is behind her avatar');
      expect(find.byKey(const Key('portfolio_due_banner')), findsNothing);
      expect(find.byKey(const Key('others_post_p9')), findsOneWidget, reason: 'her colleagues\' work in the same grid');
      expect(find.descendant(of: find.byKey(const Key('others_post_p9')), matching: find.text('Fida')), findsNothing, reason: 'only the views on a tile, as on Instagram');
      final tiles = tester.widgetList<FeedTile>(find.byType(FeedTile)).map((t) => t.key).toList();
      expect(tiles, [const Key('portfolio_post_p1'), const Key('others_post_p9')], reason: 'newest first');
      final tile = find.byKey(const Key('portfolio_post_p1'));
      expect(tile, findsOneWidget);
      expect(find.descendant(of: tile, matching: find.text('Amina K')), findsNothing, reason: 'no name on the tile, as on Instagram (2026-12-04)');
      expect(tester.getSemantics(tile).label, contains('Amina K'), reason: 'a screen reader still says whose bride it was');
      expect(find.descendant(of: tile, matching: find.text('5K')), findsOneWidget, reason: 'views');
      expect(find.descendant(of: tile, matching: find.text('Photos due')), findsOneWidget);
      expect(find.descendant(of: tile, matching: find.text('1.2K')), findsNothing, reason: 'no likes, as on Instagram\'s grid');
      expect(find.descendant(of: tile, matching: find.text('Bridal Makeup')), findsNothing, reason: 'the look and the place are in the player and the work');
      // the screen is in the dark look, its tabs pills
      expect(tester.widget<Scaffold>(find.byKey(const Key('portfolio_screen'))).backgroundColor, Reel.ground);
      // her avatar: her name, her handle, her figures — and the way to her reviews
      await tester.tap(find.byKey(const Key('portfolio_profile')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('portfolio_name')), findsOneWidget);
      expect(find.text('@nihala.makeover'), findsOneWidget);
      expect(find.text('4.8★'), findsOneWidget);
      await tester.tap(find.byKey(const Key('portfolio_profile_reviews')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('portfolio_profile_sheet')), findsNothing);
      expect(tester.widget<ReelPill>(find.byKey(const Key('portfolio_tab_reviews'))).selected, isTrue);
      expect(find.byKey(const Key('reviews_list')), findsOneWidget);
      // My Works: hers only
      await tester.tap(find.byKey(const Key('portfolio_tab_works')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('portfolio_post_p1')), findsOneWidget);
      expect(find.byKey(const Key('others_post_p9')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the search finds her work by client, place or look, a colleague\'s by artist (never by its client); the bookmark shows what she saved', (tester) async {
      final fake = _twoVideosAndOneToAdd();
      await _pump(tester, const ArtistPortfolioScreen(), service: fake);
      Future<void> search(String text) async {
        await tester.enterText(find.byKey(const Key('portfolio_search')), text);
        await tester.pumpAndSettle();
      }

      List<Key?> shown() => tester.widgetList<FeedTile>(find.byType(FeedTile)).map((t) => t.key).toList();
      expect(shown(), [const Key('portfolio_post_v1'), const Key('portfolio_post_v2'), const Key('others_post_p9')]);
      await search('ashna');
      expect(shown(), [const Key('portfolio_post_v1'), const Key('portfolio_post_v2')], reason: 'her bride');
      await search('Wayanad');
      expect(shown(), [const Key('portfolio_post_v1'), const Key('portfolio_post_v2')], reason: 'the place');
      await search('fida party');
      expect(shown(), [const Key('others_post_p9')], reason: 'an artist and a look');
      await search('rahma');
      expect(shown(), isEmpty);
      expect(find.byKey(const Key('portfolio_no_match')), findsOneWidget);
      await tester.tap(find.byKey(const Key('portfolio_search_clear')));
      await tester.pumpAndSettle();
      expect(shown(), hasLength(3));

      // saved: nothing yet; a long press saves one; the player's bookmark saves another
      await tester.tap(find.byKey(const Key('portfolio_saved')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('portfolio_no_saved')), findsOneWidget);
      await tester.tap(find.byKey(const Key('portfolio_saved')));
      await tester.pumpAndSettle();
      await tester.longPress(find.byKey(const Key('others_post_p9')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('portfolio_post_v2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('player_save')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('player_close')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('portfolio_saved')));
      await tester.pumpAndSettle();
      expect(shown(), [const Key('portfolio_post_v2'), const Key('others_post_p9')]);
      expect((await SharedPreferences.getInstance()).getStringList('portfolio.saved'), unorderedEquals(['p9', 'v2']), reason: 'kept on the device');
    });

    testWidgets('the route\'s ?tab=works opens My Works', (tester) async {
      await _pump(tester, const ArtistPortfolioScreen(initialTab: 3));
      expect(tester.widget<ReelPill>(find.byKey(const Key('portfolio_tab_works'))).selected, isTrue);
      expect(find.byKey(const Key('others_post_p9')), findsNothing);
      expect(find.byKey(const Key('portfolio_filter')), findsOneWidget);
    });

    testWidgets('My Works: ONE TILE PER finished video / photo / post (a bride\'s two Dropbox videos are two tiles); a work with nothing yet is a row in "Still to add", never a stand-in tile', (tester) async {
      final fake = _twoVideosAndOneToAdd();
      await _pump(tester, const ArtistPortfolioScreen(), service: fake);
      for (final id in ['v1', 'v2']) {
        final tile = find.byKey(Key('portfolio_post_$id'));
        expect(tile, findsOneWidget, reason: id);
        expect(find.descendant(of: tile, matching: find.text('Ashna')), findsNothing, reason: 'no name on the tile, as on Instagram (2026-12-04)');
        expect(tester.getSemantics(tile).label, contains('Ashna'), reason: 'a screen reader still hears the bride');
        expect(find.descendant(of: tile, matching: find.byIcon(Icons.favorite_border_rounded)), findsNothing, reason: 'no likes on a Dropbox video');
      }
      expect(find.descendant(of: find.byKey(const Key('portfolio_post_v1')), matching: find.byType(Image)), findsOneWidget, reason: 'the video\'s own picture');
      expect(find.descendant(of: find.byKey(const Key('portfolio_post_v2')), matching: find.byKey(const Key('feed_no_picture'))), findsOneWidget, reason: 'its picture is still being made: a plain tile');
      // the part she did on it (her hair and draping); none set: no badge
      expect(find.descendant(of: find.byKey(const Key('portfolio_post_v2')), matching: find.text('Hair + Saree draping')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('portfolio_post_v1')), matching: find.textContaining('Hair')), findsNothing);
      expect(find.text('Team N'), findsNothing, reason: 'no stand-in brand card');
      expect(find.byKey(const Key('portfolio_still_to_add')), findsNothing, reason: 'behind its pill, not under the grid');
      expect(tester.widget<ReelPill>(find.byKey(const Key('portfolio_still_to_add_pill'))).label, 'Still to add (1)');
      await tester.tap(find.byKey(const Key('portfolio_still_to_add_pill')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('portfolio_work_b7')), findsNothing, reason: 'a work with finished videos is not listed as still to add');
      final row = find.byKey(const Key('portfolio_work_b8'));
      expect(find.descendant(of: find.byKey(const Key('portfolio_still_to_add')), matching: row), findsOneWidget);
      expect(find.descendant(of: row, matching: find.text('Photos due')), findsOneWidget);
      expect(find.descendant(of: row, matching: find.textContaining('Aarron Zera Sebastian')), findsOneWidget);
      await tester.ensureVisible(row);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('work_detail')), findsOneWidget, reason: 'the row opens the work, to add her photos');
    });

    testWidgets('one tap plays a Dropbox video — My Works: with the bride, her month\'s videos in a row, Open the work; Other Artists: no bride, never the file\'s name, Review', (tester) async {
      final fake = _twoVideosAndOneToAdd()
        ..extraOthers.add({
          'id': 'o1', 'contentType': 'video', 'mediaType': 'video', 'picture': '', 'permalink': 'https://www.dropbox.com/scl/fi/o/IMG_1.MOV?rlkey=k', 'publishedDay': _day(-3), 'likes': 0, 'views': 0, 'tags': ['bridal'], //
          'artists': [{'id': 'e4', 'name': 'Fida'}], 'myReviews': [], 'source': 'dropbox', 'fileName': 'Rahma_bridal.MOV',
        });
      await _pump(tester, const ArtistPortfolioScreen(), service: fake);
      // in All, hers and her colleagues' videos play in one row
      await tester.tap(find.byKey(const Key('portfolio_post_v2')));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(find.byKey(const Key('player_count'))).data, '2 / 3');
      await tester.tap(find.byKey(const Key('player_close')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('portfolio_tab_works')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('portfolio_post_v2')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('video_player')), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('player_title'))).data, 'Reel');
      expect(tester.widget<Text>(find.byKey(const Key('player_byline'))).data, 'Ashna');
      expect(tester.widget<Text>(find.byKey(const Key('player_count'))).data, '2 / 2');
      expect(fake.opened, isEmpty, reason: 'it plays inside the app');
      await tester.tap(find.byKey(const Key('player_details')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('video_player')), findsNothing);
      expect(find.byKey(const Key('work_detail')), findsOneWidget);
      // inside the work, its videos play the same way
      await tester.tap(find.byKey(const Key('work_post_v1')));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(find.byKey(const Key('player_title'))).data, 'Makeup Final Transition');
      await tester.tap(find.byKey(const Key('player_close')));
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.byKey(const Key('work_detail')))).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('portfolio_tab_others')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('others_post_o1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('video_player')), findsOneWidget);
      expect(find.byKey(const Key('player_byline')), findsNothing, reason: 'a colleague\'s bride is not hers to see');
      expect(tester.widget<Text>(find.byKey(const Key('player_title'))).data, 'Bridal');
      expect(find.textContaining('Rahma'), findsNothing, reason: 'nor the file\'s name, which may carry it');
      await tester.tap(find.byKey(const Key('player_details')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('others_post_dialog')), findsOneWidget, reason: 'Review: the review of the one in front');
      expect(tester.takeException(), isNull);
    });

    testWidgets('no month to pick — every work she has done is asked for; the filter shows the works owing photos, or not on Instagram yet', (tester) async {
      final fake = await _pump(tester, const ArtistPortfolioScreen());
      expect(find.byKey(const Key('portfolio_month')), findsNothing);
      expect(fake.asked.toSet(), {'all'});
      expect(fake.queries.every((q) => q.month.isEmpty), isTrue, reason: 'her colleagues\' too: any time');
      expect(find.byKey(const Key('portfolio_filter')), findsNothing, reason: 'All has no filter of its own');
      await tester.tap(find.byKey(const Key('portfolio_tab_works')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('portfolio_filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('works_show_unposted')));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('portfolio_post_p1')), findsNothing, reason: 'it is on Instagram');
      expect(find.text('Nothing to show with this filter.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('works_show_clear')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('portfolio_post_p1')), findsOneWidget);
    });

    testWidgets('every work, newest first (last to first) — a work of months ago too; "Still to add" only the last 60 days', (tester) async {
      Map<String, dynamic> work(String id, int daysAgo, {bool posted = true}) => {
            'bookingId': 'b$id',
            'client': 'Bride $id',
            'services': ['Bridal Makeup'],
            'place': 'Kochi',
            'status': 'completed',
            'days': [
              {'day': _day(-daysAgo), 'folderName': 'x', 'state': 'waiting', 'photosDue': false, 'files': 0, 'links': 0},
            ],
            'team': [],
            'posts': [
              if (posted) {'id': 'v$id', 'title': 'Reel', 'contentType': 'video', 'mediaType': 'video', 'picture': '', 'permalink': '', 'publishedDay': _day(-daysAgo), 'source': 'dropbox'},
            ],
          };
      // the server's order may not be the grid's: the grid sorts by the work's latest day
      final fake = _FakePortfolio()..meJson = _me(works: [work('old', 200), work('new', 2), work('mid', 45), work('late', 30, posted: false), work('ancient', 400, posted: false)]);
      await _pump(tester, const ArtistPortfolioScreen(initialTab: 3), service: fake);
      final tiles = tester.widgetList<FeedTile>(find.byType(FeedTile)).map((t) => t.key).toList();
      expect(tiles, [const Key('portfolio_post_vnew'), const Key('portfolio_post_vmid'), const Key('portfolio_post_vold')]);
      expect(tester.widget<ReelPill>(find.byKey(const Key('portfolio_still_to_add_pill'))).label, 'Still to add (1)', reason: '30 days ago counts; 400 days ago is history');
      expect(stillToAdd(PortfolioMe.fromJson(fake.meJson)).map((w) => w.bookingId), ['blate']);
    });

    testWidgets('a work: finished posts, raw files with "Add photos" into the work\'s Dropbox, the reviews', (tester) async {
      final fake = await _pump(tester, const ArtistPortfolioScreen());
      await tester.tap(find.byKey(const Key('portfolio_post_p1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('work_detail')), findsOneWidget);
      expect(find.byKey(const Key('work_post_p1')), findsOneWidget);
      expect(find.byKey(const Key('client_review')), findsOneWidget);
      expect(find.byKey(const Key('work_head_review')), findsOneWidget);
      await tester.tap(find.byKey(const Key('work_add_photos')));
      await tester.pumpAndSettle();
      expect(fake.uploads, [('b1', _day(-1), 1)]);
      expect(find.textContaining('1 photo added'), findsOneWidget);
    });

    testWidgets('an artist does not review her own work: no "Review your work" on it', (tester) async {
      await _pump(tester, const ArtistPortfolioScreen());
      await tester.tap(find.byKey(const Key('portfolio_post_p1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('work_detail')), findsOneWidget);
      expect(find.textContaining('Review your work'), findsNothing);
      expect(find.textContaining('Your review'), findsNothing);
    });

    testWidgets('Other Artists: colleagues\' work and a peer review the colleague never sees', (tester) async {
      final fake = await _pump(tester, const ArtistPortfolioScreen());
      await tester.tap(find.byKey(const Key('portfolio_tab_others')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('others_post_p9')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('others_post_p9')), matching: find.byKey(const Key('feed_byline'))), findsNothing, reason: 'never a colleague\'s bride');
      expect(tester.getSemantics(find.byKey(const Key('others_post_p9'))).label, contains('Fida'), reason: 'her artists, read out — not written on the tile');
      // the filter: a look
      await tester.tap(find.byKey(const Key('others_filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('others_look_party')));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(fake.queries.last.look, 'party');
      expect(find.byKey(const Key('others_look_clear')), findsOneWidget);
      await tester.tap(find.byKey(const Key('others_post_p9')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Only the Artist Head sees your review'), findsOneWidget);
      await tester.tap(find.text('Review this work'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Fida will not see this'), findsOneWidget);
      await tester.tap(find.byKey(const Key('review_save')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('review_error')), findsOneWidget, reason: 'Overall is needed');
      expect(fake.peer, isEmpty);
      await tester.tap(find.byKey(const Key('review_overall_3')));
      await tester.tap(find.byKey(const Key('review_save')));
      await tester.pumpAndSettle();
      expect(fake.peer.single.$1, 'p9');
      expect(fake.peer.single.$2, 'e4');
    });

    testWidgets('her Reviews: the clients\' and the head\'s — no self-reviews, no colleagues\' section', (tester) async {
      await _pump(tester, const ArtistPortfolioScreen());
      await tester.tap(find.byKey(const Key('portfolio_tab_reviews')));
      await tester.pumpAndSettle();
      expect(find.text('From the clients'), findsOneWidget);
      expect(find.text('From the Artist Head'), findsOneWidget);
      expect(find.textContaining('own reviews'), findsNothing);
      expect(find.textContaining('From colleagues'), findsNothing);
      expect(find.text('Loved my look', findRichText: true), findsNothing);
      expect(find.textContaining('Loved my look'), findsOneWidget);
    });
  });

  group('the Artist Head', () {
    testWidgets('the queue: each artist on a work, the raw files owed; a review is written; one artist\'s reviews include the colleagues\'', (tester) async {
      final fake = await _pump(tester, const HeadReviewsScreen(), access: _a('artist_head'));
      expect(find.byKey(const Key('head_work_b1')), findsOneWidget);
      expect(find.textContaining('Raw files still owed'), findsOneWidget);
      expect(find.text('Waiting for your review'), findsNWidgets(2));
      expect(find.textContaining('Self'), findsNothing);
      await tester.tap(find.descendant(of: find.byKey(const Key('head_artist_b1_e2')), matching: find.text('Review')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Anu sees this review'), findsOneWidget);
      await tester.tap(find.byKey(const Key('review_overall_5')));
      await tester.tap(find.byKey(const Key('review_save')));
      await tester.pumpAndSettle();
      expect(fake.head.single.$1, 'b1');
      expect(fake.head.single.$2, 'e2');
      await tester.tap(find.text('Nihala P T · Lead Artist'));
      await tester.pumpAndSettle();
      expect(find.textContaining('From colleagues'), findsOneWidget);
      expect(find.textContaining('Blend the contour'), findsOneWidget);
    });
  });

  group('who opens what', () {
    test('the portfolio is the artists\'; the head\'s reviews are the Artist Head\'s, the Creative Director\'s and management\'s', () {
      expect(isRouteAllowed('/portfolio', _a('artist')), isTrue);
      for (final r in ['sales', 'crm', 'driver', 'marketing_admin']) {
        expect(isRouteAllowed('/portfolio', _a(r)), isFalse, reason: r);
      }
      expect(isRouteAllowed('/artist-head/reviews', _a('artist_head')), isTrue);
      expect(isRouteAllowed('/artist-head/reviews', _a('artist', cd: true)), isTrue);
      expect(isRouteAllowed('/artist-head/reviews', _a('artist', head: true)), isTrue);
      expect(isRouteAllowed('/artist-head/reviews', _a('admin')), isTrue);
      expect(isRouteAllowed('/artist-head/reviews', _a('artist')), isFalse);
      expect(isRouteAllowed('/artist-head/reviews', _a('sales')), isFalse);
      expect(isRouteAllowed('/artist-head', _a('artist', cd: true)), isFalse, reason: 'the Artist Head\'s own dashboard stays hers');
    });
  });

  group('raw videos and the colleagues\' filters', () {
    testWidgets('a raw video plays inside the work', (tester) async {
      await _pump(tester, const ArtistPortfolioScreen());
      await tester.tap(find.byKey(const Key('portfolio_post_p1')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('raw_clip.mp4')));
      await tester.tap(find.byKey(const Key('raw_clip.mp4')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('video_player')), findsOneWidget);
      expect(find.byKey(const Key('fake_clip_view')), findsOneWidget);
      expect(find.byKey(const Key('player_big_play')), findsNothing, reason: 'it starts playing');
      expect(find.text('Raw footage'), findsOneWidget, reason: 'where it was opened from');
      await tester.tap(find.byKey(const Key('player_surface')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('player_big_play')), findsOneWidget, reason: 'a tap pauses it');
    });

    testWidgets('a video that cannot play here says why and opens in Dropbox instead', (tester) async {
      final fake = await _pump(tester, const ArtistPortfolioScreen(), clipFails: true);
      await tester.tap(find.byKey(const Key('portfolio_post_p1')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('raw_clip.mp4')));
      await tester.tap(find.byKey(const Key('raw_clip.mp4')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('player_failed')), findsOneWidget);
      expect(find.textContaining('format'), findsOneWidget, reason: 'the plain reason, never the raw error');
      await tester.tap(find.byKey(const Key('player_failed_open')));
      await tester.pumpAndSettle();
      expect(fake.opened.single.toString(), 'https://dl.dropboxusercontent.com/temp/clip.mp4');
    });

    testWidgets('Other Artists: filter by district (no month) — only the ones with posts are offered', (tester) async {
      final fake = await _pump(tester, const ArtistPortfolioScreen(initialTab: 1));
      await tester.tap(find.byKey(const Key('others_filter')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('others_look_party')), findsOneWidget);
      expect(find.byKey(const Key('others_look_bridal')), findsNothing, reason: 'no bridal posts yet');
      expect(find.byKey(const Key('others_month_2026-11')), findsNothing, reason: 'no month filter: every work, newest first');
      await tester.tap(find.byKey(const Key('others_look_party')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('others_district_malappuram')));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(fake.queries.last.district, 'malappuram');
      expect(fake.queries.last.look, 'party');
      expect(fake.queries.last.month, '');
      expect(fake.queries.last.page, 1);
      await tester.tap(find.byKey(const Key('others_district_clear')));
      await tester.pumpAndSettle();
      expect(fake.queries.last.district, '');
      expect(fake.queries.last.look, 'party', reason: 'the other filters stay');
    });
  });

  group('the layout', () {
    testWidgets('no overflow at 390 px: two video tiles and the "Still to add" list', (tester) async {
      await _pump(tester, const ArtistPortfolioScreen(), size: const Size(390, 900), service: _twoVideosAndOneToAdd());
      // a phone: "Still to add" is in her profile's To add tab
      await tester.tap(find.byKey(const Key('portfolio_tab_to_add')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('portfolio_work_b8')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    for (final size in const [Size(390, 900), Size(1024, 1300), Size(1440, 1800)]) {
      testWidgets('no overflow at ${size.width.toInt()} px: every view, the profile and a work', (tester) async {
        await _pump(tester, const ArtistPortfolioScreen(), size: size);
        Future<void> pills() async {
          for (final tab in ['portfolio_tab_others', 'portfolio_tab_reviews', 'portfolio_tab_all', 'portfolio_tab_works']) {
            await tester.ensureVisible(find.byKey(Key(tab)));
            await tester.pumpAndSettle();
            await tester.tap(find.byKey(Key(tab)));
            await tester.pumpAndSettle();
            expect(tester.widget<ReelPill>(find.byKey(Key(tab))).selected, isTrue, reason: tab);
          }
        }
        if (size.width < 600) {
          // a phone: her profile is the page (header, then the Videos, To add, Reviews and works tabs); the search icon opens
          // today's view (Explore) with its pills
          expect(find.byKey(const Key('portfolio_name')), findsOneWidget);
          for (final (tab, body) in const [
            ('portfolio_tab_videos', null),
            ('portfolio_tab_to_add', 'portfolio_to_add_tab'),
            ('portfolio_tab_reviews', 'reviews_list'),
            ('portfolio_tab_works', 'portfolio_post_p1'),
          ]) {
            await tester.tap(find.byKey(Key(tab)));
            await tester.pumpAndSettle();
            if (body != null) expect(find.byKey(Key(body)), findsOneWidget, reason: tab);
          }
          await tester.tap(find.byKey(const Key('portfolio_explore')));
          await tester.pumpAndSettle();
          await pills();
          await tester.pageBack();
          await tester.pumpAndSettle();
        } else {
          await pills();
          await tester.tap(find.byKey(const Key('portfolio_profile')));
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('portfolio_name')), findsOneWidget);
          await tester.tapAt(const Offset(10, 10));
          await tester.pumpAndSettle();
        }
        await tester.tap(find.byKey(const Key('portfolio_post_p1')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('work_detail')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Marketing: whose work a post is', () {
    Future<(List<Map<String, dynamic>>, _FakeCredit)> pumpCredit(WidgetTester tester, {String source = 'work'}) async {
      tester.view.physicalSize = const Size(700, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final changes = <Map<String, dynamic>>[];
      final caption = TextEditingController(text: 'Glow ✨ Makeup @Nihala.Makeover');
      addTearDown(caption.dispose);
      final fake = _FakeCredit(source);
      await tester.pumpWidget(ProviderScope(
        overrides: [postCreditServiceProvider.overrideWithValue(fake)],
        child: MaterialApp(theme: AppTheme.lightTheme, home: Scaffold(body: SingleChildScrollView(child: PostCreditSection(postId: 'p1', caption: caption, onChanged: changes.add)))),
      ));
      await tester.pumpAndSettle();
      return (changes, fake);
    }

    testWidgets('it says how the post was credited, names the artists and the caption\'s tags', (tester) async {
      await pumpCredit(tester);
      expect(find.text('Credited from the work'), findsOneWidget);
      expect(find.byKey(const Key('post_credit_artist_e1')), findsOneWidget);
      expect(find.textContaining('#BK-1 · Amina K'), findsOneWidget);
      expect(find.textContaining('@nihala.makeover'), findsOneWidget);
      expect(find.byKey(const Key('post_credit_auto')), findsNothing, reason: 'automatic already');
    });

    testWidgets('clearing the work keeps the artists shown credited (as Marketing\'s pick) — never silently nobody', (tester) async {
      final (changes, _) = await pumpCredit(tester);
      await tester.tap(find.descendant(of: find.byKey(const Key('post_credit_work')), matching: find.byIcon(Icons.close_rounded)));
      await tester.pumpAndSettle();
      expect(changes.last, {'bookingId': null, 'artistIds': ['e1']}, reason: 'what is shown is what is saved');
      expect(find.byKey(const Key('post_credit_artist_e1')), findsOneWidget);
      expect(find.textContaining('the artists on this work are credited'), findsNothing);
      tester.widget<InputChip>(find.byKey(const Key('post_credit_artist_e1'))).onDeleted!();
      await tester.pumpAndSettle();
      expect(changes.last, {'bookingId': null, 'artistIds': <String>[]});
      expect(find.textContaining('nobody credited'), findsOneWidget, reason: 'it says so plainly');
    });

    testWidgets('Marketing picks the artists: sent as its own credit; a manual credit can go back to automatic', (tester) async {
      final (changes, _) = await pumpCredit(tester);
      await tester.tap(find.byKey(const Key('post_credit_add_artist')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('pick_artist_e4')));
      await tester.tap(find.byKey(const Key('pick_artist_done')));
      await tester.pumpAndSettle();
      expect(changes.last, {'artistIds': ['e1', 'e4']});
      await tester.tap(find.byKey(const Key('post_credit_auto')));
      await tester.pumpAndSettle();
      expect(changes.last, {'credit': 'auto'});
      expect(find.textContaining('Back to automatic'), findsOneWidget);
    });
  });
}

class _FakeCredit extends PostCreditService {
  _FakeCredit(this.source) : super(Dio());
  final String source;
  @override
  Future<PostCredit> credit(String postId) async => PostCredit.fromJson({
        'creditSource': source,
        'work': {'id': 'b1', 'bookingNumber': 'BK-1', 'customerName': 'Amina K'},
        'artists': [
          {'id': 'e1', 'name': 'Nihala P T'},
        ],
      });
  @override
  Future<List<CreditArtist>> artists({String q = ''}) async => const [CreditArtist(id: 'e1', name: 'Nihala P T'), CreditArtist(id: 'e4', name: 'Fida')];
}
