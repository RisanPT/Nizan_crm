import 'package:flutter/material.dart';

import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/core/utils/responsive_builder.dart';

/// Content wider than the screen (a table), scrolled sideways.
///
/// On a phone, while the content goes on past the right edge, that edge fades out and a "Swipe for more →" line shows under it,
/// so the columns off screen (often the totals or the actions) are not missed. Once scrolled to the end, both go.
/// On tablets and desktop it is just the sideways scroll, as before.
class SideScrollHint extends StatefulWidget {
  const SideScrollHint({super.key, required this.child, this.fadeColor});

  final Widget child;

  /// The colour behind the content, which the right edge fades into (default: the theme's surface, the colour of cards).
  final Color? fadeColor;

  static const hintText = 'Swipe for more →';

  @override
  State<SideScrollHint> createState() => _SideScrollHintState();
}

class _SideScrollHintState extends State<SideScrollHint> {
  final _controller = ScrollController();
  bool _more = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _onMetrics(ScrollMetricsNotification n) {
    _update(n.metrics);
    return false;
  }

  bool _onScroll(ScrollNotification n) {
    _update(n.metrics);
    return false;
  }

  void _update(ScrollMetrics m) {
    if (m.axis != Axis.horizontal) return;
    final more = m.extentAfter > 1;
    if (more != _more) setState(() => _more = more);
  }

  @override
  Widget build(BuildContext context) {
    final scroll = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      controller: _controller,
      child: widget.child,
    );
    if (!context.isPhone) return scroll;
    final fade = widget.fadeColor ?? Theme.of(context).colorScheme.surface;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NotificationListener<ScrollMetricsNotification>(
          onNotification: _onMetrics,
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: Stack(
              children: [
                scroll,
                if (_more)
                  Positioned(
                    top: 0,
                    right: 0,
                    bottom: 0,
                    width: 28,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [fade.withValues(alpha: 0), fade],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (_more)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              SideScrollHint.hintText,
              textAlign: TextAlign.end,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                // the app's muted text; Material's when the app theme is not there (a widget test)
                color:
                    Theme.of(context).extension<CrmTheme>()?.textSecondary ??
                    Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}
