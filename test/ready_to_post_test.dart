// READY TO POST and the ARTIST SCORECARD (the user, 2026-12-10, "build 8 and 9"): the approved videos on a list for Marketing — the
// credits with Instagram handles, the bride and her OK, a draft caption — marked posted (its Instagram link attaches back to the video)
// or not posting; each artist's videos to the Creative Director (approved the first time, versions, days to hand in) on Artist Quality
// and in the HR 5-Pillar dialog. Against stand-in services.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nizan_crm/core/auth/access_control.dart';
import 'package:nizan_crm/core/auth/app_role.dart';
import 'package:nizan_crm/core/auth/workspace.dart' show effectiveAccessProvider;
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/routing/app_router.dart' show isRouteAllowed;
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/hr/presentation/widgets/portfolio_score_hint.dart';
import 'package:nizan_crm/features/marketing/data/socials_models.dart';
import 'package:nizan_crm/features/marketing/presentation/media/clip_player.dart';
import 'package:nizan_crm/features/marketing/presentation/portfolio/artist_quality_tab.dart';
import 'package:nizan_crm/features/marketing/services/portfolio_service.dart' show qualityReportProvider;
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/data/video_scorecard.dart';
import 'package:nizan_crm/features/portfolio/presentation/ready_to_post_screen.dart';
import 'package:nizan_crm/features/portfolio/presentation/tile_preview.dart' show PreviewSources, previewSourcesProvider;
import 'package:nizan_crm/features/portfolio/presentation/video_player_view.dart';
import 'package:nizan_crm/features/portfolio/presentation/work_detail_sheet.dart' show portfolioLinkOpenerProvider;
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';

Access _a(String role, {bool cd = false}) => Access(AppRole.fromString(role), const {}, creativeDirector: cd, roleKey: role);

final _todayKey = DateFormat('yyyy-MM-dd').format(DateTime.now());

Map<String, dynamic> _consent(String state) => {
  'state': state,
  'source': state == 'yes' ? 'staff' : '',
  'byName': state == 'yes' ? 'Riya Sales' : '',
  'at': '2026-12-07T10:00:00Z',
};

Map<String, dynamic> _video(String id, {String consent = 'yes', Map<String, dynamic>? post, Map<String, dynamic>? found}) => {
  'id': id,
  'source': 'dropbox',
  'mediaType': 'video',
  'title': 'Reel',
  'picture': '',
  'link': 'https://www.dropbox.com/scl/fi/$id/$id.mp4?rlkey=k',
  'bookingId': 'b-$id',
  'work': {'bookingNumber': 'BK-1', 'client': 'Amina K', 'day': '2026-12-05'},
  'people': [
    {'id': 'e1', 'name': 'Nihala', 'handle': 'nihala.mua', 'part': 'makeup'},
    {'id': 'e2', 'name': 'Sana', 'handle': '', 'part': 'hair'},
  ],
  'tags': ['Hindu bridal'],
  'approvedByName': 'Cyra CD',
  'liveDay': '2026-12-09',
  'caption': '✨ Hindu bridal ✨\n\nMakeup: @nihala.mua\nHair: Sana\n\n#bridal',
  'post': post,
  'found': found,
  'consent': _consent(consent),
};

/// The list as the server sends it, by state; records what Marketing did.
class _Svc extends PortfolioService {
  _Svc() : super(Dio());
  final lists = <String, List<Map<String, dynamic>>>{
    'ready': [
      _video('v1', found: {'permalink': 'https://www.instagram.com/reel/FOUND123/', 'day': '2026-12-08', 'views': 1200}),
    ],
    'waiting': [_video('v2', consent: 'unknown')],
    'posted': [
      _video(
        'v3',
        post: {
          'state': 'posted',
          'permalink': 'https://www.instagram.com/reel/POSTED12/',
          'postedDay': '2026-12-09',
          'byName': 'Meera',
          'views': 1200,
          'likes': 88,
          'comments': null,
        },
      ),
      _video(
        'v5',
        post: {'state': 'posted', 'permalink': 'https://www.instagram.com/reel/NOSYNC12/', 'postedDay': '2026-12-09', 'byName': 'Meera'},
      ),
    ],
    'skipped': [
      _video('v4', post: {'state': 'skipped', 'note': 'Full film — too long', 'byName': 'Meera'}),
    ],
  };
  final done = <String>[];
  @override
  Future<ReadyPage> readyToPost({String state = 'ready', int page = 1}) async => ReadyPage.fromJson({
    'state': state,
    'page': page,
    'hasMore': false,
    'counts': {for (final e in lists.entries) e.key: e.value.length},
    'items': lists[state] ?? [],
  });
  @override
  Future<ReadyVideo> markPosted(String itemId, {required String link, String? day}) async {
    done.add('posted $itemId $link $day');
    return ReadyVideo.fromJson(_video(itemId));
  }

  @override
  Future<ReadyVideo> skipPosting(String itemId, {String note = ''}) async {
    done.add('skip $itemId $note');
    return ReadyVideo.fromJson(_video(itemId));
  }

  @override
  Future<ReadyVideo> undoPosting(String itemId) async {
    done.add('undo $itemId');
    return ReadyVideo.fromJson(_video(itemId));
  }
}

class _Sources extends PreviewSources {
  _Sources() : super(PortfolioService(Dio()));
  @override
  Future<List<String>> of(String id) async => ['https://dl.test/$id.mp4'];
}

class _Clip extends ClipPlayer {
  bool ready = false;
  @override
  Future<void> initialize() async => ready = true;
  @override
  bool get isReady => ready;
  @override
  bool get isPlaying => false;
  @override
  bool get isMuted => true;
  @override
  bool get isBuffering => false;
  @override
  bool get soundBlocked => false;
  @override
  Duration get position => Duration.zero;
  @override
  Duration get duration => const Duration(minutes: 1);
  @override
  double get aspectRatio => 9 / 16;
  @override
  String? get errorText => null;
  @override
  Future<void> play() async {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> setMuted(bool m) async {}
  @override
  Future<void> seekTo(Duration to) async {}
  @override
  Widget buildView() => const ColoredBox(color: Colors.black);
}

final _opened = <String>[];

List<Override> _overrides(_Svc svc, {Access? access}) => [
  authSessionProvider.overrideWithValue(
    AuthSession(token: 't', userId: 'u9', name: 'Meera', email: 'm@x', role: 'marketing_admin', employeeId: 'e9'),
  ),
  effectiveAccessProvider.overrideWithValue(access ?? _a('marketing_admin')),
  portfolioServiceProvider.overrideWithValue(svc),
  previewSourcesProvider.overrideWithValue(_Sources()),
  clipPlayerFactoryProvider.overrideWithValue((u) => _Clip()),
  portfolioLinkOpenerProvider.overrideWithValue((u) async {
    _opened.add(u.toString());
    return true;
  }),
];

Future<void> _pump(WidgetTester t, Widget child, {Size size = const Size(1440, 1800), List<Override> overrides = const []}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({});
  _opened.clear();
  await t.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(body: child),
      ),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _tapSeen(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

String _text(WidgetTester t, String key) => t.widget<Text>(find.byKey(Key(key))).data!;

void main() {
  group('what the server sends', () {
    test('an Instagram post\'s link — a reel or post, with or without https://', () {
      expect(isInstagramPostLink('https://www.instagram.com/reel/ABC123xyz/?igsh=x'), isTrue);
      expect(isInstagramPostLink('instagram.com/teamn/p/ABC123xyz'), isTrue);
      expect(isInstagramPostLink('https://www.instagram.com/teamnmakeovers/'), isFalse);
      expect(isInstagramPostLink('https://www.dropbox.com/reel/ABC123xyz'), isFalse);
      expect(isInstagramPostLink(''), isFalse);
    });

    test('a card: the work, who did which part with her handle, the answer and its figures', () {
      final v = ReadyVideo.fromJson(
        _video('v1', found: {'permalink': 'https://www.instagram.com/reel/F1234/', 'day': '2026-12-08', 'views': 5}),
      );
      expect(v.workLine, 'Amina K · #BK-1 · Sat 5 Dec');
      expect(v.peopleLine, 'Makeup · Nihala (@nihala.mua)   Hair · Sana');
      expect(v.okToPost, isTrue);
      expect(v.post, isNull);
      expect(v.found!.views, 5);
      final p = ReadyVideo.fromJson(
        _video('v3', post: {'state': 'posted', 'permalink': 'x', 'postedDay': '2026-12-09', 'byName': 'Meera', 'views': 1200, 'likes': 88}),
      ).post!;
      expect(p.line, 'Posted Wed 9 Dec by Meera');
      expect(p.figures, '1,200 views · 88 likes');
      expect(PostAnswer.fromJson({'state': 'skipped', 'byName': 'Meera'}).line, 'Not posting — Meera');
      expect(PostAnswer.maybe({'state': ''}), isNull);
      final page = ReadyPage.fromJson({
        'counts': {'ready': 2, 'posted': 1},
        'items': [],
      });
      expect(page.countOf('ready'), 2);
      expect(page.countOf('skipped'), 0);
      expect(
        OthersPost.fromJson({'id': 'x', 'instagram': 'https://www.instagram.com/reel/A1234/'}).instagram,
        'https://www.instagram.com/reel/A1234/',
      );
    });

    test('an artist\'s videos to the Creative Director, in words', () {
      const v = VideoScore(
        sent: 3,
        decided: 2,
        firstTime: 1,
        firstTimePct: 50,
        avgVersions: 1.5,
        avgHandInDays: 2.5,
        slowest: 6,
        waiting: 1,
      );
      expect(v.band, 'fair');
      expect(v.firstTimeText, '50% approved the first time (1 of 2)');
      expect(v.versionsText, '1.5 versions on average');
      expect(v.handInText, 'Hands in 2.5 days after the work (slowest 6)');
      expect(v.countsText, '3 videos sent · 1 waiting');
      expect(const VideoScore(sent: 1, avgHandInDays: 0, avgVersions: 1).handInText, 'Hands in the same day as the work');
      expect(const VideoScore(sent: 1, avgVersions: 1).versionsText, '1 version on average');
      expect(const VideoScore(sent: 1).firstTimeText, 'None decided yet');
      expect(const VideoScore(firstTimePct: 80).band, 'good');
      expect(const VideoScore(firstTimePct: 20).band, 'low');
      expect(const VideoScore().isEmpty, isTrue);
    });

    test('who opens Ready to post: Marketing, the Creative Director, admin — not artists, HR or the CEO', () {
      expect(isRouteAllowed('/ready-to-post', _a('marketing_admin')), isTrue);
      expect(isRouteAllowed('/ready-to-post', _a('artist', cd: true)), isTrue);
      expect(isRouteAllowed('/ready-to-post', _a('admin')), isTrue);
      expect(isRouteAllowed('/ready-to-post', _a('artist')), isFalse);
      expect(isRouteAllowed('/ready-to-post', _a('hr')), isFalse);
      expect(isRouteAllowed('/ready-to-post', _a('ceo')), isFalse);
    });
  });

  group('Ready to post', () {
    for (final size in const [Size(390, 844), Size(1440, 1800)]) {
      testWidgets('the list at ${size.width.toInt()} px: counts, the card, the bride\'s OK — and nothing overflows', (t) async {
        final svc = _Svc();
        await _pump(t, const ReadyToPostScreen(), size: size, overrides: _overrides(svc));
        expect(find.text('Ready to post (1)'), findsOneWidget);
        expect(find.text('Waiting for her OK (1)'), findsOneWidget);
        expect(find.text('Posted (2)'), findsOneWidget);
        expect(find.text('Not posting (1)'), findsOneWidget);
        expect(find.byKey(const Key('ready_v1')), findsOneWidget);
        expect(_text(t, 'ready_people_v1'), 'Makeup · Nihala (@nihala.mua)   Hair · Sana');
        expect(find.byKey(const Key('consent_chip_yes')), findsOneWidget);
        expect(find.byKey(const Key('ready_found_v1')), findsOneWidget);
        expect(t.takeException(), isNull);
        for (final s in ['waiting', 'posted', 'skipped']) {
          await _tapSeen(t, find.byKey(Key('ready_pill_$s')));
          expect(t.takeException(), isNull, reason: s);
        }
      });
    }

    testWidgets('the caption: the draft, editable, copied', (t) async {
      final svc = _Svc();
      final copied = <String>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied.add((call.arguments as Map)['text'] as String);
        return null;
      });
      addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await _pump(t, const ReadyToPostScreen(), overrides: _overrides(svc));
      await _tapSeen(t, find.byKey(const Key('ready_caption_v1')));
      expect(find.byKey(const Key('caption_dialog')), findsOneWidget);
      expect(t.widget<TextField>(find.byKey(const Key('caption_text'))).controller!.text, contains('Makeup: @nihala.mua'));
      await t.enterText(find.byKey(const Key('caption_text')), 'Amina\'s day ✨ Makeup: @nihala.mua');
      await _tapSeen(t, find.byKey(const Key('caption_copy')));
      expect(copied, ['Amina\'s day ✨ Makeup: @nihala.mua']);
      expect(find.text('Caption copied.'), findsOneWidget);
    });

    testWidgets('mark as posted: a wrong link is refused; the Instagram link and today are sent', (t) async {
      final svc = _Svc();
      await _pump(t, const ReadyToPostScreen(), size: const Size(390, 844), overrides: _overrides(svc));
      await _tapSeen(t, find.byKey(const Key('ready_posted_v1')));
      expect(find.byKey(const Key('posted_dialog')), findsOneWidget);
      expect(find.byKey(const Key('posted_warning')), findsNothing, reason: 'she said yes');
      expect(find.text('Posted on: Today'), findsOneWidget);
      await t.tap(find.byKey(const Key('posted_save')));
      await t.pumpAndSettle();
      expect(find.textContaining('Paste the link of the post'), findsOneWidget);
      await t.enterText(find.byKey(const Key('posted_link')), 'https://www.instagram.com/teamn/');
      await t.tap(find.byKey(const Key('posted_save')));
      await t.pumpAndSettle();
      expect(svc.done, isEmpty);
      await t.enterText(find.byKey(const Key('posted_link')), 'instagram.com/reel/NEWREEL1');
      await t.tap(find.byKey(const Key('posted_save')));
      await t.pumpAndSettle();
      expect(svc.done, ['posted v1 instagram.com/reel/NEWREEL1 $_todayKey']);
      expect(find.text('Marked posted — its artists are told.'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('without her yes: the dialog warns — and still lets Marketing mark it posted', (t) async {
      final svc = _Svc();
      await _pump(t, const ReadyToPostScreen(), overrides: _overrides(svc));
      await _tapSeen(t, find.byKey(const Key('ready_pill_waiting')));
      expect(find.byKey(const Key('ready_waiting_note')), findsOneWidget);
      expect(find.byKey(const Key('consent_chip_unknown')), findsOneWidget);
      await _tapSeen(t, find.byKey(const Key('ready_posted_v2')));
      expect(find.byKey(const Key('posted_warning')), findsOneWidget);
      expect(find.text('Mark posted anyway'), findsOneWidget);
      await t.enterText(find.byKey(const Key('posted_link')), 'https://www.instagram.com/p/WAIT1234/');
      await t.tap(find.byKey(const Key('posted_save')));
      await t.pumpAndSettle();
      expect(svc.done.single, startsWith('posted v2 https://www.instagram.com/p/WAIT1234/'));
    });

    testWidgets('found on Instagram: "It\'s this one" fills in its link and day', (t) async {
      final svc = _Svc();
      await _pump(t, const ReadyToPostScreen(), overrides: _overrides(svc));
      expect(find.textContaining('Found on Instagram · Tue 8 Dec · 1,200 views'), findsOneWidget);
      await _tapSeen(t, find.byKey(const Key('ready_found_open_v1')));
      expect(_opened, ['https://www.instagram.com/reel/FOUND123/']);
      await _tapSeen(t, find.byKey(const Key('ready_found_yes_v1')));
      expect(t.widget<TextField>(find.byKey(const Key('posted_link'))).controller!.text, 'https://www.instagram.com/reel/FOUND123/');
      expect(find.text('Posted on: Tue 8 Dec'), findsOneWidget);
      await t.tap(find.byKey(const Key('posted_save')));
      await t.pumpAndSettle();
      expect(svc.done, ['posted v1 https://www.instagram.com/reel/FOUND123/ 2026-12-08']);
    });

    testWidgets('get the video (Dropbox) and not posting (why)', (t) async {
      final svc = _Svc();
      await _pump(t, const ReadyToPostScreen(), overrides: _overrides(svc));
      await _tapSeen(t, find.byKey(const Key('ready_get_v1')));
      expect(_opened, ['https://www.dropbox.com/scl/fi/v1/v1.mp4?rlkey=k'], reason: 'her yes: no question');
      await _tapSeen(t, find.byKey(const Key('ready_skip_v1')));
      await t.enterText(find.byKey(const Key('skip_note')), 'Full film — too long');
      await _tapSeen(t, find.byKey(const Key('skip_save')));
      expect(svc.done, ['skip v1 Full film — too long']);
      // without her yes, Dropbox asks first
      await _tapSeen(t, find.byKey(const Key('ready_pill_waiting')));
      await _tapSeen(t, find.byKey(const Key('ready_get_v2')));
      expect(find.byKey(const Key('consent_warning')), findsOneWidget);
      await _tapSeen(t, find.byKey(const Key('consent_cancel')));
      expect(_opened.length, 1);
    });

    testWidgets('posted: the answer with the Instagram figures, Open on Instagram, Undo; not posting: why, back to the list', (t) async {
      final svc = _Svc();
      await _pump(t, const ReadyToPostScreen(), size: const Size(390, 844), overrides: _overrides(svc));
      await _tapSeen(t, find.byKey(const Key('ready_pill_posted')));
      expect(find.text('Posted Wed 9 Dec by Meera'), findsNWidgets(2));
      expect(_text(t, 'ready_figures_v3'), '1,200 views · 88 likes');
      expect(_text(t, 'ready_figures_v5'), 'Its views and likes show once the Instagram sync reads the post.');
      await _tapSeen(t, find.byKey(const Key('ready_open_ig_v3')));
      expect(_opened, ['https://www.instagram.com/reel/POSTED12/']);
      expect(find.byKey(const Key('ready_posted_v3')), findsNothing);
      await _tapSeen(t, find.byKey(const Key('ready_undo_v3')));
      expect(svc.done, ['undo v3']);
      await _tapSeen(t, find.byKey(const Key('ready_pill_skipped')));
      expect(find.text('“Full film — too long”'), findsOneWidget);
      expect(find.text('Back to the list'), findsOneWidget);
      await _tapSeen(t, find.byKey(const Key('ready_post_after_v4')));
      expect(find.byKey(const Key('posted_dialog')), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('the player: "On Instagram" on a posted video opens the post', (t) async {
      await _pump(
        t,
        Builder(
          builder: (c) => Center(
            child: ElevatedButton(
              key: const Key('play'),
              onPressed: () => showVideoPlayer(
                c,
                label: 'Reels',
                items: const [PlayItem(id: 'v3', title: 'Reel', instagram: 'https://www.instagram.com/reel/POSTED12/')],
              ),
              child: const Text('play'),
            ),
          ),
        ),
        size: const Size(390, 844),
        overrides: _overrides(_Svc(), access: _a('artist')),
      );
      await t.tap(find.byKey(const Key('play')));
      for (var i = 0; i < 6; i += 1) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(find.byKey(const Key('player_instagram')), findsOneWidget);
      await t.tap(find.byKey(const Key('player_instagram')));
      await t.pump();
      expect(_opened, ['https://www.instagram.com/reel/POSTED12/']);
      // one not posted: no chip
      expect(const PlayItem(id: 'x', title: 'x').instagram, '');
    });
  });

  group('the scorecard', () {
    final report = QualityReport.fromJson({
      'from': '2026-09-12',
      'to': '2026-12-10',
      'totals': {},
      'artists': [],
      'videos': [
        {
          'id': 'e2',
          'name': 'Fida',
          'sent': 2,
          'decided': 1,
          'firstTime': 0,
          'firstTimePct': 0,
          'avgVersions': null,
          'avgHandInDays': 3.5,
          'slowest': 6,
          'waiting': 1,
          'withArtist': 1,
        },
        {
          'id': 'e1',
          'name': 'Nihala',
          'sent': 2,
          'decided': 2,
          'firstTime': 1,
          'firstTimePct': 50,
          'avgVersions': 1.5,
          'avgHandInDays': 3,
          'slowest': 4,
        },
      ],
    });

    for (final size in const [Size(390, 844), Size(1440, 1800)]) {
      testWidgets('Artist Quality at ${size.width.toInt()} px: each artist\'s videos to the Creative Director', (t) async {
        await _pump(t, const ArtistQualityTab(), size: size, overrides: [qualityReportProvider.overrideWith((ref, k) async => report)]);
        await t.ensureVisible(find.byKey(const Key('quality_videos')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('quality_video_e2')), findsOneWidget);
        expect(find.text('0% first time'), findsOneWidget);
        expect(find.text('50% first time'), findsOneWidget);
        expect(find.text('1.5 versions on average'), findsOneWidget);
        expect(find.text('Hands in 3.5 days after the work (slowest 6)'), findsOneWidget);
        expect(find.text('2 videos sent · 1 waiting · 1 sent back, with her'), findsOneWidget);
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('Artist Quality with no video sent says so', (t) async {
      await _pump(
        t,
        const ArtistQualityTab(),
        overrides: [
          qualityReportProvider.overrideWith((ref, k) async => QualityReport.fromJson({'from': 'a', 'to': 'b', 'totals': {}})),
        ],
      );
      await t.ensureVisible(find.byKey(const Key('quality_videos')));
      expect(find.text('No artist sent a video for works in these days.'), findsOneWidget);
    });

    testWidgets('the HR 5-Pillar dialog: her month in videos — and nothing when she sent none', (t) async {
      const k = (employeeId: 'e1', year: 2026, month: 12);
      const none = (employeeId: 'e9', year: 2026, month: 12);
      await _pump(
        t,
        const Column(
          children: [
            PortfolioScoreHint(employeeId: 'e1', year: 2026, month: 12),
            PortfolioScoreHint(employeeId: 'e9', year: 2026, month: 12),
          ],
        ),
        overrides: [
          portfolioHintProvider.overrideWith(
            (ref, key) async => key == k
                ? const VideoScore(sent: 2, decided: 2, firstTime: 1, firstTimePct: 50, avgVersions: 1.5, avgHandInDays: 3, slowest: 4)
                : key == none
                ? const VideoScore()
                : throw StateError('unexpected $key'),
          ),
        ],
      );
      expect(find.byKey(const Key('eval_portfolio_hint')), findsOneWidget);
      expect(find.text('Videos to the Creative Director — December 2026 works'), findsOneWidget);
      expect(
        _text(t, 'eval_portfolio_hint_text'),
        '2 videos sent · 50% approved the first time (1 of 2) · 1.5 versions on average · Hands in 3 days after the work (slowest 4)',
      );
    });
  });
}
