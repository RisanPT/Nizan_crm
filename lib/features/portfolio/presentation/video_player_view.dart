import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show GestureBinding, PointerDeviceKind, PointerScrollEvent, PointerSignalEvent;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/security/media_protection.dart';
import 'package:nizan_crm/core/security/secure_screen.dart';
import 'package:nizan_crm/features/marketing/presentation/media/clip_player.dart';
import 'package:nizan_crm/features/portfolio/data/post_consent.dart';
import 'package:nizan_crm/features/portfolio/data/submission_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/locked_reel.dart';
import 'package:nizan_crm/features/portfolio/presentation/post_consent_widgets.dart' show confirmOpenOutside, consentLook;
import 'package:nizan_crm/features/portfolio/presentation/reel_style.dart';
import 'package:nizan_crm/features/portfolio/presentation/tile_preview.dart' show previewSourcesProvider, savedWorksProvider;
import 'package:nizan_crm/features/portfolio/presentation/work_detail_sheet.dart' show portfolioLinkOpenerProvider;

// THE VIDEO PLAYER of the Artist Gallery and the portfolios, laid out like Instagram Reels. One tap on a video's tile and it plays — full
// screen, with sound, from the start:
//   • one reel at a time, up and down: a swipe on a phone; the mouse wheel, ↑ ↓ / N P, or the arrows beside it on a wide screen. A wide
//     screen shows it in a tall column in the middle (a landscape film widens it); a click outside the column closes it;
//   • a tap pauses (a play mark in the middle, with the time) and a tap plays again; the thin bar at the bottom shows how far it is —
//     tap or drag it to go elsewhere;
//   • over it, as on Instagram: ← Reels and where it was opened from, the sound; at the right Details (or Review) and Dropbox; at the
//     bottom left the artists, the name and the bride, where and when. Only what is real — no likes, comments or follows;
//   • the video's own picture shows at once while it opens, with a spinner (again whenever it waits for more of the file);
//   • sound on — unless the browser refuses a video with sound that a tap did not start (Safari, iPhone): it then plays muted with a
//     "Tap for sound" button instead of not playing at all (clip_player.dart VideoPlayerClip);
//   • at the end: the next one by itself when [advance] (the Autoplay switch); else Replay and Next;
//   • keys: Space / K play-pause, ← → 5 seconds, J / L 10 seconds, M mute, ↑ ↓ N P previous / next, Esc close;
//   • when it cannot play here: why, in plain words, with Try again and Open in Dropbox.
// It is also the ARTIST LOGIN'S FIRST SCREEN (reels_home_screen.dart, the user 2026-12-09) — not a dialog there: [VideoPlayerView.onMenu]
// puts a ☰ where the back arrow was (nothing closes it), it starts muted, asks for more videos near the end and waits while the menu is open.
// A finished work plays from Dropbox itself when it can, else through our server — the addresses its tile's preview already asked for.
// NOTES PINNED to moments of a video (the user, 2026-12-10): the Creative Director taps 📍 Pin while she watches ([PlayItem.pinBoard]) and
// writes what to change there; the artist sees them on the timeline of her sent-back video ([PlayItem.pins]) — a mark on the bar, and
// the note over the video while it plays through that moment — and can open it at one ([PlayItem.startAt]).

/// The notes the Creative Director pins while she watches (the send-back dialog keeps it and sends them).
typedef PinBoard = ValueNotifier<List<PinNote>>;

/// How long a pinned note stays over the video after its moment.
const kPinShows = Duration(seconds: 4);

/// One video for the player: a finished work of the gallery ([id] — the server says where it plays from), or a raw file with its own
/// short-lived address ([url]).
class PlayItem {
  const PlayItem({
    this.id = '',
    this.url = '',
    required this.title,
    this.byline = '',
    this.who = '',
    this.avatarName = '',
    this.avatarPhoto = '',
    this.tag = '',
    this.place = '',
    this.day = '',
    this.subtitle = '',
    this.picture = '',
    this.onOpenOutside,
    this.outsideLabel = 'Dropbox',
    this.onDetails,
    this.detailsLabel = 'Details',
    this.onRate,
    this.rateLabel = 'Rate',
    this.rated = false,
    this.locked = false,
    this.sentBack,
    this.version = 1,
    this.onNewVersion,
    this.sources,
    this.pins = const [],
    this.pinBoard,
    this.startAt,
    this.consent,
    this.instagram = '',
  });
  final String id, url, title, picture;

  /// Posted on Team N's Instagram by Marketing: the post's public link ('' = not posted) — "On Instagram" opens it.
  final String instagram;

  /// May we post it — the bride's answer (only for those who may take it out of the app): shown when not a yes, and Dropbox asks first.
  final PostConsent? consent;

  /// Notes pinned to moments of it, to show (marks on the bar; the note while it plays through).
  final List<PinNote> pins;

  /// Pin notes while watching: the 📍 Pin action adds one at the moment it is at.
  final PinBoard? pinBoard;

  /// Open it at this moment (a pinned note's), not the start.
  final Duration? startAt;

  /// Sent back to her by the Creative Director (hers only): shown LOCKED ([LockedCover]) — never opened or played by itself; Watch it
  /// plays it on purpose.
  final bool locked;
  final SendBack? sentBack;
  final int version;

  /// Upload a new version of a locked one (a dialog player closes first).
  final VoidCallback? onNewVersion;

  /// Where it plays from when it is neither a gallery work ([id]) nor one address ([url]) — an earlier version: the first that plays.
  final Future<List<String>> Function()? sources;

  /// The same video, to watch (not locked) — from [at] when given, with the notes pinned on it.
  PlayItem unlocked({Duration? at}) => PlayItem(
        id: id,
        url: url,
        title: title,
        byline: byline,
        who: who,
        avatarName: avatarName,
        avatarPhoto: avatarPhoto,
        tag: tag,
        place: place,
        day: day,
        subtitle: subtitle,
        picture: picture,
        onOpenOutside: onOpenOutside,
        outsideLabel: outsideLabel,
        sources: sources,
        pins: sentBack?.marks.isNotEmpty == true ? sentBack!.marks : pins,
        startAt: at,
        consent: consent,
        instagram: instagram,
      );

  /// The same video, with [pins] shown on it / pinned into [pinBoard] / opened at [startAt].
  PlayItem copy({List<PinNote>? pins, PinBoard? pinBoard, Duration? startAt}) => PlayItem(
        id: id,
        url: url,
        title: title,
        byline: byline,
        who: who,
        avatarName: avatarName,
        avatarPhoto: avatarPhoto,
        tag: tag,
        place: place,
        day: day,
        subtitle: subtitle,
        picture: picture,
        onOpenOutside: onOpenOutside,
        outsideLabel: outsideLabel,
        onDetails: onDetails,
        detailsLabel: detailsLabel,
        onRate: onRate,
        rateLabel: rateLabel,
        rated: rated,
        locked: locked,
        sentBack: sentBack,
        version: version,
        onNewVersion: onNewVersion,
        sources: sources,
        pins: pins ?? this.pins,
        pinBoard: pinBoard ?? this.pinBoard,
        startAt: startAt ?? this.startAt,
        consent: consent,
        instagram: instagram,
      );

  /// Whose work it is — the bride (only where the viewer may see her name).
  final String byline;

  /// Who did it: its artists' names.
  final String who;

  /// The name the round avatar takes its letters from, when [who] is not a plain list of names ("Makeup · Nihala   Hair · Sana").
  final String avatarName;

  /// That artist's profile photo ('' = none: her initials show).
  final String avatarPhoto;

  /// The look ("Bridal").
  final String tag;

  /// Where and when ("Kozhikode", "8 Nov 2026"); [subtitle] when there are neither.
  final String place, day, subtitle;

  /// Open it outside the app — in [outsideLabel] (Dropbox, or Instagram for a post that is there).
  final Future<void> Function()? onOpenOutside;
  final String outsideLabel;

  /// Open what it belongs to (the player closes first).
  final VoidCallback? onDetails;
  final String detailsLabel;

  /// Rate it (the review panel): opens over the video, which stays; true when saved — it is marked and the next one plays.
  final Future<bool> Function(BuildContext context)? onRate;
  final String rateLabel;

  /// Rated already (before the player opened).
  final bool rated;
}

/// Plays [items] from [index], full screen. [label] says where it was opened from ("My Works"); [advance] = the next one plays by itself
/// when one ends; [saving] = a work can be saved (the bookmark) from here.
Future<void> showVideoPlayer(
  BuildContext context, {
  required List<PlayItem> items,
  int index = 0,
  String label = '',
  bool advance = false,
  bool saving = false,
}) {
  if (items.isEmpty) return Future.value();
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close the video',
    barrierColor: Colors.black,
    transitionDuration: const Duration(milliseconds: 220),
    transitionBuilder: (_, a, _, child) {
      final curved = CurvedAnimation(parent: a, curve: const Cubic(0.22, 1, 0.36, 1));
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(scale: Tween(begin: 0.94, end: 1.0).animate(curved), child: child),
      );
    },
    pageBuilder: (_, _, _) => VideoPlayerView(items: items, index: index, label: label, advance: advance, saving: saving),
  );
}

/// "1:05", "1:02:03".
String playerTime(Duration d) {
  final s = d.inSeconds;
  String two(int n) => n.toString().padLeft(2, '0');
  final h = s ~/ 3600, m = (s % 3600) ~/ 60, sec = s % 60;
  return h > 0 ? '$h:${two(m)}:${two(sec)}' : '$m:${two(sec)}';
}

class VideoPlayerView extends ConsumerStatefulWidget {
  const VideoPlayerView({
    super.key,
    required this.items,
    this.index = 0,
    this.label = '',
    this.advance = false,
    this.saving = false,
    this.onMenu,
    this.startMuted = false,
    this.onNearEnd,
    this.active = true,
  });
  final List<PlayItem> items;
  final int index;
  final String label;
  final bool advance, saving;

  /// A screen of its own (the artist's first screen), not a dialog: a ☰ top left opens the app's menu; nothing closes it (no back,
  /// no Esc, no click beside it) and there is no "n / N" (more come as she goes).
  final VoidCallback? onMenu;

  /// Starts without sound (the mute button turns it on).
  final bool startMuted;

  /// Called when she reaches one of the last three: load more ([items] then grows — appended, never reordered).
  final VoidCallback? onNearEnd;

  /// false = it waits (paused) — while the menu covers it; true again plays on.
  final bool active;
  @override
  ConsumerState<VideoPlayerView> createState() => _VideoPlayerViewState();
}

const _shadow = [Shadow(blurRadius: 4, color: Color(0xB3000000), offset: Offset(0, 1))];
const _white = TextStyle(color: Colors.white, shadows: _shadow);

class _VideoPlayerViewState extends ConsumerState<VideoPlayerView> {
  late int _i = widget.index.clamp(0, widget.items.length - 1);
  late final PageController _pages = PageController(initialPage: _i);
  ClipPlayer? _player;
  ClipFailure? _failure;
  int _session = 0;

  /// It has moved past its first frame: the picture under it goes.
  bool _started = false;

  /// Muted by the person: kept from one video to the next.
  late bool _muted = widget.startMuted;

  /// Where the bar is being dragged to (0–1), and whether a mouse is over it.
  double? _seeking;
  bool _barHot = false;

  /// This one already moved on to the next at its end.
  bool _advanced = false;
  DateTime _lastWheel = DateTime(2000);
  final _focus = FocusNode(debugLabel: 'video player');

  /// The viewer's name over the video when it is protected for them (media_protection.dart); '' = none.
  String _mark = '';

  PlayItem get _item => widget.items[_i];
  bool get _hasPrev => _i > 0;
  bool get _hasNext => _i < widget.items.length - 1;

  @override
  void initState() {
    super.initState();
    _open();
    _askForMore();
  }

  @override
  void didUpdateWidget(VideoPlayerView old) {
    super.didUpdateWidget(old);
    final p = _player;
    if (old.active != widget.active && p != null && p.isReady) {
      if (widget.active) {
        if (!_ended(p)) p.play();
      } else {
        p.pause();
      }
    }
    // more came while the last one had already ended: go on to the next, as the end would have
    if (widget.items.length > old.items.length && widget.advance && widget.active && !_advanced && p != null && _ended(p)) {
      _advanced = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _go(1);
      });
    }
  }

  /// Near the end of what is loaded: ask for more (after this frame — the caller rebuilds).
  void _askForMore() {
    final more = widget.onNearEnd;
    if (more == null || _i < widget.items.length - 3) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) more();
    });
  }

  @override
  void dispose() {
    _session++;
    _release();
    _focus.dispose();
    _pages.dispose();
    super.dispose();
  }

  void _release() {
    final p = _player;
    _player = null;
    p?.removeListener(_changed);
    p?.dispose();
  }

  /// Opens the video in front and plays it (with sound, unless the person muted it). Sets its fields without setState (it also runs from
  /// initState): a caller that is not initState rebuilds.
  Future<void> _open() async {
    final session = ++_session;
    _release();
    _failure = null;
    _started = false;
    _seeking = null;
    _advanced = false;
    // sent back to her: the lock shows, nothing opens (Watch it plays it on purpose)
    if (_item.locked) return;
    try {
      final it = _item;
      final urls = it.url.isNotEmpty
          ? [it.url]
          : it.sources != null
          ? await it.sources!()
          : await ref.read(previewSourcesProvider).of(it.id);
      if (!mounted || session != _session) return;
      if (urls.isEmpty) throw const ClipOpenException(ClipFailure.unknown);
      final p = await openClip(ref.read(clipPlayerFactoryProvider), urls);
      if (!mounted || session != _session) {
        p.dispose(); // closed, or moved on, while it opened
        return;
      }
      p.addListener(_changed);
      setState(() => _player = p);
      if (_muted) await p.setMuted(true);
      final from = it.startAt;
      if (from != null && from > Duration.zero) await p.seekTo(_clampTo(p, from));
      if (!mounted || session != _session) return;
      if (!mounted || session != _session || !widget.active) return; // waiting (the menu is open): it plays when it comes back
      await p.play();
    } on ClipOpenException catch (e) {
      if (mounted && session == _session) setState(() => _failure = e.failure);
    } catch (e) {
      if (mounted && session == _session) {
        setState(() => _failure = classifyClipError(e));
      }
    }
  }

  void _changed() {
    final p = _player;
    if (p == null || !mounted) return;
    if (!_started && p.position > Duration.zero) _started = true;
    if (widget.advance && _hasNext && !_advanced && _seeking == null && _ended(p)) {
      _advanced = true;
      _go(1);
    }
    setState(() {});
  }

  bool _ended(ClipPlayer p) => p.isReady && !p.isPlaying && p.duration > Duration.zero && p.position >= p.duration - const Duration(milliseconds: 250);

  /// Up / down to the one before or after (the page turns; [_land] opens it).
  void _go(int by) {
    final n = _i + by;
    if (n < 0 || n >= widget.items.length) return;
    if (_pages.hasClients) {
      _pages.animateToPage(n, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
    } else {
      _land(n);
    }
  }

  void _land(int n) {
    if (n == _i) return;
    _i = n;
    _open();
    _askForMore();
    setState(() {});
  }

  void _retry() {
    _open();
    setState(() {});
  }

  Future<void> _togglePlay() async {
    final p = _player;
    if (p == null || !p.isReady) return;
    if (p.isPlaying) {
      await p.pause();
    } else {
      if (_ended(p)) await p.seekTo(Duration.zero);
      await p.play();
    }
    if (mounted) setState(() {});
  }

  /// [to], kept between the start and the end.
  Duration _clampTo(ClipPlayer p, Duration to) => to < Duration.zero ? Duration.zero : (to > p.duration ? p.duration : to);

  Future<void> _seekBy(Duration by) async {
    final p = _player;
    if (p == null || !p.isReady || p.duration <= Duration.zero) return;
    await p.seekTo(_clampTo(p, p.position + by));
  }

  Future<void> _toggleMute() async {
    final p = _player;
    _muted = !(p?.isMuted ?? _muted);
    if (p != null) await p.setMuted(_muted);
    if (mounted) setState(() {});
  }

  /// "Tap for sound": the tap itself lets the browser turn the sound on.
  Future<void> _soundOn() async {
    _muted = false;
    await _player?.setMuted(false);
    if (mounted) setState(() {});
  }

  /// A dialog closes; the first screen ([VideoPlayerView.onMenu]) never does.
  void _close() {
    if (widget.onMenu == null) Navigator.of(context).maybePop();
  }

  void _details() {
    final open = _item.onDetails;
    if (widget.onMenu == null) Navigator.of(context).pop();
    open?.call();
  }

  Future<void> _openOutside() async {
    await _player?.pause();
    // without her yes: "She hasn't agreed to posting. Open anyway?"
    if (!mounted || !await confirmOpenOutside(context, _item.consent)) return;
    await _item.onOpenOutside?.call();
  }

  /// A locked one, watched on purpose (hers: to see what to change) — from a pinned note's moment [at].
  Future<void> _watch(PlayItem it, {Duration? at}) => showVideoPlayer(context, items: [it.unlocked(at: at)], label: 'Sent back — only you see it');

  /// The notes on [it]: the ones it came with and the ones pinned here, in time order.
  List<PinNote> _pinsOf(PlayItem it) {
    final board = it.pinBoard?.value ?? const <PinNote>[];
    if (board.isEmpty) return it.pins;
    return [...it.pins, ...board]..sort((a, b) => a.at.compareTo(b.at));
  }

  /// The note it is playing through now (from its moment, for [kPinShows]) — the latest when two are close.
  PinNote? _pinNow(PlayItem it, ClipPlayer p) {
    final at = p.position;
    PinNote? now;
    for (final m in _pinsOf(it)) {
      if (m.time <= at && at < m.time + kPinShows) now = m;
    }
    return now;
  }

  /// 📍 Pin: the video stops; she writes what to change at this moment; it is pinned there ([PlayItem.pinBoard]) and plays on.
  Future<void> _pin() async {
    final board = _item.pinBoard;
    final p = _player;
    if (board == null || p == null || !p.isReady) return;
    final wasPlaying = p.isPlaying;
    await p.pause();
    final at = _seeking != null && p.duration > Duration.zero ? Duration(milliseconds: (_seeking! * p.duration.inMilliseconds).round()) : p.position;
    if (!mounted) return;
    final note = await showDialog<String>(
      context: context,
      builder: (_) => _PinDialog(at: at, full: board.value.length >= kMaxPins),
    );
    if (!mounted) return;
    if (note != null && note.trim().isNotEmpty && board.value.length < kMaxPins) {
      board.value = [...board.value, PinNote(at: at.inMilliseconds / 1000, note: note.trim())]..sort((a, b) => a.at.compareTo(b.at));
      setState(() {});
    }
    _focus.requestFocus();
    if (wasPlaying && identical(_player, p)) await p.play();
  }

  /// A new version of a locked one: a dialog player closes first.
  void _newVersion(PlayItem it) {
    if (widget.onMenu == null) Navigator.of(context).maybePop();
    it.onNewVersion?.call();
  }

  /// Rated here (by index): marked at once, before the list behind is loaded again.
  final Set<int> _ratedHere = {};

  Future<void> _rate() async {
    final at = _i;
    final rate = _item.onRate;
    if (rate == null) return;
    await _player?.pause();
    if (!mounted) return;
    final saved = await rate(context);
    if (!mounted) return;
    if (saved) {
      setState(() => _ratedHere.add(at));
      if (at == _i && at < widget.items.length - 1) {
        _go(1);
        return;
      }
    }
    await _player?.play();
  }

  /// The mouse wheel (a trackpad's swipe) turns ONE reel per movement — not the pixels it scrolled.
  void _wheel(PointerSignalEvent e) {
    if (e is! PointerScrollEvent) return;
    GestureBinding.instance.pointerSignalResolver.register(e, (ev) {
      final dy = (ev as PointerScrollEvent).scrollDelta.dy;
      if (dy.abs() < 8) return;
      final now = DateTime.now();
      final quiet = now.difference(_lastWheel) > const Duration(milliseconds: 450);
      _lastWheel = now;
      if (quiet) _go(dy > 0 ? 1 : -1);
    });
  }

  KeyEventResult _key(FocusNode _, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    final once = e is KeyDownEvent;
    if (k == LogicalKeyboardKey.escape) {
      if (once) _close();
    } else if (k == LogicalKeyboardKey.space || k == LogicalKeyboardKey.keyK) {
      if (once) _togglePlay();
    } else if (k == LogicalKeyboardKey.arrowLeft) {
      _seekBy(const Duration(seconds: -5));
    } else if (k == LogicalKeyboardKey.arrowRight) {
      _seekBy(const Duration(seconds: 5));
    } else if (k == LogicalKeyboardKey.keyJ) {
      _seekBy(const Duration(seconds: -10));
    } else if (k == LogicalKeyboardKey.keyL) {
      _seekBy(const Duration(seconds: 10));
    } else if (k == LogicalKeyboardKey.keyM) {
      if (once) _toggleMute();
    } else if (k == LogicalKeyboardKey.keyN || k == LogicalKeyboardKey.arrowDown || k == LogicalKeyboardKey.pageDown) {
      if (once) _go(1);
    } else if (k == LogicalKeyboardKey.keyP || k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.pageUp) {
      if (once) _go(-1);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // ── pieces ──────────────────────────────────────────────────────────────

  Widget _round({
    required Key key,
    required String tooltip,
    required IconData icon,
    required VoidCallback? onPressed,
    double size = 22,
    double box = 40,
    Color fill = const Color(0x59000000),
  }) => Material(
    color: fill,
    shape: const CircleBorder(),
    child: IconButton(
      key: key,
      tooltip: tooltip,
      color: Colors.white,
      disabledColor: Colors.white24,
      iconSize: size,
      constraints: BoxConstraints.tightFor(width: box, height: box),
      padding: EdgeInsets.zero,
      onPressed: onPressed,
      icon: Icon(icon),
    ),
  );

  /// A frosted chip: where it was opened from; where and when.
  Widget _glass(Widget child, {EdgeInsets padding = const EdgeInsets.symmetric(horizontal: 9, vertical: 4)}) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: const Color(0x26FFFFFF),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0x26FFFFFF)),
    ),
    child: child,
  );

  Widget _top(ClipPlayer? p) {
    final muted = p?.isMuted ?? _muted;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
          child: Row(
            children: [
              if (widget.onMenu != null)
                _round(key: const Key('player_menu'), tooltip: 'Menu', icon: Icons.menu_rounded, onPressed: widget.onMenu)
              else
                _round(key: const Key('player_close'), tooltip: 'Back (Esc)', icon: Icons.arrow_back_rounded, onPressed: _close),
              const SizedBox(width: 10),
              Text('Reels', style: _white.copyWith(fontSize: 18, fontWeight: FontWeight.w800)),
              if (widget.label.isNotEmpty) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: _glass(
                    Text(
                      widget.label,
                      key: const Key('player_label'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
              if (widget.items.length > 1 && widget.onMenu == null) ...[
                const SizedBox(width: 8),
                Text(
                  '${_i + 1} / ${widget.items.length}',
                  key: const Key('player_count'),
                  style: _white.copyWith(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ],
              const Spacer(),
              _round(
                key: const Key('player_mute'),
                tooltip: muted ? 'Sound on (M)' : 'Mute (M)',
                icon: muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                onPressed: _toggleMute,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// One action of the stack at the right: an icon with its name under it.
  Widget _action({required Key key, required IconData icon, required String label, required VoidCallback onTap}) => Tooltip(
    message: label,
    child: InkResponse(
      key: key,
      onTap: onTap,
      radius: 30,
      child: SizedBox(
        width: 64,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 28, shadows: _shadow),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: _white.copyWith(fontSize: 11.5, fontWeight: FontWeight.w600, height: 1.15),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _actions(PlayItem it, double bottom) {
    final canSave = widget.saving && it.id.isNotEmpty;
    final saved = canSave && ref.watch(savedWorksProvider).contains(it.id);
    return Positioned(
      right: 6,
      bottom: bottom,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (it.pinBoard != null) ...[
            _action(
              key: const Key('player_pin'),
              icon: Icons.push_pin_rounded,
              label: it.pinBoard!.value.isEmpty ? 'Pin a note' : 'Pin (${it.pinBoard!.value.length})',
              onTap: _pin,
            ),
            if (it.onRate != null || canSave || it.onDetails != null || it.onOpenOutside != null) const SizedBox(height: 18),
          ],
          if (it.onRate != null) ...[
            _action(
              key: const Key('player_rate'),
              icon: it.rated || _ratedHere.contains(widget.items.indexOf(it)) ? Icons.check_circle_rounded : Icons.star_rate_rounded,
              label: it.rated || _ratedHere.contains(widget.items.indexOf(it)) ? 'Rated ✓' : it.rateLabel,
              onTap: _rate,
            ),
            if (canSave || it.onDetails != null || it.onOpenOutside != null) const SizedBox(height: 18),
          ],
          if (canSave) ...[
            _action(
              key: const Key('player_save'),
              icon: saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              label: saved ? 'Saved' : 'Save',
              onTap: () => ref.read(savedWorksProvider.notifier).toggle(it.id),
            ),
            if (it.onDetails != null || it.onOpenOutside != null) const SizedBox(height: 18),
          ],
          if (it.onDetails != null)
            _action(
              key: const Key('player_details'),
              icon: it.detailsLabel == 'Review' ? Icons.rate_review_outlined : Icons.info_outline_rounded,
              label: it.detailsLabel,
              onTap: _details,
            ),
          if (it.onDetails != null && it.onOpenOutside != null) const SizedBox(height: 18),
          if (it.onOpenOutside != null) _action(key: const Key('player_open_outside'), icon: Icons.open_in_new_rounded, label: it.outsideLabel, onTap: _openOutside),
        ],
      ),
    );
  }

  /// Bottom left: who did it (and the look), the name and the bride, where and when. [keyed] = the reel in front (its parts carry keys).
  Widget _info(PlayItem it, double bottom, {required bool keyed}) {
    Key? k(String name) => keyed ? Key(name) : null;
    final where = [it.place, it.day].where((t) => t.isNotEmpty).join('  •  ');
    final whereText = where.isNotEmpty ? where : it.subtitle;
    return Positioned(
      left: 14,
      right: 80,
      bottom: bottom,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              ReelAvatar(photo: it.avatarPhoto, name: it.avatarName.isNotEmpty ? it.avatarName : it.who, size: 34),
              const SizedBox(width: 9),
              Flexible(
                child: Text(
                  it.who.isEmpty ? 'Team N' : it.who,
                  key: k('player_who'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _white.copyWith(fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ),
              if (it.tag.isNotEmpty) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0x4D000000),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0x59FFFFFF)),
                  ),
                  child: Text(
                    it.tag,
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Flexible(
                child: Text(
                  it.title,
                  key: k('player_title'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: _white.copyWith(fontSize: 14, fontWeight: FontWeight.w800),
                ),
              ),
              if (it.byline.isNotEmpty) ...[
                Text('  •  ', style: _white.copyWith(color: Colors.white60, fontSize: 13)),
                const Icon(Icons.person_rounded, size: 15, color: Reel.rose, shadows: _shadow),
                const SizedBox(width: 3),
                Flexible(
                  child: Text(
                    it.byline,
                    key: k('player_byline'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _white.copyWith(color: Reel.rose, fontSize: 13.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ],
          ),
          if (whereText.isNotEmpty) ...[
            const SizedBox(height: 9),
            _glass(
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.place_outlined, size: 14, color: Colors.white),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      whereText,
                      key: k('player_place'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            ),
          ],
          // the bride has not said yes to posting it (only those who may take it out of the app are sent her answer)
          if (it.consent != null && !it.consent!.isYes) ...[
            const SizedBox(height: 9),
            _glass(
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(consentLook(it.consent!).icon, size: 14, color: it.consent!.isNo ? Reel.rose : Reel.amber),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      it.consent!.label,
                      key: k('player_consent'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            ),
          ],
          // Marketing posted it on Team N's Instagram: open the post
          if (it.instagram.isNotEmpty) ...[
            const SizedBox(height: 9),
            GestureDetector(
              key: k('player_instagram'),
              onTap: () => ref.read(portfolioLinkOpenerProvider)(Uri.parse(it.instagram)),
              child: _glass(
                const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.campaign_rounded, size: 14, color: Colors.white),
                    SizedBox(width: 5),
                    Text('On Instagram', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                    SizedBox(width: 3),
                    Icon(Icons.north_east_rounded, size: 12, color: Colors.white),
                  ],
                ),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// The thin bar at the very bottom: how far it is; tap or drag it to go elsewhere (thicker, with a knob, while used).
  Widget _bar(ClipPlayer p, List<PinNote> pins) {
    final total = p.duration.inMilliseconds;
    final known = total > 0;
    final f = known ? (_seeking ?? p.position.inMilliseconds / total).clamp(0.0, 1.0) : 0.0;
    final thick = _seeking != null || _barHot;
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      height: 26,
      child: LayoutBuilder(
        builder: (context, box) {
          double at(Offset local) => (local.dx / box.maxWidth).clamp(0.0, 1.0);
          Future<void> commit() async {
            final v = _seeking;
            if (v == null) return;
            await p.seekTo(Duration(milliseconds: (v * total).round()));
            if (mounted) setState(() => _seeking = null);
          }

          final line = thick ? 4.0 : 2.5;
          final lift = thick ? 4.0 : 0.0;
          return Semantics(
            slider: true,
            label: 'Where it is',
            value: '${playerTime(p.position)} of ${playerTime(p.duration)}',
            increasedValue: '${playerTime(_clampTo(p, p.position + const Duration(seconds: 10)))} of ${playerTime(p.duration)}',
            decreasedValue: '${playerTime(_clampTo(p, p.position - const Duration(seconds: 10)))} of ${playerTime(p.duration)}',
            onIncrease: () => _seekBy(const Duration(seconds: 10)),
            onDecrease: () => _seekBy(const Duration(seconds: -10)),
            child: MouseRegion(
              cursor: known ? SystemMouseCursors.click : MouseCursor.defer,
              onEnter: (_) => setState(() => _barHot = true),
              onExit: (_) => setState(() => _barHot = false),
              child: GestureDetector(
                key: const Key('player_seek'),
                behavior: HitTestBehavior.opaque,
                onTapUp: known
                    ? (d) {
                        setState(() => _seeking = at(d.localPosition));
                        commit();
                      }
                    : null,
                onHorizontalDragStart: known ? (d) => setState(() => _seeking = at(d.localPosition)) : null,
                onHorizontalDragUpdate: known ? (d) => setState(() => _seeking = at(d.localPosition)) : null,
                onHorizontalDragEnd: known ? (_) => commit() : null,
                onHorizontalDragCancel: () => setState(() => _seeking = null),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: lift,
                      height: line,
                      child: const ColoredBox(color: Color(0x40FFFFFF)),
                    ),
                    Positioned(
                      left: 0,
                      width: box.maxWidth * f,
                      bottom: lift,
                      height: line,
                      child: const ColoredBox(color: Colors.white),
                    ),
                    // the pinned notes: a yellow mark at each one's moment (a tap there goes to it)
                    if (known)
                      for (final (n, m) in pins.indexed)
                        Positioned(
                          key: Key('player_pin_mark_$n'),
                          left: (box.maxWidth * (m.at * 1000 / total).clamp(0.0, 1.0) - 2).clamp(0.0, math.max(0.0, box.maxWidth - 4)),
                          bottom: lift - 2,
                          width: 4,
                          height: line + 6,
                          child: const IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(color: Reel.pin, borderRadius: BorderRadius.all(Radius.circular(2))),
                            ),
                          ),
                        ),
                    if (thick)
                      Positioned(
                        left: (box.maxWidth * f - 6).clamp(0.0, math.max(0.0, box.maxWidth - 12)),
                        bottom: 0,
                        child: Container(
                          width: 12,
                          height: 12,
                          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _badge({required Key key, required IconData icon, required String tooltip}) => Tooltip(
    message: tooltip,
    child: GestureDetector(
      key: key,
      onTap: _togglePlay,
      child: Container(
        width: 66,
        height: 66,
        decoration: const BoxDecoration(color: Color(0x80000000), shape: BoxShape.circle),
        child: Icon(icon, color: Colors.white, size: 38),
      ),
    ),
  );

  Widget _time(ClipPlayer p, {double size = 12.5}) {
    final total = p.duration;
    final known = total > Duration.zero;
    final at = _seeking != null && known ? Duration(milliseconds: (_seeking! * total.inMilliseconds).round()) : p.position;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: const Color(0x73000000), borderRadius: BorderRadius.circular(20)),
      child: Text(
        '${playerTime(at)} / ${known ? playerTime(total) : '–:––'}',
        key: const Key('player_time'),
        style: TextStyle(color: Colors.white, fontSize: size, fontWeight: FontWeight.w600, fontFeatures: const [FontFeature.tabularFigures()]),
      ),
    );
  }

  /// The middle: a spinner while it opens or waits, the play mark (and the time) while paused, Replay / Next at the end, the time while
  /// the bar is dragged; why it cannot play.
  Widget? _middle(ClipPlayer? p) {
    if (_failure != null) return _failed();
    if (p == null || !p.isReady || p.isBuffering) {
      return const IgnorePointer(
        child: SizedBox(
          width: 46,
          height: 46,
          child: CircularProgressIndicator(key: Key('player_loading'), color: Colors.white, strokeWidth: 3),
        ),
      );
    }
    if (_ended(p)) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _badge(key: const Key('player_replay'), icon: Icons.replay_rounded, tooltip: 'Replay'),
          if (_hasNext && !widget.advance)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 260),
                child: FilledButton.tonalIcon(
                  key: const Key('player_up_next'),
                  onPressed: () => _go(1),
                  style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.black),
                  icon: const Icon(Icons.keyboard_arrow_down_rounded),
                  label: Text('Next: ${widget.items[_i + 1].title}', maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
            ),
        ],
      );
    }
    if (!p.isPlaying) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _badge(key: const Key('player_big_play'), icon: Icons.play_arrow_rounded, tooltip: 'Play (Space)'),
          const SizedBox(height: 12),
          _time(p),
        ],
      );
    }
    if (_seeking != null) return IgnorePointer(child: _time(p, size: 16));
    return null;
  }

  Widget _failed() => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 440),
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        key: const Key('player_failed'),
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.videocam_off_outlined, color: Colors.white70, size: 44),
          const SizedBox(height: 12),
          Text(clipFailureText(_failure!), textAlign: TextAlign.center, style: _white.copyWith(fontSize: 14, height: 1.45)),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              OutlinedButton.icon(
                key: const Key('player_retry'),
                onPressed: _retry,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.transparent, // the theme fills it white
                  side: const BorderSide(color: Colors.white54),
                ),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Try again'),
              ),
              if (_item.onOpenOutside != null)
                FilledButton.icon(
                  key: const Key('player_failed_open'),
                  onPressed: () async {
                    if (!await confirmOpenOutside(context, _item.consent)) return;
                    await _item.onOpenOutside!();
                    if (mounted) _close();
                  },
                  style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.black),
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  label: Text('Open in ${_item.outsideLabel}'),
                ),
            ],
          ),
        ],
      ),
    ),
  );

  /// One reel: its picture (and the video, for the one in front), the shade top and bottom, and what lies over it.
  Widget _slide(int n, Size column) {
    final it = widget.items[n];
    final active = n == _i;
    final p = active ? _player : null;
    final ready = p != null && p.isReady;
    final pad = MediaQuery.paddingOf(context);
    final portrait = column.width < column.height;
    // sent back to her: blurred under a lock, with why — nothing plays
    if (it.locked) {
      return Listener(
        onPointerSignal: _wheel,
        child: Stack(
          fit: StackFit.expand,
          children: [
            LockedCover(
              key: active ? const Key('player_locked') : null,
              picture: it.picture,
              title: it.title,
              version: it.version,
              sentBack: it.sentBack,
              topInset: 50,
              onNewVersion: it.onNewVersion == null ? null : () => _newVersion(it),
              onWatch: () => _watch(it),
              onWatchAt: (at) => _watch(it, at: at),
            ),
            if (active) _top(null),
          ],
        ),
      );
    }
    final middle = active ? _middle(p) : null;
    final pins = active ? _pinsOf(it) : const <PinNote>[];
    final pinNow = ready && pins.isNotEmpty ? _pinNow(it, p) : null;
    final soundButton = ready && p.soundBlocked && p.isMuted;
    return Listener(
      onPointerSignal: _wheel,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Colors.black),
          if (it.picture.isNotEmpty && !(active && ready && _started))
            Image.network(it.picture, key: active ? const Key('player_poster') : null, fit: BoxFit.contain, errorBuilder: (_, _, _) => const SizedBox.shrink()),
          if (ready)
            FittedBox(
              // a tall video fills a tall column, as on Instagram; a wide one is shown whole
              fit: portrait && p.aspectRatio < 1 ? BoxFit.cover : BoxFit.contain,
              clipBehavior: Clip.hardEdge,
              child: SizedBox(width: 1000 * p.aspectRatio, height: 1000, child: p.buildView()),
            ),
          // whose login watches it — on the video, under the buttons
          if (active && _mark.isNotEmpty) ViewerWatermark(text: _mark),
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x73000000), Color(0x00000000), Color(0x00000000), Color(0xD9000000)],
                  stops: [0, 0.2, 0.55, 1],
                ),
              ),
            ),
          ),
          Semantics(
            button: true,
            label: ready && p.isPlaying ? 'Pause' : 'Play',
            child: GestureDetector(key: active ? const Key('player_surface') : null, behavior: HitTestBehavior.opaque, onTap: active ? _togglePlay : null),
          ),
          _info(it, 24 + pad.bottom, keyed: active),
          if (active) ...[
            _actions(it, 30 + pad.bottom),
            _top(p),
            if (middle != null) Center(child: middle),
            // the browser would not start it with sound: it plays muted until a tap
            if (soundButton)
              Positioned(
                left: 0,
                right: 0,
                top: pad.top + 66,
                child: Center(
                  child: FilledButton.icon(
                    key: const Key('player_sound'),
                    onPressed: _soundOn,
                    style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.black87),
                    icon: const Icon(Icons.volume_up_rounded, size: 18),
                    label: const Text('Tap for sound'),
                  ),
                ),
              ),
            // the note pinned at this moment, while it plays through it
            if (pinNow != null)
              Positioned(
                left: 14,
                right: 14,
                top: pad.top + (soundButton ? 118 : 64),
                child: IgnorePointer(child: Center(child: _PinCaption(pin: pinNow))),
              ),
            if (ready && _failure == null) _bar(p, pins),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _player;
    _mark = ref.watch(viewerWatermarkProvider);
    // an iPhone starts recording the screen: a protected video stops (and is covered — SecureScreen)
    ref.listen<bool>(screenCapturedProvider, (_, on) {
      if (on && ref.read(mediaProtectedProvider)) _player?.pause();
    });
    // a landscape film widens the column on a wide screen
    final aspect = p != null && p.isReady && p.aspectRatio > 1 ? p.aspectRatio : 9 / 16;
    return SecureScreen(child: Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _key,
      child: Material(
        key: const Key('video_player'),
        color: Colors.black,
        child: LayoutBuilder(
          builder: (context, c) {
            final phone = c.maxWidth < 600;
            final width = phone ? c.maxWidth : math.max(320.0, math.min(c.maxWidth - 170, c.maxHeight * aspect));
            final column = Size(width, c.maxHeight);
            return Stack(
              children: [
                // a click beside the reel closes it, as on Instagram (not the first screen: nothing closes that)
                if (!phone && widget.onMenu == null)
                  Positioned.fill(
                    child: GestureDetector(key: const Key('player_outside'), behavior: HitTestBehavior.opaque, onTap: _close),
                  ),
                Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    width: width,
                    height: c.maxHeight,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(phone ? 0 : 10)),
                    child: ScrollConfiguration(
                      // a mouse clicks (play / pause) and its wheel turns one reel; touch, pen and trackpad swipe
                      behavior: ScrollConfiguration.of(context).copyWith(
                        scrollbars: false,
                        dragDevices: const {
                          PointerDeviceKind.touch,
                          PointerDeviceKind.stylus,
                          PointerDeviceKind.invertedStylus,
                          PointerDeviceKind.trackpad,
                          PointerDeviceKind.unknown,
                        },
                      ),
                      child: PageView.builder(
                        controller: _pages,
                        scrollDirection: Axis.vertical,
                        itemCount: widget.items.length,
                        onPageChanged: _land,
                        itemBuilder: (_, n) => _slide(n, column),
                      ),
                    ),
                  ),
                ),
                if (!phone && widget.items.length > 1)
                  Positioned(
                    right: 24,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _round(
                            key: const Key('player_prev'),
                            tooltip: 'Previous (↑)',
                            icon: Icons.keyboard_arrow_up_rounded,
                            onPressed: _hasPrev ? () => _go(-1) : null,
                            size: 28,
                            box: 46,
                            fill: const Color(0x26FFFFFF),
                          ),
                          const SizedBox(height: 14),
                          _round(
                            key: const Key('player_next'),
                            tooltip: 'Next (↓)',
                            icon: Icons.keyboard_arrow_down_rounded,
                            onPressed: _hasNext ? () => _go(1) : null,
                            size: 28,
                            box: 46,
                            fill: const Color(0x26FFFFFF),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    ));
  }
}

/// A pinned note over the video while it plays through its moment: "📍 0:20  Music too loud here".
class _PinCaption extends StatelessWidget {
  const _PinCaption({required this.pin});
  final PinNote pin;
  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Container(
          key: const Key('player_pin_note'),
          padding: const EdgeInsets.fromLTRB(10, 8, 14, 9),
          decoration: BoxDecoration(
            color: const Color(0xD9000000),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Reel.pin, width: 1.2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.push_pin_rounded, size: 16, color: Reel.pin),
              const SizedBox(width: 6),
              Text(pin.label, style: const TextStyle(color: Reel.pin, fontSize: 13, fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()])),
              const SizedBox(width: 8),
              Flexible(
                child: Text(pin.note, style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w600, height: 1.3)),
              ),
            ],
          ),
        ),
      );
}

/// What to change at [at] — the Creative Director writes it, and it is pinned there. → the note, or null.
class _PinDialog extends StatefulWidget {
  const _PinDialog({required this.at, this.full = false});
  final Duration at;

  /// As many as a video takes are pinned already.
  final bool full;
  @override
  State<_PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<_PinDialog> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _save() {
    if (_note.text.trim().isEmpty || widget.full) return;
    Navigator.pop(context, _note.text.trim());
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        key: const Key('pin_dialog'),
        title: Row(
          children: [
            const Icon(Icons.push_pin_rounded, color: Reel.pinInk, size: 20),
            const SizedBox(width: 8),
            Flexible(child: Text('Note at ${pinLabel(widget.at)}')),
          ],
        ),
        content: SizedBox(
          width: 380,
          child: widget.full
              ? const Text('A video takes up to $kMaxPins pinned notes. Take one off in the send-back window first.', key: Key('pin_full'))
              : TextField(
                  key: const Key('pin_note'),
                  controller: _note,
                  autofocus: true,
                  maxLength: kMaxPinNote,
                  minLines: 2,
                  maxLines: 4,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _save(),
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: 'Music too loud here, cut this shot…',
                    border: OutlineInputBorder(),
                  ),
                ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(widget.full ? 'OK' : 'Cancel')),
          if (!widget.full)
            FilledButton(
              key: const Key('pin_save'),
              onPressed: _note.text.trim().isEmpty ? null : _save,
              child: const Text('Pin it'),
            ),
        ],
      );
}
