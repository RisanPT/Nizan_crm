import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nizan_crm/core/auth/access_control.dart';
import 'package:nizan_crm/core/auth/app_role.dart';
import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/routing/app_router.dart' show isRouteAllowed;
import 'package:nizan_crm/core/security/media_protection.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/marketing/presentation/media/clip_player.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/data/reel_review_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/portfolio_screen.dart' show ReviewsList;
import 'package:nizan_crm/features/portfolio/presentation/reel_reviews_screen.dart';
import 'package:nizan_crm/features/portfolio/presentation/review_panel_screen.dart';
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';
import 'package:nizan_crm/features/portfolio/services/reel_review_service.dart';

// ── fakes ───────────────────────────────────────────────────────────────────

class _Reviews extends ReelReviewService {
  _Reviews({this.open = const [], this.done = const [], this.panelData, this.peopleList = const [], this.short = 0, this.resultPages})
    : super(Dio(BaseOptions(baseUrl: 'https://api.test/api')));
  final List<ReelTask> open, done;
  final ReviewPanel? panelData;
  final List<PanelPerson> peopleList;

  /// Reviewers a send could not find.
  final int short;

  /// The results by page (else [_resultsJson]).
  final Map<int, Map<String, dynamic>>? resultPages;
  final calls = <String>[];
  final rated = <(String, Map<String, dynamic>)>[];
  final settings = <Map<String, dynamic>>[];
  final sends = <Map<String, dynamic>>[];

  @override
  Future<ReelTasks> mine(String status) async {
    calls.add('mine:$status');
    final list = status == 'open' ? open : done;
    return ReelTasks(tasks: list, open: open.length, done: done.length);
  }

  @override
  Future<int> openCount() async {
    calls.add('count');
    return open.length;
  }

  @override
  Future<ReelTask> rate(String taskId, PanelRating r) async {
    rated.add((taskId, r.toJson()));
    return ReelTask(id: taskId, status: 'done', review: r);
  }

  @override
  Future<ReelTaskMedia> taskMedia(String taskId) async {
    calls.add('media:$taskId');
    return ReelTaskMedia(stream: '/marketing/media/stream/tok_$taskId');
  }

  @override
  Future<ReviewPanel> panel() async {
    calls.add('panel');
    return panelData ?? const ReviewPanel();
  }

  @override
  Future<List<PanelPerson>> people({String q = '', String dept = ''}) async {
    calls.add('people:$q:$dept');
    return [
      for (final p in peopleList)
        if (q.isEmpty || p.name.toLowerCase().contains(q.toLowerCase()))
          if (dept.isEmpty || p.dept == dept) p,
    ];
  }

  @override
  Future<void> saveSettings(Map<String, dynamic> body) async => settings.add(body);
  @override
  Future<void> exclude(String userId) async => calls.add('exclude:$userId');
  @override
  Future<void> addPeople(List<String> userIds) async => calls.add('add:${userIds.join(',')}');

  @override
  Future<SendResult> send({
    List<String> itemIds = const [],
    int? next,
    bool again = false,
    List<String> reviewers = const [],
    List<String> departments = const [],
  }) async {
    sends.add({'itemIds': itemIds, 'next': next, 'again': again, 'reviewers': reviewers});
    final reviews = reviewers.isEmpty ? 3 - short : reviewers.length;
    return SendResult(asked: itemIds.isEmpty ? (next ?? 0) : itemIds.length, sent: 1, reviews: reviews, short: short);
  }

  @override
  Future<PanelResults> results({String artist = '', String part = '', int page = 1}) async {
    calls.add(page == 1 ? 'results:$part' : 'results:$part:$page');
    return PanelResults.fromJson(resultPages?[page] ?? _resultsJson);
  }
}

/// Plays the reel by its id: a stand-in link (the server's /items/:id/media) — a reviewer's reel never asks it (2026-12-17).
class _Media extends PortfolioService {
  _Media() : super(Dio(BaseOptions(baseUrl: 'https://api.test/api')));
  final asked = <String>[];
  @override
  Future<GalleryMedia> itemMedia(String id) async {
    asked.add(id);
    return GalleryMedia(id: id, mediaType: 'video', directUrl: 'https://dl.test/$id.mp4');
  }
}

class _Clip extends ClipPlayer {
  _Clip(this.url);
  final String url;
  bool playing = false;
  @override
  Future<void> initialize() async {}
  @override
  bool get isReady => true;
  @override
  bool get isPlaying => playing;
  @override
  bool get isMuted => true;
  @override
  bool get isBuffering => false;
  @override
  bool get soundBlocked => false;
  @override
  Duration get position => Duration.zero;
  @override
  Duration get duration => const Duration(seconds: 40);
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
  Future<void> setMuted(bool m) async {}
  @override
  Future<void> seekTo(Duration to) async {}
  @override
  Widget buildView() => ColoredBox(key: Key('clip_$url'), color: Colors.black);
}

// ── data ────────────────────────────────────────────────────────────────────

ReelTask _task(
  String id, {
  List<String> parts = const ['makeup', 'hair'],
  String status = 'open',
  PanelRating? review,
  int dueInDays = 2,
  bool? editable,
}) => ReelTask.fromJson({
  'id': id,
  'status': status,
  'dueAt': DateTime.now().add(Duration(days: dueInDays)).toUtc().toIso8601String(),
  'editable': ?editable,
  // the server's blind view: known by the task's id, the month at most
  'reel': {
    'id': id,
    'mediaType': 'video',
    'picture': '',
    'month': '2026-12',
    'tags': ['bridal'],
    'parts': parts,
  },
  if (review != null)
    'review': {
      'overall': review.overall,
      'parts': [
        for (final e in review.parts.entries) {'part': e.key, 'stars': e.value},
      ],
      'comment': review.comment,
    },
});

const _resultsJson = <String, dynamic>{
  'total': 2,
  'reels': [
    {
      'itemId': 'i1',
      'title': 'Amina film',
      'day': '2026-12-01',
      'status': 'published',
      'credits': [
        {'id': 'e1', 'name': 'Nihala P T', 'part': 'makeup'},
        {'id': 'e2', 'name': 'Anu', 'part': 'hair'},
      ],
      'average': 4,
      'reviews': [
        {
          'id': 'r1',
          'reviewerName': 'Hema HR',
          'reviewerDept': 'HR',
          'overall': 5,
          'parts': [
            {'part': 'makeup', 'employeeId': 'e1', 'name': 'Nihala P T', 'stars': 5},
          ],
          'comment': 'Lovely base',
        },
        {'id': 'r2', 'reviewerName': 'Sam Sales', 'reviewerDept': 'Sales', 'overall': 3},
      ],
    },
  ],
  'people': [
    {
      'id': 'e1',
      'name': 'Nihala P T',
      'average': 4,
      'reviews': 2,
      'byPart': {'makeup': 5},
    },
  ],
};

Access _as(String role, {bool cd = false, bool artistHead = false, bool reviewer = false}) =>
    Access(AppRole.fromString(role), const {}, roleKey: role, creativeDirector: cd, artistHead: artistHead, reelReviewer: reviewer);

Future<void> _pump(
  WidgetTester t,
  Widget child, {
  required _Reviews svc,
  Access? access,
  Size size = const Size(1280, 900),
  _Media? media,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        reelReviewServiceProvider.overrideWithValue(svc),
        portfolioServiceProvider.overrideWithValue(media ?? _Media()),
        clipPlayerFactoryProvider.overrideWithValue((u) => _Clip(u.toString())),
        effectiveAccessProvider.overrideWithValue(access ?? _as('hr', reviewer: true)),
        mediaProtectedProvider.overrideWithValue(false),
        viewerWatermarkProvider.overrideWithValue(''),
      ],
      child: MaterialApp(
        theme: ThemeData(extensions: [AppTheme.crmThemeExtension]),
        home: Scaffold(body: child),
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  group('the models', () {
    test('a reel to review is BLIND: the look, the month and the parts — known by its task — the review it got back', () {
      final t = _task(
        't1',
        status: 'done',
        review: const PanelRating(overall: 4, parts: {'hair': 3}, comment: 'ok'),
      );
      expect(
        [t.reel!.id, t.reel!.month, t.reel!.tags, t.reel!.parts, t.open, t.editable],
        [
          't1',
          '2026-12',
          ['bridal'],
          ['makeup', 'hair'],
          false,
          true,
        ],
      );
      expect(
        [t.review!.overall, t.review!.parts, t.review!.comment],
        [
          4,
          {'hair': 3},
          'ok',
        ],
      );
    });

    test('a rating sends only the parts given stars, and the comment trimmed', () {
      expect(const PanelRating(overall: 5, parts: {'makeup': 4, 'hair': 0}, comment: '  nice  ').toJson(), {
        'overall': 5,
        'parts': [
          {'part': 'makeup', 'stars': 4},
        ],
        'comment': 'nice',
      });
    });

    test('a send tells who was refused and why a reel did not go', () {
      final r = SendResult.fromJson({
        'asked': 2,
        'sent': 1,
        'reviews': 3,
        'results': [
          {
            'ok': true,
            'refused': [
              {'id': 'u1', 'name': 'Nihala P T', 'why': 'credited on this reel'},
            ],
          },
          {'ok': false, 'reason': 'Already sent.'},
        ],
      });
      expect(
        [r.sent, r.reviews, r.refused, r.reasons],
        [
          1,
          3,
          ['Nihala P T — credited on this reel'],
          ['Already sent.'],
        ],
      );
    });

    test('2026-12-17: the month only (an older server\'s day is cut to it); a done review the server says is no longer hers', () {
      final old = ReelToReview.fromJson(const {'id': 'x', 'day': '2026-11-03'});
      expect([old.month, monthLabel(old.month), monthLabel('2026-12'), monthLabel(''), monthLabel('2026-13')], [
        '2026-11',
        'Nov 2026',
        'Dec 2026',
        '',
        '',
      ]);
      final locked = _task('d', status: 'done', editable: false, review: const PanelRating(overall: 3));
      expect([locked.editable, locked.rated(const PanelRating(overall: 4)).editable], [false, false]);
      expect(ReelTaskMedia.fromJson(const {'mediaType': 'video', 'stream': '/marketing/media/stream/t', 'direct': null}).stream, '/marketing/media/stream/t');
    });

    test('a send says how many reviewers were found when fewer than asked', () {
      final r = SendResult.fromJson({
        'asked': 1,
        'sent': 1,
        'reviews': 2,
        'short': 1,
        'results': [
          {'ok': true, 'short': 1},
        ],
      });
      expect([r.short, r.summary], [1, 'Sent — 2 of 3 reviewers found.']);
      expect(const SendResult(sent: 1, reviews: 3).summary, 'Sent — 3 reviews asked for.');
      expect(const SendResult().summary, 'Not sent.');
    });

    test('the results: each review\'s round and version, the reel\'s latest round; a page of reels and the real totals', () {
      final r = PanelResults.fromJson({
        'total': 120,
        'reelsTotal': 60,
        'page': 1,
        'hasMore': true,
        'reels': [
          {
            'itemId': 'i1',
            'round': 2,
            'version': 2,
            'reviews': [
              {'id': 'a', 'round': 2, 'version': 2, 'overall': 5},
              {'id': 'b', 'round': 1, 'version': null, 'overall': 2},
            ],
          },
        ],
      });
      expect([r.total, r.reelsTotal, r.hasMore, r.reels.single.round, r.reels.single.version], [120, 60, true, 2, 2]);
      expect([for (final x in r.reels.single.reviews) (x.round, x.version)], [(2, 2), (1, null)]);
      expect(PanelResults.fromJson(_resultsJson).reelsTotal, 1, reason: 'an older server: the reels it sent');
      expect(PanelPerson.fromJson(const {'id': 'u', 'name': 'Ada', 'never': 'Sees who did each reel'}).never, 'Sees who did each reel');
    });

    test('the panel and the artist\'s reviews read from the server', () {
      final p = ReviewPanel.fromJson({
        'settings': {'mode': 'everyone', 'perReel': 5, 'autoSend': false},
        'departments': [
          {'key': 'sales', 'name': 'Sales', 'staff': 4, 'allowed': 3},
        ],
        'reviewers': [
          {'id': 'u1', 'name': 'Sam', 'dept': 'sales', 'deptName': 'Sales', 'allowed': true, 'pausedUntil': '2026-12-20', 'open': 2},
        ],
        'pickable': 0,
        'staff': 40,
      });
      expect([p.settings.everyone, p.settings.perReel, p.settings.days, p.settings.autoSend], [true, 5, 3, false]);
      expect([p.reviewers.single.paused, p.reviewers.single.open, p.deptName('sales'), p.pickable], [true, 2, 'Sales', 0]);
      final a = ArtistReviews.fromJson({
        'panel': [
          {
            'id': 'r1',
            'reviewerName': 'Hema HR',
            'reviewerDept': 'HR',
            'overall': 4,
            'stars': 5,
            'parts': [
              {'part': 'makeup', 'stars': 5},
            ],
            'comment': 'Lovely',
          },
        ],
        'averages': {'panel': 4.5},
      });
      expect(
        [a.panel.single.reviewerName, a.panel.single.stars, a.panel.single.parts.single.part, a.panelAverage],
        ['Hema HR', 5.0, 'makeup', 4.5],
      );
      expect(ArtistReviews.fromJson(const {}).panel, isEmpty, reason: 'an older server: none');
    });
  });

  group('who may', () {
    test('only the Creative Director and management choose who reviews; the Artist Head sends; leadership reads; Marketing none', () {
      final cd = _as('artist', cd: true),
          head = _as('artist', artistHead: true),
          admin = _as('admin'),
          ceo = _as('ceo'),
          mkt = _as('marketing_admin'),
          hr = _as('hr');
      expect([cd.canManageReviewPanel, cd.canSendReelReviews, cd.canSeePanelResults], [true, true, true]);
      expect([admin.canManageReviewPanel, admin.canSendReelReviews], [true, true]);
      expect([head.canManageReviewPanel, head.canSendReelReviews, head.canSeePanelResults], [false, true, true]);
      expect([ceo.canManageReviewPanel, ceo.canSendReelReviews, ceo.canSeePanelResults], [false, false, true]);
      for (final a in [mkt, hr]) {
        expect([a.canManageReviewPanel, a.canSendReelReviews, a.canSeePanelResults], [false, false, false]);
      }
    });

    test('the session carries "on the panel" (any department) and keeps it across a restart', () {
      final s = AuthSession.fromJson({
        'token': 't',
        'user': {'id': 'u', 'role': 'sales', 'reelReviewer': true},
      });
      expect(s.reelReviewer, isTrue);
      expect(AuthSession.fromStorageValue(s.toStorageValue()).reelReviewer, isTrue);
      expect(Access.of(s).reelReviewer, isTrue);
      expect(
        Access.of(
          AuthSession.fromJson(const {
            'token': 't',
            'user': {'id': 'u', 'role': 'sales'},
          }),
        ).reelReviewer,
        isFalse,
      );
    });

    test('Reels to review opens for every login (the notice\'s link works at once); the panel for those it is for', () {
      for (final a in [_as('sales'), _as('hr'), _as('driver'), _as('ceo'), _as('accounts')]) {
        expect(isRouteAllowed('/reel-reviews', a), isTrue, reason: a.roleKey);
      }
      expect(isRouteAllowed('/review-panel', _as('artist', cd: true)), isTrue);
      expect(isRouteAllowed('/review-panel', _as('ceo')), isTrue, reason: 'to read');
      expect(isRouteAllowed('/review-panel', _as('hr')), isFalse);
      expect(isRouteAllowed('/review-panel', _as('marketing_admin')), isFalse);
    });

    test('the sidebar\'s count asks the server nothing unless the login is on the panel', () async {
      final svc = _Reviews(open: [_task('a')]);
      final off = ProviderContainer(
        overrides: [reelReviewServiceProvider.overrideWithValue(svc), effectiveAccessProvider.overrideWithValue(_as('sales'))],
      );
      addTearDown(off.dispose);
      expect(await off.read(reelReviewCountProvider.future), 0);
      expect(svc.calls, isEmpty);
      final on = ProviderContainer(
        overrides: [
          reelReviewServiceProvider.overrideWithValue(svc),
          effectiveAccessProvider.overrideWithValue(_as('sales', reviewer: true)),
        ],
      );
      addTearDown(on.dispose);
      expect(await on.read(reelReviewCountProvider.future), 1);
      expect(svc.calls, ['count']);
    });
  });

  group('Reels to review', () {
    testWidgets('her reels, blind: the look, the month, the parts and when it is due — never who did it', (t) async {
      final svc = _Reviews(
        open: [
          _task('a'),
          _task('b', parts: const ['draping'], dueInDays: 0),
        ],
      );
      await _pump(t, const ReelReviewsScreen(), svc: svc);
      expect(find.text('To review (2)'), findsOneWidget);
      expect(find.byKey(const Key('reel_task_a')), findsOneWidget);
      expect(find.text('Makeup'), findsOneWidget);
      expect(find.text('Hair'), findsOneWidget);
      expect(find.text('Saree draping'), findsOneWidget);
      expect(t.widget<Text>(find.byKey(const Key('reel_task_due_b'))).data, 'Due today');
      expect(find.textContaining('Bridal'), findsNWidgets(2));
      expect(find.byKey(const Key('reel_reviews_play_all')), findsOneWidget);
    });

    testWidgets('★ Rate over the video: the overall is needed; saved → marked, and the next reel plays', (t) async {
      final svc = _Reviews(open: [_task('a'), _task('b')]);
      await _pump(t, const ReelReviewsScreen(), svc: svc);
      await t.tap(find.byKey(const Key('reel_task_watch_a')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('player_rate')), findsOneWidget);
      expect(t.widget<Text>(find.byKey(const Key('player_count'))).data, '1 / 2');
      await t.tap(find.byKey(const Key('player_rate')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('reel_rating_form')), findsOneWidget);
      expect(find.byKey(const Key('rate_makeup_5')), findsOneWidget, reason: 'one row per part on the reel');
      expect(find.byKey(const Key('rate_draping_5')), findsNothing);
      await t.tap(find.byKey(const Key('rate_save')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('rate_error')), findsOneWidget);
      expect(svc.rated, isEmpty);
      await t.tap(find.byKey(const Key('rate_overall_4')));
      await t.pump();
      expect(find.byKey(const Key('rate_error')), findsNothing, reason: 'the warning goes once there is an overall rating');
      await t.tap(find.byKey(const Key('rate_makeup_5')));
      await t.enterText(find.byKey(const Key('rate_comment')), '  Clean base  ');
      await t.tap(find.byKey(const Key('rate_save')));
      await t.pumpAndSettle();
      expect(svc.rated.single.$1, 'a');
      expect(svc.rated.single.$2, {
        'overall': 4,
        'parts': [
          {'part': 'makeup', 'stars': 5},
        ],
        'comment': 'Clean base',
      });
      expect(find.byKey(const Key('reel_rating_form')), findsNothing, reason: 'the player stays');
      expect(t.widget<Text>(find.byKey(const Key('player_count'))).data, '2 / 2', reason: 'the next one');
      await t.tap(find.byKey(const Key('player_prev')));
      await t.pumpAndSettle();
      expect(find.text('Rated ✓'), findsOneWidget);
    });

    testWidgets('rated ones: her stars and comment — changed again from the same form', (t) async {
      final svc = _Reviews(
        done: [
          _task(
            'd',
            status: 'done',
            review: const PanelRating(overall: 3, parts: {'hair': 4}, comment: 'Neat'),
          ),
        ],
      );
      await _pump(t, const ReelReviewsScreen(), svc: svc);
      await t.tap(find.byKey(const Key('reel_reviews_tab_done')));
      await t.pumpAndSettle();
      expect(find.text('★★★☆☆'), findsOneWidget);
      expect(find.text('Hair 4★'), findsOneWidget);
      await t.tap(find.byKey(const Key('reel_task_edit_d')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('rate_overall_5')));
      await t.tap(find.byKey(const Key('rate_save')));
      await t.pumpAndSettle();
      expect(svc.rated.single.$2['overall'], 5);
      expect(svc.rated.single.$2['parts'], [
        {'part': 'hair', 'stars': 4},
      ], reason: 'kept as it was');
      expect(svc.rated.single.$2['comment'], 'Neat');
    });

    testWidgets('blind: the month, never the day; it plays through HER TASK — never the gallery\'s player, which knows the reel', (t) async {
      final media = _Media();
      final svc = _Reviews(open: [_task('a'), _task('b')]);
      await _pump(t, const ReelReviewsScreen(), svc: svc, media: media);
      expect(t.widget<Text>(find.byKey(const Key('reel_task_heading_a'))).data, 'Bridal · Dec 2026');
      expect(find.textContaining('2026-12-'), findsNothing);
      await t.tap(find.byKey(const Key('reel_task_watch_b')));
      await t.pumpAndSettle();
      expect(svc.calls, contains('media:b'));
      expect(find.byKey(const Key('clip_https://api.test/api/marketing/media/stream/tok_b')), findsOneWidget);
      expect(media.asked, isEmpty, reason: 'never /artist-portfolio/items/:id/media');
    });

    testWidgets('a done review the server says is no longer hers: shown, not changeable', (t) async {
      final svc = _Reviews(
        done: [
          _task('old', status: 'done', editable: false, review: const PanelRating(overall: 2)),
          _task('new', status: 'done', review: const PanelRating(overall: 4)),
        ],
      );
      await _pump(t, const ReelReviewsScreen(), svc: svc);
      await t.tap(find.byKey(const Key('reel_reviews_tab_done')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('reel_task_locked_old')), findsOneWidget);
      expect(find.byKey(const Key('reel_task_edit_old')), findsNothing);
      expect(find.byKey(const Key('reel_task_edit_new')), findsOneWidget);
      await t.tap(find.byKey(const Key('reel_task_old')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('reel_rating_form')), findsNothing, reason: 'tapping it opens nothing');
    });

    for (final size in const [Size(390, 844), Size(1440, 900)]) {
      testWidgets('fits ${size.width.toInt()} px: to review and rated', (t) async {
        final svc = _Reviews(
          open: [_task('a'), _task('b', parts: const ['makeup', 'hair', 'draping'], dueInDays: 0)],
          done: [
            _task('d', status: 'done', editable: false, review: const PanelRating(overall: 3, parts: {'hair': 4}, comment: 'Neat')),
          ],
        );
        await _pump(t, const ReelReviewsScreen(), svc: svc, size: size);
        expect(t.takeException(), isNull);
        await t.tap(find.byKey(const Key('reel_reviews_tab_done')));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('nothing to review: said so — on a phone too', (t) async {
      await _pump(t, const ReelReviewsScreen(), svc: _Reviews(), size: const Size(390, 844));
      expect(find.byKey(const Key('reel_reviews_empty_open')), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });

  group('the review panel', () {
    final panel = ReviewPanel.fromJson({
      'settings': {'mode': 'chosen', 'departments': <String>[]},
      'departments': [
        {'key': 'hr', 'name': 'HR', 'staff': 3, 'allowed': 0},
        {'key': 'sales', 'name': 'Sales', 'staff': 5, 'allowed': 0},
      ],
      'pickable': 0,
      'staff': 8,
    });
    const people = [
      PanelPerson(id: 'u1', name: 'Hema HR', dept: 'hr', deptName: 'HR'),
      PanelPerson(id: 'u2', name: 'Sam Sales', dept: 'sales', deptName: 'Sales', allowed: true, added: true, open: 1, done: 4),
    ];

    testWidgets('the Creative Director: nobody yet; everyone or chosen; a whole department; one person left out', (t) async {
      final svc = _Reviews(panelData: panel, peopleList: people);
      await _pump(t, const ReviewPanelScreen(), svc: svc, access: _as('artist', cd: true));
      expect(find.byKey(const Key('panel_tab_who')), findsOneWidget);
      expect(find.byKey(const Key('panel_tab_send')), findsOneWidget);
      expect(find.byKey(const Key('panel_tab_results')), findsOneWidget);
      expect(find.byKey(const Key('panel_nobody')), findsOneWidget);
      await t.tap(find.byKey(const Key('panel_mode_everyone')));
      await t.pumpAndSettle();
      expect(svc.settings.last, {'mode': 'everyone'});
      await t.tap(find.byKey(const Key('panel_dept_sales')));
      await t.pumpAndSettle();
      expect(svc.settings.last, {
        'departments': ['sales'],
      });
      expect(t.widget<Text>(find.byKey(const Key('panel_person_state_u2'))).data, 'Reviewer');
      expect(find.text('Sales · 1 open · 4 done'), findsOneWidget);
      await t.tap(find.byKey(const Key('panel_person_menu_u2')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('panel_person_exclude_u2')));
      await t.pumpAndSettle();
      expect(svc.calls, contains('exclude:u2'));
      await t.tap(find.byKey(const Key('panel_person_menu_u1')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('panel_person_add_u1')));
      await t.pumpAndSettle();
      expect(svc.calls, contains('add:u1'));
      await t.ensureVisible(find.byKey(const Key('panel_auto_send')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('panel_auto_send')));
      await t.pumpAndSettle();
      expect(svc.settings.last, {'autoSend': false});
    });

    testWidgets('the Creative Director, admin and management: "Never picked", and never offered as a reviewer', (t) async {
      final svc = _Reviews(
        panelData: panel,
        peopleList: const [
          PanelPerson(id: 'u9', name: 'Ada Admin', dept: 'management', deptName: 'Management', never: 'Sees who did each reel'),
          ...people,
        ],
      );
      await _pump(t, const ReviewPanelScreen(), svc: svc, access: _as('artist', cd: true));
      expect(t.widget<Text>(find.byKey(const Key('panel_person_state_u9'))).data, 'Never picked');
      expect(t.widget<Text>(find.byKey(const Key('panel_person_line_u9'))).data, 'Management · Sees who did each reel');
      await t.tap(find.byKey(const Key('panel_person_menu_u9')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('panel_person_add_u9')), findsNothing);
      expect(find.byKey(const Key('panel_person_exclude_u9')), findsOneWidget);
    });

    testWidgets('the results: each review\'s round, the average of the latest; more reels a page at a time', (t) async {
      Map<String, dynamic> page(int n, {required bool more}) => {
        'total': 3,
        'reelsTotal': 2,
        'page': n,
        'hasMore': more,
        'reels': [
          {
            'itemId': 'p$n',
            'title': 'Film $n',
            'status': 'published',
            'round': n == 1 ? 2 : 1,
            'version': n == 1 ? 2 : 1,
            'average': 4.5,
            'reviews': [
              if (n == 1) {'id': 'r1', 'round': 2, 'version': 2, 'reviewerName': 'Hema HR', 'overall': 5},
              {'id': 'r$n-old', 'round': 1, 'version': 1, 'reviewerName': 'Sam Sales', 'overall': 2},
            ],
          },
        ],
        if (n == 1)
          'people': [
            {'id': 'e1', 'name': 'Zara', 'average': 4.5, 'reviews': 1},
          ],
      };
      final svc = _Reviews(resultPages: {1: page(1, more: true), 2: page(2, more: false)});
      await _pump(t, const ReviewPanelScreen(), svc: svc, access: _as('ceo'));
      expect(find.byKey(const Key('results_reel_round_p1')), findsOneWidget);
      expect(find.textContaining('Round 2 · v2'), findsOneWidget);
      expect(find.textContaining('Round 1 · v1'), findsOneWidget);
      expect(find.text('2 reels · 3 reviews'), findsOneWidget);
      expect(find.byKey(const Key('results_reel_p2')), findsNothing);
      await t.ensureVisible(find.byKey(const Key('results_more')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('results_more')));
      await t.pumpAndSettle();
      expect(svc.calls, contains('results::2'));
      expect(find.byKey(const Key('results_reel_p2')), findsOneWidget);
      expect(find.byKey(const Key('results_more')), findsNothing, reason: 'no more');
      expect(find.byKey(const Key('results_reel_round_p2')), findsNothing, reason: 'sent once: no rounds shown');
    });

    for (final size in const [Size(390, 844), Size(1440, 900)]) {
      testWidgets('the results with rounds fit ${size.width.toInt()} px', (t) async {
        final svc = _Reviews(
          resultPages: {
            1: {
              'total': 2,
              'reelsTotal': 60,
              'hasMore': true,
              'reels': [
                {
                  'itemId': 'p1',
                  'title': 'A rather long film title for a bride\'s reception look',
                  'day': '2026-12-01',
                  'status': 'returned',
                  'round': 3,
                  'version': 3,
                  'average': 4.5,
                  'credits': [
                    {'id': 'e1', 'name': 'Nihala Parambil Thodika', 'part': 'makeup'},
                    {'id': 'e2', 'name': 'Anu Krishnan', 'part': 'hair'},
                  ],
                  'reviews': [
                    {
                      'id': 'r1',
                      'round': 3,
                      'version': 3,
                      'reviewerName': 'Hema Haridas',
                      'reviewerDept': 'Human Resources',
                      'overall': 5,
                      'parts': [
                        {'part': 'draping', 'name': 'Anu', 'stars': 4},
                      ],
                      'comment': 'A long comment about the finish and the base and the hair that goes on',
                    },
                  ],
                },
              ],
              'people': [
                {
                  'id': 'e1',
                  'name': 'Nihala Parambil Thodika',
                  'average': 4.5,
                  'reviews': 12,
                  'byPart': {'makeup': 4.5, 'hair': 4.0, 'draping': 3.5},
                },
              ],
            },
          },
        );
        await _pump(t, const ReviewPanelScreen(), svc: svc, access: _as('ceo'), size: size);
        expect(t.takeException(), isNull);
        await t.ensureVisible(find.byKey(const Key('results_more')));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('fits a phone', (t) async {
      await _pump(
        t,
        const ReviewPanelScreen(),
        svc: _Reviews(panelData: panel, peopleList: people),
        access: _as('artist', cd: true),
        size: const Size(390, 844),
      );
      expect(t.takeException(), isNull);
      await t.tap(find.byKey(const Key('panel_tab_results')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });

    testWidgets('the Artist Head: Send and Results only — the old videos go', (t) async {
      final svc = _Reviews(panelData: panel, peopleList: people);
      await _pump(t, const ReviewPanelScreen(), svc: svc, access: _as('artist', artistHead: true));
      expect(find.byKey(const Key('panel_tab_who')), findsNothing);
      expect(svc.calls, isNot(contains('panel')), reason: 'who reviews is not hers to load');
      await t.tap(find.byKey(const Key('send_next')));
      await t.pumpAndSettle();
      expect(svc.sends.single['next'], 10);
      expect(find.byKey(const Key('send_result')), findsOneWidget);
    });

    testWidgets('leadership: the results only, with each reviewer\'s name, by person and by reel', (t) async {
      final svc = _Reviews();
      await _pump(t, const ReviewPanelScreen(), svc: svc, access: _as('ceo'));
      expect(find.byKey(const Key('panel_tab_who')), findsNothing);
      expect(find.byKey(const Key('panel_tab_send')), findsNothing);
      expect(find.byKey(const Key('results_person_e1')), findsOneWidget);
      expect(find.textContaining('Hema HR'), findsOneWidget);
      expect(find.textContaining('Makeup 5.0★'), findsOneWidget);
      await t.tap(find.byKey(const Key('results_part_hair')));
      await t.pumpAndSettle();
      expect(svc.calls, contains('results:hair'));
    });

    testWidgets('"Send for review…": to the people chosen (only those who may be picked)', (t) async {
      final svc = _Reviews(peopleList: people);
      await _pump(
        t,
        Consumer(
          builder: (c, ref, _) => TextButton(
            onPressed: () => sendForReviewDialog(c, ref, itemIds: const ['i9']),
            child: const Text('send'),
          ),
        ),
        svc: svc,
        access: _as('artist', cd: true),
      );
      await t.tap(find.text('send'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('send_choose')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('send_pick_u1')), findsNothing, reason: 'not on the panel');
      await t.tap(find.byKey(const Key('send_confirm')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('send_error')), findsOneWidget);
      await t.tap(find.byKey(const Key('send_pick_u2')));
      await t.tap(find.byKey(const Key('send_confirm')));
      await t.pumpAndSettle();
      expect(svc.sends.single, {
        'itemIds': ['i9'],
        'next': null,
        'again': false,
        'reviewers': ['u2'],
      });
      expect(find.textContaining('Sent — 1 review asked for.'), findsOneWidget);
    });

    testWidgets('"Send for review…" at random, fewer found than asked: "Sent — 2 of 3 reviewers found."', (t) async {
      final svc = _Reviews(peopleList: people, short: 1);
      await _pump(
        t,
        Consumer(
          builder: (c, ref, _) => TextButton(
            onPressed: () => sendForReviewDialog(c, ref, itemIds: const ['i9']),
            child: const Text('send'),
          ),
        ),
        svc: svc,
        access: _as('artist', cd: true),
      );
      await t.tap(find.text('send'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('send_confirm')));
      await t.pumpAndSettle();
      expect(find.textContaining('Sent — 2 of 3 reviewers found.'), findsOneWidget);
    });

    testWidgets('"Send next": says how many fewer reviewers were found', (t) async {
      final svc = _Reviews(panelData: panel, peopleList: people, short: 2);
      await _pump(t, const ReviewPanelScreen(), svc: svc, access: _as('artist', artistHead: true));
      await t.tap(find.byKey(const Key('send_next')));
      await t.pumpAndSettle();
      expect(
        t.widget<Text>(find.byKey(const Key('send_result'))).data,
        '1 of 10 videos sent — 1 review asked for (2 fewer reviewers found than asked).',
      );
    });
  });

  testWidgets('her Reviews tab: the review panel\'s, with each reviewer\'s full name and her part\'s stars', (t) async {
    const reviews = ArtistReviews(
      panelAverage: 4.5,
      panel: [
        PanelReviewEntry(
          id: 'r1',
          reviewerName: 'Hema HR',
          reviewerDept: 'HR',
          overall: 4,
          stars: 5,
          parts: [(part: 'makeup', stars: 5)],
          comment: 'Lovely base',
          title: 'Amina film',
          day: '2026-12-01',
        ),
      ],
    );
    await _pump(t, const ReviewsList(reviews: reviews, own: true), svc: _Reviews());
    expect(find.text('From the review panel'), findsOneWidget);
    expect(find.byKey(const Key('panel_review_r1')), findsOneWidget);
    expect(find.textContaining('Hema HR'), findsOneWidget);
    expect(find.text('Makeup 5★'), findsOneWidget);
    expect(find.text('4.5★'), findsOneWidget);
    expect(find.text('"Lovely base"'), findsOneWidget);
  });
}
