// The artists' STORIES (the user, 2026-12-11: "in artist gallery needed instagram story ... also the portfolio screen show their stories
// and profile picture"): the row of rings ("Your story" first), the full-screen viewer (bars, tap to go on / back, hold to pause, the
// next artist), posting a photo / video, her own profile photo, the Creative Director taking one down (with a reason), seen by, and
// Highlights. Against stand-in services; phone (390) and desktop (1440). The files go to the company Dropbox in pieces through our server
// (the user: "no need store cloudinary it's store the drop box").

import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/marketing/presentation/media/clip_player.dart';
import 'package:nizan_crm/features/portfolio/data/story_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/story_widgets.dart';
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';
import 'package:nizan_crm/features/portfolio/services/story_service.dart';

final _now = DateTime.now();
String _ago(int minutes) => _now.subtract(Duration(minutes: minutes)).toUtc().toIso8601String();

Map<String, dynamic> _story(
  String id, {
  String mediaType = 'photo',
  String caption = '',
  bool seen = false,
  bool mine = false,
  int views = 0,
  int minutes = 30,
}) => {
  'id': id,
  'kind': 'own',
  'mediaType': mediaType,
  'caption': caption,
  'at': _ago(minutes),
  'expiresAt': _now.add(const Duration(hours: 20)).toUtc().toIso8601String(),
  'live': true,
  // a photo with no address: its clock starts at once (a test's network pictures never arrive)
  'url': mediaType == 'video' ? 'https://res.test/$id.mp4' : '',
  'poster': '',
  'seen': seen,
  'mine': mine,
  if (mine) 'views': views,
};

class _Svc extends StoryService {
  _Svc({this.canRemove = false, this.mineRing = false}) : super(Dio(), PortfolioService(Dio()));
  final bool canRemove, mineRing;
  final bool canPost = true;
  final calls = <String>[];
  List<Map<String, dynamic>> archiveList = [_story('a1', mine: true), _story('a2', mine: true, mediaType: 'video')];
  bool failFeed = false;

  Map<String, dynamic> get _feed => {
    'me': {'employeeId': 'e1', 'name': 'Nihala P T', 'photo': ''},
    'rings': [
      if (mineRing)
        {
          'employeeId': 'e1',
          'name': 'Nihala P T',
          'photo': '',
          'mine': true,
          'seen': true,
          'stories': [_story('m1', mine: true, views: 2, caption: 'My trial')],
        },
      {
        'employeeId': 'e2',
        'name': 'Sana Hair',
        'photo': '',
        'seen': false,
        'stories': [_story('s1', caption: 'Bridal trial', seen: true, minutes: 90), _story('s2', caption: 'Hair done')],
      },
      {
        'employeeId': 'e3',
        'name': 'Fida Rahman',
        'photo': '',
        'seen': true,
        'stories': [_story('f1', mediaType: 'video', seen: true)],
      },
    ],
    'canPost': canPost,
    'canRemove': canRemove,
    'reasons': [
      {'key': 'privacy', 'label': 'Shows the bride or a client without their OK'},
      {'key': 'other', 'label': 'Something else'},
    ],
  };

  @override
  Future<StoriesFeed> feed() async {
    if (failFeed) {
      throw DioException(
        requestOptions: RequestOptions(path: '/stories'),
        response: Response(requestOptions: RequestOptions(path: '/stories'), statusCode: 403),
      );
    }
    return StoriesFeed.fromJson(_feed);
  }

  @override
  Future<ArtistStories> ofArtist(String employeeId) async => ArtistStories.fromJson({
    'employeeId': employeeId,
    'name': employeeId == 'e1' ? 'Nihala P T' : 'Sana Hair',
    'photo': '',
    'photoMine': employeeId == 'e1',
    'mine': employeeId == 'e1',
    'canRemove': canRemove && employeeId != 'e1',
    'stories': [
      if (employeeId == 'e1' && mineRing) _story('m1', mine: true, views: 2),
      if (employeeId == 'e2') _story('s2', caption: 'Hair done'),
    ],
    'highlights': [
      {'id': 'h1', 'title': 'Bridal', 'cover': '', 'count': 2},
    ],
  });

  @override
  Future<HighlightDetail> highlight(String id) async => HighlightDetail.fromJson({
    'id': id,
    'title': 'Bridal',
    'employeeId': 'e1',
    'name': 'Nihala P T',
    'mine': true,
    'stories': [_story('a1', mine: true, caption: 'Kept one'), _story('a3', mine: true)],
  });

  @override
  Future<List<StoryItem>> archive() async => [for (final s in archiveList) StoryItem.fromJson(s)];

  @override
  Future<void> seen(String id) async => calls.add('seen $id');

  @override
  Future<({int count, List<StorySeenBy> viewers})> viewers(String id) async =>
      (count: 2, viewers: [(name: 'Sana Hair', photo: '', at: _now), (name: 'Cyra CD', photo: '', at: _now)]);

  @override
  Future<void> remove(String id, {required String reason, String note = ''}) async => calls.add('remove $id $reason $note');

  @override
  Future<void> delete(String id) async => calls.add('delete $id');

  @override
  Future<HighlightCard> createHighlight(String title, List<String> storyIds) async {
    calls.add('create $title ${storyIds.join(',')}');
    return HighlightCard(id: 'h2', title: title, count: storyIds.length);
  }

  @override
  Future<HighlightCard> updateHighlight(
    String id, {
    String? title,
    List<String> add = const [],
    List<String> remove = const [],
    String? cover,
  }) async {
    calls.add('update $id ${title ?? ''} +${add.join(',')} -${remove.join(',')}');
    return HighlightCard(id: id, title: title ?? 'Bridal', count: 1);
  }

  @override
  Future<void> deleteHighlight(String id) async => calls.add('deleteHighlight $id');

  @override
  Future<StoryItem> post(StoryPick pick, {String caption = '', void Function(double)? onProgress, bool Function()? cancelled}) async {
    onProgress?.call(0.5);
    calls.add('post ${pick.mediaType} ${pick.name} "$caption"');
    return StoryItem(id: 'new', caption: caption, mine: true);
  }

  @override
  Future<String> setProfilePhoto(StoryPick pick, {void Function(double)? onProgress}) async {
    calls.add('photo ${pick.name}');
    return 'https://res.test/me.jpg';
  }

  @override
  Future<void> removeProfilePhoto() async => calls.add('removePhoto');
}

class _Clip extends ClipPlayer {
  _Clip(this.uri);
  final Uri uri;
  bool ready = false, playing = false;
  @override
  Future<void> initialize() async => ready = true;
  @override
  bool get isReady => ready;
  @override
  bool get isPlaying => playing;
  @override
  bool get isMuted => false;
  @override
  Duration get position => Duration.zero;
  @override
  Duration get duration => const Duration(seconds: 12);
  @override
  double get aspectRatio => 9 / 16;
  @override
  Future<void> play() async => playing = true;
  @override
  Future<void> pause() async => playing = false;
  @override
  Future<void> setMuted(bool m) async {}
  @override
  Future<void> seekTo(Duration to) async {}
  @override
  String? get errorText => null;
  @override
  Widget buildView() => const ColoredBox(key: Key('fake_clip'), color: Colors.black);
}

final _clips = <String>[];
StoryPick _pick({String mediaType = 'photo', int size = 2048, String name = 'me.jpg'}) => (
  name: name,
  size: size,
  mediaType: mediaType,
  bytes: () async => Uint8List.fromList(const [0xff, 0xd8, 0xff, 0, 0, 0, 0, 0, 0, 0, 0, 0]),
  read: () => Stream.value(const [0xff, 0xd8, 0xff, 0, 0, 0, 0, 0, 0, 0, 0, 0]),
);

List<Override> _overrides(_Svc svc, {StoryPick? pick}) => [
  storyServiceProvider.overrideWithValue(svc),
  clipPlayerFactoryProvider.overrideWithValue((u) {
    _clips.add(u.toString());
    return _Clip(u);
  }),
  storyPickerProvider.overrideWithValue((source) async => pick ?? _pick()),
  profilePhotoPickerProvider.overrideWithValue((source) async => pick ?? _pick()),
  portfolioMeProvider.overrideWith((ref) => throw UnimplementedError()),
];

Future<void> _pump(WidgetTester t, Widget child, {Size size = const Size(1440, 1000), required List<Override> overrides}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({});
  _clips.clear();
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

/// A few frames — never "settle" while a story's clock runs (it would play every story to the end).
Future<void> _frames(WidgetTester t, [int n = 12]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

/// Closes the viewer if it is open (its timers stop).
Future<void> _closeViewer(WidgetTester t) async {
  if (find.byKey(const Key('story_close')).evaluate().isNotEmpty) {
    await t.tap(find.byKey(const Key('story_close')).first);
    await t.pumpAndSettle();
  }
}

class _Status implements Exception {
  const _Status(this.code, this.message);
  final int code;
  final String message;
}

/// A stand-in server for the service: each "METHOD /path" answers (or throws [_Status]); what was asked is kept.
class _Api implements HttpClientAdapter {
  _Api(this.routes) {
    dio = Dio(BaseOptions(baseUrl: 'https://api.test/api'))..httpClientAdapter = this;
  }
  final Map<String, Object? Function(RequestOptions)> routes;
  late final Dio dio;
  final asked = <String>[];

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? body, Future<void>? cancel) async {
    final path = o.path;
    final bytes = body == null ? <int>[] : (await body.toList()).expand((b) => b).toList();
    final key = '${o.method} $path';
    final q = o.queryParameters.isEmpty ? '' : '?${o.queryParameters.entries.map((e) => '${e.key}=${e.value}').join('&')}';
    asked.add(o.method == 'PUT' ? '$key$q ${bytes.length}' : (o.data is Map ? '$key ${jsonEncode(o.data)}' : key));
    final route = routes[key];
    if (route == null) return ResponseBody.fromString('{"message":"not here"}', 404, headers: _json);
    try {
      return ResponseBody.fromString(jsonEncode(route(o..data = o.method == 'PUT' ? bytes : o.data)), 200, headers: _json);
    } on _Status catch (e) {
      return ResponseBody.fromString(jsonEncode({'message': e.message}), e.code, headers: _json);
    }
  }

  static final _json = {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  };

  @override
  void close({bool force = false}) {}
}

void main() {
  group('the rings', () {
    for (final size in const [Size(390, 844), Size(1440, 1000)]) {
      testWidgets('"Your story" first (＋ to post), then the artists — not seen yet in colour (${size.width.toInt()})', (t) async {
        final svc = _Svc();
        await _pump(t, const StoriesBar(), size: size, overrides: _overrides(svc));
        expect(find.byKey(const Key('stories_bar')), findsOneWidget);
        expect(find.text('Your story'), findsOneWidget);
        expect(find.text('Sana'), findsOneWidget);
        expect(find.text('Fida'), findsOneWidget);
        double x(String k) => t.getTopLeft(find.byKey(Key(k))).dx;
        expect(x('stories_mine') < x('stories_ring_e2') && x('stories_ring_e2') < x('stories_ring_e3'), isTrue);
        final mine = t.widget<StoryAvatar>(find.descendant(of: find.byKey(const Key('stories_mine')), matching: find.byType(StoryAvatar)));
        expect(mine.badge, Icons.add_rounded);
        expect(mine.ring, StoryRingLook.none);
        expect(
          t.widget<StoryAvatar>(find.descendant(of: find.byKey(const Key('stories_ring_e2')), matching: find.byType(StoryAvatar))).ring,
          StoryRingLook.unseen,
        );
        expect(
          t.widget<StoryAvatar>(find.descendant(of: find.byKey(const Key('stories_ring_e3')), matching: find.byType(StoryAvatar))).ring,
          StoryRingLook.seen,
        );
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('nothing for someone who may not see them', (t) async {
      final svc = _Svc()..failFeed = true;
      await _pump(t, const StoriesBar(), overrides: _overrides(svc));
      expect(find.byKey(const Key('stories_bar')), findsNothing);
      expect(t.takeException(), isNull);
    });
  });

  group('the viewer', () {
    testWidgets('opens at her first unseen story; a tap goes on; the last one goes to the next artist; the end closes', (t) async {
      final svc = _Svc();
      await _pump(t, const StoriesBar(), size: const Size(390, 844), overrides: _overrides(svc));
      await t.tap(find.byKey(const Key('stories_ring_e2')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('story_viewer')), findsOneWidget);
      expect(find.text('Sana Hair'), findsOneWidget);
      expect(find.text('Hair done'), findsOneWidget, reason: 's1 was seen: s2 first');
      expect(svc.calls, contains('seen s2'));
      expect(find.text('1h'), findsNothing);
      // two bars: the first full
      final bars = t
          .widgetList<LinearProgressIndicator>(
            find.descendant(of: find.byKey(const Key('story_bars')), matching: find.byType(LinearProgressIndicator)),
          )
          .toList();
      expect(bars.length, 2);
      expect(bars.first.value, 1);
      // on the left: back to s1
      await t.tapAt(const Offset(40, 400));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Bridal trial'), findsOneWidget);
      expect(svc.calls.where((c) => c == 'seen s1'), isEmpty, reason: 'seen already');
      // on the right twice: s2, then Fida's video (one she posted — a gallery work is never a story by itself)
      await t.tapAt(const Offset(330, 400));
      await t.pump(const Duration(milliseconds: 100));
      await t.tapAt(const Offset(330, 400));
      await t.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.text('Fida Rahman'), findsOneWidget);
      expect(_clips, ['https://res.test/f1.mp4']);
      expect(find.byKey(const Key('fake_clip')), findsOneWidget);
      // the last one: on → closed
      await t.tapAt(const Offset(330, 400));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('story_viewer')), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('a photo shows 5 seconds then goes on by itself; holding it pauses', (t) async {
      final svc = _Svc();
      await _pump(t, const StoriesBar(), overrides: _overrides(svc));
      await t.tap(find.byKey(const Key('stories_ring_e2')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Hair done'), findsOneWidget);
      // held: 6 seconds pass, it stays
      final g = await t.startGesture(t.getCenter(find.byKey(const Key('story_viewer'))));
      await t.pump(const Duration(milliseconds: 600));
      await t.pump(const Duration(seconds: 6));
      expect(find.text('Hair done'), findsOneWidget);
      expect(find.byIcon(Icons.pause_rounded), findsOneWidget);
      await g.up();
      await t.pump();
      // let go: it finishes and Fida's comes
      await t.pump(const Duration(seconds: 5));
      await _frames(t);
      expect(find.text('Fida Rahman'), findsOneWidget);
      await _closeViewer(t);
      expect(t.takeException(), isNull);
    });

    testWidgets('her own: seen by (who), delete — not the take-down', (t) async {
      final svc = _Svc(mineRing: true, canRemove: true);
      await _pump(t, const StoriesBar(), size: const Size(390, 844), overrides: _overrides(svc));
      expect(
        t.widget<StoryAvatar>(find.descendant(of: find.byKey(const Key('stories_mine')), matching: find.byType(StoryAvatar))).ring,
        StoryRingLook.unseen,
      );
      await t.tap(find.byKey(const Key('stories_mine')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Your story'), findsWidgets);
      expect(svc.calls.where((c) => c.startsWith('seen')), isEmpty, reason: 'her own views do not count');
      await t.tap(find.byKey(const Key('story_seen_by')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('story_viewers')), findsOneWidget);
      expect(find.text('Seen by 2'), findsWidgets);
      expect(find.text('Cyra CD'), findsOneWidget);
      Navigator.of(t.element(find.byKey(const Key('story_viewers')))).pop(); // close the sheet
      await _frames(t);
      await t.tap(find.byKey(const Key('story_more')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('story_take_down')), findsNothing);
      await t.tap(find.byKey(const Key('story_delete')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('story_delete_yes')));
      await _frames(t);
      expect(svc.calls, contains('delete m1'));
      // her only one gone: Sana's come next
      expect(find.text('Sana Hair'), findsOneWidget);
      await _closeViewer(t);
      expect(t.takeException(), isNull);
    });

    testWidgets('the Creative Director takes one down: a reason (and words for "something else"); a colleague cannot', (t) async {
      final svc = _Svc(canRemove: true);
      await _pump(t, const StoriesBar(), overrides: _overrides(svc));
      await t.tap(find.byKey(const Key('stories_ring_e2')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.byKey(const Key('story_more')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('story_take_down')));
      await t.pumpAndSettle();
      expect(find.text('Sana is told it was taken down, and why.'), findsOneWidget);
      await t.tap(find.byKey(const Key('story_take_down_yes')));
      await t.pump();
      expect(find.text('Choose why.'), findsOneWidget);
      await t.tap(find.byKey(const Key('story_reason_other')));
      await t.pump();
      await t.tap(find.byKey(const Key('story_take_down_yes')));
      await t.pump();
      expect(find.text('Say why it is taken down.'), findsOneWidget);
      await t.enterText(find.byKey(const Key('story_take_down_note')), 'Personal photo');
      await t.tap(find.byKey(const Key('story_take_down_yes')));
      await _frames(t);
      expect(svc.calls, contains('remove s2 other Personal photo'));
      expect(find.text('Taken down — Sana is told why.'), findsOneWidget);
      await _closeViewer(t);

      final colleague = _Svc();
      await _pump(t, const StoriesBar(), overrides: _overrides(colleague));
      await t.tap(find.byKey(const Key('stories_ring_e2')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('story_more')), findsNothing);
      await _closeViewer(t);
      expect(t.takeException(), isNull);
    });

    testWidgets('keys: → on, Space holds, Esc closes', (t) async {
      final svc = _Svc();
      await _pump(t, const StoriesBar(), overrides: _overrides(svc));
      await t.tap(find.byKey(const Key('stories_ring_e2')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Bridal trial'), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await t.pump(const Duration(seconds: 7));
      expect(find.text('Bridal trial'), findsOneWidget, reason: 'held');
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('story_viewer')), findsNothing);
      expect(t.takeException(), isNull);
    });
  });

  group('posting', () {
    testWidgets('Your story → take a photo → a caption → Share: up for 24 hours', (t) async {
      final svc = _Svc();
      await _pump(t, const StoriesBar(), size: const Size(390, 844), overrides: _overrides(svc));
      await t.tap(find.byKey(const Key('stories_mine')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('story_source_cameraVideo')), findsOneWidget);
      await t.tap(find.byKey(const Key('story_source_cameraPhoto')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('story_composer')), findsOneWidget);
      await t.enterText(find.byKey(const Key('story_caption_field')), 'Bridal trial today');
      await t.tap(find.byKey(const Key('story_share')));
      await t.pumpAndSettle();
      expect(svc.calls, contains('post photo me.jpg "Bridal trial today"'));
      expect(find.byKey(const Key('story_composer')), findsNothing);
      expect(find.text('Your story is up for 24 hours.'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('a video is shared like a photo; one too big cannot be shared', (t) async {
      final svc = _Svc();
      await _pump(
        t,
        const StoriesBar(),
        overrides: _overrides(
          svc,
          pick: _pick(mediaType: 'video', name: 'clip.mov', size: 30 * 1024 * 1024),
        ),
      );
      await t.tap(find.byKey(const Key('stories_mine')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('story_source_galleryVideo')));
      await t.pumpAndSettle();
      expect(find.text('clip.mov'), findsOneWidget);
      await t.tap(find.byKey(const Key('story_share')));
      await t.pumpAndSettle();
      expect(svc.calls, contains('post video clip.mov ""'));
      expect(find.text('Your story is up for 24 hours.'), findsOneWidget);

      final big = _Svc();
      await _pump(
        t,
        const StoriesBar(),
        overrides: _overrides(
          big,
          pick: _pick(mediaType: 'video', name: 'huge.mov', size: 150 * 1024 * 1024),
        ),
      );
      await t.tap(find.byKey(const Key('stories_mine')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('story_source_galleryVideo')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('story_too_big')), findsOneWidget);
      expect(t.widget<FilledButton>(find.byKey(const Key('story_share'))).onPressed, isNull);
      await t.tap(find.byKey(const Key('story_cancel')));
      await t.pumpAndSettle();
      expect(big.calls.where((c) => c.startsWith('post')), isEmpty);
      expect(t.takeException(), isNull);
    });
  });

  group('her profile photo', () {
    for (final size in const [Size(390, 844), Size(1440, 1000)]) {
      testWidgets('she changes it (a photo only, shown round) or takes hers off (${size.width.toInt()})', (t) async {
        final svc = _Svc(mineRing: true);
        await _pump(
          t,
          const MyStoryAvatar(employeeId: 'e1', name: 'Nihala P T', photo: ''),
          size: size,
          overrides: _overrides(svc),
        );
        final a = t.widget<StoryAvatar>(find.descendant(of: find.byKey(const Key('my_story_avatar')), matching: find.byType(StoryAvatar)));
        expect(a.ring, StoryRingLook.unseen, reason: 'her story is up');
        expect(a.badge, Icons.photo_camera_rounded);
        await t.tap(find.byKey(const Key('my_story_avatar')));
        await t.pumpAndSettle();
        for (final k in ['my_avatar_view_story', 'my_avatar_add_story', 'my_avatar_change_photo', 'my_avatar_remove_photo']) {
          expect(find.byKey(Key(k)), findsOneWidget, reason: k);
        }
        await t.tap(find.byKey(const Key('my_avatar_change_photo')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('story_source_cameraVideo')), findsNothing, reason: 'a photo only');
        await t.tap(find.byKey(const Key('story_source_galleryPhoto')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('profile_photo_dialog')), findsOneWidget);
        expect(find.byType(ClipOval), findsWidgets);
        await t.tap(find.byKey(const Key('profile_photo_save')));
        await t.pumpAndSettle();
        expect(svc.calls, contains('photo me.jpg'));
        expect(find.text('Your profile photo is changed.'), findsOneWidget);
        await t.tap(find.byKey(const Key('my_story_avatar')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('my_avatar_remove_photo')));
        await t.pumpAndSettle();
        expect(svc.calls, isNot(contains('removePhoto')), reason: 'asked first');
        await t.tap(find.byKey(const Key('remove_photo_yes')));
        await t.pumpAndSettle();
        expect(svc.calls, contains('removePhoto'));
        expect(find.text('Your photo is removed.'), findsOneWidget);
        expect(t.takeException(), isNull);
      });
    }
  });

  group('Highlights', () {
    testWidgets('hers: New first; a tap plays it with its name; New picks from her recent stories', (t) async {
      final svc = _Svc();
      await _pump(
        t,
        const HighlightsRow(employeeId: 'e1', mine: true),
        size: const Size(390, 844),
        overrides: _overrides(svc),
      );
      expect(find.text('New'), findsOneWidget);
      expect(find.text('Bridal'), findsOneWidget);
      await t.tap(find.byKey(const Key('highlight_h1')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('story_viewer')), findsOneWidget);
      expect(find.text('Bridal'), findsWidgets, reason: 'its name instead of how long ago');
      expect(find.text('Kept one'), findsOneWidget);
      await _closeViewer(t);

      await t.tap(find.byKey(const Key('highlight_new')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('highlight_save')));
      await t.pump();
      expect(find.text('Name the Highlight.'), findsOneWidget);
      await t.enterText(find.byKey(const Key('highlight_title')), 'Hair');
      await t.tap(find.byKey(const Key('highlight_save')));
      await t.pump();
      expect(find.text('Choose at least one story.'), findsOneWidget);
      await t.tap(find.byKey(const Key('highlight_pick_a2')));
      await t.pump();
      await t.tap(find.byKey(const Key('highlight_save')));
      await t.pumpAndSettle();
      expect(svc.calls, contains('create Hair a2'));
      expect(t.takeException(), isNull);
    });

    testWidgets('hold one to edit: rename, take a story out, or remove it', (t) async {
      final svc = _Svc();
      await _pump(t, const HighlightsRow(employeeId: 'e1', mine: true), overrides: _overrides(svc));
      await t.longPress(find.byKey(const Key('highlight_h1')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('highlight_editor')), findsOneWidget);
      expect(find.byKey(const Key('highlight_in_a1')), findsOneWidget);
      expect(find.byKey(const Key('highlight_pick_a1')), findsNothing, reason: 'already in it');
      expect(find.byKey(const Key('highlight_pick_a2')), findsOneWidget);
      await t.enterText(find.byKey(const Key('highlight_title')), 'Bridal looks');
      await t.tap(find.byKey(const Key('highlight_in_a3')));
      await t.tap(find.byKey(const Key('highlight_save')));
      await t.pumpAndSettle();
      expect(svc.calls, contains('update h1 Bridal looks + -a3'));
      await t.longPress(find.byKey(const Key('highlight_h1')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('highlight_delete')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('highlight_delete_yes')));
      await t.pumpAndSettle();
      expect(svc.calls, contains('deleteHighlight h1'));
      expect(t.takeException(), isNull);
    });

    testWidgets('her story → Add to Highlight: one of hers or a new one', (t) async {
      final svc = _Svc(mineRing: true);
      await _pump(t, const StoriesBar(), size: const Size(390, 844), overrides: _overrides(svc));
      await t.tap(find.byKey(const Key('stories_mine')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.byKey(const Key('story_more')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('story_add_highlight')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('add_to_highlight')), findsOneWidget);
      await t.tap(find.byKey(const Key('add_to_h1')));
      await _frames(t);
      expect(svc.calls, contains('update h1  +m1 -'));
      expect(find.text('Saved to "Bridal".'), findsOneWidget);
      await _closeViewer(t);
      expect(t.takeException(), isNull);
    });

    testWidgets('a colleague picked: her ring and her Highlights (no New, no editing)', (t) async {
      final svc = _Svc();
      await _pump(
        t,
        const ArtistStoryStrip(employeeId: 'e2'),
        size: const Size(390, 844),
        overrides: _overrides(svc),
      );
      expect(find.byKey(const Key('artist_story_strip_e2')), findsOneWidget);
      expect(find.text('Sana'), findsOneWidget);
      expect(find.text('Bridal'), findsOneWidget);
      expect(find.text('New'), findsNothing);
      await t.longPress(find.byKey(const Key('highlight_h1')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('highlight_editor')), findsNothing);
      await t.tap(find.byKey(const Key('artist_story_avatar_e2')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Hair done'), findsOneWidget);
      await _closeViewer(t);
      expect(t.takeException(), isNull);
    });
  });

  test('how long ago', () {
    final now = DateTime(2026, 12, 11, 12);
    expect(storyAge(now.subtract(const Duration(seconds: 20)), now: now), 'now');
    expect(storyAge(now.subtract(const Duration(minutes: 5)), now: now), '5m');
    expect(storyAge(now.subtract(const Duration(hours: 3)), now: now), '3h');
    expect(storyAge(now.subtract(const Duration(days: 2)), now: now), '2d');
    expect(storyAge(null), '');
  });

  group('sending the files (to Dropbox, in pieces through our server)', () {
    test('her story: started with its name, size and caption; the pieces; up when the last is in', () async {
      final api = _Api({
        'POST /artist-portfolio/stories/upload': (_) => {'id': 'u1', 'size': 10, 'offset': 0, 'chunkBytes': 4, 'storyId': 's1'},
        'PUT /artist-portfolio/uploads/u1': (o) => {
          'id': 'u1',
          'offset': int.parse(o.queryParameters['offset'].toString()) + (o.data as List<int>).length,
        },
        'POST /artist-portfolio/uploads/u1/finish': (_) => {
          'kind': 'story',
          'story': {
            'id': 's1',
            'mediaType': 'video',
            'caption': 'Draping',
            'url': 'https://api.test/api/artist-portfolio/story-file/t.k',
            'mine': true,
          },
        },
      });
      final svc = StoryService(api.dio, PortfolioService(api.dio));
      final progress = <double>[];
      final s = await svc.post(
        (
          name: 'clip.mov',
          size: 10,
          mediaType: 'video',
          bytes: () async => Uint8List(0),
          read: () => Stream.fromIterable([List.filled(6, 1), List.filled(4, 2)]),
        ),
        caption: ' Draping ',
        onProgress: progress.add,
      );
      expect(s.id, 's1');
      expect(s.url, contains('/story-file/'));
      expect(api.asked, [
        'POST /artist-portfolio/stories/upload {"fileName":"clip.mov","size":10,"caption":"Draping"}',
        'PUT /artist-portfolio/uploads/u1?offset=0 4',
        'PUT /artist-portfolio/uploads/u1?offset=4 4',
        'PUT /artist-portfolio/uploads/u1?offset=8 2',
        'POST /artist-portfolio/uploads/u1/finish',
      ]);
      expect(progress.last, 1.0);
    });

    test('a story that fails half-way is dropped (not left "sending"); her photo goes in one form and comes back as its address', () async {
      final api = _Api({
        'POST /artist-portfolio/stories/upload': (_) => {'id': 'u2', 'size': 3, 'offset': 0, 'chunkBytes': 4, 'storyId': 's2'},
        'PUT /artist-portfolio/uploads/u2': (_) => throw _Status(415, 'That file is not a video.'),
        'DELETE /artist-portfolio/stories/s2': (_) => {'ok': true},
        'POST /artist-portfolio/me/photo': (o) {
          // one file, field `photo`, with its type — the server keeps it in Cloudinary
          final form = o.data as FormData;
          final file = form.files.single;
          expect(file.key, 'photo');
          expect(file.value.filename, 'me.jpg');
          expect(file.value.contentType.toString(), 'image/jpeg');
          expect(file.value.length, 3);
          return {
            'kind': 'profile',
            'photo': 'https://res.cloudinary.com/t/image/upload/v1/team_n_profile_photos/artist_1.jpg',
            'photoMine': true,
          };
        },
      });
      final svc = StoryService(api.dio, PortfolioService(api.dio));
      StoryPick pick(String name) =>
          (name: name, size: 3, mediaType: 'photo', bytes: () async => Uint8List(3), read: () => Stream.value(const [1, 2, 3]));
      await expectLater(svc.post(pick('x.mp4')), throwsA(anything));
      expect(api.asked, contains('DELETE /artist-portfolio/stories/s2'));
      expect(await svc.setProfilePhoto(pick('me.jpg')), 'https://res.cloudinary.com/t/image/upload/v1/team_n_profile_photos/artist_1.jpg');
      // to Cloudinary through the server in one go — never in pieces to Dropbox
      expect(api.asked, contains('POST /artist-portfolio/me/photo'));
      expect(api.asked.where((a) => a.contains('/me/photo/upload') || a.contains('/uploads/p')), isEmpty);
    });
  });
}
