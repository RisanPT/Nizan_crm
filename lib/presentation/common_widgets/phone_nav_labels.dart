import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The phone bottom bar with its labels on one line. Each tab gets an equal share of the bar's width; when the user's
/// text size would make a label wider than its share ("Booking / s", "Competit / ors" on a 320 px phone at 1.3× text),
/// the bar's text is made only as much smaller as the widest label needs, never below the normal size. When the labels
/// fit (every role at 360 px, at any text size up to PhoneFrame's 1.3×) the bar is exactly as before.
class PhoneNavLabelsFit extends StatelessWidget {
  const PhoneNavLabelsFit({super.key, required this.bar});

  final NavigationBar bar;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          final labels = [for (final d in bar.destinations) if (d is NavigationDestination) d.label];
          if (labels.isEmpty || !box.hasBoundedWidth) return bar;
          // the selected (bold) style, on the inherited text style as the label's Text gets it (its font): the
          // widest a label is drawn
          final style = DefaultTextStyle.of(context).style.merge(
                NavigationBarTheme.of(context).labelTextStyle?.resolve({WidgetState.selected}) ??
                    Theme.of(context).textTheme.labelMedium,
              );
          var widest = 0.0;
          for (final label in labels) {
            final painter = TextPainter(
              text: TextSpan(text: label, style: style),
              textDirection: Directionality.of(context),
              maxLines: 1,
            )..layout();
            widest = math.max(widest, painter.width);
            painter.dispose();
          }
          final slot = box.maxWidth / bar.destinations.length; // a label's room: its tab's share (no side padding)
          if (widest <= 0 || MediaQuery.textScalerOf(context).scale(widest) <= slot) return bar;
          return MediaQuery.withClampedTextScaling(maxScaleFactor: math.max(1, slot / widest), child: bar);
        },
      );
}
