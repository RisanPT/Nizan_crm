import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/marketing/data/campaign_hub_models.dart';
import 'package:nizan_crm/features/marketing/data/marketing_revenue_models.dart';
import 'package:nizan_crm/features/marketing/presentation/campaignhub/campaign_detail.dart';
import 'package:nizan_crm/features/marketing/presentation/campaignhub/hub_export.dart';
import 'package:nizan_crm/features/marketing/presentation/campaignhub/hub_widgets.dart';
import 'package:nizan_crm/features/marketing/presentation/kit/mkt_kit.dart';
import 'package:nizan_crm/features/marketing/services/campaign_hub_service.dart';

/// Campaigns → Revenue & ROI: what marketing brought in against what it cost, for the shared dates and brand (backend
/// utils/marketingRevenue.js — models in marketing_revenue_models.dart).
///  • Marketing revenue: live bookings MADE in the dates whose lead came from marketing — a campaign, or Instagram, paid / Meta / trial ads,
///    YouTube, the website. Ex-GST, after discount. WhatsApp organic, reference and walk-in count only when the lead carries a campaign.
///  • Marketing cost: ad spend + offline / events costs (the daily records) + shoot costs the Finance Head approved.
///  • Return = revenue ÷ cost (₹ back for each ₹1); ROI = (revenue − cost) ÷ cost.
class HubRevenueTab extends ConsumerWidget {
  const HubRevenueTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(hubRevenueProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(hubRevenueProvider),
      child: async.when(
        loading: () => ListView(children: const [SizedBox(height: 200), Center(child: CircularProgressIndicator())]),
        error: (e, _) => ListView(children: [AppErrorView(error: e, onRetry: () => ref.invalidate(hubRevenueProvider))]),
        data: (r) {
          final rev = r.kpi('revenue');
          final ret = r.kpi('return');
          final roi = r.kpi('roiPct');
          final share = r.kpi('share');
          final delta = hubDelta(rev.change);
          final bookingsDelta = hubDelta(r.kpi('bookings').change);
          final returnDelta = hubDelta(ret.change);
          return ListView(
            key: const Key('hub_revenue_list'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(children: [
                  Expanded(child: Text('Bookings made in these dates from marketing leads, ex-GST · compared with ${hubDay(r.previousFrom, pattern: 'd MMM')} – ${hubDay(r.previousTo, pattern: 'd MMM')}', maxLines: 2, overflow: TextOverflow.ellipsis, style: mktText(11.5, color: Mkt.inkSoft))),
                  const SizedBox(width: 8),
                  _ExportButton(report: r),
                ]),
              ),
              if (r.truncated)
                Container(
                  key: const Key('rv_truncated'),
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Mkt.tint(Mkt.warn, 0.1), borderRadius: BorderRadius.circular(10)),
                  child: Text('These dates hold more bookings than one view reads: the figures may be short. Choose fewer dates.', style: mktText(12)),
                ),
              MktKpiRow(minWidth: 176, children: [
                MktKpiCard(key: const Key('rv_kpi_revenue'), icon: Icons.currency_rupee_rounded, value: hubInr(rev.now, compact: true), label: 'Marketing Revenue', note: delta?.text, good: delta?.good, tint: Mkt.primary),
                MktKpiCard(key: const Key('rv_kpi_bookings'), icon: Icons.event_available_outlined, value: hubCount(r.kpi('bookings').now), label: 'Bookings from Marketing', note: bookingsDelta?.text, good: bookingsDelta?.good, tint: Mkt.pink),
                MktKpiCard(key: const Key('rv_kpi_cost'), icon: Icons.payments_outlined, value: hubInr(r.kpi('cost').now, compact: true), label: 'Marketing Cost', note: 'Ads, offline & approved shoots', tint: Mkt.warn),
                MktKpiCard(
                  key: const Key('rv_kpi_return'),
                  icon: Icons.trending_up_rounded,
                  value: ret.now == null ? '—' : hubRatio(ret.now),
                  label: 'Return on Marketing',
                  note: ret.now == null ? 'No cost in these dates' : 'ROI ${hubPct(roi.now, digits: 1)}${returnDelta == null ? '' : ' · ${returnDelta.text}'}',
                  good: ret.now == null ? null : ret.now! >= 1,
                  tint: Mkt.good,
                ),
                MktKpiCard(key: const Key('rv_kpi_share'), icon: Icons.pie_chart_outline_rounded, value: hubPct(share.now, digits: 1), label: 'Share of All Sales', note: 'of ${hubInr(r.allRevenue, compact: true)} · ${hubCount(r.allBookings)} bookings', tint: Mkt.blue),
                MktKpiCard(key: const Key('rv_kpi_avg'), icon: Icons.receipt_long_outlined, value: hubInr(r.kpi('avgBooking').now, compact: true), label: 'Average Booking', note: 'Marketing bookings', tint: Mkt.teal),
              ]),
              const SizedBox(height: 12),
              MktGrid(rows: [
                [(7, _TrendCard(r: r)), (5, _CostCard(c: r.costs))],
                [(12, _CampaignsCard(r: r))],
                [(12, _SourcesCard(r: r))],
              ]),
              const SizedBox(height: 10),
              Text(
                'Marketing revenue counts a booking when its lead came from a campaign, or from Instagram, paid / Meta / trial ads, YouTube or the website. WhatsApp organic, reference and walk-in leads count only when they carry a campaign. Cancelled shoots are left out; shoot costs not approved yet are shown apart and not counted.',
                key: const Key('rv_rules'),
                style: mktText(11, color: Mkt.inkSoft, height: 1.35),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TrendCard extends StatelessWidget {
  const _TrendCard({required this.r});
  final RevenueReport r;

  @override
  Widget build(BuildContext context) {
    final empty = r.trend.every((b) => b.revenue == 0 && b.cost == 0);
    final series = [
      HubSeries('Revenue (₹)', Mkt.primaryLight, [for (final b in r.trend) b.revenue]),
      HubSeries('Cost (₹)', Mkt.warn, [for (final b in r.trend) b.cost]),
    ];
    final step = r.trend.length < 2 ? '' : (r.trend.first.from == r.trend.first.to ? 'day by day' : (r.trend.first.key.length == 7 ? 'month by month' : 'week by week'));
    return MktCard(
      title: 'Revenue vs Cost',
      icon: Icons.show_chart_rounded,
      subtitle: step.isEmpty ? 'In these dates' : 'In these dates, $step',
      child: empty
          ? const MktEmpty('No marketing revenue or cost in these dates.', icon: Icons.show_chart_rounded, height: 200)
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              HubLegend(series: series),
              const SizedBox(height: 8),
              KeyedSubtree(key: const Key('rv_trend'), child: HubChart(days: [for (final b in r.trend) b.from], series: series, height: 200, valueLabel: (v) => hubInr(v, compact: true))),
            ]),
    );
  }
}

class _CostCard extends StatelessWidget {
  const _CostCard({required this.c});
  final RevenueCosts c;

  Widget _line(String key, String label, double v, {bool strong = false}) => Padding(
        key: Key(key),
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Expanded(child: Text(label, style: mktText(12.5, weight: strong ? FontWeight.w800 : FontWeight.w600))),
          Text(hubInr(v), style: mktText(12.5, weight: strong ? FontWeight.w800 : FontWeight.w600)),
        ]),
      );

  @override
  Widget build(BuildContext context) => MktCard(
        title: 'What Marketing Cost',
        icon: Icons.account_balance_wallet_outlined,
        subtitle: 'In these dates',
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _line('rv_cost_ads', 'Ad spend', c.adSpend),
          _line('rv_cost_offline', 'Offline & events', c.offlineEvents),
          _line('rv_cost_shoots', 'Shoots (approved)', c.shoots),
          _line('rv_cost_free', c.freeWorksCount > 0 ? 'Free works (${c.freeWorksCount})' : 'Free works', c.freeWorks),
          const Divider(height: 12),
          _line('rv_cost_total', 'Total', c.total, strong: true),
          if (c.shootsAwaiting > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('${hubInr(c.shootsAwaiting)} of shoot costs are waiting for the Finance Head and are not counted yet.', key: const Key('rv_cost_awaiting'), style: mktText(11.5, color: Mkt.warn, weight: FontWeight.w600)),
            ),
          if (c.freeWorksCount > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Free works = influencer collaborations, marketing shoots and complimentary works: their artists, travel, vehicles and '
                'freelancers. They gave ${hubInr(c.valueGiven)} of work at client prices (not counted as cost).',
                key: const Key('rv_cost_free_note'),
                style: mktText(11.5, color: Mkt.inkSoft),
              ),
            ),
        ]),
      );
}

class _CampaignsCard extends ConsumerWidget {
  const _CampaignsCard({required this.r});
  final RevenueReport r;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = r.campaigns;
    return MktCard(
      title: 'By Campaign',
      icon: Icons.campaign_outlined,
      subtitle: 'Spend in these dates, and the bookings its leads made',
      child: rows.isEmpty && r.untaggedBookings == 0
          ? const MktEmpty('No campaign spent or sold in these dates.', icon: Icons.campaign_outlined, height: 110)
          : MktTable(
              key: const Key('rv_campaigns'),
              minWidth: 760,
              columns: const [MktCol('Campaign', flex: 5), MktCol('Platform', flex: 3), MktCol('Spend', flex: 3, align: Alignment.centerRight), MktCol('Bookings', flex: 2, align: Alignment.centerRight), MktCol('Revenue', flex: 3, align: Alignment.centerRight), MktCol('Return', flex: 2, align: Alignment.centerRight)],
              onRowTap: (i) {
                if (i < rows.length && rows[i].status.isNotEmpty) showCampaignDetail(context, ref, rows[i].id);
              },
              rowKeys: [for (final c in rows) Key('rv_campaign_${c.id}'), if (r.untaggedBookings > 0) const Key('rv_untagged')],
              rows: [
                for (final c in rows)
                  [
                    Text(c.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: mktText(12.5, weight: FontWeight.w700)),
                    Text(c.platformLabel.isNotEmpty ? c.platformLabel : hubPlatformLabel(c.platform), maxLines: 1, overflow: TextOverflow.ellipsis, style: mktText(12)),
                    Text(hubInr(c.spend, compact: true), style: mktText(12)),
                    Text(hubCount(c.bookings), style: mktText(12)),
                    Text(hubInr(c.revenue, compact: true), style: mktText(12, weight: FontWeight.w700)),
                    Text(c.ret == null ? '—' : hubRatio(c.ret), style: mktText(12, color: c.ret == null ? Mkt.inkSoft : (c.ret! >= 1 ? Mkt.good : Mkt.bad), weight: FontWeight.w700)),
                  ],
                if (r.untaggedBookings > 0)
                  [
                    Text('No campaign (organic marketing)', maxLines: 2, overflow: TextOverflow.ellipsis, style: mktText(12.5, weight: FontWeight.w700, color: Mkt.inkSoft)),
                    Text('Instagram, YouTube, website', maxLines: 1, overflow: TextOverflow.ellipsis, style: mktText(11.5, color: Mkt.inkSoft)),
                    Text('—', style: mktText(12, color: Mkt.inkSoft)),
                    Text(hubCount(r.untaggedBookings), style: mktText(12)),
                    Text(hubInr(r.untaggedRevenue, compact: true), style: mktText(12, weight: FontWeight.w700)),
                    Text('—', style: mktText(12, color: Mkt.inkSoft)),
                  ],
              ],
            ),
    );
  }
}

class _SourcesCard extends StatelessWidget {
  const _SourcesCard({required this.r});
  final RevenueReport r;

  @override
  Widget build(BuildContext context) => MktCard(
        title: 'All Sales by Lead Source',
        icon: Icons.hub_outlined,
        subtitle: 'Every booking made in these dates; the marketing part of each source',
        child: r.sources.isEmpty
            ? const MktEmpty('No bookings were made in these dates.', icon: Icons.hub_outlined, height: 110)
            : MktTable(
                key: const Key('rv_sources'),
                minWidth: 700,
                columns: const [MktCol('Source', flex: 5), MktCol('Bookings', flex: 2, align: Alignment.centerRight), MktCol('Revenue', flex: 3, align: Alignment.centerRight), MktCol('From marketing', flex: 3, align: Alignment.centerRight), MktCol('Marketing revenue', flex: 3, align: Alignment.centerRight)],
                rowKeys: [for (final s in r.sources) Key('rv_source_${s.key}')],
                rows: [
                  for (final s in r.sources)
                    [
                      Row(children: [
                        Flexible(child: Text(s.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: mktText(12.5, weight: FontWeight.w700))),
                        if (s.marketingSource) ...[const SizedBox(width: 6), const MktChip('Marketing', color: Mkt.primaryLight)],
                      ]),
                      Text(hubCount(s.bookings), style: mktText(12)),
                      Text(hubInr(s.revenue, compact: true), style: mktText(12)),
                      Text(hubCount(s.marketingBookings), style: mktText(12)),
                      Text(hubInr(s.marketingRevenue, compact: true), style: mktText(12, weight: FontWeight.w700)),
                    ],
                ],
              ),
      );
}

/// "Export CSV": the figures of the tab as one file — the cards, the costs, the campaigns and the sources.
class _ExportButton extends ConsumerStatefulWidget {
  const _ExportButton({required this.report});
  final RevenueReport report;

  @override
  ConsumerState<_ExportButton> createState() => _ExportButtonState();
}

/// The rows of the Revenue & ROI CSV.
List<List<Object?>> revenueCsvRows(RevenueReport r) {
  return [
    ['Marketing Revenue', '${r.from} to ${r.to}', 'Brand: ${r.brand}'],
    [],
    ['Figure', 'This period', 'Period before', 'Change %'],
    for (final k in const [('revenue', 'Marketing revenue (ex-GST)'), ('bookings', 'Bookings from marketing'), ('cost', 'Marketing cost'), ('return', 'Return (revenue ÷ cost)'), ('roiPct', 'ROI %'), ('share', 'Share of all sales %'), ('avgBooking', 'Average booking')])
      [k.$2, r.kpi(k.$1).now, r.kpi(k.$1).before, r.kpi(k.$1).change],
    ['All sales (revenue)', r.allRevenue],
    ['All sales (bookings)', r.allBookings],
    [],
    ['Cost', 'Amount'],
    ['Ad spend', r.costs.adSpend],
    ['Offline & events', r.costs.offlineEvents],
    ['Shoots (approved)', r.costs.shoots],
    ['Free works (influencer / marketing shoot / complimentary)', r.costs.freeWorks],
    ['Total', r.costs.total],
    ['Free works: value given at client prices (not counted)', r.costs.valueGiven],
    ['Shoot costs awaiting approval (not counted)', r.costs.shootsAwaiting],
    [],
    ['Campaign', 'Platform', 'Brand', 'Spend', 'Bookings', 'Revenue', 'Return'],
    for (final c in r.campaigns) [c.title, c.platformLabel, c.brand, c.spend, c.bookings, c.revenue, c.ret],
    if (r.untaggedBookings > 0) ['No campaign (organic marketing)', '', '', '', r.untaggedBookings, r.untaggedRevenue, ''],
    [],
    ['Lead source', 'Bookings', 'Revenue', 'From marketing', 'Marketing revenue'],
    for (final s in r.sources) [s.label, s.bookings, s.revenue, s.marketingBookings, s.marketingRevenue],
  ];
}

class _ExportButtonState extends ConsumerState<_ExportButton> {
  bool _busy = false;

  Future<void> _run() async {
    setState(() => _busy = true);
    try {
      final r = widget.report;
      final name = 'marketing-revenue-${r.from}_${r.to}.csv';
      await ref.read(hubCsvSaverProvider)(name, revenueCsvRows(r));
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Marketing Revenue saved as $name')));
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        key: const Key('rv_export'),
        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 34), padding: const EdgeInsets.symmetric(horizontal: 12), foregroundColor: Mkt.primary, side: const BorderSide(color: Mkt.border)),
        onPressed: _busy ? null : _run,
        icon: _busy ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.download_rounded, size: 16),
        label: Text('Export CSV', style: mktText(12, weight: FontWeight.w700, color: Mkt.primary)),
      );
}
