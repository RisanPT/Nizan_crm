// The Finance Head dashboard's parts, laid out after the user's mockup (2026-12-07): the 4 cards, Revenue vs Expenses, Sales Overview,
// Receivables and Department-wise Expenses. Figures: lib/features/finance/services/finance_head_service.dart.
import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/core/widgets/range_calendar.dart';
import 'package:nizan_crm/features/finance/data/finance_head.dart';
import 'package:nizan_crm/features/finance/services/finance_head_service.dart';

/// The mockup's orange (expenses) and the colours a change is read in.
const fhOrange = Color(0xFFF08A24);
const fhBad = Color(0xFFE8590C);
const fhGreen = Color(0xFF2E9E5B);
const fhRed = Color(0xFFC0392B);

/// A white card with the mockup's soft border.
class FhPanel extends StatelessWidget {
  const FhPanel({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(18, 14, 18, 16)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: crm.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: crm.border),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 3))],
      ),
      child: child,
    );
  }
}

/// A card's title row: an icon, the title, and what sits on the right (the pills).
class FhTitle extends StatelessWidget {
  const FhTitle({super.key, required this.icon, required this.title, this.trailing = const []});
  final IconData icon;
  final String title;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final head = Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 20, color: crm.primary),
      const SizedBox(width: 8),
      Flexible(child: Text(title, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: crm.textPrimary))),
    ]);
    if (trailing.isEmpty) return head;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 10,
      children: [head, Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: trailing)],
    );
  }
}

/// The mockup's pill toggle: the chosen one filled burgundy. [selected] may be null (a custom range).
class FhPills extends StatelessWidget {
  const FhPills({super.key, required this.options, required this.selected, required this.onSelected, this.keyPrefix = 'fh_pill'});
  final List<(String, String)> options; // (value, label)
  final String? selected;
  final ValueChanged<String> onSelected;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(999), border: Border.all(color: crm.border)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (final (value, label) in options)
          InkWell(
            key: Key('${keyPrefix}_$value'),
            borderRadius: BorderRadius.circular(999),
            onTap: () => onSelected(value),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(color: value == selected ? crm.primary : Colors.transparent, borderRadius: BorderRadius.circular(999)),
              child: Text(label,
                  style: TextStyle(fontSize: 12.5, fontWeight: value == selected ? FontWeight.w700 : FontWeight.w500, color: value == selected ? Colors.white : crm.textPrimary)),
            ),
          ),
      ]),
    );
  }
}

/// "▲ 14% vs last month" — green when the move is good, orange when it is not ([upIsGood]: a bigger figure is good).
class FhChange extends StatelessWidget {
  const FhChange({super.key, required this.change, required this.against, this.upIsGood = true, this.size = 12});
  final double? change;
  final String against;
  final bool upIsGood;
  final double size;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final c = change;
    if (c == null) {
      return Text('n/a vs $against', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: size, color: crm.textSecondary));
    }
    final flat = c.abs() < 0.05;
    final up = c > 0;
    final color = flat ? crm.textSecondary : (up == upIsGood ? fhGreen : fhBad);
    final pct = c.abs() >= 10 || flat ? c.abs().toStringAsFixed(0) : c.abs().toStringAsFixed(1);
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: flat ? '■ ' : (up ? '▲ ' : '▼ '), style: TextStyle(fontSize: size - 2)),
        TextSpan(text: '$pct% vs $against'),
      ]),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: size, fontWeight: FontWeight.w600, color: color),
    );
  }
}

/// One of the 4 cards on top.
class FhKpiCard extends StatelessWidget {
  const FhKpiCard({
    super.key,
    required this.icon,
    required this.tint,
    required this.label,
    required this.figure,
    this.upIsGood = true,
    this.against = 'last month',
    this.note,
    this.onTap,
  });
  final IconData icon;
  final Color tint;
  final String label;
  final FhFigure figure;
  final bool upIsGood;

  /// What the change is read against: 'last month', or a custom range's 'previous 10 days' / '30 Nov' (bank and cash).
  final String against;
  final String? note;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Material(
      color: crm.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: crm.border)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        // a narrow card (two to a phone's row) puts its icon above the figures
        child: LayoutBuilder(builder: (context, box) {
          final narrow = box.maxWidth < 240;
          final badge = Container(
            width: narrow ? 38 : 50,
            height: narrow ? 38 : 50,
            decoration: BoxDecoration(color: tint.withValues(alpha: 0.12), shape: BoxShape.circle),
            child: Icon(icon, color: tint, size: narrow ? 20 : 25),
          );
          final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: crm.textPrimary)),
            const SizedBox(height: 2),
            SizedBox(
              height: (narrow ? 22 : 25) * 1.15, // a figure shrunk to fit keeps the card as tall as its neighbours
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(fhMoney(figure.value), style: TextStyle(fontSize: narrow ? 22 : 25, fontWeight: FontWeight.w800, color: crm.primary, height: 1.15)),
              ),
            ),
            const SizedBox(height: 2),
            // a custom range's "▲ 253% vs previous 16 days" shrinks to fit rather than being cut (one height, so the cards stay even)
            SizedBox(
              height: (narrow ? 11 : 12) * 1.4,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: FhChange(change: figure.change, against: against, upIsGood: upIsGood, size: narrow ? 11 : 12),
              ),
            ),
            if (note != null) Text(note!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: fhBad)),
          ]);
          return Padding(
            padding: EdgeInsets.all(narrow ? 12 : 16),
            child: narrow
                ? Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [badge, const SizedBox(height: 8), text])
                : Row(children: [badge, const SizedBox(width: 14), Expanded(child: text)]),
          );
        }),
      ),
    );
  }
}

/// A nice top and step for an axis that has to reach [maxValue] (about 3–4 lines).
(double, double) fhScale(double maxValue) {
  if (maxValue <= 0) return (4, 1);
  final raw = maxValue / 3;
  final mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
  final step = [1.0, 2.0, 2.5, 5.0, 10.0].map((m) => m * mag).firstWhere((s) => s >= raw);
  return ((maxValue / step).ceil() * step, step);
}

/// An axis label in the mockup's style: 0L, 5L, 10L (or k / plain for small amounts, [money] false for counts).
String fhAxis(double v, double top, {bool money = true}) {
  if (!money) return v.toStringAsFixed(0);
  String n(double x) => x == x.roundToDouble() ? x.toStringAsFixed(0) : x.toStringAsFixed(1);
  if (top >= 1e7) return '${n(v / 1e7)}Cr';
  if (top >= 1e5) return '${n(v / 1e5)}L';
  if (top >= 1e3) return '${n(v / 1e3)}k';
  return n(v);
}

final _inr = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

// ── Revenue vs Expenses ─────────────────────────────────────────────────────────────────────────────────────────────────────────
class FhRevenueExpenseCard extends StatefulWidget {
  const FhRevenueExpenseCard({super.key, required this.summary, required this.wide});
  final FhSummary summary;
  final bool wide;

  @override
  State<FhRevenueExpenseCard> createState() => _FhRevenueExpenseCardState();
}

class _FhRevenueExpenseCardState extends State<FhRevenueExpenseCard> {
  String _by = 'monthly';

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final s = widget.summary;
    final points = _by == 'quarterly' ? s.quarters : s.months;
    final totals = Column(
      key: const Key('fh_trend_totals'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Revenue', style: TextStyle(fontSize: 13, color: crm.textSecondary)),
        Text(fhMoney(s.fyRevenue), style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: crm.primary)),
        const SizedBox(height: 14),
        Text('Expenses', style: TextStyle(fontSize: 13, color: crm.textSecondary)),
        Text(fhMoney(s.fyExpense), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: fhOrange)),
        const SizedBox(height: 6),
        Text('${s.fyLabel} so far', style: TextStyle(fontSize: 11.5, color: crm.textSecondary)),
      ],
    );
    final chart = Column(children: [
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        _Legend(color: crm.primary, label: 'Revenue'),
        const SizedBox(width: 18),
        const _Legend(color: fhOrange, label: 'Expenses'),
      ]),
      const SizedBox(height: 8),
      _GroupedBars(key: ValueKey(_by), points: points, revenueColor: crm.primary),
    ]);
    return FhPanel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        FhTitle(icon: Icons.bar_chart_rounded, title: 'Revenue vs Expenses', trailing: [
          FhPills(
            keyPrefix: 'fh_trend',
            options: const [('monthly', 'Monthly'), ('quarterly', 'Quarterly')],
            selected: _by,
            onSelected: (v) => setState(() => _by = v),
          ),
        ]),
        const SizedBox(height: 12),
        // (no IntrinsicHeight: the chart measures itself with a LayoutBuilder)
        if (widget.wide)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 150, child: Padding(padding: const EdgeInsets.only(top: 18), child: totals)),
            Container(width: 1, height: 230, margin: const EdgeInsets.symmetric(horizontal: 12), color: crm.border),
            Expanded(child: chart),
          ])
        else ...[
          totals,
          const SizedBox(height: 12),
          chart,
        ],
      ]),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(fontSize: 12.5, color: context.crmColors.textPrimary)),
      ]);
}

class _GroupedBars extends StatelessWidget {
  const _GroupedBars({super.key, required this.points, required this.revenueColor});
  final List<FhTrendPoint> points;
  final Color revenueColor;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    if (points.isEmpty) return const SizedBox(height: 200);
    final (top, step) = fhScale(points.fold<double>(0, (m, p) => math.max(m, math.max(p.revenue, p.expense))));
    return LayoutBuilder(builder: (context, box) {
      final slot = (box.maxWidth - 44) / points.length;
      final rod = (slot * 0.3).clamp(4.0, 26.0);
      final narrow = box.maxWidth < 420 && points.length > 6;
      return SizedBox(
        height: 210,
        child: BarChart(
          BarChartData(
            maxY: top,
            minY: 0,
            alignment: BarChartAlignment.spaceAround,
            gridData: FlGridData(show: true, drawVerticalLine: false, horizontalInterval: step, getDrawingHorizontalLine: (_) => FlLine(color: crm.border, strokeWidth: 1)),
            borderData: FlBorderData(show: true, border: Border(bottom: BorderSide(color: crm.border))),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 40,
                  interval: step,
                  getTitlesWidget: (v, meta) => Text(fhAxis(v, top), style: TextStyle(fontSize: 11, color: crm.textSecondary)),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 26,
                  getTitlesWidget: (v, meta) {
                    final i = v.round();
                    if (i < 0 || i >= points.length || (narrow && i.isOdd)) return const SizedBox.shrink();
                    return Padding(padding: const EdgeInsets.only(top: 6), child: Text(points[i].label, style: TextStyle(fontSize: 11.5, color: crm.textSecondary)));
                  },
                ),
              ),
            ),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => crm.textPrimary,
                tooltipBorderRadius: BorderRadius.circular(6),
                fitInsideHorizontally: true,
                fitInsideVertically: true,
                getTooltipItem: (group, gi, rodData, ri) {
                  final p = points[gi];
                  return BarTooltipItem(
                    '${ri == 0 ? 'Revenue' : 'Expenses'}\n',
                    const TextStyle(fontSize: 11.5, color: Colors.white70),
                    children: [
                      TextSpan(text: _inr.format(rodData.toY), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white)),
                      TextSpan(text: '\n${p.span.isEmpty ? p.label : '${p.label} · ${p.span}'}', style: const TextStyle(fontSize: 11, color: Colors.white70)),
                    ],
                  );
                },
              ),
            ),
            barGroups: [
              for (var i = 0; i < points.length; i++)
                BarChartGroupData(
                  x: i,
                  barsSpace: 3,
                  barRods: points[i].future
                      ? const []
                      : [
                          BarChartRodData(toY: points[i].revenue, color: revenueColor, width: rod, borderRadius: const BorderRadius.vertical(top: Radius.circular(3))),
                          BarChartRodData(toY: points[i].expense, color: fhOrange, width: rod, borderRadius: const BorderRadius.vertical(top: Radius.circular(3))),
                        ],
                ),
            ],
          ),
        ),
      );
    });
  }
}

// ── Sales Overview / Receivables ────────────────────────────────────────────────────────────────────────────────────────────────
const _views = [('daily', 'Daily'), ('weekly', 'Weekly'), ('monthly', 'Monthly')];

/// A small figure tile inside Sales Overview / Receivables.
class FhStatTile extends StatelessWidget {
  const FhStatTile({super.key, required this.icon, required this.label, required this.value, required this.change, required this.against, this.upIsGood = true});
  final IconData icon;
  final String label;
  final String value;
  final double? change;
  final String against;
  final bool upIsGood;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(color: crm.background, borderRadius: BorderRadius.circular(12), border: Border.all(color: crm.border.withValues(alpha: 0.6))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        // a phone's tile (two to a row) gives its label two lines, every tile the same, so the row stays even
        LayoutBuilder(builder: (context, box) {
          final narrow = box.maxWidth < 200;
          const style = TextStyle(fontSize: 11.5, height: 1.25);
          return Row(children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(color: crm.primary.withValues(alpha: 0.1), shape: BoxShape.circle),
              child: Icon(icon, size: 14, color: crm.primary),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: SizedBox(
                height: narrow ? 11.5 * 1.25 * 2 + 1 : null,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(label, maxLines: narrow ? 2 : 1, overflow: TextOverflow.ellipsis, style: style.copyWith(color: crm.textPrimary)),
                ),
              ),
            ),
          ]);
        }),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value, style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: crm.textPrimary)),
        ),
        const SizedBox(height: 4),
        // (a custom range's "vs previous 12 days" shrinks to fit a phone's tile rather than being cut; one height, so a row stays even)
        SizedBox(
          height: 11 * 1.4,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: FhChange(change: change, against: against, upIsGood: upIsGood, size: 11),
          ),
        ),
      ]),
    );
  }
}

/// Lays tiles out [perRow] to a row, the same height.
class _TileGrid extends StatelessWidget {
  const _TileGrid({required this.tiles});
  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final perRow = box.maxWidth >= 520 ? tiles.length : 2;
        final w = (box.maxWidth - 10 * (perRow - 1)) / perRow;
        return Wrap(spacing: 10, runSpacing: 10, children: [for (final t in tiles) SizedBox(width: w, child: t)]);
      });
}

/// The line under the tiles: one point per bucket (none for one still to come).
class FhLineChart extends StatelessWidget {
  const FhLineChart({super.key, required this.labels, required this.values, this.money = false, this.height = 120, this.fit = false});
  final List<String> labels;
  final List<double?> values;
  final bool money;
  final double height;

  /// Show every n-th label, as many as fit the width (a custom range's line: up to 31 days or 14 weeks).
  final bool fit;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final spots = [for (var i = 0; i < values.length; i++) if (values[i] != null) FlSpot(i.toDouble(), values[i]!)];
    final (top, step) = fhScale(values.fold<double>(0, (m, v) => math.max(m, v ?? 0)));
    return LayoutBuilder(builder: (context, box) {
      final crowded = labels.length > 7 && box.maxWidth < 520;
      final widest = labels.fold<int>(0, (m, l) => math.max(m, l.length));
      final every = fit ? math.max(1, (labels.length * (widest * 6.2 + 12) / math.max(1, box.maxWidth - 34)).ceil()) : (crowded ? 2 : 1);
      return SizedBox(
        height: height,
        child: LineChart(
          LineChartData(
            minX: -0.3,
            maxX: math.max(0, labels.length - 1) + 0.3,
            minY: 0,
            maxY: top,
            gridData: FlGridData(show: true, drawVerticalLine: false, horizontalInterval: step, getDrawingHorizontalLine: (_) => FlLine(color: crm.border, strokeWidth: 1)),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 34,
                  interval: step,
                  getTitlesWidget: (v, meta) => Text(fhAxis(v, top, money: money), style: TextStyle(fontSize: 10.5, color: crm.textSecondary)),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  interval: 1,
                  reservedSize: 24,
                  getTitlesWidget: (v, meta) {
                    final i = v.round();
                    if ((v - i).abs() > 0.01 || i < 0 || i >= labels.length || i % every != 0) return const SizedBox.shrink();
                    return Padding(padding: const EdgeInsets.only(top: 6), child: Text(labels[i], style: TextStyle(fontSize: 10.5, color: crm.textSecondary)));
                  },
                ),
              ),
            ),
            lineTouchData: LineTouchData(
              touchTooltipData: LineTouchTooltipData(
                getTooltipColor: (_) => crm.textPrimary,
                fitInsideHorizontally: true,
                fitInsideVertically: true,
                getTooltipItems: (spots) => [
                  for (final s in spots)
                    LineTooltipItem(
                      '${labels[s.x.round()]}\n',
                      const TextStyle(fontSize: 11, color: Colors.white70),
                      children: [TextSpan(text: money ? _inr.format(s.y) : s.y.toStringAsFixed(0), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white))],
                    ),
                ],
              ),
            ),
            lineBarsData: [
              LineChartBarData(
                spots: spots,
                color: crm.primary,
                barWidth: 2,
                dotData: FlDotData(show: true, getDotPainter: (_, _, _, _) => FlDotCirclePainter(radius: 3.5, color: crm.primary, strokeWidth: 0)),
                belowBarData: BarAreaData(
                  show: true,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [crm.primary.withValues(alpha: 0.14), crm.primary.withValues(alpha: 0.0)],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    });
  }
}

/// Sales Overview or Receivables for [month], with its own Daily / Weekly / Monthly — or over the header's custom [range], drawn by
/// day / week / month as its length suits (no pills then).
class FhActivityCard extends ConsumerStatefulWidget {
  const FhActivityCard({super.key, required this.month, required this.receivables, this.range});
  final String month;
  final ({String from, String to})? range;

  /// false: Sales Overview; true: Receivables.
  final bool receivables;

  @override
  ConsumerState<FhActivityCard> createState() => _FhActivityCardState();
}

class _FhActivityCardState extends ConsumerState<FhActivityCard> {
  String _view = 'daily';

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final range = widget.range;
    final q = (month: widget.month, view: _view);
    final async = range != null ? ref.watch(fhActivityRangeProvider(range)) : ref.watch(fhActivityProvider(q));
    final rec = widget.receivables;
    final prefix = rec ? 'fh_recv' : 'fh_sales';
    final unit = switch (async.value?.unit) { 'week' => 'By week', 'month' => 'By month', _ => 'By day' };
    return FhPanel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        FhTitle(
          icon: rec ? Icons.currency_rupee_rounded : Icons.groups_rounded,
          title: rec ? 'Receivables' : 'Sales Overview',
          trailing: [
            if (range == null)
              FhPills(keyPrefix: prefix, options: _views, selected: _view, onSelected: (v) => setState(() => _view = v))
            else
              Text(unit, key: Key('${prefix}_unit'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: crm.textSecondary)),
          ],
        ),
        const SizedBox(height: 12),
        // the figures already on screen stay while another view loads
        switch (async) {
          AsyncValue(:final value?) => _body(value),
          AsyncValue(:final error?) => AppErrorView(
              error: error,
              compact: true,
              onRetry: () => range != null ? ref.invalidate(fhActivityRangeProvider(range)) : ref.invalidate(fhActivityProvider(q)),
            ),
          _ => const SizedBox(height: 220, child: Center(child: CircularProgressIndicator())),
        },
      ]),
    );
  }

  Widget _body(FhActivity a) {
    final against = a.compare;
    final labels = [for (final b in a.buckets) b.label];
    if (widget.receivables) {
      final r = a.receivables;
      final p = a.receivablesBefore;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _TileGrid(tiles: [
          FhStatTile(key: const Key('fh_recv_customers'), icon: Icons.person_outline_rounded, label: 'Customer Count', value: '${r.customers}', change: changePct(r.customers.toDouble(), p.customers.toDouble()), against: against),
          FhStatTile(key: const Key('fh_recv_collected'), icon: Icons.currency_rupee_rounded, label: 'Collected Amount', value: fhMoney(r.collected), change: changePct(r.collected, p.collected), against: against),
          FhStatTile(key: const Key('fh_recv_balance'), icon: Icons.balance_rounded, label: 'Balance Receivables', value: fhMoney(r.balance), change: changePct(r.balance, p.balance), against: against, upIsGood: false),
        ]),
        const SizedBox(height: 14),
        FhLineChart(key: const Key('fh_recv_line'), labels: labels, values: [for (final b in a.buckets) b.collected], money: true, fit: a.view == 'custom'),
      ]);
    }
    final s = a.sales;
    final p = a.salesBefore;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _TileGrid(tiles: [
        FhStatTile(key: const Key('fh_sales_customers'), icon: Icons.person_outline_rounded, label: 'Customer Count', value: '${s.customers}', change: changePct(s.customers.toDouble(), p.customers.toDouble()), against: against),
        FhStatTile(key: const Key('fh_sales_advance'), icon: Icons.currency_rupee_rounded, label: 'Advance Received', value: fhMoney(s.advance), change: changePct(s.advance, p.advance), against: against),
        FhStatTile(key: const Key('fh_sales_package'), icon: Icons.card_giftcard_rounded, label: 'Total Package Amount', value: fhMoney(s.packageAmount), change: changePct(s.packageAmount, p.packageAmount), against: against),
        FhStatTile(key: const Key('fh_sales_balance'), icon: Icons.balance_rounded, label: 'Balance Amount', value: fhMoney(s.balance), change: changePct(s.balance, p.balance), against: against, upIsGood: false),
      ]),
      const SizedBox(height: 14),
      FhLineChart(key: const Key('fh_sales_line'), labels: labels, values: [for (final b in a.buckets) b.customers?.toDouble()], fit: a.view == 'custom'),
    ]);
  }
}

// ── Department-wise Expenses ────────────────────────────────────────────────────────────────────────────────────────────────────
/// Department-wise Expenses: Daily (the anchor day), Weekly (its Mon–Sun so far), Monthly (the chosen month) or a range picked on
/// the calendar. Monthly adds up to the Total Expenses card.
class FhDepartmentCard extends ConsumerStatefulWidget {
  const FhDepartmentCard({super.key, required this.month, required this.anchor, this.now, this.range});
  final DateTime month; // the first of the chosen month
  final DateTime anchor; // today while the month runs, else its last day
  final DateTime? now;

  /// The header's custom range: the card starts on it (its own pills and calendar still work).
  final DateTimeRange? range;

  @override
  ConsumerState<FhDepartmentCard> createState() => _FhDepartmentCardState();
}

class _FhDepartmentCardState extends ConsumerState<FhDepartmentCard> {
  late String? _preset = widget.range == null ? 'monthly' : null;
  late DateTimeRange? _custom = widget.range;

  DateTimeRange get _range {
    final a = widget.anchor;
    switch (_preset) {
      case 'daily':
        return DateTimeRange(start: a, end: a);
      case 'weekly':
        return DateTimeRange(start: DateTime(a.year, a.month, a.day - (a.weekday - 1)), end: a);
      case 'monthly':
        return DateTimeRange(start: widget.month, end: DateTime(widget.month.year, widget.month.month + 1, 0));
    }
    return _custom ?? DateTimeRange(start: widget.month, end: DateTime(widget.month.year, widget.month.month + 1, 0));
  }

  @override
  void didUpdateWidget(covariant FhDepartmentCard old) {
    super.didUpdateWidget(old);
    if (old.range != widget.range) {
      // the header's range picked (that range) or cleared (back to the month)
      _custom = widget.range;
      _preset = widget.range == null ? 'monthly' : null;
    } else if (old.month != widget.month && _preset == null) {
      _preset = 'monthly'; // a new month: back to that month
    }
  }

  Future<void> _pick() async {
    final now = widget.now ?? DateTime.now();
    final picked = await showRangeCalendar(context, initial: _range, lastDate: DateTime(now.year, now.month, now.day), title: 'Department expenses', now: widget.now);
    if (picked == null || !mounted) return;
    setState(() {
      _custom = picked;
      _preset = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final r = _range;
    final q = (from: fhDay(r.start), to: fhDay(r.end));
    final async = ref.watch(fhDepartmentsProvider(q));
    final fmt = DateFormat('MMM dd, yyyy');
    final rangeButton = OutlinedButton.icon(
      key: const Key('fh_dept_range'),
      onPressed: _pick,
      style: OutlinedButton.styleFrom(
        foregroundColor: crm.textPrimary,
        side: BorderSide(color: crm.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      ),
      icon: Icon(Icons.calendar_month_outlined, size: 16, color: crm.primary),
      label: Row(mainAxisSize: MainAxisSize.min, children: [
        Flexible(
          child: Text(r.start == r.end ? fmt.format(r.start) : '${fmt.format(r.start)} – ${fmt.format(r.end)}',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)),
        ),
        const SizedBox(width: 4),
        const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
      ]),
    );
    return FhPanel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        FhTitle(icon: Icons.pie_chart_rounded, title: 'Department-wise Expenses', trailing: [
          FhPills(keyPrefix: 'fh_dept', options: _views, selected: _preset, onSelected: (v) => setState(() => _preset = v)),
          rangeButton,
        ]),
        const SizedBox(height: 14),
        switch (async) {
          AsyncValue(:final value?) => _body(value),
          AsyncValue(:final error?) => AppErrorView(error: error, compact: true, onRetry: () => ref.invalidate(fhDepartmentsProvider(q))),
          _ => const SizedBox(height: 180, child: Center(child: CircularProgressIndicator())),
        },
      ]),
    );
  }

  Widget _body(FhDepartments d) {
    final crm = context.crmColors;
    if (d.rows.isEmpty) {
      return Padding(
        key: const Key('fh_dept_empty'),
        padding: const EdgeInsets.symmetric(vertical: 30),
        child: Text('No expenses in the books for these days.', textAlign: TextAlign.center, style: TextStyle(color: crm.textSecondary)),
      );
    }
    return LayoutBuilder(builder: (context, box) {
      final bars = _DeptBars(rows: d.rows);
      final table = _DeptTable(data: d);
      if (box.maxWidth >= 900) {
        // (no IntrinsicHeight: the bars measure themselves with a LayoutBuilder) — the table carries the line between them
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 11, child: bars),
          const SizedBox(width: 16),
          Expanded(
            flex: 9,
            child: Container(
              padding: const EdgeInsets.only(left: 16),
              decoration: BoxDecoration(border: Border(left: BorderSide(color: crm.border))),
              child: table,
            ),
          ),
        ]);
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [bars, const SizedBox(height: 18), table]);
    });
  }
}

class _DeptBars extends StatelessWidget {
  const _DeptBars({required this.rows});
  final List<FhDepartmentRow> rows;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final (top, step) = fhScale(rows.fold<double>(0, (m, r) => math.max(m, r.amount)));
    final ticks = [for (var v = 0.0; v <= top + step / 2; v += step) v];
    return LayoutBuilder(builder: (context, box) {
      final labelW = math.min(140.0, box.maxWidth * 0.32);
      const valueW = 64.0;
      final track = math.max(10.0, box.maxWidth - labelW - 10 - valueW);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final r in rows)
          Padding(
            key: Key('fh_dept_bar_${r.department}'),
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              SizedBox(
                width: labelW,
                child: Text(r.department, textAlign: TextAlign.right, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: crm.textPrimary)),
              ),
              const SizedBox(width: 10),
              Container(
                width: math.max(2.0, track * (r.amount.clamp(0, top) / top)),
                height: 13,
                decoration: BoxDecoration(color: crm.primary, borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(width: 6),
              Flexible(child: Text(fhMoney(r.amount), maxLines: 1, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: crm.textPrimary))),
            ]),
          ),
        const SizedBox(height: 6),
        // the axis under the bars: 0L … top
        Padding(
          padding: EdgeInsets.only(left: labelW + 10, right: valueW),
          child: Column(children: [
            Container(height: 1, color: crm.border),
            const SizedBox(height: 4),
            SizedBox(
              height: 14,
              child: Stack(clipBehavior: Clip.none, children: [
                for (final t in ticks)
                  Positioned(
                    left: track * (t / top) - 14,
                    width: 28,
                    child: Text(fhAxis(t, top), textAlign: TextAlign.center, style: TextStyle(fontSize: 10.5, color: crm.textSecondary)),
                  ),
              ]),
            ),
          ]),
        ),
      ]);
    });
  }
}

class _DeptTable extends StatelessWidget {
  const _DeptTable({required this.data});
  final FhDepartments data;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    Widget row(String a, String b, String c, {bool head = false, Key? key}) {
      final style = TextStyle(fontSize: 12.5, fontWeight: head ? FontWeight.w700 : FontWeight.w500, color: crm.textPrimary);
      return Container(
        key: key,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: head ? crm.background : null,
          border: Border(bottom: BorderSide(color: crm.border.withValues(alpha: head ? 1 : 0.5))),
        ),
        child: Row(children: [
          Expanded(flex: 5, child: Text(a, maxLines: 1, overflow: TextOverflow.ellipsis, style: style)),
          Expanded(flex: 4, child: Text(b, textAlign: TextAlign.center, maxLines: 1, style: style)),
          Expanded(flex: 3, child: Text(c, textAlign: TextAlign.right, maxLines: 1, style: style)),
        ]),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      row('Department', 'Expense Amount', '% of Total', head: true),
      for (final r in data.rows) row(r.department, fhMoney(r.amount), '${r.pct.toStringAsFixed(1)}%', key: Key('fh_dept_row_${r.department}')),
      row('Total', fhMoney(data.total), '100%', head: true, key: const Key('fh_dept_total')),
    ]);
  }
}
