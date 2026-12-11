// COMPARE TWO VERSIONS side by side (the user, 2026-12-10): the Creative Director re-checks a new version quicker. The earlier one
// (left / top) and the one now (right / bottom) play together, with the sound from one side; each has its own bar. The notes pinned on the
// earlier one when it was sent back mark both bars — tap one and both go to that moment: is it fixed?

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/security/media_protection.dart';
import 'package:nizan_crm/core/security/secure_screen.dart';
import 'package:nizan_crm/features/marketing/presentation/media/clip_player.dart';
import 'package:nizan_crm/features/marketing/presentation/media/media_stream.dart' show mediaStreamAddress;
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/locked_reel.dart' show sentBackDay;
import 'package:nizan_crm/features/portfolio/presentation/reel_style.dart';
import 'package:nizan_crm/features/portfolio/presentation/tile_preview.dart' show previewSourcesProvider;
import 'package:nizan_crm/features/portfolio/presentation/video_player_view.dart' show playerTime;
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';

/// Below this width the two stack, one over the other.
const kCompareSideBySide = 720.0;

/// Opens [s]'s earlier version (its [ItemVersion.n]; the one just before now when null) beside the one now — full screen.
Future<void> showCompareVersions(BuildContext context, {required Submission s, int? earlier}) {
  if (s.versions.isEmpty) return Future.value();
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close the comparison',
    barrierColor: Colors.black,
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (_, _, _) => CompareVersionsView(submission: s, earlier: earlier),
  );
}

class CompareVersionsView extends ConsumerStatefulWidget {
  const CompareVersionsView({super.key, required this.submission, this.earlier});
  final Submission submission;

  /// The earlier version to show ([ItemVersion.n]); null = the one just before now.
  final int? earlier;
  @override
  ConsumerState<CompareVersionsView> createState() => _CompareVersionsViewState();
}

/// One side: its player once open, or why it would not open.
class _Side {
  ClipPlayer? player;
  ClipFailure? failure;
  int session = 0;
  bool get loading => player == null && failure == null;
}

class _CompareVersionsViewState extends ConsumerState<CompareVersionsView> {
  final _left = _Side(), _right = _Side();

  /// The sound comes from the one now (right) unless switched.
  bool _soundRight = true;
  late ItemVersion _earlier;
  Submission get s => widget.submission;

  @override
  void initState() {
    super.initState();
    _earlier = s.versions.firstWhere((v) => v.n == widget.earlier, orElse: () => s.versions.first);
    unawaited(_open(_left));
    unawaited(_open(_right));
  }

  @override
  void dispose() {
    _release(_left);
    _release(_right);
    super.dispose();
  }

  void _release(_Side side) {
    final p = side.player;
    side.player = null;
    p?.removeListener(_changed);
    p?.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<List<String>> _sourcesOf(_Side side) async {
    if (identical(side, _right)) return ref.read(previewSourcesProvider).of(s.id);
    final api = ref.read(portfolioServiceProvider);
    final m = await api.versionMedia(s.id, _earlier.n);
    return [if (m.directUrl.isNotEmpty) m.directUrl, if (m.stream.isNotEmpty) mediaStreamAddress(api.apiBase, m.stream)];
  }

  Future<void> _open(_Side side) async {
    final session = ++side.session;
    _release(side);
    side.failure = null;
    if (mounted) setState(() {});
    try {
      final urls = await _sourcesOf(side);
      if (!mounted || session != side.session) return;
      if (urls.isEmpty) throw const ClipOpenException(ClipFailure.unknown);
      final p = await openClip(ref.read(clipPlayerFactoryProvider), urls);
      if (!mounted || session != side.session) {
        p.dispose(); // closed, or another version chosen, while it opened
        return;
      }
      await p.setMuted(identical(side, _right) ? !_soundRight : _soundRight);
      p.addListener(_changed);
      setState(() => side.player = p);
    } on ClipOpenException catch (e) {
      if (mounted && session == side.session) setState(() => side.failure = e.failure);
    } catch (e) {
      if (mounted && session == side.session) setState(() => side.failure = classifyClipError(e));
    }
  }

  Iterable<ClipPlayer> get _players => [_left.player, _right.player].whereType<ClipPlayer>();
  bool get _playing => _players.any((p) => p.isPlaying);

  Duration _clamp(ClipPlayer p, Duration at) =>
      p.duration > Duration.zero && at > p.duration ? p.duration : (at < Duration.zero ? Duration.zero : at);

  Future<void> _playBoth() async {
    if (_playing) {
      await Future.wait(_players.map((p) => p.pause()));
    } else {
      // one that has reached its end starts again
      for (final p in _players) {
        if (p.duration > Duration.zero && p.position >= p.duration - const Duration(milliseconds: 250)) await p.seekTo(Duration.zero);
      }
      await Future.wait(_players.map((p) => p.play()));
    }
    if (mounted) setState(() {});
  }

  Future<void> _restart() async {
    await Future.wait(_players.map((p) => p.seekTo(Duration.zero)));
    await Future.wait(_players.map((p) => p.play()));
    if (mounted) setState(() {});
  }

  /// Both to [at] (a pinned note's moment), paused there.
  Future<void> _bothTo(Duration at) async {
    await Future.wait(_players.map((p) => p.pause()));
    await Future.wait(_players.map((p) => p.seekTo(_clamp(p, at))));
    if (mounted) setState(() {});
  }

  /// The one now to where the earlier one is.
  Future<void> _sameMoment() async {
    final from = _left.player?.position;
    final to = _right.player;
    if (from == null || to == null) return;
    await to.seekTo(_clamp(to, from));
    if (mounted) setState(() {});
  }

  Future<void> _sound({required bool right}) async {
    setState(() => _soundRight = right);
    await _left.player?.setMuted(right);
    await _right.player?.setMuted(!right);
  }

  void _choose(ItemVersion v) {
    if (v.n == _earlier.n) return;
    setState(() => _earlier = v);
    unawaited(_right.player?.pause());
    unawaited(_open(_left));
  }

  /// The notes pinned on the earlier one when it was sent back — what to check in the one now.
  List<PinNote> get _pins => _earlier.sentBack?.marks ?? const [];

  @override
  Widget build(BuildContext context) {
    final mark = ref.watch(viewerWatermarkProvider);
    // an iPhone starts recording the screen: a protected video stops
    ref.listen<bool>(screenCapturedProvider, (_, on) {
      if (on && ref.read(mediaProtectedProvider)) {
        for (final p in _players) {
          unawaited(p.pause());
        }
      }
    });
    final sentBack = _earlier.sentBack;
    final left = _pane(
      side: _left,
      keyName: 'compare_left',
      label: 'v${_earlier.version}',
      detail: sentBack == null ? 'Earlier' : 'Sent back ${sentBackDay(sentBack.at)}',
      soundOn: !_soundRight,
      onSound: () => _sound(right: false),
      mark: mark,
    );
    final right = _pane(
      side: _right,
      keyName: 'compare_right',
      label: 'v${s.version}',
      detail: s.submittedAt == null ? 'Now' : 'Now · sent ${sentBackDay(s.submittedAt)}',
      soundOn: _soundRight,
      onSound: () => _sound(right: true),
      mark: mark,
      now: true,
    );
    return SecureScreen(
      child: Material(
        key: const Key('compare_versions'),
        color: Colors.black,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, c) {
              final wide = c.maxWidth >= kCompareSideBySide;
              return Column(
                children: [
                  _top(),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: wide
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(child: left),
                                const SizedBox(width: 8),
                                Expanded(child: right),
                              ],
                            )
                          : Column(
                              children: [
                                Expanded(child: left),
                                const SizedBox(height: 6),
                                Expanded(child: right),
                              ],
                            ),
                    ),
                  ),
                  _controls(),
                  if (_pins.isNotEmpty) _pinList(wide),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _top() {
    final earlier = s.versions;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
      child: Row(
        children: [
          IconButton(
            key: const Key('compare_close'),
            tooltip: 'Close',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.close_rounded, color: Colors.white),
          ),
          const SizedBox(width: 2),
          Expanded(
            child: Text(
              [if (s.title.isNotEmpty) s.title, if (s.client.isNotEmpty) s.client].join(' · ').ifEmpty('Compare versions'),
              key: const Key('compare_title'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800),
            ),
          ),
          // more than one earlier version: which one goes beside the one now
          if (earlier.length > 1)
            Flexible(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                reverse: true,
                child: Row(
                  children: [
                    for (final v in earlier.reversed)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ChoiceChip(
                          key: Key('compare_earlier_${v.n}'),
                          label: Text('v${v.version}'),
                          selected: v.n == _earlier.n,
                          onSelected: (_) => _choose(v),
                          visualDensity: VisualDensity.compact,
                          showCheckmark: false,
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _pane({
    required _Side side,
    required String keyName,
    required String label,
    required String detail,
    required bool soundOn,
    required VoidCallback onSound,
    required String mark,
    bool now = false,
  }) {
    final p = side.player;
    Widget video;
    if (p != null) {
      video = Center(
        child: AspectRatio(aspectRatio: p.aspectRatio, child: p.buildView()),
      );
    } else if (side.failure != null) {
      video = Center(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                clipFailureText(side.failure!),
                key: Key('${keyName}_failed'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 12.5),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => _open(side),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.transparent, // the theme fills it white
                  side: const BorderSide(color: Colors.white54),
                ),
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    } else {
      video = const Center(
        child: SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)),
      );
    }
    return Container(
      key: Key(keyName),
      decoration: BoxDecoration(color: const Color(0xFF111111), borderRadius: BorderRadius.circular(10)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 4, 2),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: now ? Reel.greenWash : Reel.amberWash, borderRadius: BorderRadius.circular(20)),
                  child: Text(
                    label,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: now ? Reel.green : Reel.amberInk),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ),
                IconButton(
                  key: Key('${keyName}_sound'),
                  tooltip: soundOn ? 'Sound from this one' : 'Hear this one',
                  visualDensity: VisualDensity.compact,
                  onPressed: soundOn ? null : onSound,
                  icon: Icon(
                    soundOn ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                    size: 20,
                    color: soundOn ? Colors.white : Colors.white54,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                video,
                if (mark.isNotEmpty && p != null) IgnorePointer(child: ViewerWatermark(text: mark)),
              ],
            ),
          ),
          _CompareBar(key: Key('${keyName}_bar'), player: p, pins: _pins, onSeek: p == null ? null : (at) => p.seekTo(_clamp(p, at))),
        ],
      ),
    );
  }

  Widget _controls() {
    final ready = _players.isNotEmpty;
    final both = _left.player != null && _right.player != null;
    final style = OutlinedButton.styleFrom(
      foregroundColor: Colors.white,
      backgroundColor: Colors.transparent, // the theme fills it white
      side: const BorderSide(color: Colors.white38),
      visualDensity: VisualDensity.compact,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 6,
        children: [
          FilledButton.icon(
            key: const Key('compare_play'),
            onPressed: ready ? _playBoth : null,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Colors.black,
              visualDensity: VisualDensity.compact,
            ),
            icon: Icon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 20),
            label: Text(_playing ? 'Pause both' : 'Play both'),
          ),
          OutlinedButton.icon(
            key: const Key('compare_restart'),
            onPressed: ready ? _restart : null,
            style: style,
            icon: const Icon(Icons.replay_rounded, size: 18),
            label: const Text('From the start'),
          ),
          Tooltip(
            message: 'Move v${s.version} to where v${_earlier.version} is',
            child: OutlinedButton.icon(
              key: const Key('compare_same_moment'),
              onPressed: both ? _sameMoment : null,
              style: style,
              icon: const Icon(Icons.sync_alt_rounded, size: 18),
              label: const Text('Same moment'),
            ),
          ),
        ],
      ),
    );
  }

  /// "Pinned when sent back": each note — tap it, both go there.
  Widget _pinList(bool wide) => Container(
    key: const Key('compare_pins'),
    constraints: BoxConstraints(maxHeight: wide ? 110 : 92),
    margin: const EdgeInsets.fromLTRB(8, 2, 8, 8),
    child: SingleChildScrollView(
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final (n, pin) in _pins.indexed)
            ActionChip(
              key: Key('compare_pin_$n'),
              onPressed: () => _bothTo(pin.time),
              backgroundColor: const Color(0xFF1F1F1F),
              side: const BorderSide(color: Color(0x33FFFFFF)),
              avatar: const Icon(Icons.push_pin_rounded, size: 15, color: Reel.pin),
              label: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 260),
                child: Text(
                  '${pin.label}  ${pin.note}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

/// A pane's own bar: how far it is, the pinned moments on it; tap or drag to go elsewhere.
class _CompareBar extends StatefulWidget {
  const _CompareBar({super.key, required this.player, required this.pins, this.onSeek});
  final ClipPlayer? player;
  final List<PinNote> pins;
  final Future<void> Function(Duration at)? onSeek;
  @override
  State<_CompareBar> createState() => _CompareBarState();
}

class _CompareBarState extends State<_CompareBar> {
  double? _dragging;

  @override
  Widget build(BuildContext context) {
    final p = widget.player;
    final total = p?.duration ?? Duration.zero;
    final known = total > Duration.zero;
    final f = known ? (_dragging ?? (p!.position.inMilliseconds / total.inMilliseconds)).clamp(0.0, 1.0) : 0.0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
      child: Row(
        children: [
          Text(
            p == null ? '0:00' : playerTime(known ? total * f : p.position),
            style: const TextStyle(color: Colors.white70, fontSize: 11.5, fontFeatures: [FontFeature.tabularFigures()]),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SizedBox(
              height: 22,
              child: LayoutBuilder(
                builder: (context, box) {
                  double at(Offset o) => (o.dx / box.maxWidth).clamp(0.0, 1.0);
                  void go(double x) {
                    if (known) widget.onSeek?.call(total * x);
                  }

                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: known ? (d) => go(at(d.localPosition)) : null,
                    onHorizontalDragStart: known ? (d) => setState(() => _dragging = at(d.localPosition)) : null,
                    onHorizontalDragUpdate: known ? (d) => setState(() => _dragging = at(d.localPosition)) : null,
                    onHorizontalDragEnd: known
                        ? (_) {
                            final x = _dragging;
                            setState(() => _dragging = null);
                            if (x != null) go(x);
                          }
                        : null,
                    child: Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        Container(
                          height: 4,
                          decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
                        ),
                        FractionallySizedBox(
                          widthFactor: f,
                          child: Container(
                            height: 4,
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(2)),
                          ),
                        ),
                        if (known)
                          for (final (n, pin) in widget.pins.indexed)
                            if (pin.time <= total)
                              Positioned(
                                left: (box.maxWidth * pin.time.inMilliseconds / total.inMilliseconds - 4).clamp(0.0, box.maxWidth - 8),
                                child: Container(
                                  key: Key('compare_bar_pin_$n'),
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(color: Reel.pin, shape: BoxShape.circle),
                                ),
                              ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            known ? playerTime(total) : '–:––',
            style: const TextStyle(color: Colors.white70, fontSize: 11.5, fontFeatures: [FontFeature.tabularFigures()]),
          ),
        ],
      ),
    );
  }
}
