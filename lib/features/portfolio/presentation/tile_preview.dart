import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nizan_crm/core/routing/route_changes.dart';
import 'package:nizan_crm/features/marketing/presentation/media/card_preview.dart' show CardPreviewPool, cardPreviewPoolProvider, kPreviewLength, previewGranted;
import 'package:nizan_crm/features/marketing/presentation/media/clip_player.dart';
import 'package:nizan_crm/features/marketing/presentation/media/gallery_prefs.dart' show GalleryAutoplay;
import 'package:nizan_crm/features/marketing/presentation/media/media_stream.dart' show mediaStreamAddress;
import 'package:nizan_crm/features/portfolio/presentation/reel_style.dart';
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';

// AUTOPLAY PREVIEWS in the Artist Gallery and the artists' portfolios (My Works, Other Artists, a work's sheet): a Dropbox video's tile
// plays a short, muted, looping preview over its picture — like the Marketing Gallery's (card_preview.dart), with the same limits:
//   • only a tile that is actually on screen (at least half of it), on the screen in front (a dialog over the grid stops it),
//   • at most [kMaxCardPreviews] play at once in the whole app — the first that came on screen; the rest wait for a free place,
//   • only the first [kPreviewLength] of the video loops, so a 30-minute film is never streamed whole,
//   • always muted (a browser only lets a video start by itself when it is muted). Tapping the tile opens it: the full video, with sound.
// Instagram posts stay pictures (the app has no file to play for them). It is ON until a person switches it off for themselves.

/// "Autoplay" for the Artist Gallery and the portfolios — each person's own, remembered on this device, ON to begin with (the Marketing
/// Gallery keeps its own setting, off to begin with).
final portfolioAutoplayProvider = NotifierProvider<GalleryAutoplay, bool>(() => GalleryAutoplay(key: 'portfolio.autoplay', initial: true));

/// The works a person saved (the bookmark): her own list, kept on this device.
class SavedWorks extends Notifier<Set<String>> {
  static const _key = 'portfolio.saved';

  @override
  Set<String> build() {
    _load();
    return const {};
  }

  Future<void> _load() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getStringList(_key);
      if (saved != null && ref.mounted) state = {...saved};
    } catch (_) {
      // storage unavailable (a private window): the list just does not last
    }
  }

  /// Saves [id], or takes it off the list when it is on it.
  Future<void> toggle(String id) async {
    final next = {...state};
    if (!next.remove(id)) next.add(id);
    state = next;
    try {
      await (await SharedPreferences.getInstance()).setStringList(_key, next.toList());
    } catch (_) {}
  }
}

final savedWorksProvider = NotifierProvider<SavedWorks, Set<String>>(SavedWorks.new);

/// How long the addresses a work plays from are kept before asking the server again (its links last hours).
const kPreviewSourcesKeep = Duration(minutes: 20);

/// Where a Dropbox video plays from, best first (straight from Dropbox, then through our server) — asked once per work and kept
/// [kPreviewSourcesKeep], so a tile scrolled off and back on screen does not ask again. A photo has none.
class PreviewSources {
  PreviewSources(this._svc, {DateTime Function()? now}) : _now = now ?? DateTime.now;
  final PortfolioService _svc;
  final DateTime Function() _now;
  final _kept = <String, ({DateTime at, Future<List<String>> urls})>{};
  static const _maxKept = 200;

  Future<List<String>> of(String id) {
    final now = _now();
    final hit = _kept[id];
    if (hit != null && now.difference(hit.at) < kPreviewSourcesKeep) return hit.urls;
    final urls = _ask(id);
    _kept.remove(id);
    _kept[id] = (at: now, urls: urls);
    if (_kept.length > _maxKept) _kept.remove(_kept.keys.first);
    // a failed ask is not kept: the next tile that wants it asks again
    urls.then((_) {}, onError: (Object _) {
      if (identical(_kept[id]?.urls, urls)) _kept.remove(id);
    });
    return urls;
  }

  Future<List<String>> _ask(String id) async {
    final m = await _svc.itemMedia(id);
    if (!m.isVideo) return const [];
    return [if (m.directUrl.isNotEmpty) m.directUrl, if (m.stream.isNotEmpty) mediaStreamAddress(_svc.apiBase, m.stream)];
  }
}

final previewSourcesProvider = Provider<PreviewSources>((ref) => PreviewSources(ref.watch(portfolioServiceProvider)));

/// The muted looping preview of the Dropbox video [itemId], laid over its tile's picture (nothing until it plays). Taps pass through to
/// the tile.
class TilePreview extends ConsumerStatefulWidget {
  const TilePreview({super.key, required this.itemId});
  final String itemId;

  @override
  ConsumerState<TilePreview> createState() => _TilePreviewState();
}

class _TilePreviewState extends ConsumerState<TilePreview> {
  late final CardPreviewPool _pool;
  late final RootRouteWatch _rootRoutes;
  ScrollPosition? _position;
  bool _routeCurrent = true;

  /// A dialog or the video player opened on the app's root navigator covers it (its own screen sits in a nested one).
  bool _rootCovered = false;
  bool _onScreen = false;
  ClipPlayer? _player;
  bool _live = false;

  /// It has moved past its first frame: only then does it cover the picture (no black box while it opens).
  bool _framed = false;
  bool _failed = false;
  bool _opening = false;
  int _session = 0;

  /// Its place in the app-wide pool (shared with the Marketing Gallery's cards, so the limit holds across both). Each tile has its own —
  /// the same work can be on two tiles at once (the grid, and the dialog opened over it).
  static int _tiles = 0;
  final int _tile = _tiles++;
  String _poolIdOf(String itemId) => 'portfolio:$itemId#$_tile';
  String get _poolId => _poolIdOf(widget.itemId);

  @override
  void initState() {
    super.initState();
    _pool = ref.read(cardPreviewPoolProvider.notifier);
    _rootRoutes = ref.read(rootRouteWatchProvider)..addListener(_rootChanged);
  }

  /// The root navigator changed (it may change mid-build): look again once the frame is laid out.
  void _rootChanged() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _rootCovered = _rootRoutes.covers(context);
      _check();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final p = Scrollable.maybeOf(context)?.position;
    if (p != _position) {
      _position?.removeListener(_check);
      _position = p;
      _position?.addListener(_check);
    }
    // rebuilt when a dialog opens over this screen or closes again
    _routeCurrent = ModalRoute.isCurrentOf(context) ?? true;
    _rootChanged();
  }

  @override
  void didUpdateWidget(covariant TilePreview old) {
    super.didUpdateWidget(old);
    if (old.itemId != widget.itemId) {
      // the same tile now shows another work: let go of the old one's place and start over
      _pool.drop(_poolIdOf(old.itemId));
      _onScreen = false;
      _stop();
      _failed = false;
    }
    _afterFrame();
  }

  @override
  void dispose() {
    _position?.removeListener(_check);
    _rootRoutes.removeListener(_rootChanged);
    _session++;
    _disposePlayer();
    final pool = _pool;
    final id = _poolId;
    // letting go of the place changes provider state: not while the tree is being torn down
    scheduleMicrotask(() {
      try {
        pool.drop(id);
      } catch (_) {
        // the container is already gone
      }
    });
    super.dispose();
  }

  void _afterFrame() => WidgetsBinding.instance.addPostFrameCallback((_) => _check());

  /// Should this tile want to play: Autoplay on, the screen in front, and at least half of it inside the area it scrolls in?
  void _check() {
    if (!mounted) return;
    var visible = false;
    if (!_failed && _routeCurrent && !_rootCovered && ref.read(portfolioAutoplayProvider)) {
      final box = context.findRenderObject();
      if (box is RenderBox && box.attached && box.hasSize && box.size.height > 0) {
        final scroller = Scrollable.maybeOf(context)?.context.findRenderObject();
        final view = scroller is RenderBox && scroller.attached && scroller.hasSize ? scroller.localToGlobal(Offset.zero) & scroller.size : Offset.zero & MediaQuery.sizeOf(context);
        final mine = box.localToGlobal(Offset.zero) & box.size;
        final seen = mine.intersect(view);
        visible = !seen.isEmpty && seen.height >= mine.height * 0.5;
      }
    }
    _setOnScreen(visible);
  }

  void _setOnScreen(bool v) {
    if (v == _onScreen) return;
    _onScreen = v;
    if (v) {
      _pool.want(_poolId);
    } else {
      _pool.drop(_poolId);
    }
  }

  Future<void> _start() async {
    if (_player != null || _opening || _failed || !mounted) return;
    final session = ++_session;
    _opening = true;
    ClipPlayer? p;
    try {
      final urls = await ref.read(previewSourcesProvider).of(widget.itemId);
      if (!mounted || session != _session) return; // stopped while it was asking
      if (urls.isEmpty) throw const ClipOpenException(ClipFailure.unknown);
      p = await openClip(ref.read(clipPlayerFactoryProvider), urls);
      if (!mounted || session != _session) {
        p.dispose(); // stopped while it was opening
        return;
      }
      await p.setMuted(true);
      await p.setLooping(true);
      if (!mounted || session != _session) {
        p.dispose();
        return;
      }
      _player = p;
      p.addListener(_tick);
      await p.play();
      if (mounted && session == _session) setState(() => _live = true);
    } catch (_) {
      // it will not play here (no player on this platform, Dropbox refused, a photo): the tile stays a picture and gives its place away
      if (_player == null) p?.dispose();
      if (session == _session) {
        _disposePlayer();
        _failed = true;
        _framed = false;
        _setOnScreen(false);
        if (mounted && _live) setState(() => _live = false);
      }
    } finally {
      if (session == _session) _opening = false;
    }
  }

  /// A preview only loops its first seconds; it shows once it has started moving.
  void _tick() {
    final p = _player;
    if (p == null) return;
    if (!_framed && p.position > Duration.zero && mounted) setState(() => _framed = true);
    if (p.position >= kPreviewLength) p.seekTo(Duration.zero);
  }

  void _stop() {
    _session++;
    _opening = false;
    _disposePlayer();
    if (_live) {
      _live = false;
      _framed = false;
      if (mounted) setState(() {});
    }
  }

  void _disposePlayer() {
    final p = _player;
    _player = null;
    p?.removeListener(_tick);
    p?.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final id = _poolId;
    ref.listen<bool>(portfolioAutoplayProvider, (_, on) {
      if (on) {
        _afterFrame();
      } else {
        _setOnScreen(false);
        _stop();
      }
    });
    ref.listen<bool>(cardPreviewPoolProvider.select((s) => previewGranted(s, id)), (_, granted) {
      if (granted) {
        _start();
      } else {
        _stop();
      }
    });
    final p = _player;
    if (!_live || p == null || !p.isReady) return const SizedBox.shrink();
    // faded in over the picture once it moves (kept a hair above 0 until then: a web video that is not drawn at all may never start)
    return IgnorePointer(
      child: AnimatedOpacity(
        key: Key('tile_preview_${widget.itemId}'),
        opacity: _framed ? 1 : 0.01,
        duration: const Duration(milliseconds: 280),
        child: FittedBox(fit: BoxFit.cover, clipBehavior: Clip.hardEdge, child: SizedBox(width: 160 * p.aspectRatio, height: 160, child: p.buildView())),
      ),
    );
  }
}

/// The Autoplay switch of the Artist Gallery and the portfolios — each person's own: a pill, green while on.
class PortfolioAutoplayToggle extends ConsumerWidget {
  const PortfolioAutoplayToggle({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(portfolioAutoplayProvider);
    final fg = on ? Reel.green : Reel.soft;
    return Tooltip(
      message: 'Videos play as short muted previews: only the ones on screen, 3 at a time, the first 8 seconds. Tap one to watch it all with sound — and the next one follows when it ends. Your own setting, on this device.',
      child: Semantics(
        toggled: on,
        child: Material(
          key: const Key('portfolio_autoplay'),
          color: on ? Reel.greenWash : Reel.pill,
          shape: StadiumBorder(side: BorderSide(color: on ? const Color(0x4D10B981) : Colors.transparent)),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: () => ref.read(portfolioAutoplayProvider.notifier).set(!on),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(11, 7, 14, 7),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(on ? Icons.play_circle_outline_rounded : Icons.pause_circle_outline_rounded, size: 17, color: fg),
                const SizedBox(width: 6),
                Text(on ? 'Autoplay on' : 'Autoplay off', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: fg)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
