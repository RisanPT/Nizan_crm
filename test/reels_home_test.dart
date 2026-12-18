// The artist login's first screen (the user, 2026-12-09: "first start screen was portfolio screen and play video then menu button click
// then show complete app"): Reels — every artist's videos full screen, the last uploaded first, muted; a ☰ opens the whole app's menu
// (the shell's drawer) and the video waits while it is open; a menu item opens the normal app. The real shell (MainLayout) is used.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nizan_crm/core/auth/access_control.dart';
import 'package:nizan_crm/core/auth/app_role.dart';
import 'package:nizan_crm/core/auth/workspace.dart' show effectiveAccessProvider, effectiveRoleProvider, isDualRoleProvider;
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/routing/app_router.dart' show isRouteAllowed, landingRouteFor;
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/core/widgets/app_pull_to_refresh.dart' show pullRefreshObserver;
import 'package:nizan_crm/features/ceo/services/decision_service.dart' show leadershipOpenCountProvider;
import 'package:nizan_crm/features/client_chat/controllers/live_client_chat.dart' show clientChatUnreadProvider;
import 'package:nizan_crm/features/crm/services/crm_service.dart' show crmOverdueCasesProvider;
import 'package:nizan_crm/features/hr/approvals/service/approval_service.dart' show approvalInboxProvider;
import 'package:nizan_crm/features/mail/controllers/mail_api_service.dart' show mailUnreadProvider;
import 'package:nizan_crm/features/marketing/presentation/media/clip_player.dart';
import 'package:nizan_crm/features/notifications/controllers/live_notifications.dart' show liveNotificationsProvider;
import 'package:nizan_crm/features/notifications/controllers/notification_providers.dart' show unreadCountProvider;
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/reels_home_screen.dart';
import 'package:nizan_crm/features/portfolio/presentation/tile_preview.dart' show PreviewSources, previewSourcesProvider;
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';
import 'package:nizan_crm/presentation/common_widgets/main_layout.dart';
import 'package:nizan_crm/presentation/common_widgets/sidebar.dart' show Sidebar;

/// A stand-in player: whether it plays and is muted.
class _Clip extends ClipPlayer {
  _Clip(this.url);
  final String url;
  static final made = <_Clip>[];
  static _Clip get now => made.lastWhere((c) => !c.disposed);
  bool ready = false, playing = false, muted = false, disposed = false;
  @override
  Future<void> initialize() async => ready = true;
  @override
  bool get isReady => ready;
  @override
  bool get isPlaying => playing;
  @override
  bool get isMuted => muted;
  @override
  bool get isBuffering => false;
  @override
  bool get soundBlocked => false;
  @override
  Duration get position => const Duration(seconds: 3);
  @override
  Duration get duration => const Duration(minutes: 1);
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
  Future<void> pause() async {
    playing = false;
    notifyListeners();
  }

  @override
  Future<void> setMuted(bool m) async {
    muted = m;
    notifyListeners();
  }

  @override
  Future<void> seekTo(Duration to) async {}
  @override
  Widget buildView() => ColoredBox(key: Key('clip_$url'), color: Colors.black);
  @override
  void dispose() {
    disposed = true;
    super.dispose();
  }
}

/// Every video plays from its own address.
class _Sources extends PreviewSources {
  _Sources() : super(PortfolioService(Dio()));
  @override
  Future<List<String>> of(String id) async => ['https://dl.test/$id.mp4'];
}

Map<String, dynamic> _video(String id, String artist, {bool mine = false}) => {
  'id': id,
  'mediaType': 'video',
  'source': 'dropbox',
  'tags': ['bridal'],
  'publishedDay': '2026-12-01',
  'artists': [
    {'id': 'e-$artist', 'name': artist},
  ],
  'mine': mine,
};

class _Reels extends PortfolioService {
  _Reels(this.pages, {this.fail}) : super(Dio());

  /// page number → its JSON
  final Map<int, Map<String, dynamic>> pages;
  final Object? fail;

  /// Pages that fail (while in here).
  final failing = <int>{};
  final asked = <int>[];
  @override
  Future<ReelsPage> reels({int page = 1}) async {
    asked.add(page);
    if (fail != null) throw fail!;
    if (failing.contains(page)) throw DioException(requestOptions: RequestOptions(path: '/artist-portfolio/reels'), type: DioExceptionType.connectionError);
    return ReelsPage.fromJson(pages[page] ?? {'page': page, 'hasMore': false, 'posts': []});
  }
}

const _artist = Access(AppRole.artist, {'calendar'}, roleKey: 'artist');

/// An artist whose role opens Home (the dashboard) too.
const _artistHome = Access(AppRole.artist, {'calendar', 'dashboard'}, roleKey: 'artist');

/// A list page in the shell: how many times its data was loaded (pull-to-refresh, 2026-12-16).
var _listLoads = 0;
final _listData = FutureProvider.autoDispose<int>((ref) async => ++_listLoads);

/// The real shell around Reels, Home and Works; [start] = where the app opens.
Future<GoRouter> _pump(WidgetTester t, _Reels svc, {Size size = const Size(390, 844), String start = '/reels', Access access = _artist}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({});
  _Clip.made.clear();
  final router = GoRouter(
    initialLocation: start,
    routes: [
      ShellRoute(
        builder: (_, _, child) => MainLayout(title: 'Team N', child: child),
        routes: [
          GoRoute(path: '/reels', builder: (_, _) => const ReelsHomeScreen()),
          GoRoute(
            path: '/',
            builder: (_, _) => const Center(child: Text('HOME PAGE')),
          ),
          GoRoute(
            path: '/works',
            builder: (_, _) => const Center(child: Text('WORKS PAGE')),
          ),
          GoRoute(
            path: '/calendar',
            builder: (_, _) => const Center(child: Text('CALENDAR PAGE')),
          ),
          GoRoute(
            path: '/hr/home',
            builder: (_, _) => const Center(child: Text('MY HR PAGE')),
          ),
          GoRoute(
            path: '/list',
            builder: (_, _) => Consumer(
              builder: (_, ref, _) => ListView(children: [
                Text('LIST ${ref.watch(_listData).value}'),
                for (var i = 0; i < 20; i++) SizedBox(height: 60, child: Text('row $i')),
              ]),
            ),
          ),
        ],
      ),
    ],
  );
  await t.pumpWidget(
    ProviderScope(
      observers: [pullRefreshObserver],
      overrides: <Override>[
        authSessionProvider.overrideWithValue(
          AuthSession(token: 't', userId: 'u1', name: 'Nihala', email: 'n@x', role: 'artist', employeeId: 'e1'),
        ),
        effectiveAccessProvider.overrideWithValue(access),
        effectiveRoleProvider.overrideWithValue(AppRole.artist),
        isDualRoleProvider.overrideWithValue(false),
        unreadCountProvider.overrideWith((ref) async => 0),
        mailUnreadProvider.overrideWith((ref) => Stream.value(0)),
        clientChatUnreadProvider.overrideWith((ref) => Stream.value(0)),
        crmOverdueCasesProvider.overrideWith((ref) async => 0),
        approvalInboxProvider.overrideWith((ref) async => const []),
        leadershipOpenCountProvider.overrideWithValue(0),
        liveNotificationsProvider.overrideWith((ref) => const Stream.empty()),
        portfolioServiceProvider.overrideWithValue(svc),
        previewSourcesProvider.overrideWithValue(_Sources()),
        clipPlayerFactoryProvider.overrideWithValue((u) {
          final c = _Clip(u.toString());
          _Clip.made.add(c);
          return c;
        }),
      ],
      child: MaterialApp.router(theme: AppTheme.lightTheme, routerConfig: router),
    ),
  );
  await _settle(t);
  return router;
}

/// Lets the loads and the player's opening finish (the player has no endless animation while it plays).
Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i += 1) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

String _who(WidgetTester t) => t.widget<Text>(find.byKey(const Key('player_who'))).data!;

_Reels _three({bool hasMore = false}) => _Reels({
  1: {
    'page': 1,
    'hasMore': hasMore,
    'posts': [_video('v3', 'Fida'), _video('v2', 'Nihala', mine: true), _video('v1', 'Anu')],
  },
  2: {
    'page': 2,
    'hasMore': false,
    'posts': [_video('v0', 'Ayana')],
  },
});

void main() {
  setUp(() => WidgetController.hitTestWarningShouldBeFatal = true);
  tearDown(() => WidgetController.hitTestWarningShouldBeFatal = false);

  group('where an artist lands', () {
    test('an artist (an assistant, the Creative Director) opens on Reels; it is hers to open, not a salesperson\'s', () {
      expect(landingRouteFor(_artist), '/reels');
      expect(isRouteAllowed('/reels', _artist), isTrue);
      const sales = Access(AppRole.sales, {'sales', 'bookings'}, roleKey: 'sales');
      expect(isRouteAllowed('/reels', sales), isFalse);
      expect(landingRouteFor(sales), isNot('/reels'));
      const ceo = Access(AppRole.ceo, {'ceo'}, roleKey: 'ceo');
      expect(landingRouteFor(ceo), '/ceo');
    });
  });

  group('pull to refresh (2026-12-16)', () {
    testWidgets('on the phone, pulling a page in the shell down reloads it; Reels has no pull', (t) async {
      _listLoads = 0;
      await _pump(t, _three(), start: '/list');
      expect(find.text('LIST 1'), findsOneWidget);
      await t.fling(find.text('LIST 1'), const Offset(0, 300), 1000);
      await t.pump();
      for (var i = 0; i < 3; i++) {
        await t.pump(const Duration(seconds: 1));
      }
      expect(_listLoads, 2);
      expect(find.text('LIST 2'), findsOneWidget);

      await _pump(t, _three());
      expect(find.byKey(const Key('reels_home')), findsOneWidget);
      expect(find.byType(RefreshIndicator), findsNothing, reason: 'the video page is left as it is');
    });
  });

  group('the first screen', () {
    testWidgets('only the video: no app bar, no bottom bar — the last uploaded first, playing, muted', (t) async {
      final svc = _three();
      await _pump(t, svc);
      expect(find.byKey(const Key('reels_home')), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(AppBar), findsNothing);
      expect(find.byKey(const Key('player_close')), findsNothing, reason: 'nothing closes the first screen');
      expect(find.byKey(const Key('player_count')), findsNothing);
      expect(_who(t), 'Fida', reason: 'the newest upload first, as the server sent them');
      expect(_Clip.now.url, 'https://dl.test/v3.mp4');
      expect(_Clip.now.playing, isTrue);
      expect(_Clip.now.muted, isTrue, reason: 'it starts without sound');
      expect(svc.asked, [1]);
    });

    testWidgets('☰ opens the whole menu (Reels first) and the video waits; closing the menu plays it again', (t) async {
      await _pump(t, _three());
      await t.tap(find.byKey(const Key('player_menu')));
      await _settle(t);
      expect(find.byType(Sidebar), findsOneWidget);
      expect(find.byKey(const Key('sidebar_reels')), findsOneWidget);
      expect(find.text('Dashboard'), findsOneWidget);
      expect(find.text('My Works'), findsOneWidget);
      expect(_Clip.now.playing, isFalse, reason: 'paused while the menu is open');
      await t.tapAt(const Offset(370, 420)); // beside the drawer
      await _settle(t);
      expect(find.byType(Sidebar), findsNothing);
      expect(_Clip.now.playing, isTrue);
    });

    testWidgets('a menu item opens the normal app there — with its bottom bar; Reels in the menu comes back', (t) async {
      await _pump(t, _three());
      await t.tap(find.byKey(const Key('player_menu')));
      await _settle(t);
      await t.tap(find.text('Dashboard'));
      await _settle(t);
      expect(find.text('HOME PAGE'), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(_Clip.made.every((c) => c.disposed), isTrue, reason: 'the video stopped when she left');
      // back to Reels from the menu
      final menu = find.byTooltip('Open navigation menu');
      await t.tap(menu);
      await _settle(t);
      await t.tap(find.byKey(const Key('sidebar_reels')));
      await _settle(t);
      expect(find.byKey(const Key('reels_home')), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(_Clip.now.playing, isTrue, reason: 'a menu left open last time never keeps it waiting');
    });

    testWidgets('near the end of what is loaded, the next page comes; the next video follows', (t) async {
      final svc = _three(hasMore: true);
      await _pump(t, svc);
      expect(svc.asked, [1, 2], reason: 'three loaded: the first is already one of the last three');
      await t.drag(find.byKey(const Key('video_player')), const Offset(0, -600));
      await _settle(t);
      expect(_who(t), 'Nihala');
      await t.drag(find.byKey(const Key('video_player')), const Offset(0, -600));
      await _settle(t);
      await t.drag(find.byKey(const Key('video_player')), const Offset(0, -600));
      await _settle(t);
      expect(_who(t), 'Ayana', reason: 'page 2 joined the end');
      expect(svc.asked, [1, 2], reason: 'nothing more to ask');
    });

    // audit 2026-12-15: a later page that failed was kept to itself — the feed just ended, no word, no retry
    testWidgets('the next page fails: she is told, with Try again — which brings it', (t) async {
      final svc = _three(hasMore: true)..failing.add(2);
      await _pump(t, svc);
      expect(svc.asked, [1, 2]);
      expect(find.byKey(const Key('reels_more_failed')), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.byKey(const Key('video_player')), findsOneWidget, reason: 'what she has keeps playing');
      svc.failing.clear();
      await t.tap(find.text('Try again'));
      await _settle(t);
      expect(svc.asked, [1, 2, 2]);
      for (var i = 0; i < 3; i++) {
        await t.drag(find.byKey(const Key('video_player')), const Offset(0, -600));
        await _settle(t);
      }
      expect(_who(t), 'Ayana', reason: 'page 2 joined the end');
    });

    testWidgets('no videos yet: straight to Home, as before', (t) async {
      await _pump(
        t,
        _Reels({
          1: {'page': 1, 'hasMore': false, 'posts': []},
        }),
        access: _artistHome,
      );
      expect(find.text('HOME PAGE'), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);
    });

    // audit 2026-12-15: a role that does not open Home sent '/' straight back to Reels — a black spinner for good
    testWidgets('no videos, and her role does not open Home: the first page it does open — never a spinner for good', (t) async {
      expect(isRouteAllowed('/', _artist), isFalse, reason: 'this role leaves Home out');
      expect(landingRouteFor(_artist), '/reels');
      expect(landingRouteFor(_artist, skipReels: true), '/calendar');
      await _pump(
        t,
        _Reels({
          1: {'page': 1, 'hasMore': false, 'posts': []},
        }),
      );
      expect(find.text('CALENDAR PAGE'), findsOneWidget);
      expect(find.byKey(const Key('reels_loading')), findsNothing);
    });

    testWidgets('no videos, and her role opens nothing but Reels: her own HR page (every login has one) — not Reels again', (t) async {
      const reelsOnly = Access(AppRole.artist, {'portfolio_only'}, roleKey: 'artist');
      expect(landingRouteFor(reelsOnly, skipReels: true), '/hr/home');
      await _pump(
        t,
        _Reels({
          1: {'page': 1, 'hasMore': false, 'posts': []},
        }),
        access: reelsOnly,
      );
      expect(find.text('MY HR PAGE'), findsOneWidget);
    });

    testWidgets('not hers to open (refused): Home', (t) async {
      final refused = DioException(
        requestOptions: RequestOptions(path: '/artist-portfolio/reels'),
        response: Response(
          requestOptions: RequestOptions(path: '/artist-portfolio/reels'),
          statusCode: 403,
          data: {'message': 'no'},
        ),
        type: DioExceptionType.badResponse,
      );
      await _pump(t, _Reels(const {}, fail: refused), access: _artistHome);
      expect(find.text('HOME PAGE'), findsOneWidget);
    });

    testWidgets('it cannot load: says so, Try again — and the ☰ still opens the menu', (t) async {
      final down = DioException(
        requestOptions: RequestOptions(path: '/artist-portfolio/reels'),
        type: DioExceptionType.connectionError,
      );
      await _pump(t, _Reels(const {}, fail: down));
      expect(find.byKey(const Key('reels_error')), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      await t.tap(find.byKey(const Key('player_menu')));
      await _settle(t);
      expect(find.byType(Sidebar), findsOneWidget);
    });
  });

  group('sizes', () {
    for (final size in const [Size(360, 740), Size(390, 844), Size(1440, 900)]) {
      testWidgets('${size.width.toInt()} wide: the video alone (no sidebar beside it); the menu opens as a drawer', (t) async {
        await _pump(t, _three(), size: size);
        expect(t.takeException(), isNull);
        expect(find.byType(Sidebar), findsNothing);
        expect(find.byType(NavigationBar), findsNothing);
        await t.tap(find.byKey(const Key('player_menu')));
        await _settle(t);
        expect(find.byType(Sidebar), findsOneWidget);
        expect(t.takeException(), isNull);
      });
    }
  });
}
