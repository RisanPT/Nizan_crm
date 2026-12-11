import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/accounts/presentation/widgets/list_common.dart' show rupeesWhole;
import 'package:nizan_crm/features/ceo/data/ceo_sales_models.dart';

// THE CEO'S SALES OVERVIEW — laid out after the mockup the user sent on 2026-12-08 ("Dashboard › Sales"): four figures (leads today,
// leads / conversions / revenue in the period, each against the period before), leads vs conversions with the conversion rate as a
// line, the conversion-rate trend, revenue today / this week / this month with revenue per column, the four lead sources as a donut,
// and a few sentences the figures say. Every figure comes from the server (GET /api/ceo/sales/summary, backend utils/ceoSales.js).
// The charts are drawn by hand (CustomPainter): the screen's rows are IntrinsicHeight, which a chart that measures itself cannot sit in.

/// The colours of the four lead sources (Instagram takes the brand colour).
const kMetaAdColour = Color(0xFFE07A9A);
const kWhatsAppColour = Color(0xFF2E9E5B);
const kAwarenessColour = Color(0xFFF0973A);

/// The conversion-rate line over the leads / conversions bars.
const kRateLineColour = Color(0xFFE0912B);

/// A lead source's colour by its key (instagram · whatsapp · profile_awareness · meta_ads).
Color leadSourceColour(CrmTheme crm, String key) => switch (key) {
  'instagram' => crm.primary,
  'meta_ads' => kMetaAdColour,
  'whatsapp' => kWhatsAppColour,
  _ => kAwarenessColour,
};

/// "MTD", "this week", "last 7 days"… — what the period figures are for, after "Leads" / "Revenue".
String periodShort(String key) => switch (key) {
  'today' => 'today',
  'week' => 'this week',
  'month' => 'MTD',
  'last_month' => 'last month',
  '7d' => 'last 7 days',
  '30d' => 'last 30 days',
  _ => 'in these dates',
};

/// What one column of the charts is: Daily, Weekly or Monthly (custom dates pick by their length on the server).
String bucketWord(List<SummaryBucket> b) {
  if (b.isEmpty) return '';
  final first = b.first;
  if (first.from.isNotEmpty && first.from == first.to) return 'Daily';
  if (first.key.length == 7) return 'Monthly';
  return 'Weekly';
}

/// 16.9 → "16.9", 16.0 → "16".
String pctText(num v) {
  final r = (v * 10).round() / 10;
  return r == r.roundToDouble() ? r.toStringAsFixed(0) : r.toStringAsFixed(1);
}

/// The Overview: the mockup's cards, laid out for the room there is (four figures in a row on a laptop, two by two on a phone).
/// [onDetails] = "View Detailed Report" (the Revenue Analytics tab).
class CeoSalesOverviewBody extends StatelessWidget {
  const CeoSalesOverviewBody(this.s, {super.key, this.onDetails});
  final CeoSalesSummary s;
  final VoidCallback? onDetails;

  static const gap = 14.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final w = c.maxWidth;
      final wide = w >= 1100, medium = w >= 720;
      final kpis = _kpis(compact: !medium);
      final combo = _LeadsVsConversions(s);
      final trend = _ConversionTrend(s);
      final revenue = _RevenuePerformance(s);
      final sources = _LeadSources(s);
      final insights = _Insights(s, onDetails: onDetails);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (medium)
            _row(kpis, gap: 12)
          else ...[
            _row(kpis.sublist(0, 2), gap: 10),
            const SizedBox(height: 10),
            _row(kpis.sublist(2), gap: 10),
          ],
          const SizedBox(height: gap),
          if (medium) _row([combo, trend], flex: const [3, 2]) else ...[combo, const SizedBox(height: gap), trend],
          const SizedBox(height: gap),
          if (wide)
            _row([revenue, sources, insights], flex: const [5, 4, 4])
          else if (medium) ...[
            revenue,
            const SizedBox(height: gap),
            _row([sources, insights]),
          ] else ...[
            revenue,
            const SizedBox(height: gap),
            sources,
            const SizedBox(height: gap),
            insights,
          ],
        ],
      );
    },
  );

  /// Cards side by side, as tall as the tallest ([flex] = their shares of the row).
  static Widget _row(List<Widget> cards, {double gap = gap, List<int>? flex}) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, card) in cards.indexed) ...[if (i > 0) SizedBox(width: gap), Expanded(flex: flex?[i] ?? 1, child: card)],
      ],
    ),
  );

  List<Widget> _kpis({required bool compact}) {
    final short = periodShort(s.periodKey);
    final before = previousPhrase(s.periodKey);
    return [
      SalesKpiCard(
        key: const Key('kpiLeadsToday'),
        label: 'Leads Today',
        value: '${s.leadsToday}',
        icon: Icons.person_add_alt_1_rounded,
        compact: compact,
        foot: SalesDelta(changePct(s.leadsToday, s.leadsYesterday), vs: 'vs yesterday'),
      ),
      SalesKpiCard(
        key: const Key('kpiLeadsPeriod'),
        label: 'Leads $short',
        value: '${s.leads}',
        icon: Icons.groups_rounded,
        compact: compact,
        foot: SalesDelta(changePct(s.leads, s.leadsPrev), vs: 'vs $before'),
      ),
      SalesKpiCard(
        key: const Key('kpiConversions'),
        label: 'Conversions $short',
        value: '${s.conversions}',
        icon: Icons.handshake_rounded,
        compact: compact,
        foot: Builder(
          builder: (context) {
            final crm = context.crmColors;
            return Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${pctText(s.conversionPct)}%',
                    style: TextStyle(fontWeight: FontWeight.w700, color: crm.primary),
                  ),
                  const TextSpan(text: ' conversion rate'),
                ],
              ),
              key: const Key('kpiConversionRate'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: crm.textSecondary),
            );
          },
        ),
      ),
      SalesKpiCard(
        key: const Key('kpiRevenue'),
        label: 'Revenue $short',
        value: rupeesCompact(s.revenue),
        icon: Icons.currency_rupee_rounded,
        compact: compact,
        foot: SalesDelta(changePct(s.revenue, s.revenuePrev), vs: 'vs $before'),
      ),
    ];
  }
}

/// One of the four figures: the label, the figure, what it is against (the icon in a soft circle on the right).
class SalesKpiCard extends StatelessWidget {
  const SalesKpiCard({super.key, required this.label, required this.value, required this.icon, required this.foot, this.compact = false});
  final String label, value;
  final IconData icon;
  final Widget foot;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Container(
      padding: EdgeInsets.fromLTRB(compact ? 12 : 16, 14, compact ? 10 : 14, 14),
      decoration: BoxDecoration(
        color: crm.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: crm.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: crm.textSecondary),
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: TextStyle(fontSize: compact ? 22 : 26, fontWeight: FontWeight.w700, color: crm.textPrimary),
                  ),
                ),
                const SizedBox(height: 8),
                foot,
              ],
            ),
          ),
          if (!compact) ...[
            const SizedBox(width: 8),
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: crm.primary.withValues(alpha: 0.09), shape: BoxShape.circle),
              child: Icon(icon, size: 19, color: crm.primary),
            ),
          ],
        ],
      ),
    );
  }
}

/// "↑ 12% vs yesterday" in green, "↓ 4% vs last month" in red, "— vs last month" when there was nothing before. [upIsGood] false
/// turns the colours round.
class SalesDelta extends StatelessWidget {
  const SalesDelta(this.pct, {super.key, required this.vs, this.upIsGood = true, this.short = false});
  final double? pct;
  final String vs;
  final bool upIsGood, short;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final p = pct;
    final colour = p == null || p == 0 ? crm.textSecondary : ((p > 0) == upIsGood ? crm.success : crm.destructive);
    final arrow = p == null || p == 0 ? null : (p > 0 ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded);
    final figure = p == null ? '—' : '${pctText(p.abs())}%';
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (arrow != null)
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(arrow, size: 13, color: colour),
          ),
        Flexible(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: figure,
                  style: TextStyle(fontWeight: FontWeight.w700, color: colour),
                ),
                if (!short) TextSpan(text: ' $vs'),
              ],
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, color: crm.textSecondary),
          ),
        ),
      ],
    );
  }
}

/// A white card with a title (and a line under it, and something on the right).
class SalesCard extends StatelessWidget {
  const SalesCard({super.key, required this.title, required this.child, this.subtitle, this.trailing});
  final String title;
  final String? subtitle;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: crm.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: crm.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: crm.textPrimary),
                ),
              ),
              ?trailing,
            ],
          ),
          if (subtitle != null) ...[const SizedBox(height: 2), Text(subtitle!, style: TextStyle(fontSize: 11.5, color: crm.textSecondary))],
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

/// A dot and its words, for a chart's legend ([line] = a short stroke instead of a dot).
class _Key extends StatelessWidget {
  const _Key(this.label, this.colour, {this.line = false});
  final String label;
  final Color colour;
  final bool line;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: line ? 14 : 10,
        height: line ? 3 : 10,
        decoration: BoxDecoration(color: colour, borderRadius: BorderRadius.circular(line ? 2 : 3)),
      ),
      const SizedBox(width: 6),
      Text(label, style: TextStyle(fontSize: 11.5, color: context.crmColors.textSecondary)),
    ],
  );
}

/// The chart text's style (the app's font, small).
TextStyle _axisStyle(BuildContext context) => DefaultTextStyle.of(context).style.copyWith(fontSize: 10.5, height: 1.1);

// ── the cards ─────────────────────────────────────────────────────────────────

/// Leads and conversions per column as bars, the conversion rate over them as a line (its scale on the right).
class _LeadsVsConversions extends StatelessWidget {
  const _LeadsVsConversions(this.s);
  final CeoSalesSummary s;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final past = s.buckets.where((b) => !b.future).toList();
    return SalesCard(
      key: const Key('ceoSalesLeadsVsConversions'),
      title: '${bucketWord(s.buckets)} Leads vs Conversions'.trim(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              _Key('Leads', crm.primary),
              const _Key('Conversions', kMetaAdColour),
              const _Key('Conversion %', kRateLineColour, line: true),
            ],
          ),
          const SizedBox(height: 10),
          Semantics(
            label: [
              for (final b in past) '${b.label}: ${b.leads} leads, ${b.conversions} conversions (${pctText(b.conversionPct)}%)',
            ].join('; '),
            child: SizedBox(
              height: 220,
              child: CustomPaint(
                key: const Key('ceoSalesComboChart'),
                size: Size.infinite,
                painter: LeadsConversionsPainter(
                  buckets: s.buckets,
                  leadColour: crm.primary,
                  convColour: kMetaAdColour,
                  lineColour: kRateLineColour,
                  gridColour: crm.border,
                  textStyle: _axisStyle(context).copyWith(color: crm.textSecondary),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The conversion rate per column as a line with the area under it.
class _ConversionTrend extends StatelessWidget {
  const _ConversionTrend(this.s);
  final CeoSalesSummary s;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final past = s.buckets.where((b) => !b.future).toList();
    return SalesCard(
      key: const Key('ceoSalesConversionTrend'),
      title: 'Conversion Rate Trend',
      subtitle: 'Booked leads ÷ leads, ${pctText(s.conversionPct)}% ${periodPhrase(s.periodKey)}',
      child: Semantics(
        label: [for (final b in past) '${b.label}: ${pctText(b.conversionPct)}%'].join('; '),
        child: SizedBox(
          height: 220,
          child: CustomPaint(
            key: const Key('ceoSalesTrendChart'),
            size: Size.infinite,
            painter: ConversionTrendPainter(
              buckets: s.buckets,
              colour: crm.primary,
              gridColour: crm.border,
              textStyle: _axisStyle(context).copyWith(color: crm.textSecondary),
            ),
          ),
        ),
      ),
    );
  }
}

/// Revenue today, this week and this month — each against the same days before — and revenue per column as bars; the month's target
/// under them when one is set.
class _RevenuePerformance extends StatelessWidget {
  const _RevenuePerformance(this.s);
  final CeoSalesSummary s;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final t = s.target;
    Widget stat(String key, String label, double now, double before, String vs) => Expanded(
      child: Tooltip(
        message: '${rupeesWhole(before)} $vs',
        child: Container(
          key: Key(key),
          padding: const EdgeInsets.fromLTRB(10, 9, 8, 9),
          decoration: BoxDecoration(color: crm.primary.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(10)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: crm.textSecondary),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  rupeesWhole(now),
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: crm.textPrimary),
                ),
              ),
              const SizedBox(height: 4),
              SalesDelta(changePct(now, before), vs: vs, short: true),
            ],
          ),
        ),
      ),
    );

    return SalesCard(
      key: const Key('ceoSalesRevenuePerf'),
      title: 'Revenue Performance',
      subtitle: 'Bookings made · package + add-ons · cancelled left out',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                stat('revToday', 'Today', s.revToday, s.revYesterday, 'yesterday'),
                const SizedBox(width: 8),
                stat('revWeek', 'This Week', s.revWeek, s.revWeekBefore, 'the same days last week'),
                const SizedBox(width: 8),
                stat('revMonth', 'This Month', s.revMonth, s.revMonthBefore, 'the same days last month'),
              ],
            ),
          ),
          if (t != null) ...[const SizedBox(height: 12), _TargetBar(t)],
          const SizedBox(height: 12),
          Text(
            '${bucketWord(s.buckets)} revenue'.trim(),
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: crm.textPrimary),
          ),
          const SizedBox(height: 6),
          Semantics(
            label: [for (final b in s.buckets.where((b) => !b.future)) '${b.label}: ${rupeesWhole(b.revenue)}'].join('; '),
            child: SizedBox(
              height: 170,
              child: CustomPaint(
                key: const Key('ceoSalesRevenueChart'),
                size: Size.infinite,
                painter: RevenueBarsPainter(
                  buckets: s.buckets,
                  colour: crm.primary,
                  gridColour: crm.border,
                  textStyle: _axisStyle(context).copyWith(color: crm.textSecondary),
                  valueStyle: _axisStyle(context).copyWith(color: crm.textPrimary, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The month's sales target: how much is sold, and where it should be by today.
class _TargetBar extends StatelessWidget {
  const _TargetBar(this.t);
  final SummaryTarget t;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final ahead = t.achievedPct >= t.expectedPct;
    return Column(
      key: const Key('ceoSalesTarget'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: '${t.monthLabel} target ${rupeesCompact(t.amount)} · '),
              TextSpan(
                text: '${pctText(t.achievedPct)}% sold',
                style: TextStyle(fontWeight: FontWeight.w700, color: ahead ? crm.success : crm.warning),
              ),
              TextSpan(text: ' (${pctText(t.expectedPct)}% of the month gone)'),
            ],
          ),
          style: TextStyle(fontSize: 11.5, color: crm.textSecondary),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 8,
          child: CustomPaint(
            painter: _TargetPainter(
              achieved: t.achievedPct / 100,
              expected: t.expectedPct / 100,
              fill: ahead ? crm.success : crm.warning,
              track: crm.primary.withValues(alpha: 0.10),
              mark: crm.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _TargetPainter extends CustomPainter {
  _TargetPainter({required this.achieved, required this.expected, required this.fill, required this.track, required this.mark});
  final double achieved, expected;
  final Color fill, track, mark;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(size.height / 2);
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, r), Paint()..color = track);
    final w = size.width * achieved.clamp(0.0, 1.0);
    if (w > 0) canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, size.height), r), Paint()..color = fill);
    final x = size.width * expected.clamp(0.0, 1.0);
    canvas.drawLine(
      Offset(x, -2),
      Offset(x, size.height + 2),
      Paint()
        ..color = mark
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_TargetPainter old) =>
      old.achieved != achieved || old.expected != expected || old.fill != fill || old.track != track || old.mark != mark;
}

/// The four lead sources: a donut with the period's leads in the middle, and each source's count and share.
class _LeadSources extends StatelessWidget {
  const _LeadSources(this.s);
  final CeoSalesSummary s;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final total = s.sources.fold<int>(0, (a, x) => a + x.count);
    return SalesCard(
      key: const Key('ceoSalesLeadSources'),
      title: 'Lead Sources',
      subtitle: 'Leads ${periodPhrase(s.periodKey)}',
      child: Center(
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 22,
          runSpacing: 16,
          children: [
            SizedBox(
              width: 140,
              height: 140,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      key: const Key('ceoSalesDonut'),
                      painter: SourceDonutPainter(
                        values: [for (final x in s.sources) x.count.toDouble()],
                        colours: [for (final x in s.sources) leadSourceColour(crm, x.key)],
                        track: crm.primary.withValues(alpha: 0.08),
                      ),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$total',
                        key: const Key('ceoSalesDonutTotal'),
                        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: crm.textPrimary),
                      ),
                      Text('Total leads', style: TextStyle(fontSize: 11, color: crm.textSecondary)),
                    ],
                  ),
                ],
              ),
            ),
            SizedBox(
              width: 212,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final x in s.sources)
                    Padding(
                      key: Key('source_${x.key}'),
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(color: leadSourceColour(crm, x.key), borderRadius: BorderRadius.circular(3)),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              x.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12.5, color: crm.textPrimary),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text('${x.count}', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
                          SizedBox(
                            width: 46,
                            child: Text(
                              '${pctText(x.pct)}%',
                              textAlign: TextAlign.right,
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: crm.textPrimary),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A few sentences the figures say (from the server), and "View Detailed Report".
class _Insights extends StatelessWidget {
  const _Insights(this.s, {this.onDetails});
  final CeoSalesSummary s;
  final VoidCallback? onDetails;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return SalesCard(
      key: const Key('ceoSalesInsights'),
      title: 'Recent Insights',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (s.insights.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text('Nothing stands out yet.', style: TextStyle(fontSize: 13, color: crm.textSecondary)),
            ),
          for (final (i, x) in s.insights.indexed)
            Padding(
              key: Key('insight_$i'),
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    switch (x.tone) {
                      'good' => Icons.check_circle_rounded,
                      'bad' => Icons.error_rounded,
                      _ => Icons.info_rounded,
                    },
                    size: 18,
                    color: switch (x.tone) {
                      'good' => crm.success,
                      'bad' => crm.destructive,
                      _ => crm.primary,
                    },
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(x.text, style: TextStyle(fontSize: 13, height: 1.35, color: crm.textPrimary)),
                  ),
                ],
              ),
            ),
          if (onDetails != null) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('ceoSalesDetails'),
              onPressed: onDetails,
              style: OutlinedButton.styleFrom(
                foregroundColor: crm.primary,
                side: BorderSide(color: crm.primary.withValues(alpha: 0.4)),
                visualDensity: VisualDensity.compact,
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: Text('View Detailed Report', maxLines: 1, overflow: TextOverflow.ellipsis)),
                  SizedBox(width: 6),
                  Icon(Icons.arrow_forward_rounded, size: 16),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ── the charts ────────────────────────────────────────────────────────────────

/// A round step for an axis of four steps that reaches [raw] ([whole] = counts: no step under 1, none with a fraction).
double niceStep(double raw, {bool whole = false}) {
  if (raw <= 0) return 1;
  final e = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
  const ms = [1.0, 1.5, 2.0, 2.5, 3.0, 4.0, 5.0, 6.0, 8.0, 10.0];
  for (final m in ms) {
    final s = m * e;
    if (s >= raw - 1e-9 && (!whole || s == s.roundToDouble())) return s;
  }
  return 10 * e;
}

String _count(double v) {
  if (v >= 1000) return '${pctText(v / 1000)}k';
  return v.toStringAsFixed(0);
}

TextPainter _text(String t, TextStyle style, {double maxWidth = double.infinity}) => TextPainter(
  text: TextSpan(text: t, style: style),
  textDirection: TextDirection.ltr,
  maxLines: 1,
  ellipsis: '…',
)..layout(maxWidth: math.max(0, maxWidth));

/// Four grid lines from 0 to [max] across [chart], their figures on the left ([left]) and/or right ([right]).
void _grid(
  Canvas canvas,
  Rect chart,
  Color colour,
  TextStyle style, {
  String Function(double)? left,
  String Function(double)? right,
  double max = 1,
  double rightMax = 1,
}) {
  final paint = Paint()
    ..color = colour.withValues(alpha: 0.7)
    ..strokeWidth = 1;
  for (var i = 0; i <= 4; i++) {
    final y = chart.bottom - chart.height * i / 4;
    canvas.drawLine(Offset(chart.left, y), Offset(chart.right, y), paint);
    if (left != null) {
      final p = _text(left(max * i / 4), style);
      p.paint(canvas, Offset(chart.left - p.width - 6, y - p.height / 2));
    }
    if (right != null) {
      final p = _text(right(rightMax * i / 4), style);
      p.paint(canvas, Offset(chart.right + 6, y - p.height / 2));
    }
  }
}

/// The columns' names under [chart] — every other (or fewer) when they would run into each other; columns after today faded.
void _xLabels(Canvas canvas, Rect chart, List<SummaryBucket> b, TextStyle style) {
  if (b.isEmpty) return;
  final slot = chart.width / b.length;
  final widest = b.fold<double>(0, (m, x) => math.max(m, _text(x.label, style).width));
  final stride = math.max(1, ((widest + 6) / slot).ceil());
  for (var i = 0; i < b.length; i += stride) {
    final x = b[i];
    final p = _text(x.label, x.future ? style.copyWith(color: style.color?.withValues(alpha: 0.45)) : style, maxWidth: slot * stride - 2);
    p.paint(canvas, Offset(chart.left + slot * (i + 0.5) - p.width / 2, chart.bottom + 7));
  }
}

/// Grouped bars (leads, conversions) per column on the left scale, the conversion rate as a line with dots on the right scale.
/// Columns after today get their name only.
class LeadsConversionsPainter extends CustomPainter {
  LeadsConversionsPainter({
    required this.buckets,
    required this.leadColour,
    required this.convColour,
    required this.lineColour,
    required this.gridColour,
    required this.textStyle,
  });
  final List<SummaryBucket> buckets;
  final Color leadColour, convColour, lineColour, gridColour;
  final TextStyle textStyle;

  /// The scales: counts to [countMax], the rate to [pctMax] (both four round steps).
  double get countMax => 4 * niceStep(buckets.fold<int>(0, (m, b) => math.max(m, b.leads)) * 1.1 / 4, whole: true);
  double get pctMax => math.min(100, 4 * niceStep(math.max(4, buckets.fold<double>(0, (m, b) => math.max(m, b.conversionPct))) * 1.15 / 4));

  @override
  void paint(Canvas canvas, Size size) {
    if (buckets.isEmpty || size.width <= 0) return;
    final cMax = countMax, pMax = pctMax;
    final leftW = _text(_count(cMax), textStyle).width + 8;
    final rightW = _text('${pctText(pMax)}%', textStyle).width + 8;
    final chart = Rect.fromLTRB(leftW, 14, size.width - rightW, size.height - 22);
    _grid(canvas, chart, gridColour, textStyle, left: _count, right: (v) => '${pctText(v)}%', max: cMax, rightMax: pMax);
    _xLabels(canvas, chart, buckets, textStyle);

    final slot = chart.width / buckets.length;
    final barW = math.min(18.0, slot * 0.3);
    final roomForFigures = slot >= 44;
    final figure = textStyle.copyWith(fontSize: 9.5, fontWeight: FontWeight.w600);
    double y(num v, double max) => chart.bottom - chart.height * (v / max).clamp(0.0, 1.0);
    void bar(double left, num v, Color c) {
      final top = y(v, cMax);
      final h = chart.bottom - top;
      if (h > 0) {
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(left, top, barW, h),
            topLeft: const Radius.circular(3),
            topRight: const Radius.circular(3),
          ),
          Paint()..color = c,
        );
      }
      if (roomForFigures) {
        final p = _text('$v', figure.copyWith(color: c));
        p.paint(canvas, Offset(left + barW / 2 - p.width / 2, top - p.height - 2));
      }
    }

    final points = <Offset>[];
    for (final (i, b) in buckets.indexed) {
      if (b.future) continue;
      final cx = chart.left + slot * (i + 0.5);
      bar(cx - barW - 1.5, b.leads, leadColour);
      bar(cx + 1.5, b.conversions, convColour);
      points.add(Offset(cx, y(b.conversionPct, pMax)));
    }
    if (points.isEmpty) return;
    final line = Paint()
      ..color = lineColour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round;
    if (points.length > 1) canvas.drawPath(Path()..addPolygon(points, false), line);
    for (final p in points) {
      canvas.drawCircle(p, 3.5, Paint()..color = Colors.white);
      canvas.drawCircle(p, 3.5, line);
    }
  }

  @override
  bool shouldRepaint(LeadsConversionsPainter old) =>
      old.buckets != buckets ||
      old.leadColour != leadColour ||
      old.convColour != convColour ||
      old.lineColour != lineColour ||
      old.gridColour != gridColour ||
      old.textStyle != textStyle;
}

/// The conversion rate per column: a line, dots, the area under it softly filled, each dot's figure over it when there is room.
class ConversionTrendPainter extends CustomPainter {
  ConversionTrendPainter({required this.buckets, required this.colour, required this.gridColour, required this.textStyle});
  final List<SummaryBucket> buckets;
  final Color colour, gridColour;
  final TextStyle textStyle;

  double get pctMax => math.min(100, 4 * niceStep(math.max(4, buckets.fold<double>(0, (m, b) => math.max(m, b.conversionPct))) * 1.2 / 4));

  @override
  void paint(Canvas canvas, Size size) {
    if (buckets.isEmpty || size.width <= 0) return;
    final pMax = pctMax;
    final leftW = _text('${pctText(pMax)}%', textStyle).width + 8;
    final chart = Rect.fromLTRB(leftW, 16, size.width - 8, size.height - 22);
    _grid(canvas, chart, gridColour, textStyle, left: (v) => '${pctText(v)}%', max: pMax);
    _xLabels(canvas, chart, buckets, textStyle);
    final slot = chart.width / buckets.length;
    final points = <Offset>[
      for (final (i, b) in buckets.indexed)
        if (!b.future) Offset(chart.left + slot * (i + 0.5), chart.bottom - chart.height * (b.conversionPct / pMax).clamp(0.0, 1.0)),
    ];
    if (points.isEmpty) return;
    if (points.length > 1) {
      // down from the first dot, along the line, down from the last dot (addPolygon would start a separate shape)
      final area = Path()..moveTo(points.first.dx, chart.bottom);
      for (final p in points) {
        area.lineTo(p.dx, p.dy);
      }
      area
        ..lineTo(points.last.dx, chart.bottom)
        ..close();
      canvas.drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [colour.withValues(alpha: 0.28), colour.withValues(alpha: 0.02)],
          ).createShader(chart),
      );
    }
    final line = Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeJoin = StrokeJoin.round;
    if (points.length > 1) canvas.drawPath(Path()..addPolygon(points, false), line);
    final figure = textStyle.copyWith(fontSize: 9.5, fontWeight: FontWeight.w700, color: colour);
    final past = buckets.where((b) => !b.future).toList();
    for (final (i, p) in points.indexed) {
      canvas.drawCircle(p, 3.5, Paint()..color = Colors.white);
      canvas.drawCircle(p, 3.5, line);
      if (slot >= 38) {
        final t = _text('${pctText(past[i].conversionPct)}%', figure);
        t.paint(canvas, Offset(p.dx - t.width / 2, p.dy - t.height - 6));
      }
    }
  }

  @override
  bool shouldRepaint(ConversionTrendPainter old) =>
      old.buckets != buckets || old.colour != colour || old.gridColour != gridColour || old.textStyle != textStyle;
}

/// Revenue per column as bars, each with its figure (₹3.5L) over it when there is room.
class RevenueBarsPainter extends CustomPainter {
  RevenueBarsPainter({
    required this.buckets,
    required this.colour,
    required this.gridColour,
    required this.textStyle,
    required this.valueStyle,
  });
  final List<SummaryBucket> buckets;
  final Color colour, gridColour;
  final TextStyle textStyle, valueStyle;

  double get revenueMax => 4 * niceStep(buckets.fold<double>(0, (m, b) => math.max(m, b.revenue)) * 1.15 / 4, whole: true);

  @override
  void paint(Canvas canvas, Size size) {
    if (buckets.isEmpty || size.width <= 0) return;
    final rMax = revenueMax;
    final leftW = _text(rupeesCompact(rMax), textStyle).width + 8;
    final chart = Rect.fromLTRB(leftW, 16, size.width - 4, size.height - 22);
    _grid(canvas, chart, gridColour, textStyle, left: rupeesCompact, max: rMax);
    _xLabels(canvas, chart, buckets, textStyle);
    final slot = chart.width / buckets.length;
    final barW = math.min(30.0, slot * 0.5);
    final figures = slot >= 40;
    for (final (i, b) in buckets.indexed) {
      if (b.future) continue;
      final cx = chart.left + slot * (i + 0.5);
      final top = chart.bottom - chart.height * (b.revenue / rMax).clamp(0.0, 1.0);
      if (chart.bottom - top > 0) {
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTRB(cx - barW / 2, top, cx + barW / 2, chart.bottom),
            topLeft: const Radius.circular(4),
            topRight: const Radius.circular(4),
          ),
          Paint()..color = colour.withValues(alpha: 0.85),
        );
      }
      if (figures && b.revenue > 0) {
        final p = _text(rupeesCompact(b.revenue), valueStyle.copyWith(fontSize: 9.5), maxWidth: slot);
        p.paint(canvas, Offset(cx - p.width / 2, top - p.height - 2));
      }
    }
  }

  @override
  bool shouldRepaint(RevenueBarsPainter old) =>
      old.buckets != buckets ||
      old.colour != colour ||
      old.gridColour != gridColour ||
      old.textStyle != textStyle ||
      old.valueStyle != valueStyle;
}

/// A donut of [values] in [colours] (a small gap between pieces), over a [track] ring — the ring alone when they are all 0.
class SourceDonutPainter extends CustomPainter {
  SourceDonutPainter({required this.values, required this.colours, required this.track, this.thickness = 22});
  final List<double> values;
  final List<Color> colours;
  final Color track;
  final double thickness;

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.min(size.width, size.height) / 2 - thickness / 2;
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: r);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = thickness;
    canvas.drawArc(rect, 0, 2 * math.pi, false, ring..color = track);
    final total = values.fold<double>(0, (a, v) => a + v);
    if (total <= 0) return;
    final pieces = values.where((v) => v > 0).length;
    final gap = pieces > 1 ? 0.025 : 0.0;
    var start = -math.pi / 2;
    for (final (i, v) in values.indexed) {
      if (v <= 0) continue;
      final sweep = 2 * math.pi * v / total;
      canvas.drawArc(rect, start + gap / 2, math.max(0.001, sweep - gap), false, ring..color = colours[i % colours.length]);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(SourceDonutPainter old) =>
      old.values != values || old.colours != colours || old.track != track || old.thickness != thickness;
}
