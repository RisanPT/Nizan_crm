// Pull-to-refresh on EVERY page of the phone app (2026-12-16).
//
// MainLayout wraps the shell's pages in [AppPullToRefresh]. Pulling down at the top of a page's main list reloads what
// the page shows: every async provider that is alive (FutureProvider / AsyncNotifier — the data screens watch) is
// invalidated. Riverpod re-runs only the ones a visible widget watches (hidden pages wait until they are shown again),
// and the spinner stays until those have answered (20 s at most). Filters, tabs, typed text and drafts live in plain
// Notifier / StateProvider / State and are NOT touched.
//
// A page with its own RefreshIndicator keeps it: this one stands aside for any list under another indicator.
// Not pulled: sideways and reversed lists (chat), small inner lists, bottom sheets, dialogs and menus, text fields,
// mouse and trackpad drags. Live streams (notifications, chat and mail counts) stay as they are.
//
// Short pages can be pulled too: inside the shell, a page's outermost top-to-bottom list may always be dragged
// (AlwaysScrollableScrollPhysics). Inner lists, text fields, sheets and menus keep their usual physics.
//
// Pages with nothing to scroll can be pulled as well — an empty list's message, an error, a fixed header (2026-12-16):
// a downward finger drag that nothing on the page takes (no list, map, zoomable picture or slider under the finger)
// moves the same spinner. It waits longer before it takes a drag (_kPullSlop) than lists, maps and pictures do, so they
// keep theirs. Not while a sheet, dialog or menu is open over the page, and never with a mouse.

import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show PlatformViewRenderBox, RenderDarwinPlatformView;
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;

/// The one observer main.dart's ProviderScope registers.
final pullRefreshObserver = PullRefreshObserver();

/// Knows every async provider that is alive, so a pull can reload them. Keeps only whether each is loading, not its data.
final class PullRefreshObserver extends ProviderObserver {
  final Map<ProviderContainer, Map<ProviderBase<Object?>, bool>> _alive = {};
  final List<Set<(ProviderContainer, ProviderBase<Object?>)>> _recording = [];
  Completer<void>? _tick;

  /// Data a screen shows (a future or an async notifier); not live streams, not plain state.
  static bool _reloadable(ProviderBase<Object?> provider, Object? value) => value is AsyncValue && provider is! StreamProvider;

  @visibleForTesting
  int aliveIn(ProviderContainer container) => _alive[container]?.length ?? 0;

  /// Still waiting for its answer (an error is an answer too — Riverpod may go on retrying it on its own).
  static bool _loading(Object? value) => value is AsyncValue && value.isLoading && !value.hasError;

  void _changed() {
    final t = _tick;
    _tick = null;
    if (t != null && !t.isCompleted) t.complete();
  }

  @override
  void didAddProvider(ProviderObserverContext context, Object? value) {
    if (!_reloadable(context.provider, value)) return;
    (_alive[context.container] ??= {})[context.provider] = _loading(value);
  }

  @override
  void didUpdateProvider(ProviderObserverContext context, Object? previousValue, Object? newValue) {
    final known = _alive[context.container];
    if (known == null || !known.containsKey(context.provider)) return;
    known[context.provider] = _loading(newValue);
    for (final r in _recording) {
      r.add((context.container, context.provider));
    }
    _changed();
  }

  /// Called on every rebuild as well as when the provider goes: forget it only if it is really gone.
  @override
  void didDisposeProvider(ProviderObserverContext context) {
    final container = context.container;
    final provider = context.provider;
    if (!(_alive[container]?.containsKey(provider) ?? false)) return;
    scheduleMicrotask(() {
      bool gone;
      try {
        gone = !container.exists(provider);
      } catch (_) {
        gone = true; // its container was disposed
      }
      if (!gone) return;
      final known = _alive[container];
      known?.remove(provider);
      if (known != null && known.isEmpty) _alive.remove(container);
      _changed();
    });
  }

  bool _isLoading((ProviderContainer, ProviderBase<Object?>) key) => _alive[key.$1]?[key.$2] ?? false;

  /// Reloads every async provider that is alive; waits until the ones Riverpod re-ran — those a visible widget
  /// watches — have answered. Returns how many were reloaded.
  Future<int> reload({Duration timeout = const Duration(seconds: 20)}) async {
    final targets = [
      for (final e in _alive.entries)
        for (final p in e.value.keys) (e.key, p),
    ];
    final rerun = <(ProviderContainer, ProviderBase<Object?>)>{};
    _recording.add(rerun);
    try {
      for (final (c, p) in targets) {
        try {
          c.invalidate(p);
        } catch (_) {
          // a provider that cannot be reloaded keeps what it has
        }
      }
      // Riverpod re-runs the watched ones with the next frame
      await SchedulerBinding.instance.endOfFrame;
      final end = DateTime.now().add(timeout);
      while (rerun.any(_isLoading)) {
        final left = end.difference(DateTime.now());
        if (left <= Duration.zero) break;
        try {
          await (_tick ??= Completer<void>()).future.timeout(left);
        } on TimeoutException {
          break;
        }
      }
    } finally {
      _recording.remove(rerun);
    }
    return targets.length;
  }
}

/// A scroll view that belongs to the page itself: not a text field, a bottom sheet, a dialog, a menu or a popup route.
bool _onPage(BuildContext ctx) {
  if (ctx.findAncestorWidgetOfExactType<EditableText>() != null) return false;
  if (ctx.findAncestorWidgetOfExactType<BottomSheet>() != null) return false;
  if (ctx.findAncestorWidgetOfExactType<Dialog>() != null) return false;
  if (ctx.findAncestorWidgetOfExactType<MenuAnchor>() != null) return false;
  final route = ModalRoute.of(ctx);
  return route == null || route is PageRoute;
}

/// Inside the shell: a page's outermost top-to-bottom list can always be dragged, so a short page can be pulled too.
class PullScrollBehavior extends MaterialScrollBehavior {
  const PullScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    final base = super.getScrollPhysics(context);
    final w = context.widget;
    if (w is! Scrollable || w.axisDirection != AxisDirection.down || !_onPage(context)) return base;
    // an inner list (shrink-wrapped, in a card…) keeps letting the page scroll
    for (var a = context.findAncestorStateOfType<ScrollableState>(); a != null; a = a.context.findAncestorStateOfType<ScrollableState>()) {
      if (axisDirectionToAxis(a.widget.axisDirection) == Axis.vertical) return base;
    }
    return AlwaysScrollableScrollPhysics(parent: base);
  }
}

/// How far a finger moves on a part of the page that does not scroll before the pull takes it: further than lists (one
/// touch slop) and maps / zoomable pictures (two) need, so they keep their drags.
const double _kPullSlop = kTouchSlop * 3;

/// Takes a touch drag on a part of the page nothing else wants, if [allowed] says the finger came down on the page.
class _PullDrag extends VerticalDragGestureRecognizer {
  _PullDrag({required this.allowed, super.debugOwner})
    : super(supportedDevices: const {PointerDeviceKind.touch, PointerDeviceKind.stylus, PointerDeviceKind.invertedStylus});

  final bool Function(PointerDownEvent event) allowed;

  @override
  bool isPointerAllowed(PointerEvent event) => super.isPointerAllowed(event) && (event is! PointerDownEvent || allowed(event));
}

/// Pull down at the top of a page to reload what it shows. See the top of this file.
class AppPullToRefresh extends StatefulWidget {
  final Widget child;

  /// Off: the [child] as it is (desktop).
  final bool enabled;

  /// Tests pass their own; the app uses [pullRefreshObserver].
  final PullRefreshObserver? observer;

  const AppPullToRefresh({super.key, required this.child, this.enabled = true, this.observer});

  @override
  State<AppPullToRefresh> createState() => _AppPullToRefreshState();
}

class _AppPullToRefreshState extends State<AppPullToRefresh> {
  final _indicator = GlobalKey<RefreshIndicatorState>();
  final _mine = Expando<bool>('pullToRefreshMine');

  /// Where the spinner comes down: the top of the list being pulled (below the page's own bar or tabs).
  double _edge = 0;

  bool _isMine(BuildContext ctx) =>
      // the page has its own RefreshIndicator for this list: that one does it
      identical(ctx.findAncestorStateOfType<RefreshIndicatorState>(), _indicator.currentState) && _onPage(ctx);

  bool _accepts(ScrollNotification n) {
    if (n.metrics.axisDirection != AxisDirection.down) return false;
    final ctx = n.context;
    if (ctx == null) return false;
    if (n is ScrollStartNotification) {
      final kind = n.dragDetails?.kind;
      if (kind == PointerDeviceKind.mouse || kind == PointerDeviceKind.trackpad) return false;
    }
    if (!(_mine[ctx] ??= _isMine(ctx))) return false;
    // a small inner list (a card's, a menu's) is not the page. The page's height is read from its constraints: a list
    // whose length changes during layout sends its start notification then, when reading a size is not allowed.
    final box = context.findRenderObject();
    final pageHeight = box is RenderBox && box.hasSize ? box.constraints.maxHeight : double.infinity;
    if (pageHeight.isFinite && n.metrics.viewportDimension < pageHeight * 0.4) return false;
    if (n is ScrollStartNotification) {
      if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
        // sent during layout (a list whose length changed): measure once the frame is laid out
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (mounted && ctx.mounted) _placeSpinner(ctx);
        });
      } else {
        _placeSpinner(ctx);
      }
    }
    return true;
  }

  void _placeSpinner(BuildContext list) {
    final me = context.findRenderObject();
    final it = list.findRenderObject();
    if (me is! RenderBox || it is! RenderBox || !me.attached || !it.attached || !me.hasSize) return;
    final top = it.localToGlobal(Offset.zero, ancestor: me).dy.clamp(0.0, me.size.height).toDouble();
    if ((top - _edge).abs() < 1) return;
    _edge = top;
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
  }

  Future<void> _reload() => (widget.observer ?? pullRefreshObserver).reload();

  // ── A pull on a part of the page that does not scroll ──────────────────────────────────────────────────────────────

  /// Just under the spinner, around the pages: the pull's notifications come from here.
  BuildContext? _page;
  NavigatorState? _navigator;
  DragStartDetails? _start;
  bool _pulling = false;

  /// The finger came down on the page itself: not on a map or web page, and no sheet, dialog or menu is open over it.
  bool _allowed(PointerDownEvent event) {
    if (!mounted) return false;
    final hit = HitTestResult();
    WidgetsBinding.instance.hitTestInView(hit, event.position, event.viewId);
    for (final entry in hit.path) {
      if (entry.target is PlatformViewRenderBox || entry.target is RenderDarwinPlatformView) return false;
    }
    final nav = _pagesNavigator();
    if (nav == null) return true;
    Route<dynamic>? top;
    // looks at the top route only: answering true at once pops nothing
    nav.popUntil((route) {
      top = route;
      return true;
    });
    return top == null || top is PageRoute;
  }

  /// The navigator the pages are on (the shell's): the first one under the spinner.
  NavigatorState? _pagesNavigator() {
    if (_navigator?.mounted ?? false) return _navigator;
    NavigatorState? found;
    void visit(Element e) {
      if (found != null) return;
      if (e is StatefulElement && e.state is NavigatorState) {
        found = e.state as NavigatorState;
        return;
      }
      e.visitChildren(visit);
    }

    _page?.visitChildElements(visit);
    return _navigator = found;
  }

  ScrollMetrics? _pageMetrics(BuildContext page) {
    final box = page.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return FixedScrollMetrics(
      minScrollExtent: 0,
      maxScrollExtent: 0,
      pixels: 0,
      viewportDimension: box.size.height,
      axisDirection: AxisDirection.down,
      devicePixelRatio: MediaQuery.maybeDevicePixelRatioOf(page) ?? 1,
    );
  }

  void _dragStart(DragStartDetails d) {
    _start = d;
    _pulling = false;
  }

  /// Tells the spinner as if the page had been pulled past its top. Only a downward drag: one that goes up first is left.
  void _dragUpdate(DragUpdateDetails d) {
    final page = _page;
    final start = _start;
    if (page == null || !page.mounted || start == null) return;
    final metrics = _pageMetrics(page);
    if (metrics == null) return;
    if (_pulling) {
      OverscrollNotification(metrics: metrics, context: page, dragDetails: d, overscroll: -d.delta.dy).dispatch(page);
      return;
    }
    // decided on the whole way the finger has gone (a first move can be nothing, or a tremble)
    final moved = d.globalPosition.dy - start.globalPosition.dy;
    if (moved < -kTouchSlop) {
      _start = null;
      return;
    }
    if (moved <= 0) return;
    _pulling = true;
    ScrollStartNotification(metrics: metrics, context: page, dragDetails: start).dispatch(page);
    OverscrollNotification(metrics: metrics, context: page, dragDetails: d, overscroll: -moved).dispatch(page);
  }

  void _dragEnd([DragEndDetails? d]) {
    final page = _page;
    if (_pulling && page != null && page.mounted) {
      final metrics = _pageMetrics(page);
      if (metrics != null) ScrollEndNotification(metrics: metrics, context: page, dragDetails: d).dispatch(page);
    }
    _pulling = false;
    _start = null;
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return ScrollConfiguration(
      behavior: const PullScrollBehavior(),
      // a pull on a part that does not scroll is for the spinner only, not the page's bars or the help tab
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) => _page != null && identical(n.context, _page),
        child: RefreshIndicator(
          key: _indicator,
          edgeOffset: _edge,
          notificationPredicate: _accepts,
          onRefresh: _reload,
          child: Builder(
            builder: (page) {
              _page = page;
              return RawGestureDetector(
                behavior: HitTestBehavior.translucent,
                gestures: {
                  _PullDrag: GestureRecognizerFactoryWithHandlers<_PullDrag>(() => _PullDrag(allowed: _allowed, debugOwner: this), (r) {
                    r
                      ..gestureSettings = const DeviceGestureSettings(touchSlop: _kPullSlop)
                      ..dragStartBehavior = DragStartBehavior.down
                      ..onStart = _dragStart
                      ..onUpdate = _dragUpdate
                      ..onEnd = _dragEnd
                      ..onCancel = _dragEnd;
                  }),
                },
                child: widget.child,
              );
            },
          ),
        ),
      ),
    );
  }
}
