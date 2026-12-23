// An artist sends her edited video and its raw clips to the Creative Director; the CD approves it into Reels or SENDS IT BACK — then
// only its artists see it, locked and blurred with why, first in their Reels, till a new version is approved (the user, 2026-12-10).
// Against stand-in services.
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nizan_crm/core/auth/access_control.dart';
import 'package:nizan_crm/core/auth/app_role.dart';
import 'package:nizan_crm/core/auth/workspace.dart' show effectiveAccessProvider;
import 'package:nizan_crm/core/error/errors.dart' show AppException;
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/routing/app_router.dart' show isRouteAllowed;
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/marketing/data/footage_models.dart';
import 'package:nizan_crm/features/marketing/presentation/media/clip_player.dart';
import 'package:nizan_crm/features/marketing/services/footage_service.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/portfolio_screen.dart';
import 'package:nizan_crm/features/portfolio/presentation/post_consent_widgets.dart';
import 'package:nizan_crm/features/portfolio/presentation/reels_home_screen.dart';
import 'package:nizan_crm/features/portfolio/presentation/submissions_screen.dart';
import 'package:nizan_crm/features/portfolio/presentation/submit_work_sheet.dart';
import 'package:nizan_crm/features/portfolio/presentation/video_player_view.dart';
import 'package:nizan_crm/features/portfolio/presentation/tile_preview.dart' show PreviewSources, previewSourcesProvider;
import 'package:nizan_crm/features/portfolio/services/media_upload.dart';
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';
import 'package:nizan_crm/presentation/common_widgets/main_layout.dart' show artistTabIndex;

Access _a(String role, {bool cd = false}) => Access(AppRole.fromString(role), const {}, creativeDirector: cd, roleKey: role);

final _today = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
String _day(int add) {
  final d = _today.add(Duration(days: add));
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

Map<String, dynamic> _sentBack({
  String kind = 'reedit',
  String note = 'Cut the first 10 seconds',
  List<Map<String, dynamic>> marks = const [],
}) => {
  'kind': kind,
  'reasons': [
    {'key': 'editing', 'label': 'Editing / cut'},
    {'key': 'audio', 'label': 'Music / sound'},
  ],
  'note': note,
  'marks': marks,
  'byName': 'Fida CD',
  'at': '2026-12-06T09:30:00Z',
};

/// Notes the CD pinned on a video: at 0:20 (and 0:02 when [early]).
List<Map<String, dynamic>> _marks({bool early = true}) => [
  {'at': 20.5, 'note': 'No close-up of the jewellery here'},
  if (early) {'at': 2, 'note': 'Start on her face'},
];

Map<String, dynamic> _reel(String id, String artist, {bool locked = false, List<Map<String, dynamic>> marks = const []}) => {
  'id': id,
  'mediaType': 'video',
  'source': 'dropbox',
  'tags': ['bridal'],
  'publishedDay': '2026-12-01',
  'artists': [
    {'id': 'e-$artist', 'name': artist},
  ],
  if (locked) ...{
    'mine': true,
    'locked': true,
    'version': 1,
    'title': 'Reel',
    'bookingId': 'b1',
    'workDay': '2026-12-05',
    'sentBack': _sentBack(marks: marks),
  },
};

Map<String, dynamic> _sub(String id, {String status = 'submitted', int version = 1, bool mine = false, Map<String, dynamic>? consent}) => {
  'consent': ?consent,
  'id': id,
  'source': 'dropbox',
  'mediaType': 'video',
  'title': 'Reel',
  'picture': '',
  'workDay': '2026-12-05',
  'bookingId': 'b1',
  'status': status,
  'version': version,
  'credits': [
    {'employeeId': 'e1', 'part': 'makeup'},
  ],
  'work': {'bookingNumber': 'BK-7', 'client': 'Amina K', 'day': '2026-12-05'},
  'people': [
    {'id': 'e1', 'name': 'Nihala', 'part': 'makeup'},
    {'id': 'e2', 'name': 'Sana', 'part': 'hair'},
  ],
  'submittedBy': 'Nihala',
  'submittedAt': '2026-12-06T10:00:00Z',
  'note': 'Used the slow-mo',
  'raw': [
    {'n': 0, 'name': 'C0001.MP4', 'size': 2048000, 'at': '2026-12-06T10:00:00Z'},
    {'n': 1, 'name': 'C0002.MP4', 'size': 4096, 'at': null},
  ],
  'versions': [
    if (version > 1)
      {
        'n': 0,
        'version': 1,
        'fileName': 'Edit v1.mp4',
        'picture': '',
        'at': '2026-12-05T10:00:00Z',
        'byName': 'Nihala',
        'sentBack': _sentBack(
          note: 'Music too loud',
          marks: [
            {'at': 7, 'note': 'Too dark here'},
          ],
        ),
      },
  ],
  'sentBack': status == 'returned' ? _sentBack() : null,
  'mine': mine,
};

Map<String, dynamic> _me({List<Map<String, dynamic>> posts = const []}) => {
  'employeeId': 'e1',
  'name': 'Nihala P T',
  'photo': '',
  'instagram': '',
  'artistRole': 'artist',
  'month': _day(0).substring(0, 7),
  'today': _day(0),
  'dropbox': true,
  'totals': {'works': 1, 'posts': posts.length, 'clientReviews': 0},
  'works': [
    {
      'bookingId': 'b1',
      'client': 'Amina K',
      'services': ['Bridal Makeup'],
      'place': 'Kozhikode',
      'status': 'completed',
      'days': [
        {'day': _day(-1), 'folderName': 'x', 'state': 'uploaded', 'photosDue': false, 'files': 2, 'links': 0},
      ],
      'team': [
        {'id': 'e1', 'name': 'Nihala P T', 'role': 'Lead Artist'},
      ],
      'posts': posts,
    },
  ],
};

Map<String, dynamic> _myVideo(String id, String state, {int version = 1}) => {
  'id': id,
  'title': 'Reel',
  'mediaType': 'video',
  'source': 'dropbox',
  'picture': 'https://img.test/$id.jpg',
  'bookingId': 'b1',
  'workDay': _day(-1),
  'publishedDay': _day(-1),
  'review': {
    'state': state,
    'version': version,
    'title': 'Reel',
    'sentBack': state == 'returned' ? _sentBack(marks: _marks(early: false)) : null,
    'submittedAt': '2026-12-06T10:00:00Z',
    'submittedByName': 'Nihala P T',
    'note': 'Used the slow-mo',
    'rawClips': 2,
  },
};

/// The server, standing in: every call is written down.
class _Svc extends PortfolioService {
  _Svc() : super(Dio());
  List<Map<String, dynamic>> reelPosts = [];
  Map<String, dynamic> meJson = _me();
  final starts = <(String kind, String bookingId, String day, String name)>[];
  final submitted = <Map<String, dynamic>>[];
  final versions = <Map<String, dynamic>>[];
  final withdrawn = <String>[];
  final reviews = <(String, Map<String, dynamic>)>[];
  final states = <String>[];

  /// Raw files whose start fails (the network gone).
  final failRaw = <String>{};
  Object? reviewFails;
  Map<String, dynamic> subs = {
    'state': 'submitted',
    'page': 1,
    'hasMore': false,
    'counts': {'submitted': 2, 'returned': 1},
    'reasons': [
      {'key': 'editing', 'label': 'Editing / cut'},
      {'key': 'audio', 'label': 'Music / sound'},
      {'key': 'other', 'label': 'Other'},
    ],
    'items': [_sub('s1', version: 2), _sub('s2', mine: true)],
  };

  @override
  Future<ReelsPage> reels({int page = 1}) async =>
      ReelsPage.fromJson({'page': page, 'hasMore': false, 'posts': page == 1 ? reelPosts : []});
  @override
  Future<PortfolioMe> me(String month) async => PortfolioMe.fromJson(meJson);
  @override
  Future<OthersPage> others(OthersQuery q) async => OthersPage.fromJson({'page': 1, 'pageSize': 24, 'total': 0, 'posts': []});
  @override
  Future<PortfolioFilters> filters() async => PortfolioFilters.fromJson({});
  @override
  Future<List<PortfolioArtist>> artists() async => const [];
  @override
  Future<RawFiles> raw(String bookingId, String day) async => RawFiles.fromJson({'day': day, 'dropbox': true, 'files': [], 'links': []});
  @override
  Future<GalleryMedia> itemMedia(String id) async =>
      GalleryMedia.fromJson({'id': id, 'mediaType': 'video', 'stream': '/marketing/media/stream/T-$id'});

  /// An earlier version: Dropbox's own address.
  @override
  Future<GalleryMedia> versionMedia(String itemId, int n) async => GalleryMedia.fromJson({
    'id': itemId,
    'mediaType': 'video',
    'direct': {'url': 'https://dl.test/v-$itemId-$n.mp4'},
  });

  /// "Client OK to post" on the booking: as the server sends it; [consentFails] = a login it is not for.
  Map<String, dynamic> consentJson = {'state': 'unknown', 'history': [], 'mayRecord': true};
  Object? consentFails;
  final consentSaves = <(String, bool, String)>[];
  @override
  Future<PostConsent> postConsent(String bookingId) async {
    if (consentFails != null) throw consentFails!;
    return PostConsent.fromJson(consentJson);
  }

  @override
  Future<PostConsent> setPostConsent(String bookingId, {required bool yes, String note = ''}) async {
    consentSaves.add((bookingId, yes, note));
    final answer = {'answer': yes ? 'yes' : 'no', 'source': 'staff', 'byName': 'Riya', 'note': note, 'at': '2026-12-09T10:00:00Z'};
    consentJson = {
      ...answer,
      'state': answer['answer'],
      'history': [answer, ...(consentJson['history'] as List)],
      'mayRecord': true,
    };
    return PostConsent.fromJson(consentJson);
  }

  UploadTicket _ticket(String kind, String bookingId, String day, String name, int size) {
    starts.add((kind, bookingId, day, name));
    if (kind == 'raw' && failRaw.contains(name)) {
      throw AppException(
        DioException(requestOptions: RequestOptions(), type: DioExceptionType.connectionError),
        action: 'start the video',
      );
    }
    return UploadTicket(id: 'up-$name', size: size);
  }

  @override
  Future<UploadTicket> startSubmissionVideo(String bookingId, String day, {required String name, required int size, String itemId = ''}) async {
    startedFor.add(itemId);
    return _ticket('edited', bookingId, day, name, size);
  }

  @override
  Future<UploadTicket> startRawVideo(String bookingId, String day, {required String name, required int size, String itemId = ''}) async {
    startedFor.add(itemId);
    return _ticket('raw', bookingId, day, name, size);
  }

  /// The video each upload was started for ('' = a new one).
  final startedFor = <String>[];
  @override
  Future<int> putUploadPiece(String id, int offset, Uint8List bytes) async => offset + bytes.length;
  @override
  Future<Map<String, dynamic>> finishUpload(String id) async => {'uploadId': id};
  @override
  Future<void> cancelUpload(String id) async {}
  @override
  Future<OthersPost> submitWork(
    String bookingId, {
    required String day,
    required String editedUploadId,
    required List<String> rawUploadIds,
    String title = '',
    String note = '',
    String look = 'full',
    String part = '',
  }) async {
    submitted.add({
      'bookingId': bookingId,
      'day': day,
      'edited': editedUploadId,
      'raw': rawUploadIds,
      'title': title,
      'note': note,
      'look': look,
      'part': part,
    });
    return OthersPost(id: 'new', mediaType: 'video');
  }

  @override
  Future<OthersPost> uploadVersion(
    String itemId, {
    required String editedUploadId,
    List<String> rawUploadIds = const [],
    String title = '',
    String note = '',
  }) async {
    versions.add({'item': itemId, 'edited': editedUploadId, 'raw': rawUploadIds, 'title': title, 'note': note});
    return OthersPost(id: itemId, mediaType: 'video');
  }

  @override
  Future<void> withdrawSubmission(String itemId) async => withdrawn.add(itemId);
  @override
  Future<SubmissionsPage> submissions({String state = 'submitted', int page = 1}) async {
    states.add(state);
    return SubmissionsPage.fromJson({
      ...subs,
      'state': state,
      if (state == 'returned') 'items': [_sub('s3', status: 'returned')],
    });
  }

  @override
  Future<OthersPost> reviewItem(String itemId, ReviewDecision d) async {
    reviews.add((itemId, d.body));
    if (reviewFails != null) throw reviewFails!;
    return OthersPost(id: itemId, mediaType: 'video');
  }

  @override
  Future<({String name, int size, String url})> rawClip(String itemId, int n) async =>
      (name: 'C000$n.MP4', size: 1, url: 'https://dl.test/raw-$itemId-$n.mp4');
}

class _NoFootage extends FootageService {
  _NoFootage() : super(Dio());
  @override
  Future<BookingFootage> booking(String bookingId) async => throw Exception('no footage in this test');
}

class _Sources extends PreviewSources {
  _Sources() : super(PortfolioService(Dio()));
  @override
  Future<List<String>> of(String id) async => ['https://dl.test/$id.mp4'];
}

/// A stand-in player: which address it opened, and whether it plays.
class _Clip extends ClipPlayer {
  _Clip(this.url);
  final String url;
  static final made = <_Clip>[];
  bool ready = false, playing = false, muted = false;

  /// Where it is (a test moves it), and where it was sent.
  Duration at = const Duration(seconds: 3);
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
  bool get isBuffering => false;
  @override
  bool get soundBlocked => false;
  @override
  Duration get position => at;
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
  Future<void> setMuted(bool m) async => muted = m;
  @override
  Future<void> seekTo(Duration to) async => seeks.add(to);
  @override
  Widget buildView() => ColoredBox(key: Key('clip_$url'), color: Colors.black);
}

PickedMedia _file(String name) => (name: name, size: 3, read: () => Stream<List<int>>.value(const [1, 2, 3]));

List<Override> _overrides(_Svc svc, {Access? access, List<List<PickedMedia>>? picks}) => [
  authSessionProvider.overrideWithValue(
    AuthSession(token: 't', userId: 'u1', name: 'Nihala', email: 'n@x', role: 'artist', employeeId: 'e1'),
  ),
  effectiveAccessProvider.overrideWithValue(access ?? _a('artist')),
  portfolioServiceProvider.overrideWithValue(svc),
  footageServiceProvider.overrideWithValue(_NoFootage()),
  previewSourcesProvider.overrideWithValue(_Sources()),
  portfolioMediaPickerProvider.overrideWithValue(
    ({bool videosOnly = false}) async => picks == null || picks.isEmpty ? const <PickedMedia>[] : picks.removeAt(0),
  ),
  clipPlayerFactoryProvider.overrideWithValue((u) {
    final c = _Clip(u.toString());
    _Clip.made.add(c);
    return c;
  }),
];

Future<void> _size(WidgetTester t, Size size) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({});
  _Clip.made.clear();
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 8; i += 1) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// Reels, the artist's first screen, in a plain router.
Future<void> _pumpReels(WidgetTester t, _Svc svc, {Size size = const Size(390, 844), List<List<PickedMedia>>? picks}) async {
  await _size(t, size);
  final router = GoRouter(
    initialLocation: '/reels',
    routes: [
      GoRoute(
        path: '/reels',
        builder: (_, _) => const Scaffold(body: ReelsHomeScreen()),
      ),
      GoRoute(
        path: '/',
        builder: (_, _) => const Scaffold(body: Text('HOME PAGE')),
      ),
    ],
  );
  await t.pumpWidget(
    ProviderScope(
      overrides: _overrides(svc, picks: picks),
      child: MaterialApp.router(theme: AppTheme.lightTheme, routerConfig: router),
    ),
  );
  await _settle(t);
}

/// A screen of its own in a plain app.
Future<void> _pumpScreen(
  WidgetTester t,
  _Svc svc,
  Widget child, {
  Size size = const Size(1440, 1800),
  Access? access,
  List<List<PickedMedia>>? picks,
}) async {
  await _size(t, size);
  await t.pumpWidget(
    ProviderScope(
      overrides: _overrides(svc, access: access, picks: picks),
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(body: child),
      ),
    ),
  );
  await t.pumpAndSettle();
}

/// A button that opens the submit sheet for [target]; [result] gets what it closed with.
Widget _opener(SubmitTarget target, List<bool> result) => Builder(
  builder: (c) => Center(
    child: ElevatedButton(
      key: const Key('open_sheet'),
      onPressed: () async => result.add(await showSubmitWorkSheet(c, target)),
      child: const Text('open'),
    ),
  ),
);

String _text(WidgetTester t, String key) => t.widget<Text>(find.byKey(Key(key))).data!;

/// Scrolls [f] into view, then taps it.
Future<void> _tapSeen(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
}

void main() {
  group('what the server sends', () {
    test('a locked reel, her waiting / sent-back video, the CD\'s list and a decision read as sent', () {
      final r = OthersPost.fromJson(_reel('v9', 'Nihala', locked: true));
      expect(r.locked, isTrue);
      expect(r.sentBack!.kindLabel, 'Re-edit this video');
      expect(r.sentBack!.reasonsText, 'Editing / cut · Music / sound');
      expect(r.bookingId, 'b1');
      expect(OthersPost.fromJson(_reel('v1', 'Fida')).locked, isFalse);

      final mine = MyPost.fromJson(_myVideo('m1', 'returned', version: 2));
      expect(mine.sentBack, isTrue);
      expect(mine.waitingForCd, isFalse);
      expect(mine.review!.version, 2);
      expect(mine.review!.rawClips, 2);
      expect(MyPost.fromJson(_myVideo('m2', 'submitted')).waitingForCd, isTrue);
      expect(MyPost.fromJson({'id': 'x'}).review, isNull);

      final page = SubmissionsPage.fromJson({
        'counts': {'submitted': 3, 'returned': 1},
        'items': [_sub('s1', version: 2)],
      });
      expect((page.waiting, page.sentBack), (3, 1));
      expect(page.reasons.map((r) => r.key), contains('audio'), reason: 'the reasons the app knows when the server sends none');
      final s = page.items.single;
      expect(s.workLine, 'Amina K · #BK-7 · Sat 5 Dec', reason: 'the day as the portfolio shows days');
      expect(s.people.map((p) => p.part), ['makeup', 'hair']);
      expect(s.credits.single.id, 'e1');
      expect(s.raw.map((r) => r.n), [0, 1]);
      expect(s.versions.single.sentBack!.note, 'Music too loud');
      expect(s.lastSendBack!.note, 'Music too loud', reason: 'what asked for this version');

      expect(const ReviewDecision.approve(version: 2).body, {'action': 'approve', 'version': 2});
      const back = ReviewDecision.sendBack(kind: 'resubmit', reasons: ['audio'], note: ' Too loud ', version: 1);
      expect(back.body, {
        'action': 'send_back',
        'version': 1,
        'kind': 'resubmit',
        'reasons': ['audio'],
        'note': 'Too loud',
      });
      expect(const ReviewDecision.sendBack(reasons: [], note: 'Fix the colour').problem, 'Pick at least one reason.');
      expect(const ReviewDecision.sendBack(reasons: ['colour'], note: 'bad').problem, contains('Write what to change'));
      expect(back.problem, isNull);

      // notes pinned on the video: in time order, as the player shows a moment; enough without a note
      final locked = OthersPost.fromJson(_reel('v9', 'Nihala', locked: true, marks: _marks()));
      expect(locked.sentBack!.marks.map((m) => (m.label, m.note)), [
        ('0:02', 'Start on her face'),
        ('0:20', 'No close-up of the jewellery here'),
      ]);
      expect(locked.sentBack!.marks.last.time, const Duration(milliseconds: 20500));
      expect(SendBack.fromJson({'kind': 'reedit'}).marks, isEmpty, reason: 'older send-backs have none');
      expect(pinLabel(const Duration(seconds: 3723)), '1:02:03');
      const pinned = ReviewDecision.sendBack(
        reasons: ['audio'],
        note: '',
        marks: [PinNote(at: 3.04, note: ' Too loud ')],
      );
      expect(pinned.problem, isNull);
      expect(pinned.body['marks'], [
        {'at': 3.0, 'note': 'Too loud'},
      ]);
      expect(const ReviewDecision.sendBack(reasons: ['audio'], note: '').problem, contains('or pin a note on the video'));
      expect(back.body.containsKey('marks'), isFalse, reason: 'none sent when there are none');
    });

    test('the CD\'s list is the Creative Director\'s and admin\'s — never an artist\'s, Marketing\'s or the CEO\'s', () {
      expect(isRouteAllowed('/portfolio-submissions', _a('marketing', cd: true)), isTrue);
      expect(isRouteAllowed('/portfolio-submissions', _a('admin')), isTrue);
      expect(isRouteAllowed('/portfolio-submissions', _a('artist')), isFalse, reason: 'the artists\' /portfolio rule must not let her in');
      expect(isRouteAllowed('/portfolio-submissions', _a('marketing')), isFalse);
      expect(isRouteAllowed('/portfolio-submissions', _a('ceo')), isFalse);
      expect(isRouteAllowed('/portfolio', _a('artist')), isTrue, reason: 'her own portfolio as before');
    });

    test('on a phone the CD\'s list is under More (it hangs off Artist Gallery), not the Portfolio tab', () {
      expect(artistTabIndex('/portfolio-submissions'), 4);
      expect(artistTabIndex('/portfolio'), 2, reason: 'her own portfolio still lights the Portfolio tab');
    });
  });

  group('her Reels', () {
    for (final size in const [Size(390, 844), Size(1440, 900)]) {
      testWidgets(
        'a video sent back to her comes FIRST, locked and blurred with why — never played by itself (${size.width.toInt()} wide)',
        (t) async {
          final svc = _Svc()..reelPosts = [_reel('v9', 'Nihala', locked: true), _reel('v1', 'Fida')];
          await _pumpReels(t, svc, size: size);
          expect(find.byKey(const Key('player_locked')), findsOneWidget);
          expect(find.byKey(const Key('locked_picture')), findsNothing, reason: 'no picture yet in this test — nothing breaks');
          expect(_text(t, 'locked_title'), 'Sent back to you');
          expect(_text(t, 'locked_note'), 'Cut the first 10 seconds');
          expect(_text(t, 'locked_by'), contains('Fida CD'));
          expect(find.byKey(const Key('locked_reason_audio')), findsOneWidget);
          expect(find.text('Re-edit this video'), findsOneWidget);
          expect(find.byKey(const Key('locked_new_version')), findsOneWidget);
          expect(_Clip.made, isEmpty, reason: 'a locked one never opens');
          expect(find.byKey(const Key('player_menu')), findsOneWidget, reason: 'the menu is still there');
          expect(t.takeException(), isNull);

          // ↓ — the next one plays as before
          await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await _settle(t);
          expect(find.byKey(const Key('player_locked')), findsNothing);
          expect(_Clip.made.single.url, 'https://dl.test/v1.mp4');
          expect(_Clip.made.single.playing, isTrue);
          expect(t.takeException(), isNull);
        },
      );
    }

    for (final size in const [Size(390, 844), Size(1440, 900)]) {
      testWidgets(
        'the notes pinned on it are listed on the lock; a tap plays it from that moment — marks on the bar, the note at its moment '
        '(${size.width.toInt()} wide)',
        (t) async {
          final svc = _Svc()..reelPosts = [_reel('v9', 'Nihala', locked: true, marks: _marks())];
          await _pumpReels(t, svc, size: size);
          expect(find.byKey(const Key('locked_pins')), findsOneWidget);
          expect(find.descendant(of: find.byKey(const Key('locked_pin_0')), matching: find.text('0:02')), findsOneWidget);
          expect(
            find.descendant(of: find.byKey(const Key('locked_pin_1')), matching: find.text('No close-up of the jewellery here')),
            findsOneWidget,
          );
          expect(_Clip.made, isEmpty, reason: 'still locked: nothing plays by itself');
          await _tapSeen(t, find.byKey(const Key('locked_pin_1')));
          await _settle(t);
          final clip = _Clip.made.single;
          expect(clip.url, 'https://dl.test/v9.mp4');
          expect(clip.seeks, [const Duration(milliseconds: 20500)], reason: 'from the moment she tapped');
          expect(clip.playing, isTrue);
          expect(find.byKey(const Key('player_pin_mark_0')), findsOneWidget);
          expect(find.byKey(const Key('player_pin_mark_1')), findsOneWidget);
          expect(
            find.descendant(of: find.byKey(const Key('player_pin_note')), matching: find.text('Start on her face')),
            findsOneWidget,
            reason: 'at 0:03 it plays through the note pinned at 0:02',
          );
          expect(find.byKey(const Key('player_pin')), findsNothing, reason: 'she reads the notes; only the CD pins');
          clip.at = const Duration(seconds: 10);
          clip.notifyListeners();
          await t.pump();
          expect(find.byKey(const Key('player_pin_note')), findsNothing, reason: 'past it, the note goes');
          expect(t.takeException(), isNull);
        },
      );
    }

    testWidgets('sent back with pinned notes only: who sent it closes the list — no empty note box', (t) async {
      final reel = _reel('v9', 'Nihala', locked: true);
      reel['sentBack'] = _sentBack(note: '', marks: _marks(early: false));
      final svc = _Svc()..reelPosts = [reel];
      await _pumpReels(t, svc);
      expect(find.byKey(const Key('locked_note')), findsNothing);
      expect(find.descendant(of: find.byKey(const Key('locked_pins')), matching: find.byKey(const Key('locked_by'))), findsOneWidget);
      expect(_text(t, 'locked_by'), contains('Fida CD'));
      expect(t.takeException(), isNull);
    });

    testWidgets('Watch it plays her locked video on purpose; Upload new version sends it — and it leaves her Reels', (t) async {
      final svc = _Svc()..reelPosts = [_reel('v9', 'Nihala', locked: true), _reel('v1', 'Fida')];
      await _pumpReels(
        t,
        svc,
        picks: [
          [_file('Edit v2.mp4')],
        ],
      );
      await t.tap(find.byKey(const Key('locked_watch')));
      await _settle(t);
      expect(_Clip.made.single.url, 'https://dl.test/v9.mp4');
      expect(_Clip.made.single.playing, isTrue);
      expect(_text(t, 'player_label'), 'Sent back — only you see it');
      await t.tap(find.byKey(const Key('player_close')));
      await t.pumpAndSettle();

      await t.tap(find.byKey(const Key('locked_new_version')));
      await t.pumpAndSettle();
      expect(_text(t, 'submit_heading'), 'Upload new version');
      expect(find.text('What to change'), findsOneWidget);
      expect(find.byKey(const Key('send_back_note')), findsOneWidget, reason: 'the CD\'s note, while she works on it');
      await _tapSeen(t, find.byKey(const Key('submit_pick_edited')));
      await t.pumpAndSettle();
      await t.ensureVisible(find.byKey(const Key('submit_note')));
      await t.enterText(find.byKey(const Key('submit_note')), 'Cut the intro');
      await _tapSeen(t, find.byKey(const Key('submit_send')));
      await t.pumpAndSettle();
      expect(svc.starts.single, ('edited', 'b1', '2026-12-05', 'Edit v2.mp4'), reason: 'into the day of the work the video is of');
      expect(svc.versions.single, {'item': 'v9', 'edited': 'up-Edit v2.mp4', 'raw': <String>[], 'title': 'Reel', 'note': 'Cut the intro'});
      await _settle(t);
      expect(find.byKey(const Key('player_locked')), findsNothing, reason: 'it waits for the CD now — out of her Reels');
      expect(_Clip.made.last.url, 'https://dl.test/v1.mp4');
      expect(t.takeException(), isNull);
    });
  });

  group('the submit sheet', () {
    for (final size in const [Size(390, 844), Size(1440, 900)]) {
      testWidgets(
        'the edited video AND a raw clip are needed; each goes in pieces, then the video to the CD (${size.width.toInt()} wide)',
        (t) async {
          final svc = _Svc();
          final result = <bool>[];
          await _pumpScreen(
            t,
            svc,
            _opener(SubmitTarget.work(bookingId: 'b1', client: 'Amina K', days: [_day(-1), _day(-2)]), result),
            size: size,
            picks: [
              [_file('Final.mp4'), _file('Other.mp4')],
              [_file('C0001.MP4'), _file('C0002.MP4')],
            ],
          );
          await t.tap(find.byKey(const Key('open_sheet')));
          await t.pumpAndSettle();
          expect(_text(t, 'submit_heading'), 'Submit to Creative Director');
          // first: what the video shows (the user, 2026-12-16) — whose portfolio it goes into
          expect(_text(t, 'submit_hint'), 'Choose what the video shows: the full look, or just your part.');
          await _tapSeen(t, find.byKey(const Key('submit_send')));
          await t.pumpAndSettle();
          expect(_text(t, 'submit_error'), 'Choose what the video shows: the full look, or just your part.');
          await _tapSeen(t, find.byKey(const Key('submit_look_full')));
          await t.pumpAndSettle();
          expect(find.byKey(const Key('submit_parts')), findsNothing, reason: 'the full look has no one part');
          expect(_text(t, 'submit_hint'), 'Choose the edited video.');
          await _tapSeen(t, find.byKey(const Key('submit_send')));
          await t.pumpAndSettle();
          expect(_text(t, 'submit_error'), 'Choose the edited video.');
          expect(svc.starts, isEmpty);

          await _tapSeen(t, find.byKey(Key('submit_day_${_day(-2)}')));
          await _tapSeen(t, find.byKey(const Key('submit_pick_edited')));
          await t.pumpAndSettle();
          expect(
            find.descendant(of: find.byKey(const Key('submit_edited')), matching: find.textContaining('Final.mp4')),
            findsOneWidget,
            reason: 'one edited video — the first picked',
          );
          expect(find.textContaining('One edited video at a time'), findsOneWidget, reason: 'the other one is not taken silently');
          await _tapSeen(t, find.byKey(const Key('submit_send')));
          await t.pumpAndSettle();
          expect(_text(t, 'submit_error'), 'Add at least one raw clip with the edited video.');

          await _tapSeen(t, find.byKey(const Key('submit_name_Full film')));
          await _tapSeen(t, find.byKey(const Key('submit_add_raw')));
          await t.pumpAndSettle();
          expect(find.byKey(const Key('submit_raw_1')), findsOneWidget);
          await t.ensureVisible(find.byKey(const Key('submit_note')));
          await t.enterText(find.byKey(const Key('submit_note')), 'Used the slow-mo');
          await _tapSeen(t, find.byKey(const Key('submit_send')));
          await t.pumpAndSettle();
          expect(svc.starts, [
            ('edited', 'b1', _day(-2), 'Final.mp4'),
            ('raw', 'b1', _day(-2), 'C0001.MP4'),
            ('raw', 'b1', _day(-2), 'C0002.MP4'),
          ]);
          expect(svc.submitted.single, {
            'bookingId': 'b1',
            'day': _day(-2),
            'edited': 'up-Final.mp4',
            'raw': ['up-C0001.MP4', 'up-C0002.MP4'],
            'title': 'Full film',
            'note': 'Used the slow-mo',
            'look': 'full',
            'part': '',
          });
          expect(result, [true]);
          expect(find.byKey(const Key('submit_sheet')), findsNothing);
          expect(t.takeException(), isNull);
        },
      );
    }

    for (final size in const [Size(390, 844), Size(1440, 900)]) {
      testWidgets('just my part: her part on the work is picked for her, she can change it; only that part is sent (${size.width.toInt()} wide)', (
        t,
      ) async {
        final svc = _Svc();
        await _pumpScreen(
          t,
          svc,
          _opener(SubmitTarget.work(bookingId: 'b1', days: [_day(-1)], myParts: ['hair']), []),
          size: size,
          picks: [
            [_file('Hair.mp4')],
            [_file('C0001.MP4')],
          ],
        );
        await t.tap(find.byKey(const Key('open_sheet')));
        await t.pumpAndSettle();
        await _tapSeen(t, find.byKey(const Key('submit_look_part')));
        await t.pumpAndSettle();
        expect(t.widget<ChoiceChip>(find.byKey(const Key('submit_part_hair'))).selected, isTrue, reason: 'her part on this work');
        expect(find.text('Hair · yours'), findsOneWidget);
        await _tapSeen(t, find.byKey(const Key('submit_part_draping')));
        await _tapSeen(t, find.byKey(const Key('submit_pick_edited')));
        await t.pumpAndSettle();
        await _tapSeen(t, find.byKey(const Key('submit_add_raw')));
        await t.pumpAndSettle();
        await _tapSeen(t, find.byKey(const Key('submit_send')));
        await t.pumpAndSettle();
        expect(svc.submitted.single['look'], 'part');
        expect(svc.submitted.single['part'], 'draping');
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('just my part with nothing saying her part: she must pick one', (t) async {
      await _pumpScreen(t, _Svc(), _opener(SubmitTarget.work(bookingId: 'b1', days: [_day(-1)]), []));
      await t.tap(find.byKey(const Key('open_sheet')));
      await t.pumpAndSettle();
      await _tapSeen(t, find.byKey(const Key('submit_look_part')));
      await t.pumpAndSettle();
      expect(_text(t, 'submit_hint'), 'Choose the part the video shows.');
      for (final k in ['makeup', 'hair', 'draping']) {
        expect(t.widget<ChoiceChip>(find.byKey(Key('submit_part_$k'))).selected, isFalse);
      }
    });

    testWidgets('a full look of this day already waiting (sent by her team-mate): she is told, and can still send a different one', (t) async {
      final waiting = MyPost(
        id: 'w1',
        title: 'Reel',
        mediaType: 'video',
        source: 'dropbox',
        workDay: _day(-1),
        bookingId: 'b1',
        look: 'full',
        review: const SubmissionReview(state: 'submitted', submittedByName: 'Sana', byMe: false),
      );
      await _pumpScreen(t, _Svc(), _opener(SubmitTarget.work(bookingId: 'b1', days: [_day(-1)], existing: [waiting]), []));
      await t.tap(find.byKey(const Key('open_sheet')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('submit_already')), findsNothing);
      await _tapSeen(t, find.byKey(const Key('submit_look_full')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('submit_already')), findsOneWidget);
      expect(find.textContaining('already waiting for the Creative Director ("Reel"), sent by Sana'), findsOneWidget);
      await _tapSeen(t, find.byKey(const Key('submit_look_part')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('submit_already')), findsNothing, reason: 'her own part is another video');
    });

    testWidgets('a team-mate\'s full look, as she sees it: whose portfolio, whose note — and no "Take it back" (only the sender)', (t) async {
      Widget opener(MyPost post) => Builder(
        builder: (c) => Center(
          child: ElevatedButton(key: const Key('open_sheet'), onPressed: () => showMySubmission(c, post: post), child: const Text('open')),
        ),
      );
      MyPost post({required bool byMe, String look = 'full', String label = 'Full look'}) => MyPost(
        id: 'w1',
        mediaType: 'video',
        source: 'dropbox',
        look: look,
        review: SubmissionReview(state: 'submitted', submittedByName: 'Sana', note: 'Slow-mo', byMe: byMe, look: look, label: label),
      );
      await _pumpScreen(t, _Svc(), opener(post(byMe: false)));
      await t.tap(find.byKey(const Key('open_sheet')));
      await t.pumpAndSettle();
      expect(_text(t, 'my_submission_look'), 'Full look · everyone who worked the day');
      expect(find.text('Note from Sana: Slow-mo'), findsOneWidget);
      expect(find.byKey(const Key('my_submission_withdraw')), findsNothing);
      expect(find.textContaining('your team on this work and the Creative Director'), findsOneWidget);
      Navigator.of(t.element(find.byKey(const Key('my_submission')))).pop();
      await t.pumpAndSettle();

      await _pumpScreen(t, _Svc(), opener(post(byMe: true, look: 'part', label: 'Hair')));
      await t.tap(find.byKey(const Key('open_sheet')));
      await t.pumpAndSettle();
      expect(_text(t, 'my_submission_look'), 'Hair · only your portfolio');
      expect(find.text('Your note: Slow-mo'), findsOneWidget);
      expect(find.byKey(const Key('my_submission_withdraw')), findsOneWidget, reason: 'hers: she takes it back');
    });

    testWidgets('a raw clip that did not go: nothing is sent to the CD; taken out, the rest goes — the edited video is not sent twice', (
      t,
    ) async {
      final svc = _Svc()..failRaw.add('C0002.MP4');
      await _pumpScreen(
        t,
        svc,
        _opener(SubmitTarget.work(bookingId: 'b1', days: [_day(-1)]), []),
        picks: [
          [_file('Final.mp4')],
          [_file('C0001.MP4'), _file('C0002.MP4')],
        ],
      );
      await t.tap(find.byKey(const Key('open_sheet')));
      await t.pumpAndSettle();
      await _tapSeen(t, find.byKey(const Key('submit_look_full')));
      await _tapSeen(t, find.byKey(const Key('submit_pick_edited')));
      await t.pumpAndSettle();
      await _tapSeen(t, find.byKey(const Key('submit_add_raw')));
      await t.pumpAndSettle();
      await _tapSeen(t, find.byKey(const Key('submit_send')));
      await t.pumpAndSettle();
      expect(_text(t, 'submit_error'), contains('Some raw clips did not go'));
      expect(svc.submitted, isEmpty);
      expect(find.byKey(const Key('upload_error_2')), findsOneWidget, reason: 'its row says why');

      await _tapSeen(t, find.descendant(of: find.byKey(const Key('submit_raw_1')), matching: find.byIcon(Icons.close_rounded)));
      await t.pumpAndSettle();
      expect(
        find.descendant(of: find.byKey(const Key('submit_raw_0')), matching: find.byIcon(Icons.close_rounded)),
        findsNothing,
        reason: 'a clip that went stays',
      );
      await _tapSeen(t, find.byKey(const Key('submit_send')));
      await t.pumpAndSettle();
      expect(svc.starts.where((s) => s.$1 == 'edited'), hasLength(1));
      expect(svc.submitted.single['raw'], ['up-C0001.MP4']);
      expect(t.takeException(), isNull);
    });
  });

  group('My Works', () {
    testWidgets(
      'her sent-back video is blurred under a lock, the waiting one is marked; each opens its own — Take it back only while waiting',
      (t) async {
        final svc = _Svc()..meJson = _me(posts: [_myVideo('m1', 'returned'), _myVideo('m2', 'submitted')]);
        await _pumpScreen(t, svc, const ArtistPortfolioScreen());
        final back = find.byKey(const Key('portfolio_post_m1'));
        expect(find.descendant(of: back, matching: find.byKey(const Key('feed_locked'))), findsOneWidget);
        expect(find.descendant(of: back, matching: find.text('Sent back')), findsOneWidget);
        final waiting = find.byKey(const Key('portfolio_post_m2'));
        expect(find.descendant(of: waiting, matching: find.text('Waiting for CD')), findsOneWidget);
        expect(find.descendant(of: waiting, matching: find.byKey(const Key('feed_locked'))), findsNothing);
        // the user, 2026-12-16: at "90%" like an upload, and not played till the Creative Director approves it
        expect(find.descendant(of: waiting, matching: find.byKey(const Key('feed_waiting'))), findsOneWidget);
        expect(find.descendant(of: waiting, matching: find.text('90%')), findsOneWidget);
        expect(find.descendant(of: waiting, matching: find.byKey(const Key('feed_play'))), findsNothing, reason: 'no ▷: it does not play');
        expect(find.descendant(of: back, matching: find.byKey(const Key('feed_waiting'))), findsNothing, reason: 'sent back: locked, not 90%');
        expect(find.text('Sent back (1)'), findsOneWidget);
        expect(
          find.byKey(const Key('portfolio_still_to_add_pill')),
          findsNothing,
          reason: 'a work with a video sent in is not "still to add"',
        );

        await t.tap(waiting);
        await t.pumpAndSettle();
        expect(find.text('Waiting for the Creative Director'), findsOneWidget);
        expect(_Clip.made, isEmpty, reason: 'it opens its sheet, not the player');
        expect(find.byKey(const Key('my_submission_watch')), findsNothing, reason: 'no Watch it while it waits');
        expect(find.descendant(of: find.byKey(const Key('my_submission')), matching: find.text('90%')), findsOneWidget);
        await t.tap(find.descendant(of: find.byKey(const Key('my_submission')), matching: find.byKey(const Key('feed_waiting'))));
        await t.pumpAndSettle();
        expect(_Clip.made, isEmpty, reason: 'its picture does not play it either');
        expect(find.textContaining('It plays once the Creative Director approves it'), findsOneWidget);
        await t.tap(find.byKey(const Key('my_submission_withdraw')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('my_submission_withdraw_yes')));
        await t.pumpAndSettle();
        expect(svc.withdrawn, ['m2']);

        await t.tap(back);
        await t.pumpAndSettle();
        expect(find.text('Sent back to you'), findsOneWidget);
        expect(find.byKey(const Key('send_back_note')), findsOneWidget);
        // the note pinned at 0:20 plays it from there
        await _tapSeen(t, find.byKey(const Key('send_back_pin_0')));
        await _settle(t);
        expect(_Clip.made.single.seeks, [const Duration(milliseconds: 20500)]);
        expect(find.byKey(const Key('player_pin_mark_0')), findsOneWidget);
        await t.tap(find.byKey(const Key('player_close')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('my_submission_withdraw')), findsNothing);
        await t.tap(find.byKey(const Key('my_submission_new_version')));
        await t.pumpAndSettle();
        expect(_text(t, 'submit_heading'), 'Upload new version');
        expect(t.takeException(), isNull);
      },
    );

    testWidgets('＋ picks one of her works, then opens its submit sheet', (t) async {
      final svc = _Svc();
      await _pumpScreen(t, svc, const ArtistPortfolioScreen());
      await t.tap(find.byKey(const Key('portfolio_submit')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('submit_work_b1')));
      await t.pumpAndSettle();
      expect(_text(t, 'submit_heading'), 'Submit to Creative Director');
      expect(t.takeException(), isNull);
    });

    // the user, 2026-12-16: "in my portfolio of artist they can add the raw and edited file in the screen also"
    // a phone (Phase 3, 2026-12-21): her profile header's first button, "Add work", above the tabs
    testWidgets('"Add raw + edited" is the first button of her profile, on a phone without scrolling, on every tab; it opens the same sheet', (t) async {
      final svc = _Svc();
      await _pumpScreen(t, svc, const ArtistPortfolioScreen(), size: const Size(390, 844));
      final pill = find.byKey(const Key('portfolio_add_raw_edited'));
      expect(pill, findsOneWidget);
      final box = t.getRect(pill);
      expect(box.left, lessThan(30), reason: 'first in the row');
      expect(box.right, lessThanOrEqualTo(390), reason: 'all of it on a phone screen');
      expect(box.bottom, lessThan(t.getRect(find.byKey(const Key('portfolio_tab_works'))).top), reason: 'above the tabs');
      for (final tab in ['portfolio_tab_videos', 'portfolio_tab_to_add', 'portfolio_tab_reviews', 'portfolio_tab_works']) {
        await t.tap(find.byKey(Key(tab)));
        await t.pumpAndSettle();
        expect(t.getRect(pill), box, reason: 'it stays put on $tab');
      }
      await t.tap(pill);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('submit_work_b1')));
      await t.pumpAndSettle();
      expect(_text(t, 'submit_heading'), 'Submit to Creative Director');
      expect(t.takeException(), isNull);
    });

    testWidgets('a wide screen has the words on the button at the top, and keeps the pill row for the filters', (t) async {
      final svc = _Svc();
      await _pumpScreen(t, svc, const ArtistPortfolioScreen(), size: const Size(1440, 1000));
      expect(find.descendant(of: find.byKey(const Key('portfolio_submit')), matching: find.text('Add raw + edited')), findsOneWidget);
      expect(find.byKey(const Key('portfolio_add_raw_edited')), findsNothing);
      expect(t.getRect(find.byKey(const Key('portfolio_submit'))).top, lessThan(t.getRect(find.byKey(const Key('portfolio_tab_all'))).top));
      expect(t.takeException(), isNull);
    });

    testWidgets('no "Add raw + edited" while Dropbox is not connected', (t) async {
      final svc = _Svc()..meJson = {..._me(), 'dropbox': false};
      await _pumpScreen(t, svc, const ArtistPortfolioScreen(), size: const Size(390, 844));
      expect(find.byKey(const Key('portfolio_add_raw_edited')), findsNothing);
      expect(find.byKey(const Key('portfolio_submit')), findsNothing);
      expect(t.takeException(), isNull);
    });
  });

  group('the Creative Director\'s list', () {
    for (final size in const [Size(390, 844), Size(1440, 1000)]) {
      testWidgets(
        'each video with its raw clips and earlier version; Approve; her own work is someone else\'s to decide (${size.width.toInt()} wide)',
        (t) async {
          final svc = _Svc();
          await _pumpScreen(t, svc, const SubmissionsScreen(), size: size, access: _a('marketing', cd: true));
          expect(find.text('Waiting (2)'), findsOneWidget);
          expect(find.text('Sent back (1)'), findsOneWidget);
          expect(_text(t, 'submission_note_s1'), '“Used the slow-mo”');
          expect(find.byKey(const Key('submission_raw_s1_1')), findsOneWidget);
          expect(find.byKey(const Key('submission_version_play_s1_0')), findsOneWidget);
          expect(find.text('You sent v1 back (Fida CD)'), findsOneWidget, reason: 'what asked for this version');
          expect(find.byKey(const Key('submission_mine_s2')), findsOneWidget);
          expect(find.byKey(const Key('submission_approve_s2')), findsNothing);

          await t.ensureVisible(find.byKey(const Key('submission_raw_s1_1')));
          await t.tap(find.byKey(const Key('submission_raw_s1_1')));
          await _settle(t);
          expect(_Clip.made.single.url, 'https://dl.test/raw-s1-1.mp4', reason: 'a raw clip plays from its own short-lived address');
          await t.tap(find.byKey(const Key('player_close')));
          await t.pumpAndSettle();

          await t.ensureVisible(find.byKey(const Key('submission_approve_s1')));
          await t.tap(find.byKey(const Key('submission_approve_s1')));
          await t.pumpAndSettle();
          expect(svc.reviews.single.$1, 's1');
          expect(svc.reviews.single.$2, {'action': 'approve', 'version': 2});
          expect(t.takeException(), isNull);
        },
      );
    }

    testWidgets('Send back: a reason and a note she sees are needed; the kind, reasons and note go', (t) async {
      final svc = _Svc();
      await _pumpScreen(t, svc, const SubmissionsScreen(), access: _a('marketing', cd: true));
      await t.tap(find.byKey(const Key('submission_send_back_s1')));
      await t.pumpAndSettle();
      expect(find.text('Send it back to Nihala, Sana'), findsOneWidget);
      expect(_text(t, 'send_back_info'), contains('Only the artist sees it'));
      await t.tap(find.byKey(const Key('send_back_send')));
      await t.pumpAndSettle();
      expect(_text(t, 'send_back_problem'), 'Pick at least one reason.');
      await t.tap(find.byKey(const Key('send_back_reason_audio')));
      await t.tap(find.byKey(const Key('send_back_kind_resubmit')));
      await t.enterText(find.byKey(const Key('send_back_note')), 'bad');
      await t.pump();
      expect(_text(t, 'send_back_problem'), contains('Write what to change'));
      await t.enterText(find.byKey(const Key('send_back_note')), 'The music drowns the vows');
      await t.tap(find.byKey(const Key('send_back_send')));
      await t.pumpAndSettle();
      expect(svc.reviews.single.$1, 's1');
      expect(svc.reviews.single.$2, {
        'action': 'send_back',
        'version': 2,
        'kind': 'resubmit',
        'reasons': ['audio'],
        'note': 'The music drowns the vows',
      });
      expect(find.byKey(const Key('send_back_dialog')), findsNothing);
      expect(t.takeException(), isNull);
    });

    for (final size in const [Size(390, 844), Size(1440, 1000)]) {
      testWidgets(
        'Watch and pin: 📍 at a moment, what to change there; then no note is needed; one taken off; the moments go — and her notes on '
        'v1 play v2 there (${size.width.toInt()} wide)',
        (t) async {
          final svc = _Svc();
          await _pumpScreen(t, svc, const SubmissionsScreen(), size: size, access: _a('marketing', cd: true));
          // the note pinned on v1: does v2 fix it? — v2 plays at that moment, with it marked
          await _tapSeen(t, find.byKey(const Key('send_back_pin_0')));
          await _settle(t);
          expect(_Clip.made.single.url, 'https://dl.test/s1.mp4');
          expect(_Clip.made.single.seeks, [const Duration(seconds: 7)]);
          expect(_text(t, 'player_label'), 'v2 — your notes on v1');
          expect(find.byKey(const Key('player_pin_mark_0')), findsOneWidget);
          expect(find.byKey(const Key('player_pin')), findsNothing, reason: 'pinning is in Send back');
          await t.tap(find.byKey(const Key('player_close')));
          await t.pumpAndSettle();

          await _tapSeen(t, find.byKey(const Key('submission_send_back_s1')));
          await t.pumpAndSettle();
          await _tapSeen(t, find.byKey(const Key('send_back_watch')));
          await _settle(t);
          final clip = _Clip.made.last;
          expect(clip.playing, isTrue);
          expect(find.text('Pin a note'), findsOneWidget);
          await t.tap(find.byKey(const Key('player_pin')));
          await t.pumpAndSettle();
          expect(clip.playing, isFalse, reason: 'it stops while she writes');
          expect(find.text('Note at 0:03'), findsOneWidget);
          expect(t.widget<FilledButton>(find.byKey(const Key('pin_save'))).onPressed, isNull, reason: 'a note needs words');
          await t.enterText(find.byKey(const Key('pin_note')), 'Music too loud here');
          await t.pump();
          await t.tap(find.byKey(const Key('pin_save')));
          await t.pumpAndSettle();
          expect(clip.playing, isTrue, reason: 'and plays on');
          expect(find.text('Pin (1)'), findsOneWidget);
          expect(find.byKey(const Key('player_pin_mark_0')), findsOneWidget);
          expect(find.descendant(of: find.byKey(const Key('player_pin_note')), matching: find.text('Music too loud here')), findsOneWidget);

          clip.at = const Duration(seconds: 12);
          await t.tap(find.byKey(const Key('player_pin')));
          await t.pumpAndSettle();
          await t.enterText(find.byKey(const Key('pin_note')), 'Cut this shot');
          await t.pump();
          await t.tap(find.byKey(const Key('pin_save')));
          await t.pumpAndSettle();
          expect(find.text('Pin (2)'), findsOneWidget);
          await t.tap(find.byKey(const Key('player_close')));
          await t.pumpAndSettle();

          expect(find.text('Pinned on the video (2)'), findsOneWidget);
          expect(find.descendant(of: find.byKey(const Key('send_back_pinned_1')), matching: find.text('0:12')), findsOneWidget);
          await _tapSeen(t, find.byKey(const Key('send_back_pinned_remove_1')));
          await t.pumpAndSettle();
          expect(find.byKey(const Key('send_back_pinned_1')), findsNothing);
          await _tapSeen(t, find.byKey(const Key('send_back_reason_audio')));
          await _tapSeen(t, find.byKey(const Key('send_back_send')));
          await t.pumpAndSettle();
          expect(svc.reviews.single.$2, {
            'action': 'send_back',
            'version': 2,
            'kind': 'reedit',
            'reasons': ['audio'],
            'note': '',
            'marks': [
              {'at': 3.0, 'note': 'Music too loud here'},
            ],
          });
          expect(find.byKey(const Key('send_back_dialog')), findsNothing);
          expect(t.takeException(), isNull);
        },
      );
    }

    testWidgets('Sent back lists the ones with the artists; a refused decision is said plainly', (t) async {
      final svc = _Svc()..reviewFails = AppException(Exception('A new version just came in. Look again.'), action: 'approve it');
      await _pumpScreen(t, svc, const SubmissionsScreen(), access: _a('marketing', cd: true));
      await t.tap(find.byKey(const Key('submission_approve_s1')));
      await t.pumpAndSettle();
      expect(find.byType(SnackBar), findsOneWidget);
      await t.tap(find.byKey(const Key('submissions_sent_back')));
      await t.pumpAndSettle();
      expect(svc.states, contains('returned'));
      expect(find.byKey(const Key('submission_s3')), findsOneWidget);
      expect(find.byKey(const Key('send_back_note')), findsOneWidget, reason: 'why it went back');
      expect(find.byKey(const Key('submission_approve_s3')), findsNothing, reason: 'it waits for the artist');
      expect(t.takeException(), isNull);
    });
  });

  group('Compare two versions + Client OK to post (2026-12-10)', () {
    for (final size in const [Size(390, 844), Size(1440, 900)]) {
      testWidgets('Compare v1 · v2 at ${size.width.toInt()}: both play together, the sound from one side, a pinned note moves both', (t) async {
        final svc = _Svc();
        await _pumpScreen(t, svc, const SubmissionsScreen(), size: size, access: _a('marketing', cd: true));
        expect(find.descendant(of: find.byKey(const Key('submission_compare_s1')), matching: find.text('Compare v1 · v2')), findsOneWidget);
        expect(find.byKey(const Key('submission_compare_s2')), findsNothing, reason: 'v1 only: nothing to compare');
        await _tapSeen(t, find.byKey(const Key('submission_compare_s1')));
        await _settle(t);
        expect(find.byKey(const Key('compare_versions')), findsOneWidget);
        final earlier = _Clip.made.lastWhere((c) => c.url == 'https://dl.test/v-s1-0.mp4');
        final now = _Clip.made.lastWhere((c) => c.url == 'https://dl.test/s1.mp4');
        // side by side on a wide screen; one over the other on a phone
        final l = t.getRect(find.byKey(const Key('compare_left'))), r = t.getRect(find.byKey(const Key('compare_right')));
        if (size.width >= 720) {
          expect(l.right <= r.left, isTrue, reason: 'side by side');
        } else {
          expect(l.bottom <= r.top, isTrue, reason: 'stacked');
        }
        // readable on black: the theme fills an outlined button white — not here
        for (final k in const ['compare_restart', 'compare_same_moment']) {
          final style = t.widget<ButtonStyleButton>(find.byKey(Key(k))).style;
          expect(style?.backgroundColor?.resolve({}), Colors.transparent, reason: k);
        }
        // the sound from the one now; both start together
        expect([earlier.muted, now.muted], [true, false]);
        await t.tap(find.byKey(const Key('compare_play')));
        await t.pump();
        expect([earlier.playing, now.playing], [true, true]);
        expect(find.text('Pause both'), findsOneWidget);
        await t.tap(find.byKey(const Key('compare_left_sound')));
        await t.pump();
        expect([earlier.muted, now.muted], [false, true], reason: 'hear the earlier one instead');
        // the note pinned on v1 when it went back: on both bars; tap it — both to 0:07, paused
        expect(find.byKey(const Key('compare_bar_pin_0')), findsNWidgets(2));
        expect(find.descendant(of: find.byKey(const Key('compare_pin_0')), matching: find.textContaining('Too dark here')), findsOneWidget);
        await _tapSeen(t, find.byKey(const Key('compare_pin_0')));
        await t.pump();
        expect([earlier.seeks.last, now.seeks.last], [const Duration(seconds: 7), const Duration(seconds: 7)]);
        expect([earlier.playing, now.playing], [false, false]);
        // the one now to where the earlier one is
        earlier.at = const Duration(seconds: 12);
        await t.tap(find.byKey(const Key('compare_same_moment')));
        await t.pump();
        expect(now.seeks.last, const Duration(seconds: 12));
        await t.tap(find.byKey(const Key('compare_restart')));
        await t.pump();
        expect([earlier.seeks.last, now.seeks.last, earlier.playing, now.playing], [Duration.zero, Duration.zero, true, true]);
        expect(t.takeException(), isNull);
        await t.tap(find.byKey(const Key('compare_close')));
        await _settle(t);
        expect(find.byKey(const Key('compare_versions')), findsNothing);
      });
    }

    testWidgets('several earlier versions: choose which goes beside the one now', (t) async {
      final svc = _Svc();
      final three = _sub('s1', version: 2)
        ..['version'] = 3
        ..['versions'] = [
          {'n': 0, 'version': 2, 'fileName': 'v2.mp4', 'picture': '', 'at': '2026-12-07T10:00:00Z', 'byName': 'Nihala', 'sentBack': _sentBack(note: 'Still dark', marks: [{'at': 4, 'note': 'Still dark'}])},
          {'n': 1, 'version': 1, 'fileName': 'v1.mp4', 'picture': '', 'at': '2026-12-05T10:00:00Z', 'byName': 'Nihala', 'sentBack': _sentBack(note: 'Music too loud', marks: [{'at': 7, 'note': 'Too dark here'}])},
        ];
      svc.subs = {...svc.subs, 'items': [three]};
      await _pumpScreen(t, svc, const SubmissionsScreen(), access: _a('marketing', cd: true));
      expect(find.text('Compare v2 · v3'), findsOneWidget);
      await _tapSeen(t, find.byKey(const Key('submission_compare_s1')));
      await _settle(t);
      expect(_Clip.made.map((c) => c.url), contains('https://dl.test/v-s1-0.mp4'), reason: 'the one just before now first');
      expect(find.descendant(of: find.byKey(const Key('compare_pin_0')), matching: find.textContaining('Still dark')), findsOneWidget);
      await t.tap(find.byKey(const Key('compare_earlier_1')));
      await _settle(t);
      expect(_Clip.made.last.url, 'https://dl.test/v-s1-1.mp4');
      expect(find.descendant(of: find.byKey(const Key('compare_pin_0')), matching: find.textContaining('Too dark here')), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('the CD card says when the client has not agreed to posting; the player says it too', (t) async {
      final svc = _Svc();
      svc.subs = {
        ...svc.subs,
        'items': [
          _sub('s1', version: 2, consent: {'state': 'no', 'source': 'staff', 'byName': 'Riya', 'note': 'Private wedding', 'at': '2026-12-06T10:00:00Z'}),
          _sub('s2', mine: true, consent: {'state': 'yes', 'source': 'review', 'at': '2026-12-06T10:00:00Z'}),
        ],
      };
      await _pumpScreen(t, svc, const SubmissionsScreen(), size: const Size(390, 844), access: _a('marketing', cd: true));
      expect(find.descendant(of: find.byKey(const Key('submission_s1')), matching: find.byKey(const Key('consent_chip_no'))), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('submission_s2')), matching: find.byKey(const Key('consent_chip_yes'))), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('the player: without her yes it says so and Dropbox asks first; with her yes it opens at once', (t) async {
      final svc = _Svc();
      var opened = 0;
      Future<void> open() async => opened += 1;
      await _pumpScreen(
        t,
        svc,
        Builder(
          builder: (c) => Column(children: [
            TextButton(
              key: const Key('play_no'),
              onPressed: () => showVideoPlayer(c, items: [PlayItem(id: 'p1', title: 'Reel', onOpenOutside: open, consent: const PostConsent(state: 'unknown'))]),
              child: const Text('no'),
            ),
            TextButton(
              key: const Key('play_yes'),
              onPressed: () => showVideoPlayer(c, items: [PlayItem(id: 'p2', title: 'Reel', onOpenOutside: open, consent: const PostConsent(state: 'yes'))]),
              child: const Text('yes'),
            ),
          ]),
        ),
        size: const Size(390, 844),
      );
      await t.tap(find.byKey(const Key('play_no')));
      await _settle(t);
      expect(t.widget<Text>(find.byKey(const Key('player_consent'))).data, 'Client not asked yet');
      await _tapSeen(t, find.byKey(const Key('player_open_outside')));
      await t.pumpAndSettle();
      expect(find.text("She hasn't agreed to posting. Open anyway?"), findsOneWidget);
      expect(t.widget<Text>(find.byKey(const Key('consent_warning_why'))).data, contains('Nobody has asked her yet'));
      await t.tap(find.byKey(const Key('consent_cancel')));
      await t.pumpAndSettle();
      expect(opened, 0);
      await _tapSeen(t, find.byKey(const Key('player_open_outside')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('consent_open_anyway')));
      await t.pumpAndSettle();
      expect(opened, 1);
      Navigator.of(t.element(find.byKey(const Key('video_player')))).pop();
      await _settle(t);
      await t.tap(find.byKey(const Key('play_yes')));
      await _settle(t);
      expect(find.byKey(const Key('player_consent')), findsNothing, reason: 'nothing to say on a yes');
      await _tapSeen(t, find.byKey(const Key('player_open_outside')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('consent_warning')), findsNothing);
      expect(opened, 2);
      expect(t.takeException(), isNull);
    });

    for (final size in const [Size(390, 844), Size(1440, 900)]) {
      testWidgets('Manage Booking at ${size.width.toInt()}: record what she said; every answer kept; the latest counts', (t) async {
        final svc = _Svc();
        await _pumpScreen(t, svc, const Center(child: PostConsentButton(bookingId: 'b1')), size: size);
        expect(find.text('OK to post?'), findsOneWidget);
        await t.tap(find.byKey(const Key('post_consent_button')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('post_consent_dialog')), findsOneWidget);
        expect(find.text('Nobody has asked her yet.'), findsOneWidget);
        expect(t.widget<FilledButton>(find.byKey(const Key('post_consent_save'))).onPressed, isNull, reason: 'choose Yes or No first');
        await t.tap(find.byKey(const Key('post_consent_yes')));
        await t.enterText(find.byKey(const Key('post_consent_note')), 'On WhatsApp');
        await t.pump();
        await t.tap(find.byKey(const Key('post_consent_save')));
        await t.pumpAndSettle();
        expect(svc.consentSaves.single, ('b1', true, 'On WhatsApp'));
        expect(find.byKey(const Key('post_consent_dialog')), findsNothing);
        expect(find.text('OK to post: Yes'), findsOneWidget);
        await t.tap(find.byKey(const Key('post_consent_button')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('consent_chip_yes')), findsOneWidget);
        expect(find.descendant(of: find.byKey(const Key('post_consent_history_0')), matching: find.textContaining('Yes · Riya')), findsOneWidget);
        await t.tap(find.byKey(const Key('post_consent_no')));
        await t.pump();
        await t.tap(find.byKey(const Key('post_consent_save')));
        await t.pumpAndSettle();
        expect(svc.consentSaves.last, ('b1', false, ''));
        expect(find.text('OK to post: No'), findsOneWidget);
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('Manage Booking: a reader only sees what she said', (t) async {
      final svc = _Svc()
        ..consentJson = {
          'state': 'no',
          'source': 'review',
          'at': '2026-12-06T10:00:00Z',
          'history': [
            {'answer': 'no', 'source': 'review', 'at': '2026-12-06T10:00:00Z'},
          ],
          'mayRecord': false,
        };
      await _pumpScreen(t, svc, const Center(child: PostConsentButton(bookingId: 'b1')), size: const Size(390, 844));
      expect(find.text('OK to post: No'), findsOneWidget);
      await t.tap(find.byKey(const Key('post_consent_button')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('post_consent_save')), findsNothing);
      expect(find.byKey(const Key('post_consent_yes')), findsNothing);
      expect(find.descendant(of: find.byKey(const Key('post_consent_history_0')), matching: find.textContaining('No · her review form')), findsOneWidget);
      await t.tap(find.text('Close'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });

    testWidgets('Manage Booking: a login the server does not show it to sees no button', (t) async {
      final denied = _Svc()..consentFails = AppException(Exception('403'), action: 'load');
      await _pumpScreen(t, denied, const Center(child: PostConsentButton(bookingId: 'b1')), size: const Size(390, 844));
      expect(find.byKey(const Key('post_consent_button')), findsNothing);
      expect(t.takeException(), isNull);
    });

    test('her answer in words; the tile tag only without a yes', () {
      expect(PostConsent.fromJson({'state': 'maybe'}).isUnknown, isTrue);
      expect(PostConsent.fromJson({'state': 'no', 'source': 'review', 'at': '2026-12-06T10:00:00Z'}).detail, startsWith('In her review form · '));
      expect(PostConsent.fromJson({'state': 'yes', 'source': 'staff', 'byName': 'Riya', 'note': 'On WhatsApp', 'at': '2026-12-06T10:00:00Z'}).detail, allOf(startsWith('Recorded by Riya'), endsWith('— On WhatsApp')));
      expect(consentTileBadge(null), isNull);
      expect(consentTileBadge(const PostConsent(state: 'yes')), isNull);
      expect(consentTileBadge(const PostConsent(state: 'no'))?.text, 'Not OK to post');
      expect(consentTileBadge(const PostConsent())?.text, 'Not asked');
    });
  });
}
