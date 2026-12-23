// ignore_for_file: depend_on_referenced_packages
import 'dart:async';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import 'package:nizan_crm/core/security/media_protection.dart';
import 'package:nizan_crm/features/marketing/presentation/media/clip_player.dart';
import 'package:nizan_crm/features/portfolio/presentation/reel_style.dart';
import 'package:nizan_crm/features/portfolio/presentation/video_player_view.dart';

/// A stand-in player the test drives: where it is, whether it plays, waits, or was refused its sound.
class _Clip extends ClipPlayer {
  _Clip(this.url, {this.fails = false});
  final String url;
  final bool fails;
  static final made = <_Clip>[];
  static _Clip get now => made.lastWhere((c) => !c.disposed);
  bool ready = false, playing = false, muted = false, disposed = false, buffering = false, blocked = false;
  Duration pos = const Duration(seconds: 30);
  Duration dur = const Duration(minutes: 2);
  final seeks = <Duration>[];

  @override
  Future<void> initialize() async {
    if (fails) throw Exception('MEDIA_ERR_NETWORK');
    ready = true;
  }

  @override
  bool get isReady => ready;
  @override
  bool get isPlaying => playing;
  @override
  bool get isMuted => muted;
  @override
  bool get isBuffering => buffering;
  @override
  bool get soundBlocked => blocked;
  @override
  Duration get position => pos;
  @override
  Duration get duration => dur;
  /// a landscape film's address → its shape
  static final aspects = <String, double>{};
  @override
  double get aspectRatio => aspects[url] ?? 9 / 16;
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
    if (!m) blocked = false;
    notifyListeners();
  }

  @override
  Future<void> seekTo(Duration to) async {
    seeks.add(to);
    pos = to;
    notifyListeners();
  }

  /// The test moved it: tell the player.
  void changed() => notifyListeners();

  @override
  Widget buildView() => ColoredBox(key: Key('clip_$url'), color: Colors.black);
  @override
  void dispose() {
    disposed = true;
    super.dispose();
  }
}

const _a = PlayItem(url: 'https://dl.test/a.mp4', title: 'Full film', byline: 'Ashna', who: 'Nihala, Amina K', tag: 'Bridal', place: 'Kozhikode', day: '8 Nov');
const _b = PlayItem(url: 'https://dl.test/b.mp4', title: 'Reel', byline: 'Ashna');
const _c = PlayItem(url: 'https://dl.test/c.mp4', title: 'Highlights', byline: 'Amina K');

Future<void> _open(WidgetTester t, List<PlayItem> items, {int index = 0, Size size = const Size(1280, 800), Set<String>? failing, bool advance = false, String label = 'My Works', List overrides = const [], ProviderContainer? container}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  _Clip.made.clear();
  // a fresh app each time (a second open in one test must not find the first player still up)
  final app = MaterialApp(
    home: Builder(
      builder: (c) => Scaffold(body: Center(child: TextButton(onPressed: () => showVideoPlayer(c, items: items, index: index, label: label, advance: advance), child: const Text('open')))),
    ),
  );
  await t.pumpWidget(container != null
      ? UncontrolledProviderScope(key: UniqueKey(), container: container, child: app)
      : ProviderScope(
          key: UniqueKey(),
          overrides: [
            clipPlayerFactoryProvider.overrideWithValue((u) {
              final c = _Clip(u.toString(), fails: failing?.contains(u.toString()) ?? false);
              _Clip.made.add(c);
              return c;
            }),
            ...overrides.cast(),
          ],
          child: app,
        ));
  await t.tap(find.text('open'));
  await t.pumpAndSettle();
}

String _text(WidgetTester t, String key) => t.widget<Text>(find.byKey(Key(key))).data!;

final _clips = clipPlayerFactoryProvider.overrideWithValue((u) {
  final c = _Clip(u.toString());
  _Clip.made.add(c);
  return c;
});

/// The clip in front comes to its end.
Future<void> _toTheEnd(WidgetTester t) async {
  _Clip.now
    ..pos = _Clip.now.dur
    ..playing = false
    ..changed();
  await t.pumpAndSettle();
}
/// The video platform the real player (VideoPlayerClip) talks to — a browser that will not start a video WITH sound.
class _Browser extends VideoPlayerPlatform {
  final _events = <int, StreamController<VideoEvent>>{};
  final calls = <String>[];
  var _next = 0;
  bool refuseSound = true;

  /// A phone saving power: not even a muted one.
  bool refuseMuted = false;
  String refusal = "play() failed because the user didn't interact with the document first. https://goo.gl/xX8pDD";
  final _muted = <int, bool>{};

  void fail(int id, String code, String message) => _events[id]!.addError(PlatformException(code: code, message: message));

  @override
  Future<void> init() async {}
  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    final id = _next++;
    final c = _events[id] = StreamController<VideoEvent>();
    scheduleMicrotask(() => c.add(VideoEvent(eventType: VideoEventType.initialized, duration: const Duration(seconds: 30), size: const Size(1080, 1920))));
    return id;
  }

  @override
  Future<int?> create(DataSource dataSource) async => throw UnimplementedError();
  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => _events[playerId]!.stream;
  @override
  Future<void> setLooping(int playerId, bool looping) async {}
  @override
  Future<void> setVolume(int playerId, double volume) async {
    _muted[playerId] = volume == 0;
    calls.add('volume:$volume');
  }

  @override
  Future<void> play(int playerId) async {
    calls.add('play');
    if (refuseMuted || (refuseSound && !(_muted[playerId] ?? false))) {
      fail(playerId, 'NotAllowedError', refusal);
      return;
    }
    _events[playerId]!.add(VideoEvent(eventType: VideoEventType.isPlayingStateUpdate, isPlaying: true));
  }

  @override
  Future<void> pause(int playerId) async => calls.add('pause');
  @override
  Future<void> seekTo(int playerId, Duration position) async {}
  @override
  Future<Duration> getPosition(int playerId) async => Duration.zero;
  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}
  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}
  @override
  Future<void> setWebOptions(int playerId, VideoPlayerWebOptions options) async {}
  @override
  Future<void> dispose(int playerId) async {}
  @override
  Widget buildViewWithOptions(VideoViewOptions options) => const SizedBox.shrink();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the player (Reels)', () {
    testWidgets('one tap: full screen, playing with sound — the artists and look, the name and the bride, where and when, where it was opened from', (t) async {
      await _open(t, [_a, _b, _c]);
      expect(find.byKey(const Key('video_player')), findsOneWidget);
      expect(find.byKey(const Key('clip_https://dl.test/a.mp4')), findsOneWidget);
      expect([_Clip.now.playing, _Clip.now.muted], [true, false]);
      expect(_text(t, 'player_who'), 'Nihala, Amina K');
      expect(find.text('NA'), findsOneWidget, reason: 'the avatar: the names\' letters');
      expect(find.text('Bridal'), findsOneWidget, reason: 'the look');
      expect(_text(t, 'player_title'), 'Full film');
      expect(_text(t, 'player_byline'), 'Ashna');
      expect(_text(t, 'player_place'), 'Kozhikode  •  8 Nov');
      expect(_text(t, 'player_label'), 'My Works');
      expect(_text(t, 'player_count'), '1 / 3');
      expect(find.text('Reels'), findsOneWidget);
      expect(find.byKey(const Key('player_time')), findsNothing, reason: 'nothing over the video while it plays');
      expect(find.byKey(const Key('player_seek')), findsOneWidget, reason: 'only the thin bar at the bottom');
      expect(find.byKey(const Key('player_details')), findsNothing, reason: 'nothing to open: no Details');
      expect(t.takeException(), isNull);
    });

    testWidgets('a credit line by part: the avatar takes the lead person\'s letters, never the part\'s', (t) async {
      await _open(t, [
        const PlayItem(url: 'https://dl.test/p.mp4', title: 'Reel', who: 'Makeup · Nihala P T   Hair · Anu', avatarName: 'Nihala P T'),
      ]);
      expect(_text(t, 'player_who'), 'Makeup · Nihala P T   Hair · Anu');
      expect(find.text('NP'), findsOneWidget);
      expect(find.text('M·'), findsNothing);
    });

    testWidgets('the avatar shows the artist\'s profile photo when she has one (it showed her initials only)', (t) async {
      await _open(t, [
        const PlayItem(url: 'https://dl.test/p.mp4', title: 'Reel', who: 'Makeup · Nihala P T   Hair · Anu', avatarName: 'Nihala P T', avatarPhoto: 'https://api.test/photos/nihala'),
      ]);
      final avatar = find.byType(ReelAvatar);
      expect(avatar, findsOneWidget);
      final photo = find.descendant(of: avatar, matching: find.byType(Image));
      expect(photo, findsOneWidget);
      expect((t.widget<Image>(photo).image as NetworkImage).url, 'https://api.test/photos/nihala');
      t.takeException(); // the test has no network: the photo's load fails and her letters show instead
    });

    testWidgets('a tap pauses — the play mark and the time — and a tap plays again; a mouse click too', (t) async {
      await _open(t, [_a]);
      await t.tap(find.byKey(const Key('player_surface')));
      await t.pumpAndSettle();
      expect(_Clip.now.playing, isFalse);
      expect(find.byKey(const Key('player_big_play')), findsOneWidget);
      expect(_text(t, 'player_time'), '0:30 / 2:00');
      await t.tap(find.byKey(const Key('player_big_play')));
      await t.pumpAndSettle();
      expect(_Clip.now.playing, isTrue);
      expect(find.byKey(const Key('player_big_play')), findsNothing);
      final g = await t.createGesture(kind: PointerDeviceKind.mouse);
      await g.addPointer(location: const Offset(640, 400));
      await g.down(const Offset(640, 400));
      await g.up();
      await t.pumpAndSettle();
      expect(_Clip.now.playing, isFalse);
      await g.removePointer();
    });

    testWidgets('seek: the bar (a tap, a drag) and the keys — never past either end', (t) async {
      await _open(t, [_a]);
      final c = _Clip.now;
      // the bar: a tap in its middle goes to about the middle
      await t.tap(find.byKey(const Key('player_seek')));
      await t.pumpAndSettle();
      expect(c.pos.inSeconds, inInclusiveRange(50, 70));
      // dragged to its start: the time shows while it moves
      final bar = t.getRect(find.byKey(const Key('player_seek')));
      final drag = await t.startGesture(bar.center);
      await drag.moveBy(const Offset(-60, 0));
      await t.pump();
      expect(find.byKey(const Key('player_time')), findsOneWidget);
      await drag.moveTo(Offset(bar.left - 40, bar.center.dy));
      await drag.up();
      await t.pumpAndSettle();
      expect(c.pos, Duration.zero);
      // the keys
      c.pos = const Duration(seconds: 30);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await t.pump();
      expect(c.pos, const Duration(seconds: 35));
      await t.sendKeyEvent(LogicalKeyboardKey.keyL);
      await t.pump();
      expect(c.pos, const Duration(seconds: 45));
      await t.sendKeyEvent(LogicalKeyboardKey.keyJ);
      await t.pump();
      expect(c.pos, const Duration(seconds: 35));
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await t.pump();
      expect(c.playing, isFalse);
      await t.sendKeyEvent(LogicalKeyboardKey.keyK);
      await t.pump();
      expect(c.playing, isTrue);
      await t.sendKeyEvent(LogicalKeyboardKey.keyM);
      await t.pump();
      expect(c.muted, isTrue);
      c.pos = const Duration(seconds: 3);
      await t.sendKeyEvent(LogicalKeyboardKey.keyJ);
      await t.pump();
      expect(c.pos, Duration.zero);
    });

    testWidgets('up and down: the arrows beside it, ↓ ↑ N P, a swipe — the next one opens, the last one is let go; mute carries over', (t) async {
      await _open(t, [_a, _b, _c]);
      final first = _Clip.now;
      expect(t.widget<IconButton>(find.byKey(const Key('player_prev'))).onPressed, isNull, reason: 'nothing before the first');
      await t.tap(find.byKey(const Key('player_mute')));
      await t.pump();
      await t.tap(find.byKey(const Key('player_next')));
      await t.pumpAndSettle();
      expect(first.disposed, isTrue);
      expect(_Clip.now.url, 'https://dl.test/b.mp4');
      expect([_Clip.now.playing, _Clip.now.muted], [true, true], reason: 'muted by the person: the next one too');
      expect(_text(t, 'player_count'), '2 / 3');
      await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await t.pumpAndSettle();
      expect(_text(t, 'player_title'), 'Highlights');
      expect(t.widget<IconButton>(find.byKey(const Key('player_next'))).onPressed, isNull, reason: 'nothing after the last');
      await t.fling(find.byKey(const Key('player_surface')), const Offset(0, 400), 1500);
      await t.pumpAndSettle();
      expect(_text(t, 'player_title'), 'Reel', reason: 'a swipe down: the one before');
      await t.sendKeyEvent(LogicalKeyboardKey.keyP);
      await t.pumpAndSettle();
      expect(_text(t, 'player_title'), 'Full film');
      await t.sendKeyEvent(LogicalKeyboardKey.keyN);
      await t.pumpAndSettle();
      expect(_text(t, 'player_title'), 'Reel');
      await t.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await t.pumpAndSettle();
      expect(_text(t, 'player_title'), 'Full film');
      expect(_Clip.made.where((c) => !c.disposed), hasLength(1), reason: 'one player at a time');
    });

    testWidgets('the mouse wheel turns one reel, however far it scrolled', (t) async {
      await _open(t, [_a, _b, _c]);
      final mouse = TestPointer(1, PointerDeviceKind.mouse);
      await t.sendEventToBinding(mouse.hover(const Offset(640, 400)));
      await t.sendEventToBinding(mouse.scroll(const Offset(0, 900)));
      await t.pumpAndSettle();
      expect(_text(t, 'player_title'), 'Reel');
      expect(_Clip.now.url, 'https://dl.test/b.mp4');
    });

    testWidgets('at the end: Replay and Next; with Autoplay on, the next one follows by itself', (t) async {
      await _open(t, [_a, _b]);
      final c = _Clip.now;
      await _toTheEnd(t);
      expect(find.byKey(const Key('player_replay')), findsOneWidget);
      expect(find.text('Next: Reel'), findsOneWidget);
      await t.tap(find.byKey(const Key('player_replay')));
      await t.pumpAndSettle();
      expect(c.seeks.last, Duration.zero);
      expect(c.playing, isTrue);
      await _toTheEnd(t);
      await t.tap(find.byKey(const Key('player_up_next')));
      await t.pumpAndSettle();
      expect(_text(t, 'player_title'), 'Reel');

      await _open(t, [_a, _b], advance: true);
      await _toTheEnd(t);
      expect(_text(t, 'player_title'), 'Reel', reason: 'Autoplay on: the next one plays by itself');
      expect([_Clip.now.url, _Clip.now.playing], ['https://dl.test/b.mp4', true]);
      await _toTheEnd(t);
      expect(find.byKey(const Key('player_replay')), findsOneWidget, reason: 'the last one: Replay');
    });

    testWidgets('a browser that would not start it with sound: it plays muted with "Tap for sound"; the tap turns it on', (t) async {
      await _open(t, [_a]);
      _Clip.now
        ..blocked = true
        ..muted = true
        ..changed();
      await t.pump();
      expect(find.byKey(const Key('player_sound')), findsOneWidget);
      await t.tap(find.byKey(const Key('player_sound')));
      await t.pump();
      expect(_Clip.now.muted, isFalse);
      expect(find.byKey(const Key('player_sound')), findsNothing);
    });

    testWidgets('while it waits for more of the file: a spinner, no play mark', (t) async {
      await _open(t, [_a]);
      _Clip.now
        ..buffering = true
        ..playing = false
        ..changed();
      await t.pump();
      expect(find.byKey(const Key('player_loading')), findsOneWidget);
      expect(find.byKey(const Key('player_big_play')), findsNothing);
      _Clip.now
        ..buffering = false
        ..changed();
      await t.pump();
      expect(find.byKey(const Key('player_loading')), findsNothing);
    });

    testWidgets('cannot play here: why in plain words, Try again, Open in Dropbox', (t) async {
      final opened = <String>[];
      final failing = {'https://dl.test/x.mp4'};
      final x = PlayItem(url: 'https://dl.test/x.mp4', title: 'clip.mov', onOpenOutside: () async => opened.add('x'));
      await _open(t, [x], failing: failing);
      expect(find.byKey(const Key('player_failed')), findsOneWidget);
      expect(find.textContaining('Dropbox did not send the video'), findsOneWidget, reason: 'the plain reason, never the raw error');
      expect(find.textContaining('MEDIA_ERR'), findsNothing);
      await t.tap(find.byKey(const Key('player_retry')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('player_failed')), findsOneWidget, reason: 'still not');
      failing.clear();
      await t.tap(find.byKey(const Key('player_retry')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('player_failed')), findsNothing);
      expect(_Clip.now.playing, isTrue);
      // Dropbox at the right: it pauses, the player stays
      await t.tap(find.byKey(const Key('player_open_outside')));
      await t.pumpAndSettle();
      expect(opened, ['x']);
      expect(_Clip.now.playing, isFalse);
      expect(find.byKey(const Key('video_player')), findsOneWidget);
      // failed: Open in Dropbox, and the player closes
      await _open(t, [x], failing: {'https://dl.test/x.mp4'});
      await t.tap(find.byKey(const Key('player_failed_open')));
      await t.pumpAndSettle();
      expect(opened, ['x', 'x']);
      expect(find.byKey(const Key('video_player')), findsNothing);
    });

    testWidgets('Details closes the player and opens what it belongs to; Esc, ← and a click beside it close it', (t) async {
      var details = 0;
      await _open(t, [PlayItem(url: 'https://dl.test/a.mp4', title: 'Full film', onDetails: () => details++, detailsLabel: 'Open the work')]);
      expect(find.text('Open the work'), findsOneWidget);
      await t.tap(find.byKey(const Key('player_details')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('video_player')), findsNothing);
      expect(details, 1);
      expect(_Clip.made.single.disposed, isTrue, reason: 'closed: the video is let go');
      for (final close in <Future<void> Function()>[
        () => t.sendKeyEvent(LogicalKeyboardKey.escape),
        () => t.tap(find.byKey(const Key('player_close'))),
        () => t.tapAt(const Offset(60, 400)), // beside the reel, on a wide screen
      ]) {
        await t.tap(find.text('open'));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('video_player')), findsOneWidget);
        await close();
        await t.pumpAndSettle();
        expect(find.byKey(const Key('video_player')), findsNothing);
      }
    });

    testWidgets('a wide screen: a tall column in the middle; a landscape film widens it', (t) async {
      _Clip.aspects['https://dl.test/wide.mp4'] = 16 / 9;
      addTearDown(_Clip.aspects.clear);
      await _open(t, [_a, const PlayItem(url: 'https://dl.test/wide.mp4', title: 'Full film (16:9)')]);
      expect(t.getSize(find.byKey(const Key('player_surface'))).width, closeTo(800 * 9 / 16, 1));
      await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await t.pumpAndSettle();
      expect(t.getSize(find.byKey(const Key('player_surface'))).width, closeTo(1280 - 170, 1), reason: 'as wide as fits beside the arrows');
      expect(t.takeException(), isNull);
    });

    testWidgets('phone: full screen — it lays out playing, paused, at the end and failed', (t) async {
      await _open(t, [_a, _b], size: const Size(390, 844));
      expect(t.takeException(), isNull);
      expect(t.getSize(find.byKey(const Key('player_surface'))).width, 390);
      expect(find.byKey(const Key('player_next')), findsNothing, reason: 'a phone swipes');
      await t.tap(find.byKey(const Key('player_surface')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('player_big_play')), findsOneWidget);
      await _toTheEnd(t);
      expect(find.byKey(const Key('player_up_next')), findsOneWidget);
      expect(t.takeException(), isNull);
      await _open(t, [const PlayItem(url: 'https://dl.test/z.mp4', title: 'A very long name of a raw video straight from the phone.mp4', onOpenOutside: _none)], size: const Size(390, 844), failing: {'https://dl.test/z.mp4'});
      expect(find.byKey(const Key('player_failed')), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    test('the time reads as minutes, or hours when it is that long', () {
      expect(playerTime(const Duration(seconds: 65)), '1:05');
      expect(playerTime(const Duration(hours: 1, minutes: 2, seconds: 3)), '1:02:03');
      expect(playerTime(Duration.zero), '0:00');
    });
  });

  group('protected (an artist, a reviewer — media_protection.dart)', () {
    testWidgets('her name over the video, under the buttons; none for Marketing', (t) async {
      await _open(t, [_a, _b], overrides: [mediaProtectedProvider.overrideWithValue(true), viewerWatermarkProvider.overrideWithValue('Anu · 123456 · 9 Dec 2026')]);
      expect(find.byKey(const Key('viewer_watermark')), findsOneWidget, reason: 'on the reel in front only');
      expect(_text(t, 'viewer_watermark'), 'Anu · 123456 · 9 Dec 2026');
      // a tap on it still pauses
      await t.tapAt(t.getCenter(find.byKey(const Key('viewer_watermark'))));
      await t.pumpAndSettle();
      expect(_Clip.now.playing, isFalse);
      await _open(t, [_a], overrides: [mediaProtectedProvider.overrideWithValue(false), viewerWatermarkProvider.overrideWithValue('')]);
      expect(find.byKey(const Key('viewer_watermark')), findsNothing);
    });

    testWidgets('the iPhone starts recording the screen: it stops and is covered; Marketing\'s goes on', (t) async {
      for (final protectedFor in [true, false]) {
        final c = ProviderContainer(overrides: [_clips, mediaProtectedProvider.overrideWithValue(protectedFor)]);
        addTearDown(c.dispose);
        await _open(t, [_a], container: c);
        expect(_Clip.now.playing, isTrue);
        c.read(screenCapturedProvider.notifier).debugSet(true);
        await t.pumpAndSettle();
        expect([_Clip.now.playing, find.byKey(const Key('secure_cover')).evaluate().length], protectedFor ? [false, 1] : [true, 0], reason: '$protectedFor');
      }
    });
  });

  group('the real player (VideoPlayerClip) when the browser refuses a play', () {
    late _Browser browser;
    setUp(() => VideoPlayerPlatform.instance = browser = _Browser());

    test('the browsers\' refusals are told apart from a broken file', () {
      for (final m in [
        "play() failed because the user didn't interact with the document first. https://goo.gl/xX8pDD",
        'The request is not allowed by the user agent or the platform in the current context, possibly because the user denied permission.',
        'The play method is not allowed by the user agent or the platform in the current context.',
        'play() can only be initiated by a user gesture.',
      ]) {
        expect(isSoundRefusal(m), isTrue, reason: m);
        expect(isPlayRefusal(m), isTrue, reason: m);
      }
      for (final m in ['The play() request was interrupted by a call to pause(). https://goo.gl/LdLk22', 'The operation was aborted.']) {
        expect([isPlayRefusal(m), isSoundRefusal(m)], [true, false], reason: m);
      }
      for (final m in [
        'A network error occurred while fetching the video, despite having previously been available.',
        'The video has been found to be unsuitable (missing or in a format not supported by your browser).',
        'MEDIA_ELEMENT_ERROR: Format error',
        'No further diagnostic information can be determined or provided.',
        null,
      ]) {
        expect(isPlayRefusal(m), isFalse, reason: '$m');
      }
    });

    test('refused its sound: it plays muted instead — not stuck as failed — and a tap can turn the sound on', () async {
      final c = VideoPlayerClip(Uri.parse('https://dl.dropboxusercontent.com/v.mp4'));
      await c.initialize();
      await pumpEventQueue();
      browser.calls.clear();
      await c.play();
      await pumpEventQueue();
      expect(c.errorText, isNull);
      expect(c.isReady, isTrue);
      expect([c.isPlaying, c.isMuted, c.soundBlocked], [true, true, true]);
      expect(browser.calls, ['play', 'volume:0.0', 'play']);
      await c.setMuted(false);
      expect([c.isMuted, c.soundBlocked], [false, false]);
      expect(browser.calls.last, 'volume:1.0');
      c.dispose();
    });

    test('a play cut short by a pause: paused, still working, sound untouched', () async {
      browser.refusal = 'The play() request was interrupted by a call to pause(). https://goo.gl/LdLk22';
      final c = VideoPlayerClip(Uri.parse('https://dl.dropboxusercontent.com/v.mp4'));
      await c.initialize();
      await c.play();
      await pumpEventQueue();
      expect([c.isReady, c.isPlaying, c.isMuted, c.soundBlocked, c.errorText], [true, false, false, false, null]);
      browser.refuseSound = false;
      await c.play();
      await pumpEventQueue();
      expect(c.isPlaying, isTrue, reason: 'it plays again');
      c.dispose();
    });

    test('a muted video refused too (a phone saving power): paused and working, no endless retry', () async {
      browser.refuseMuted = true;
      final c = VideoPlayerClip(Uri.parse('https://dl.dropboxusercontent.com/v.mp4'));
      await c.initialize();
      await pumpEventQueue();
      browser.calls.clear();
      await c.play();
      await pumpEventQueue();
      expect([c.isReady, c.isPlaying, c.errorText], [true, false, null]);
      expect(browser.calls.where((x) => x == 'play'), hasLength(2), reason: 'with sound, then muted — then it stops trying');
      c.dispose();
    });

    test('a broken file is still a failure', () async {
      final c = VideoPlayerClip(Uri.parse('https://dl.dropboxusercontent.com/v.mp4'));
      await c.initialize();
      browser.fail(0, 'MEDIA_ERR_NETWORK', 'A network error occurred while fetching the video, despite having previously been available.');
      await pumpEventQueue();
      expect(c.errorText, contains('network error'));
      expect(c.isReady, isFalse);
      c.dispose();
    });
  });
}

Future<void> _none() async {}
