import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// The CRM report's look, in the app's own Team N brand (core/theme/app_theme.dart): the burgundy for Nizan, buttons, bars and the header
// band; the brand gold for Team; the warm ground, white cards and hairlines; Plus Jakarta Sans. The report's chart rules stay: bars for
// counts and comparisons, rings for completion, stars for rating — always the number beside the graphic.

class RC {
  static const nizan = Color(0xFF601A29); // the brand burgundy
  static const primary = Color(0xFF601A29);
  static const team = Color(0xFFC9A66B); // the brand gold
  static const panel = Color(0xFFF2EDE4);
  static const card = Colors.white;
  static const bg = Color(0xFFF5F3EF);
  static const border = Color(0xFFECE6DE);
  static const ink = Color(0xFF1C1A19);
  static const muted = Color(0xFF8C837B);
  static const dark = Color(0xFF3E111B); // the sidebar's deep burgundy
  static const upcoming = Color(0xFF8F2E43); // the lighter burgundy
  static const soft = Color(0xFFF6E9EC); // a light burgundy tint
  static const red = Color(0xFFB23B3B);
  static const green = Color(0xFF2E7D4F);
  static const warn = Color(0xFFA9781B);
  static const warnSoft = Color(0xFFFBF3E2);
}

TextStyle rcText(double size, {FontWeight weight = FontWeight.w500, Color color = RC.ink, double? height}) =>
    GoogleFonts.plusJakartaSans(fontSize: size, fontWeight: weight, color: color, height: height);

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "23 Nov" (or "23 Nov 2026"); '' → '—'.
String rcDay(String d, {bool year = false}) {
  final t = DateTime.tryParse(d);
  if (t == null) return '—';
  return '${t.day.toString().padLeft(2, '0')} ${_months[t.month - 1]}${year ? ' ${t.year}' : ''}';
}

/// A white report card with its numbered title.
class RcCard extends StatelessWidget {
  final String? title;
  final Widget? trailing;
  final Widget child;
  final EdgeInsets padding;
  const RcCard({super.key, this.title, this.trailing, required this.child, this.padding = const EdgeInsets.all(16)});

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: RC.card,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: RC.border),
    ),
    padding: padding,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(title!, style: rcText(15, weight: FontWeight.w700)),
                ),
                ?trailing,
              ],
            ),
          ),
        child,
      ],
    ),
  );
}

/// A rounded bar: [fraction] of [color] over the panel track.
class RcBar extends StatelessWidget {
  final double fraction;
  final Color color;
  final double height;
  final Color track;
  const RcBar({super.key, required this.fraction, this.color = RC.primary, this.height = 12, this.track = RC.panel});

  @override
  // no LayoutBuilder: the cards sit in IntrinsicHeight rows (RcGrid), which a LayoutBuilder cannot answer
  Widget build(BuildContext context) {
    final f = fraction.isNaN ? 0.0 : fraction.clamp(0.0, 1.0);
    return Container(
      height: height,
      decoration: BoxDecoration(color: track, borderRadius: BorderRadius.circular(height)),
      child: f == 0
          ? null
          : FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: math.max(f, 0.02),
              child: Container(
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(height)),
              ),
            ),
    );
  }
}

/// Nizan (dark) against Team (light) in one bar.
class RcSplitBar extends StatelessWidget {
  final int nizan;
  final int team;
  final double height;
  const RcSplitBar({super.key, required this.nizan, required this.team, this.height = 28});

  @override
  Widget build(BuildContext context) {
    final total = nizan + team;
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: height,
        child: total == 0
            ? Container(color: RC.panel)
            : Row(
                children: [
                  if (nizan > 0)
                    Expanded(
                      flex: nizan,
                      child: Container(color: RC.nizan),
                    ),
                  if (team > 0)
                    Expanded(
                      flex: team,
                      child: Container(color: RC.team),
                    ),
                ],
              ),
      ),
    );
  }
}

/// A completion ring with its number in the middle.
class RcRing extends StatelessWidget {
  final double fraction;
  final String big;
  final String small;
  final double size;
  const RcRing({super.key, required this.fraction, required this.big, required this.small, this.size = 130});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: CustomPaint(
      painter: _RingPainter(fraction.isNaN ? 0 : fraction.clamp(0.0, 1.0)),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(big, style: rcText(size / 5.2, weight: FontWeight.w800)),
            Text(small, style: rcText(11, color: RC.muted)),
          ],
        ),
      ),
    ),
  );
}

class _RingPainter extends CustomPainter {
  final double f;
  _RingPainter(this.f);
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.15;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    final track = Paint()
      ..color = RC.panel
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    final fill = Paint()
      ..color = RC.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawArc(rect, 0, 2 * math.pi, false, track);
    if (f > 0) canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * f, false, fill);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.f != f;
}

/// Five stars, filled to [value] (halves shown).
class RcStars extends StatelessWidget {
  final double value;
  final double size;
  const RcStars({super.key, required this.value, this.size = 20});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 1; i <= 5; i++)
        Icon(
          value >= i ? Icons.star_rounded : (value >= i - 0.5 ? Icons.star_half_rounded : Icons.star_outline_rounded),
          size: size,
          color: RC.primary,
        ),
    ],
  );
}

/// A small boxed figure (leave counts).
class RcStatBox extends StatelessWidget {
  final String value;
  final String label;
  final Color color;
  final Color text;
  final bool alignLeft;
  const RcStatBox({super.key, required this.value, required this.label, this.color = RC.soft, this.text = RC.ink, this.alignLeft = false});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10)),
    child: Column(
      crossAxisAlignment: alignLeft ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        Text(
          value,
          style: rcText(alignLeft ? 30 : 24, weight: FontWeight.w800, color: text),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: rcText(12, color: text),
          textAlign: alignLeft ? TextAlign.left : TextAlign.center,
        ),
      ],
    ),
  );
}

/// A label · value line in a list with a divider under it.
class RcLine extends StatelessWidget {
  final String lead;
  final String middle;
  final String trail;
  const RcLine({super.key, required this.lead, this.middle = '', required this.trail});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 9),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: RC.border)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 96,
          child: Text(
            lead,
            style: rcText(12, weight: FontWeight.w700),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Expanded(child: Text(middle, style: rcText(12))),
        const SizedBox(width: 8),
        Text(trail, style: rcText(12, weight: FontWeight.w700)),
      ],
    ),
  );
}

/// Lays [children] out two to a row on a wide screen, one per row on a narrow one; each row's cards are the same height.
class RcGrid extends StatelessWidget {
  final List<Widget> children;
  final double breakpoint;
  const RcGrid({super.key, required this.children, this.breakpoint = 900});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      if (c.maxWidth < breakpoint) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(height: 16), children[i]],
          ],
        );
      }
      final rows = <Widget>[];
      for (var i = 0; i < children.length; i += 2) {
        if (rows.isNotEmpty) rows.add(const SizedBox(height: 16));
        rows.add(
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: children[i]),
                const SizedBox(width: 16),
                Expanded(child: i + 1 < children.length ? children[i + 1] : const SizedBox()),
              ],
            ),
          ),
        );
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
    },
  );
}

/// Asks for a line of text (it owns its controller, so the field outlives the dialog's closing animation). → the text, or null.
Future<String?> askRcText(
  BuildContext context, {
  required String title,
  String initial = '',
  String hint = '',
  String confirm = 'Save',
  int maxLength = 4000,
  int maxLines = 6,
  Key? fieldKey,
  Key? confirmKey,
}) => showDialog<String>(
  context: context,
  builder: (_) => _RcTextDialog(
    title: title,
    initial: initial,
    hint: hint,
    confirm: confirm,
    maxLength: maxLength,
    maxLines: maxLines,
    fieldKey: fieldKey,
    confirmKey: confirmKey,
  ),
);

class _RcTextDialog extends StatefulWidget {
  final String title;
  final String initial;
  final String hint;
  final String confirm;
  final int maxLength;
  final int maxLines;
  final Key? fieldKey;
  final Key? confirmKey;
  const _RcTextDialog({
    required this.title,
    required this.initial,
    required this.hint,
    required this.confirm,
    required this.maxLength,
    required this.maxLines,
    this.fieldKey,
    this.confirmKey,
  });

  @override
  State<_RcTextDialog> createState() => _RcTextDialogState();
}

class _RcTextDialogState extends State<_RcTextDialog> {
  late final _ctl = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title, style: rcText(16, weight: FontWeight.w700)),
    content: SizedBox(
      width: 480,
      child: TextField(
        key: widget.fieldKey,
        controller: _ctl,
        maxLines: widget.maxLines,
        minLines: 2,
        maxLength: widget.maxLength,
        decoration: InputDecoration(border: const OutlineInputBorder(), hintText: widget.hint),
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(
        key: widget.confirmKey,
        style: FilledButton.styleFrom(backgroundColor: RC.primary),
        onPressed: () => Navigator.pop(context, _ctl.text.trim()),
        child: Text(widget.confirm),
      ),
    ],
  );
}
