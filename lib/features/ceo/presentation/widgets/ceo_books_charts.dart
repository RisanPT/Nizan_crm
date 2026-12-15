import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import 'package:nizan_crm/features/ceo/data/ceo_books_models.dart';

/// The dashboard's colours, as Zoho draws them.
class BooksPalette {
  static const blue = Color(0xFF2486E8);
  static const blueSoft = Color(0xFFEAF3FD);
  static const amber = Color(0xFFF2B648);
  static const green = Color(0xFF16855B);
  static const red = Color(0xFFD62C2C);
  static const ink = Color(0xFF1F2430);
  static const muted = Color(0xFF6B7280);
  static const line = Color(0xFFE6E8EE);
  static const panel = Color(0xFFF6F8FC);
  static const expenses = [Color(0xFF4A8DF6), Color(0xFF8FD0F8), Color(0xFFF7D57A), Color(0xFF7466D9), Color(0xFF5CC8A0), Color(0xFFF0936E)];
}

const _shortMonths = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
String _short(String key) => _shortMonths[(int.tryParse(key.length >= 7 ? key.substring(5, 7) : '') ?? 1) - 1];

/// Round axis steps, as Zoho marks them (0, 1M, 2M, 3M …): about four steps over the values, a bottom under 0 when the line goes below.
/// → (bottom, top, step)
(double, double, double) _scale(Iterable<double> values) {
  final hi = values.fold<double>(0, math.max);
  final lo = values.fold<double>(0, math.min);
  final span = hi - lo;
  if (span <= 0) return (0, 1, 1);
  final raw = span / 4;
  final p = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
  final step = [1.0, 2.0, 2.5, 5.0, 10.0].map((m) => m * p).firstWhere((s) => s >= raw);
  final top = (hi / step).ceil() * step;
  final bottom = lo < 0 ? -((-lo / step).ceil() * step) : 0.0;
  return (bottom, top <= bottom ? bottom + step : top, step);
}

/// Cash Flow: the balance at the start of the year, then at the end of each month — touch a point for its month (opening, income,
/// outgoing, ending), like Zoho. The card stays until another point is touched; touching the same point again closes it.
class CeoCashFlowChart extends StatefulWidget {
  const CeoCashFlowChart({super.key, required this.flow, this.height = 250});
  final CeoCashFlow flow;
  final double height;
  @override
  State<CeoCashFlowChart> createState() => _CeoCashFlowChartState();
}

class _CeoCashFlowChartState extends State<CeoCashFlowChart> {
  int? _selected; // 0 = the year's start, 1..12 = the months

  @override
  Widget build(BuildContext context) {
    final f = widget.flow;
    if (f.months.isEmpty) return SizedBox(height: widget.height);
    // the point before the first month: the opening balance, marked with the month before ("Mar")
    final firstKey = f.months.first.key;
    final y0 = int.parse(firstKey.substring(0, 4)), m0 = int.parse(firstKey.substring(5, 7));
    final before = DateTime(y0, m0 - 1);
    final labels = [_shortMonths[before.month - 1], for (final m in f.months) _short(m.key)];
    // a month before the balances were entered is not drawn: the line starts at the balance where they are known
    final firstKnown = f.months.indexWhere((m) => m.known); // -1: none
    final values = <double?>[
      firstKnown == 0 ? f.opening : null,
      for (final (i, m) in f.months.indexed) m.known ? m.closing : (i + 1 == firstKnown ? f.opening : null),
    ];
    final (minY, maxY, step) = _scale([for (final v in values) ?v]);
    final spots = [for (var i = 0; i < values.length; i++) values[i] == null ? FlSpot.nullSpot : FlSpot(i.toDouble(), values[i]!)];

    return LayoutBuilder(builder: (context, box) {
      final narrow = box.maxWidth < 420;
      final cardWidth = math.min(260.0, box.maxWidth * 0.72);
      final sel = _selected;
      return SizedBox(
        height: widget.height,
        child: Stack(clipBehavior: Clip.none, children: [
          LineChart(
            LineChartData(
              minX: 0,
              maxX: (values.length - 1).toDouble(),
              minY: minY,
              maxY: maxY,
              clipData: const FlClipData.all(),
              gridData: FlGridData(show: true, drawVerticalLine: false, horizontalInterval: step, getDrawingHorizontalLine: (_) => const FlLine(color: BooksPalette.line, strokeWidth: 1)),
              borderData: FlBorderData(show: true, border: const Border(bottom: BorderSide(color: BooksPalette.line))),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 40,
                    interval: step,
                    getTitlesWidget: (v, meta) => Text(axisBooks(v), style: const TextStyle(fontSize: 11, color: BooksPalette.muted)),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: 1,
                    reservedSize: 26,
                    getTitlesWidget: (v, meta) {
                      final i = v.round();
                      if (i < 0 || i >= labels.length || (narrow && i.isOdd && i != labels.length - 1)) return const SizedBox.shrink();
                      return Padding(padding: const EdgeInsets.only(top: 6), child: Text(labels[i], style: const TextStyle(fontSize: 11, color: BooksPalette.muted)));
                    },
                  ),
                ),
              ),
              extraLinesData: ExtraLinesData(verticalLines: [
                if (sel != null) VerticalLine(x: sel.toDouble(), color: BooksPalette.muted.withValues(alpha: 0.35), strokeWidth: 1),
              ]),
              lineTouchData: LineTouchData(
                handleBuiltInTouches: false,
                touchSpotThreshold: 40,
                touchCallback: (event, response) {
                  final spot = response?.lineBarSpots?.isNotEmpty == true ? response!.lineBarSpots!.first.spotIndex : null;
                  if (spot == null) return;
                  if (event is FlTapUpEvent) {
                    setState(() => _selected = _selected == spot ? null : spot);
                  } else if (event is FlPanUpdateEvent || event is FlLongPressMoveUpdate || event is FlLongPressStart || event is FlPointerHoverEvent) {
                    if (_selected != spot) setState(() => _selected = spot);
                  }
                },
              ),
              lineBarsData: [
                LineChartBarData(
                  spots: spots,
                  isCurved: true,
                  curveSmoothness: 0.3,
                  preventCurveOverShooting: true,
                  color: BooksPalette.blue,
                  barWidth: 2.4,
                  dotData: FlDotData(
                    show: true,
                    checkToShowDot: (spot, _) => spot.x.round() == sel,
                    getDotPainter: (_, _, _, _) => FlDotCirclePainter(radius: 4.5, color: Colors.white, strokeWidth: 2.4, strokeColor: BooksPalette.blue),
                  ),
                  belowBarData: BarAreaData(
                    show: true,
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [BooksPalette.blue.withValues(alpha: 0.12), BooksPalette.blue.withValues(alpha: 0.02)]),
                  ),
                ),
              ],
            ),
          ),
          if (sel != null)
            Positioned(
              top: 0,
              left: sel >= values.length / 2 ? 44 : null,
              right: sel < values.length / 2 ? 0 : null,
              width: cardWidth,
              child: _CashCard(
                key: const Key('ceo_cash_card'),
                // the point where the line starts (the year's start, or the month before the first known one): its balance alone
                title: sel == 0 ? '${_shortMonths[before.month - 1]} ${before.year}' : f.months[sel - 1].label,
                month: sel == 0 || !f.months[sel - 1].known ? null : f.months[sel - 1],
                opening: sel == 0 || !f.months[sel - 1].known ? f.opening : null,
              ),
            ),
        ]),
      );
    });
  }
}

class _CashCard extends StatelessWidget {
  const _CashCard({super.key, required this.title, this.month, this.opening});
  final String title;
  final CeoCashMonth? month;
  final double? opening;

  @override
  Widget build(BuildContext context) {
    Widget row(String label, double v, Color color) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(children: [
            Expanded(child: Text(label, style: TextStyle(fontSize: 13, color: color))),
            Text(inrBooks(v), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: BooksPalette.ink)),
          ]),
        );
    final m = month;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: BooksPalette.panel,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: BooksPalette.line, width: 1.4),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: BooksPalette.ink)),
        if (m == null)
          row('Balance', opening ?? 0, BooksPalette.blue)
        else ...[
          row('Opening Bal.', m.opening, BooksPalette.muted),
          row('Income', m.incoming, BooksPalette.green),
          row('Outgoing', m.outgoing, BooksPalette.red),
          row('Ending Bal.', m.closing, BooksPalette.blue),
        ],
      ]),
    );
  }
}

/// Income and Expense: each month's income (blue) and expense (amber) side by side; touch a bar for its amount and month.
class CeoIncomeExpenseChart extends StatefulWidget {
  const CeoIncomeExpenseChart({super.key, required this.data, this.height = 250});
  final CeoIncomeExpense data;
  final double height;
  @override
  State<CeoIncomeExpenseChart> createState() => _CeoIncomeExpenseChartState();
}

class _CeoIncomeExpenseChartState extends State<CeoIncomeExpenseChart> {
  (int, int)? _selected; // (month, 0 = income / 1 = expense)

  @override
  Widget build(BuildContext context) {
    final months = widget.data.months;
    if (months.isEmpty) return SizedBox(height: widget.height);
    final (_, maxY, step) = _scale([for (final m in months) ...[m.income, m.expense]]);
    return LayoutBuilder(builder: (context, box) {
      final slot = (box.maxWidth - 44) / months.length;
      final rod = (slot * 0.34).clamp(4.0, 22.0);
      final sel = _selected;
      return SizedBox(
        height: widget.height,
        child: BarChart(
          BarChartData(
            maxY: maxY,
            minY: 0,
            alignment: BarChartAlignment.spaceAround,
            gridData: FlGridData(show: true, drawVerticalLine: false, horizontalInterval: step, getDrawingHorizontalLine: (_) => const FlLine(color: BooksPalette.line, strokeWidth: 1)),
            borderData: FlBorderData(show: true, border: const Border(bottom: BorderSide(color: BooksPalette.line))),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 40,
                  interval: step,
                  getTitlesWidget: (v, meta) => Text(axisBooks(v), style: const TextStyle(fontSize: 11, color: BooksPalette.muted)),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 26,
                  getTitlesWidget: (v, meta) {
                    final i = v.round();
                    if (i < 0 || i >= months.length || (box.maxWidth < 420 && i.isOdd)) return const SizedBox.shrink();
                    return Padding(padding: const EdgeInsets.only(top: 6), child: Text(_short(months[i].key), style: const TextStyle(fontSize: 11, color: BooksPalette.muted)));
                  },
                ),
              ),
            ),
            barTouchData: BarTouchData(
              handleBuiltInTouches: false,
              touchCallback: (event, response) {
                final spot = response?.spot;
                if (spot == null || event is! FlTapUpEvent && event is! FlPanUpdateEvent && event is! FlLongPressStart && event is! FlPointerHoverEvent) return;
                final next = (spot.touchedBarGroupIndex, spot.touchedRodDataIndex);
                setState(() => _selected = event is FlTapUpEvent && _selected == next ? null : next);
              },
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => const Color(0xFFEDEFF3),
                tooltipBorderRadius: BorderRadius.circular(6),
                fitInsideHorizontally: true,
                fitInsideVertically: true,
                tooltipPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                getTooltipItem: (group, gi, rodData, ri) => BarTooltipItem(
                  '${inrBooks(rodData.toY)}\n',
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: BooksPalette.ink),
                  children: [TextSpan(text: months[gi].label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: BooksPalette.muted))],
                ),
              ),
            ),
            barGroups: [
              for (var i = 0; i < months.length; i++)
                BarChartGroupData(
                  x: i,
                  barsSpace: 2,
                  showingTooltipIndicators: sel != null && sel.$1 == i ? [sel.$2] : const [],
                  barRods: [
                    BarChartRodData(toY: months[i].income, color: BooksPalette.blue, width: rod, borderRadius: const BorderRadius.vertical(top: Radius.circular(2))),
                    BarChartRodData(toY: months[i].expense, color: BooksPalette.amber, width: rod, borderRadius: const BorderRadius.vertical(top: Radius.circular(2))),
                  ],
                ),
            ],
          ),
        ),
      );
    });
  }
}

/// Top Expenses as one bar: each expense its share of the length, in its colour.
class CeoExpenseBar extends StatelessWidget {
  const CeoExpenseBar({super.key, required this.items});
  final List<CeoExpense> items;

  @override
  Widget build(BuildContext context) {
    final shown = items.where((e) => e.amount > 0).toList();
    if (shown.isEmpty) return const SizedBox(height: 14);
    return ClipRRect(
      borderRadius: BorderRadius.circular(7),
      child: SizedBox(
        height: 14,
        child: Row(children: [
          for (final (i, e) in shown.indexed)
            Expanded(
              flex: math.max(1, (e.share * 100).round()),
              child: Container(color: BooksPalette.expenses[i % BooksPalette.expenses.length]),
            ),
        ]),
      ),
    );
  }
}
