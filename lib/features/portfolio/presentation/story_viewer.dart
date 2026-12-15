import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/security/secure_screen.dart';
import 'package:nizan_crm/features/marketing/presentation/media/clip_player.dart';
import 'package:nizan_crm/features/portfolio/data/story_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/story_widgets.dart';
import 'package:nizan_crm/features/portfolio/services/story_service.dart';

// THE STORY VIEWER, as on Instagram: full screen (a tall column in the middle of a wide screen), one artist's stories after another.
//   • thin bars at the top, one per story — the one showing fills (a photo 5 seconds, a video as long as it plays, at most 60 s);
//   • a tap on the right third goes on, on the left back; HOLD pauses (let go and it goes on); a swipe goes to the next / previous
//     artist; ← → and Space on a keyboard, Esc closes;
//   • hers: "Seen by N" (who), Add to Highlight, Delete. The Creative Director / admin: Take down… (she is told why);
//   • a work of hers approved in the last 24 hours plays from the gallery itself ("New in the gallery").

/// How long a photo shows.
const kStoryPhotoTime = Duration(seconds: 5);

/// Plays [rings] from [start] (each from its first unseen story; [highlight] = a Highlight's name instead of how long ago). The rings,
/// her page and the Highlights are read again when it closes.
Future<void> showStories(
  BuildContext context,
  WidgetRef ref, {
  required List<StoryRing> rings,
  int start = 0,
  bool canRemove = false,
  List<StoryReason> reasons = const [],
  String highlight = '',
}) async {
  final shown = [
    for (final r in rings)
      if (r.stories.isNotEmpty) r,
  ];
  if (shown.isEmpty) return;
  final first = shown.indexWhere((r) => r.employeeId == rings[start.clamp(0, rings.length - 1)].employeeId);
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.black,
    transitionDuration: const Duration(milliseconds: 200),
    transitionBuilder: (_, a, _, child) => FadeTransition(
      opacity: a,
      child: ScaleTransition(scale: Tween(begin: 0.96, end: 1.0).animate(a), child: child),
    ),
    pageBuilder: (_, _, _) =>
        StoryViewer(rings: shown, start: first < 0 ? 0 : first, canRemove: canRemove, reasons: reasons, highlight: highlight),
  );
  if (context.mounted) refreshStories(ref);
}

class StoryViewer extends ConsumerStatefulWidget {
  const StoryViewer({super.key, required this.rings, this.start = 0, this.canRemove = false, this.reasons = const [], this.highlight = ''});
  final List<StoryRing> rings;
  final int start;
  final bool canRemove;
  final List<StoryReason> reasons;
  final String highlight;
  @override
  ConsumerState<StoryViewer> createState() => _StoryViewerState();
}

class _StoryViewerState extends ConsumerState<StoryViewer> {
  late int _ring = widget.start.clamp(0, widget.rings.length - 1);
  late final PageController _pages = PageController(initialPage: _ring);
  final _muted = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _pages.dispose();
    _muted.dispose();
    super.dispose();
  }

  void _close() => Navigator.of(context).maybePop();

  void _goRing(int by) {
    final n = _ring + by;
    if (n < 0) return;
    if (n >= widget.rings.length) return _close();
    _pages.animateToPage(n, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 700;
    final pages = PageView.builder(
      key: const Key('story_viewer_pages'),
      controller: _pages,
      itemCount: widget.rings.length,
      onPageChanged: (i) => setState(() => _ring = i),
      itemBuilder: (_, i) => _RingPlayer(
        key: ValueKey('story_ring_${widget.rings[i].employeeId}'),
        ring: widget.rings[i],
        active: i == _ring,
        muted: _muted,
        canRemove: widget.canRemove,
        reasons: widget.reasons,
        highlight: widget.highlight,
        onDone: () => _goRing(1),
        onBack: () => _goRing(-1),
        onClose: _close,
      ),
    );
    // a wide screen: a tall column in the middle, the next / previous artist beside it
    final body = wide
        ? Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _SideArrow(key: const Key('story_prev_ring'), icon: Icons.chevron_left_rounded, onTap: _ring > 0 ? () => _goRing(-1) : null),
              SizedBox(
                width: (size.height * 9 / 16).clamp(320.0, 460.0),
                child: ClipRRect(borderRadius: BorderRadius.circular(14), child: pages),
              ),
              _SideArrow(
                key: const Key('story_next_ring'),
                icon: Icons.chevron_right_rounded,
                onTap: _ring < widget.rings.length - 1 ? () => _goRing(1) : null,
              ),
            ],
          )
        : pages;
    // its own messenger: "Taken down", "Saved to …" show over the stories, not behind them
    return SecureScreen(
      child: ScaffoldMessenger(
        child: Scaffold(
          key: const Key('story_viewer'),
          backgroundColor: Colors.black,
          body: SafeArea(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: wide ? 16 : 0),
              child: body,
            ),
          ),
        ),
      ),
    );
  }
}

class _SideArrow extends StatelessWidget {
  const _SideArrow({super.key, required this.icon, this.onTap});
  final IconData icon;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14),
    child: IconButton.filledTonal(
      onPressed: onTap,
      icon: Icon(icon, size: 30),
      style: IconButton.styleFrom(
        backgroundColor: Colors.white24,
        foregroundColor: Colors.white,
        disabledBackgroundColor: Colors.transparent,
        disabledForegroundColor: Colors.transparent,
      ),
    ),
  );
}

const _shade = [Shadow(blurRadius: 6, color: Color(0x99000000), offset: Offset(0, 1))];

/// One artist's stories, one after another.
class _RingPlayer extends ConsumerStatefulWidget {
  const _RingPlayer({
    super.key,
    required this.ring,
    required this.active,
    required this.muted,
    required this.canRemove,
    required this.reasons,
    required this.highlight,
    required this.onDone,
    required this.onBack,
    required this.onClose,
  });
  final StoryRing ring;
  final bool active, canRemove;
  final ValueNotifier<bool> muted;
  final List<StoryReason> reasons;
  final String highlight;
  final VoidCallback onDone, onBack, onClose;
  @override
  ConsumerState<_RingPlayer> createState() => _RingPlayerState();
}

class _RingPlayerState extends ConsumerState<_RingPlayer> with SingleTickerProviderStateMixin {
  late final List<StoryItem> _stories = [...widget.ring.stories];
  // from the first she has not seen (all seen: the first)
  late int _i = (() {
    final n = _stories.indexWhere((s) => !s.seen);
    return n < 0 ? 0 : n;
  })();
  late final AnimationController _clock = AnimationController(vsync: this, duration: kStoryPhotoTime)..addStatusListener(_clockDone);
  ClipPlayer? _player;
  int _session = 0;
  bool _failed = false;

  /// Held (a long press), or a sheet / dialog is open over it.
  bool _held = false, _covered = false;

  /// The photo's picture is in (or could not be): its clock may run.
  bool _pictureReady = false;
  final _focus = FocusNode(debugLabel: 'story viewer');

  StoryItem get _story => _stories[_i];
  bool get _paused => _held || _covered || !widget.active;

  @override
  void initState() {
    super.initState();
    widget.muted.addListener(_mutedChanged);
    if (widget.active && _stories.isNotEmpty) _show(_i);
  }

  @override
  void didUpdateWidget(_RingPlayer old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) {
      if (widget.active && _stories.isNotEmpty) {
        _show(_i);
      } else {
        _stop();
      }
    }
  }

  @override
  void dispose() {
    _session++;
    widget.muted.removeListener(_mutedChanged);
    _releasePlayer();
    _clock.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _mutedChanged() {
    _player?.setMuted(widget.muted.value);
    if (mounted) setState(() {});
  }

  void _releasePlayer() {
    final p = _player;
    _player = null;
    p?.removeListener(_videoTick);
    p?.dispose();
  }

  void _stop() {
    _session++;
    _clock.stop();
    _releasePlayer();
    if (mounted) setState(() {});
  }

  /// Shows story [i]: marks it seen, starts its clock (a photo: once its picture is in; a video: as it plays).
  Future<void> _show(int i) async {
    final session = ++_session;
    _releasePlayer();
    _clock
      ..stop()
      ..value = 0
      ..duration = kStoryPhotoTime;
    _failed = false;
    _pictureReady = false;
    _i = i;
    final s = _story;
    if (!s.seen && !s.mine) {
      _stories[i] = s.seenNow();
      unawaited(ref.read(storyServiceProvider).seen(s.id));
    }
    if (mounted) setState(() {});
    if (_paused) return;
    if (mounted) _focus.requestFocus();
    if (!s.isVideo) return; // a photo: its picture starts the clock (_pictureIn)
    try {
      final urls = [s.url];
      if (!mounted || session != _session) return;
      if (urls.isEmpty || urls.first.isEmpty) throw const ClipOpenException(ClipFailure.unknown);
      final p = await openClip(ref.read(clipPlayerFactoryProvider), urls);
      if (!mounted || session != _session) {
        p.dispose();
        return;
      }
      p.addListener(_videoTick);
      setState(() => _player = p);
      await p.setMuted(widget.muted.value);
      if (!_paused) await p.play();
    } catch (_) {
      if (!mounted || session != _session) return;
      // it cannot play here: its picture shows for a photo's time
      setState(() => _failed = _pictureReady = true);
      _startClock();
    }
  }

  void _videoTick() {
    final p = _player;
    if (p == null || !mounted || !p.isReady) return;
    final total = p.duration > const Duration(seconds: 60) ? const Duration(seconds: 60) : p.duration;
    if (total > Duration.zero) {
      _clock.value = (p.position.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
      if (p.position >= total - const Duration(milliseconds: 200) && (!p.isPlaying || p.position >= total)) {
        _next();
        return;
      }
    }
    setState(() {});
  }

  /// A photo's picture is in (or could not be): its 5 seconds start.
  void _pictureIn() {
    if (_story.isVideo && !_failed) return;
    if (_pictureReady) return;
    _pictureReady = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _startClock());
  }

  void _startClock() {
    if (!mounted || _paused || _clock.isAnimating || !_pictureReady) return;
    _clock.forward();
  }

  void _clockDone(AnimationStatus st) {
    if (st == AnimationStatus.completed && (!_story.isVideo || _failed)) _next();
  }

  void _next() {
    if (_i < _stories.length - 1) {
      _show(_i + 1);
    } else {
      _stop();
      widget.onDone();
    }
  }

  void _prev() {
    if (_i > 0) {
      _show(_i - 1);
    } else if (_clock.value > 0.15 || _story.isVideo) {
      _show(0); // the first one again
    } else {
      widget.onBack();
    }
  }

  /// Held / covered: everything waits; let go and it goes on.
  void _setHeld(bool held) {
    _held = held;
    _applyPause();
  }

  void _applyPause() {
    if (_paused) {
      _clock.stop();
      _player?.pause();
    } else {
      if (_player != null) {
        _player!.play();
      } else if (!_story.isVideo || _failed) {
        _startClock();
      }
    }
    if (mounted) setState(() {});
  }

  /// Opens something over it (a sheet, a dialog): it waits meanwhile.
  Future<T?> _over<T>(Future<T?> Function() open) async {
    _covered = true;
    _applyPause();
    try {
      return await open();
    } finally {
      if (mounted) {
        _covered = false;
        _applyPause();
      }
    }
  }

  /// This story leaves the ring (deleted / taken down): the next shows, or the ring is done.
  void _drop() {
    _stories.removeAt(_i);
    if (_stories.isEmpty) {
      _stop();
      widget.onDone();
      return;
    }
    _show(_i.clamp(0, _stories.length - 1));
  }

  Future<void> _delete() async {
    final yes = await _over(
      () => showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Delete this story?'),
          content: const Text('It is gone for everyone, and from your Highlights.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
            FilledButton(key: const Key('story_delete_yes'), onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
          ],
        ),
      ),
    );
    if (yes != true || !mounted) return;
    try {
      await ref.read(storyServiceProvider).delete(_story.id);
      if (mounted) _drop();
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    }
  }

  Future<void> _takeDown() async {
    final who = widget.ring.name.split(' ').first;
    final r = await _over(
      () => showDialog<({String reason, String note})>(
        context: context,
        builder: (_) => TakeDownDialog(reasons: widget.reasons, who: who),
      ),
    );
    if (r == null || !mounted) return;
    try {
      await ref.read(storyServiceProvider).remove(_story.id, reason: r.reason, note: r.note);
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text('Taken down — $who is told why.')));
      _drop();
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    }
  }

  Future<void> _seenBy() => _over(
    () => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => StoryViewersSheet(storyId: _story.id),
    ),
  );

  Future<void> _toHighlight() async {
    final said = await _over(
      () => showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (_) => AddToHighlightSheet(employeeId: widget.ring.employeeId, storyId: _story.id),
      ),
    );
    if (said != null && mounted) ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(said)));
  }

  KeyEventResult _key(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent || _stories.isEmpty) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.arrowRight) {
      _next();
    } else if (k == LogicalKeyboardKey.arrowLeft) {
      _prev();
    } else if (k == LogicalKeyboardKey.space) {
      _setHeld(!_held);
    } else if (k == LogicalKeyboardKey.escape) {
      widget.onClose();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    // every story of this ring is gone (deleted / taken down) — the viewer is moving on
    if (_stories.isEmpty) return const ColoredBox(color: Colors.black);
    final s = _story;
    final mine = widget.ring.mine || s.mine;
    final p = _player;
    final picture = s.isVideo ? s.poster : (s.url.isNotEmpty ? s.url : s.poster);
    final media = p != null && p.isReady && !_failed
        ? Center(
            child: AspectRatio(aspectRatio: p.aspectRatio, child: p.buildView()),
          )
        : picture.isEmpty
        ? const SizedBox.expand()
        : Image.network(
            picture,
            key: ValueKey('story_picture_${s.id}'),
            fit: BoxFit.contain,
            width: double.infinity,
            height: double.infinity,
            frameBuilder: (_, child, frame, sync) {
              if (frame != null || sync) _pictureIn();
              return child;
            },
            errorBuilder: (_, _, _) {
              _pictureIn();
              return const Center(child: Icon(Icons.broken_image_outlined, color: Colors.white38, size: 48));
            },
          );
    // a story with no picture at all: its clock starts by itself
    if (picture.isEmpty && (!s.isVideo || _failed)) _pictureIn();
    final waiting = s.isVideo && !_failed && (p == null || !p.isReady || p.isBuffering);
    final moreActions = [
      if (mine) ...[
        (key: 'story_add_highlight', icon: Icons.bookmark_add_outlined, label: 'Add to Highlight', run: _toHighlight),
        (key: 'story_delete', icon: Icons.delete_outline_rounded, label: 'Delete', run: _delete),
      ] else if (widget.canRemove)
        (key: 'story_take_down', icon: Icons.block_rounded, label: 'Take down…', run: _takeDown),
    ];

    return Focus(
      focusNode: _focus,
      autofocus: widget.active,
      onKeyEvent: _key,
      child: LayoutBuilder(
        builder: (context, box) => GestureDetector(
          key: Key('story_tap_${s.id}'),
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => d.localPosition.dx < box.maxWidth / 3 ? _prev() : _next(),
          onLongPressStart: (_) => _setHeld(true),
          onLongPressEnd: (_) => _setHeld(false),
          onLongPressCancel: () => _setHeld(false),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: Colors.black, child: media),
              if (waiting)
                const Center(
                  child: SizedBox(width: 34, height: 34, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white70)),
                ),
              // the top: bars, who and when, the actions
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x99000000), Color(0x00000000)],
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 10, 4, 18),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          key: const Key('story_bars'),
                          children: [
                            for (var k = 0; k < _stories.length; k++) ...[
                              if (k > 0) const SizedBox(width: 3),
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(2),
                                  child: AnimatedBuilder(
                                    animation: _clock,
                                    builder: (_, _) => LinearProgressIndicator(
                                      minHeight: 2.5,
                                      value: k < _i ? 1 : (k == _i ? _clock.value : 0),
                                      backgroundColor: Colors.white30,
                                      valueColor: const AlwaysStoppedAnimation(Colors.white),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            StoryAvatar(photo: widget.ring.photo, name: widget.ring.name, size: 34, ring: StoryRingLook.none),
                            const SizedBox(width: 9),
                            Flexible(
                              child: Text(
                                mine ? 'Your story' : widget.ring.name,
                                key: const Key('story_name'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14, shadows: _shade),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              widget.highlight.isNotEmpty ? widget.highlight : storyAge(s.at),
                              style: const TextStyle(color: Colors.white70, fontSize: 13, shadows: _shade),
                            ),
                            if (_held)
                              const Padding(
                                padding: EdgeInsets.only(left: 6),
                                child: Icon(Icons.pause_rounded, color: Colors.white70, size: 16),
                              ),
                            const Spacer(),
                            if (s.isVideo)
                              IconButton(
                                key: const Key('story_mute'),
                                tooltip: widget.muted.value ? 'Sound on' : 'Mute',
                                color: Colors.white,
                                onPressed: () => widget.muted.value = !widget.muted.value,
                                icon: Icon(widget.muted.value ? Icons.volume_off_rounded : Icons.volume_up_rounded),
                              ),
                            if (moreActions.isNotEmpty)
                              PopupMenuButton<int>(
                                key: const Key('story_more'),
                                tooltip: 'More',
                                iconColor: Colors.white,
                                onOpened: () {
                                  _covered = true;
                                  _applyPause();
                                },
                                onCanceled: () {
                                  _covered = false;
                                  _applyPause();
                                },
                                onSelected: (i) {
                                  _covered = false;
                                  moreActions[i].run();
                                },
                                itemBuilder: (_) => [
                                  for (final (i, a) in moreActions.indexed)
                                    PopupMenuItem(
                                      value: i,
                                      key: Key(a.key),
                                      child: Row(children: [Icon(a.icon, size: 20), const SizedBox(width: 10), Text(a.label)]),
                                    ),
                                ],
                              ),
                            IconButton(
                              key: const Key('story_close'),
                              tooltip: 'Close',
                              color: Colors.white,
                              onPressed: widget.onClose,
                              icon: const Icon(Icons.close_rounded),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // the bottom: a work's mark, the caption, and (hers) who saw it
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [Color(0x99000000), Color(0x00000000)],
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 28, 16, 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (s.caption.isNotEmpty)
                          Text(
                            s.caption,
                            key: const Key('story_caption'),
                            style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.3, shadows: _shade),
                          ),
                        if (_failed)
                          const Text(
                            'This video cannot play here just now.',
                            style: TextStyle(color: Colors.white70, fontSize: 12.5, shadows: _shade),
                          ),
                        if (mine) ...[
                          const SizedBox(height: 8),
                          TextButton.icon(
                            key: const Key('story_seen_by'),
                            onPressed: s.views > 0 ? _seenBy : null,
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white,
                              disabledForegroundColor: Colors.white70,
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                            ),
                            icon: const Icon(Icons.visibility_outlined, size: 18),
                            label: Text(s.views == 0 ? 'No one yet' : 'Seen by ${s.views}'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Taking a colleague's story down: why (she is told), and a note — needed for "Something else".
class TakeDownDialog extends StatefulWidget {
  const TakeDownDialog({super.key, required this.reasons, required this.who});
  final List<StoryReason> reasons;
  final String who;
  @override
  State<TakeDownDialog> createState() => _TakeDownDialogState();
}

class _TakeDownDialogState extends State<TakeDownDialog> {
  final _note = TextEditingController();
  String _reason = '';
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _done() {
    if (_reason.isEmpty) return setState(() => _error = 'Choose why.');
    if (_reason == 'other' && _note.text.trim().length < 3) return setState(() => _error = 'Say why it is taken down.');
    Navigator.pop(context, (reason: _reason, note: _note.text.trim()));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    key: const Key('story_take_down_dialog'),
    title: const Text('Take this story down?'),
    content: SizedBox(
      width: 420,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${widget.who} is told it was taken down, and why.', style: const TextStyle(fontSize: 12.5)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final r in widget.reasons)
                  ChoiceChip(
                    key: Key('story_reason_${r.key}'),
                    label: Text(r.label),
                    selected: _reason == r.key,
                    onSelected: (_) => setState(() {
                      _reason = r.key;
                      _error = null;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('story_take_down_note'),
              controller: _note,
              maxLength: 300,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: _reason == 'other' ? 'Why (needed)' : 'A note for her (optional)',
                border: const OutlineInputBorder(),
                isDense: true,
                errorText: _error,
              ),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(
        key: const Key('story_take_down_yes'),
        style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB91C1C)),
        onPressed: _done,
        child: const Text('Take down'),
      ),
    ],
  );
}

/// Who saw her story, the latest first.
class StoryViewersSheet extends ConsumerWidget {
  const StoryViewersSheet({super.key, required this.storyId});
  final String storyId;
  @override
  Widget build(BuildContext context, WidgetRef ref) => FutureBuilder(
    future: ref.read(storyServiceProvider).viewers(storyId),
    builder: (context, snap) {
      if (snap.hasError) {
        return Padding(
          padding: const EdgeInsets.all(16),
          child: AppErrorView(error: snap.error!),
        );
      }
      final d = snap.data;
      if (d == null) {
        return const Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.6),
        child: ListView(
          key: const Key('story_viewers'),
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          children: [
            Text('Seen by ${d.count}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            for (final v in d.viewers)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: StoryAvatar(photo: v.photo, name: v.name, size: 38, ring: StoryRingLook.none),
                title: Text(v.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                trailing: Text(storyAge(v.at), style: TextStyle(color: Theme.of(context).hintColor)),
              ),
          ],
        ),
      );
    },
  );
}
