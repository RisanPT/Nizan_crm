// The artists' portfolio screens (lib/features/portfolio/) and Marketing's credit section on a post — against stand-in services.
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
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
  final peer = <(String, String, Map<String, dynamic>)>[];
  final head = <(String, String, Map<String, dynamic>)>[];

  @override
  Future<PortfolioMe> me(String month) async => PortfolioMe.fromJson(meJson);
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
  Future<OthersPage> others(OthersQuery q) async {
    queries.add(q);
    return _othersPage();
  }

  OthersPage _othersPage() => OthersPage.fromJson({
        'page': 1,
        'pageSize': 24,
        'total': 1,
        'posts': [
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

Future<_FakePortfolio> _pump(WidgetTester tester, Widget child, {Size size = const Size(1440, 1800), Access? access, List<({String name, Uint8List bytes})>? photos, bool clipFails = false}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final fake = _FakePortfolio();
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

void main() {
  group('the portfolio', () {
    testWidgets('My Works: her header and her works as an Instagram-style feed — the look, the place and day, views and likes', (tester) async {
      await _pump(tester, const ArtistPortfolioScreen());
      expect(find.byKey(const Key('portfolio_name')), findsOneWidget);
      expect(find.text('@nihala.makeover'), findsOneWidget);
      expect(find.text('4.8★'), findsOneWidget);
      expect(find.byKey(const Key('portfolio_due_banner')), findsOneWidget);
      final tile = find.byKey(const Key('portfolio_work_b1'));
      expect(tile, findsOneWidget);
      expect(find.descendant(of: tile, matching: find.text('Bridal Makeup')), findsOneWidget);
      expect(find.descendant(of: tile, matching: find.textContaining('Kozhikode')), findsOneWidget);
      expect(find.descendant(of: tile, matching: find.text('1.2K')), findsOneWidget, reason: 'likes');
      expect(find.descendant(of: tile, matching: find.text('5K')), findsOneWidget, reason: 'views');
      expect(find.descendant(of: tile, matching: find.text('Photos due')), findsOneWidget);
      expect(find.descendant(of: tile, matching: find.byIcon(Icons.smart_display_rounded)), findsOneWidget, reason: 'a reel');
    });

    testWidgets('the month chip opens the months; the filter shows the works owing photos, or not on Instagram yet', (tester) async {
      await _pump(tester, const ArtistPortfolioScreen());
      await tester.tap(find.byKey(const Key('portfolio_month')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('portfolio_months')), findsOneWidget);
      final prev = DateTime(_today.year, _today.month - 1);
      final prevKey = '${prev.year}-${prev.month.toString().padLeft(2, '0')}';
      await tester.tap(find.byKey(Key('portfolio_month_$prevKey')));
      await tester.pumpAndSettle();
      expect(find.descendant(of: find.byKey(const Key('portfolio_month')), matching: find.textContaining('${prev.year}')), findsOneWidget);
      await tester.tap(find.byKey(const Key('portfolio_filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('works_show_unposted')));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('portfolio_work_b1')), findsNothing, reason: 'it is on Instagram');
      expect(find.text('Nothing to show with this filter.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('works_show_clear')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('portfolio_work_b1')), findsOneWidget);
    });

    testWidgets('a work: finished posts, raw files with "Add photos" into the work\'s Dropbox, the reviews', (tester) async {
      final fake = await _pump(tester, const ArtistPortfolioScreen());
      await tester.tap(find.byKey(const Key('portfolio_work_b1')));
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
      await tester.tap(find.byKey(const Key('portfolio_work_b1')));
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
      expect(find.text('Fida'), findsWidgets);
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
      await tester.tap(find.byKey(const Key('portfolio_work_b1')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('raw_clip.mp4')));
      await tester.tap(find.byKey(const Key('raw_clip.mp4')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('raw_video_viewer')), findsOneWidget);
      expect(find.byKey(const Key('fake_clip_view')), findsOneWidget);
      expect(find.byTooltip('Pause'), findsOneWidget, reason: 'it starts playing');
      await tester.tap(find.byKey(const Key('raw_video_play')));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Play'), findsOneWidget);
    });

    testWidgets('a video that cannot play here says why and opens in Dropbox instead', (tester) async {
      final fake = await _pump(tester, const ArtistPortfolioScreen(), clipFails: true);
      await tester.tap(find.byKey(const Key('portfolio_work_b1')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('raw_clip.mp4')));
      await tester.tap(find.byKey(const Key('raw_clip.mp4')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('raw_video_failed')), findsOneWidget);
      expect(find.textContaining('format'), findsOneWidget, reason: 'the plain reason, never the raw error');
      await tester.tap(find.byKey(const Key('raw_video_open_outside')));
      await tester.pumpAndSettle();
      expect(fake.opened.single.toString(), 'https://dl.dropboxusercontent.com/temp/clip.mp4');
    });

    testWidgets('Other Artists: filter by district and month — only the ones with posts are offered', (tester) async {
      final fake = await _pump(tester, const ArtistPortfolioScreen(initialTab: 1));
      await tester.tap(find.byKey(const Key('others_filter')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('others_look_party')), findsOneWidget);
      expect(find.byKey(const Key('others_look_bridal')), findsNothing, reason: 'no bridal posts yet');
      await tester.tap(find.byKey(const Key('others_district_malappuram')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('others_month_2026-11')));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(fake.queries.last.district, 'malappuram');
      expect(fake.queries.last.month, '2026-11');
      expect(fake.queries.last.page, 1);
      expect(find.text('Nov 2026'), findsOneWidget);
      await tester.tap(find.byKey(const Key('others_district_clear')));
      await tester.pumpAndSettle();
      expect(fake.queries.last.district, '');
      expect(fake.queries.last.month, '2026-11', reason: 'the other filters stay');
    });
  });

  group('the layout', () {
    for (final size in const [Size(390, 900), Size(1024, 1300), Size(1440, 1800)]) {
      testWidgets('no overflow at ${size.width.toInt()} px: the three tabs and a work', (tester) async {
        await _pump(tester, const ArtistPortfolioScreen(), size: size);
        for (final tab in ['portfolio_tab_others', 'portfolio_tab_reviews', 'portfolio_tab_works']) {
          await tester.tap(find.byKey(Key(tab)));
          await tester.pumpAndSettle();
        }
        await tester.tap(find.byKey(const Key('portfolio_work_b1')));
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
