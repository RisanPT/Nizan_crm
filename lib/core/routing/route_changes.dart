import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Keeps the routes of the app's ROOT navigator in view and says when they change.
///
/// Screens live in a nested navigator (the ShellRoute's), but dialogs, sheets and the full-screen video player open on the root one, so
/// `ModalRoute.isCurrentOf` inside a screen never learns it was covered. Something that must stop when it is covered (an autoplaying
/// preview) asks [covers] instead.
class RootRouteWatch extends NavigatorObserver with ChangeNotifier {
  final _stack = <Route<dynamic>>[];

  /// The route on top of the root navigator (null before the first one, or once its navigator is gone).
  Route<dynamic>? get top => navigator == null || _stack.isEmpty ? null : _stack.last;

  /// Is something on the root navigator covering [context]: its top route is a page or dialog that [context] is not inside?
  bool covers(BuildContext context) {
    final t = top;
    if (t is! ModalRoute) return false;
    final sub = t.subtreeContext;
    // pushed this frame, not built yet: it is not [context]'s own
    if (sub == null) return true;
    var inside = false;
    context.visitAncestorElements((e) {
      if (identical(e, sub)) {
        inside = true;
        return false;
      }
      return true;
    });
    return !inside;
  }

  void _changed() => notifyListeners();

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.add(route);
    _changed();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.remove(route);
    _changed();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.remove(route);
    _changed();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final i = oldRoute == null ? -1 : _stack.indexOf(oldRoute);
    if (newRoute != null) {
      if (i >= 0) {
        _stack[i] = newRoute;
      } else {
        _stack.add(newRoute);
      }
    } else if (i >= 0) {
      _stack.removeAt(i);
    }
    _changed();
  }
}

/// The app's one [RootRouteWatch] — handed to GoRouter as an observer of its root navigator.
final rootRouteWatchProvider = Provider<RootRouteWatch>((ref) {
  final w = RootRouteWatch();
  ref.onDispose(w.dispose);
  return w;
});
