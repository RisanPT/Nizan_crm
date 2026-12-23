import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/utils/file_saver.dart';
import 'package:nizan_crm/features/hr/analytics/utils/hr_metrics_export.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/hr/analytics/service/hr_analytics_service.dart';
import 'package:nizan_crm/features/hr/shared/hr_ui.dart';

/// Recruitment & retention metrics (HR metrics guide v1.0): one card per metric with
/// value, target and met/missed; tap a card to see the records behind the number.
class HrMetricsView extends ConsumerStatefulWidget {
  const HrMetricsView({super.key});

  @override
  ConsumerState<HrMetricsView> createState() => _HrMetricsViewState();
}

class _HrMetricsViewState extends ConsumerState<HrMetricsView> {
  String _period = 'month';
  String _dept = '';

  static const _periods = {'week': 'This week', 'month': 'This month', 'ytd': 'Year to date'};

  Future<void> _export(List<HrMetric> metrics, String ext) async {
    final now = DateTime.now();
    final period = _periods[_period] ?? _period;
    final scope = _dept.isEmpty ? 'All departments' : _dept;
    try {
      if (ext == 'xlsx') {
        await saveFileBytes(
          hrMetricsFileName('$period $scope', 'xlsx'),
          hrMetricsXlsx(metrics: metrics, periodLabel: period, scopeLabel: scope, at: now),
          mime: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        );
      } else {
        await saveFileBytes(
          hrMetricsFileName('$period $scope', 'pdf'),
          await hrMetricsPdf(metrics: metrics, periodLabel: period, scopeLabel: scope, at: now),
          mime: 'application/pdf',
        );
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    }
  }

  Future<void> _saveSnapshot() async {
    try {
      final created = await ref.read(hrAnalyticsServiceProvider).saveSnapshot('month');
      ref.invalidate(hrMetricSnapshotsProvider('month'));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(created ? 'Last month\'s metrics saved.' : 'Last month\'s saved metrics were recalculated.'),
        ));
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final q = HrMetricsQuery(period: _period, department: _dept);
    final data = ref.watch(hrMetricsProvider(q));
    final saved = ref.watch(hrMetricSnapshotsProvider('month'));
    final history = saved.value?.snapshots ?? const <MetricSnapshot>[];
    final flags = saved.value?.flags ?? const <MetricFlag>[];
    final depts = ref.watch(hrAnalyticsSummaryProvider).value?.byDepartment.map((d) => d.department).toList() ?? const <String>[];

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(hrMetricsProvider(q)),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final e in _periods.entries)
                ChoiceChip(
                  label: Text(e.value),
                  selected: _period == e.key,
                  onSelected: (_) => setState(() => _period = e.key),
                ),
              if (depts.isNotEmpty)
                DropdownButton<String>(
                  value: depts.contains(_dept) ? _dept : '',
                  underline: const SizedBox.shrink(),
                  items: [
                    const DropdownMenuItem(value: '', child: Text('All departments')),
                    for (final d in depts) DropdownMenuItem(value: d, child: Text(d)),
                  ],
                  onChanged: (v) => setState(() => _dept = v ?? ''),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (flags.isNotEmpty) _FlagBanner(flags: flags),
          _Actions(
            enabled: data.hasValue,
            onExcel: () => _export(data.value!, 'xlsx'),
            onPdf: () => _export(data.value!, 'pdf'),
            onSave: _saveSnapshot,
          ),
          const SizedBox(height: 10),
          data.when(
            loading: () => const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
            error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(hrMetricsProvider(q))),
            data: (metrics) => Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [for (final m in metrics) _MetricCard(metric: m, history: history)],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Attrition and retention are always shown month-to-date and year-to-date. '
            'Dates come from system records; people and offers with no recorded date are left out.',
            style: TextStyle(fontSize: 11.5, color: crm.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.metric, this.history = const []});
  final HrMetric metric;
  final List<MetricSnapshot> history;

  String get _valueText {
    final v = metric.value;
    if (v == null) return '—';
    final t = v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
    return metric.unit == '%' ? '$t%' : '$t ${metric.unit}';
  }

  String get _targetText {
    final t = metric.target;
    if (t == null) return 'No target';
    final n = t == t.roundToDouble() ? t.toStringAsFixed(0) : t.toStringAsFixed(1);
    final u = metric.unit == '%' ? '%' : ' ${metric.unit}';
    return 'Target ${metric.better == 'higher' ? '≥' : '≤'} $n$u';
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final color = switch (metric.status) {
      'met' => crm.success,
      'missed' => crm.destructive,
      _ => crm.textSecondary,
    };
    final badge = switch (metric.status) {
      'met' => 'On target',
      'missed' => 'Off target',
      'info' => 'For information',
      _ => 'No data',
    };
    return SizedBox(
      width: 240,
      child: HrCard(
        onTap: () => _showDetail(context),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(metric.label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: crm.textPrimary)),
            const SizedBox(height: 8),
            Text(_valueText, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: color)),
            const SizedBox(height: 6),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
                  child: Text(badge, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(_targetText, style: TextStyle(fontSize: 11, color: crm.textSecondary))),
              ],
            ),
            const SizedBox(height: 6),
            Text('Based on ${metric.sample}', style: TextStyle(fontSize: 11, color: crm.textSecondary)),
          ],
        ),
      ),
    );
  }

  /// This metric in the saved monthly snapshots (newest first, up to 6).
  List<Widget> _historyRows(CrmTheme crm) {
    final rows = <Widget>[];
    for (final snap in history.take(6)) {
      final m = snap.metrics.where((x) => x.key == metric.key).firstOrNull;
      if (m == null) continue;
      final off = m.status == 'missed';
      rows.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          Expanded(child: Text(snap.label, style: TextStyle(fontSize: 12, color: crm.textSecondary))),
          Text(metricValueText(m), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: off ? crm.destructive : crm.textPrimary)),
        ]),
      ));
    }
    if (rows.isEmpty) return const [];
    return [
      const SizedBox(height: 14),
      Text('Saved months', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: crm.textPrimary)),
      const SizedBox(height: 4),
      ...rows,
    ];
  }

  void _showDetail(BuildContext context) {
    final crm = context.crmColors;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (_, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.all(18),
          children: [
            Text(metric.label, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: crm.textPrimary)),
            const SizedBox(height: 4),
            Text('$_valueText · $_targetText', style: TextStyle(color: crm.textSecondary)),
            if (metric.note.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(metric.note, style: TextStyle(fontSize: 12.5, color: crm.textPrimary)),
            ],
            ..._historyRows(crm),
            const SizedBox(height: 14),
            if (metric.records.isEmpty)
              Text('No records to show.', style: TextStyle(color: crm.textSecondary))
            else ...[
              Text(
                metric.sample > metric.records.length
                    ? 'Showing ${metric.records.length} of ${metric.sample}'
                    : '${metric.records.length} record(s)',
                style: TextStyle(fontSize: 11.5, color: crm.textSecondary),
              ),
              for (final r in metric.records)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(r.name),
                  subtitle: r.detail.isEmpty ? null : Text(r.detail),
                  trailing: Text(r.value, style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FlagBanner extends StatelessWidget {
  const _FlagBanner({required this.flags});
  final List<MetricFlag> flags;

  String _v(double? v, String unit) => v == null ? '-' : (unit == '%' ? '${v.toStringAsFixed(1)}%' : '${v.toStringAsFixed(1)} $unit');

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: crm.destructive.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: crm.destructive.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Off target two months in a row - needs corrective action',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: crm.destructive)),
          const SizedBox(height: 4),
          for (final f in flags)
            Text('${f.label}: ${_v(f.value, f.unit)} (before: ${_v(f.previousValue, f.unit)})', style: TextStyle(fontSize: 12, color: crm.textPrimary)),
        ],
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.enabled, required this.onExcel, required this.onPdf, required this.onSave});
  final bool enabled;
  final VoidCallback onExcel;
  final VoidCallback onPdf;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(onPressed: enabled ? onExcel : null, icon: const Icon(Icons.table_chart_outlined, size: 16), label: const Text('Excel')),
        OutlinedButton.icon(onPressed: enabled ? onPdf : null, icon: const Icon(Icons.picture_as_pdf_outlined, size: 16), label: const Text('PDF')),
        OutlinedButton.icon(onPressed: onSave, icon: const Icon(Icons.save_outlined, size: 16), label: const Text("Save last month's metrics")),
      ],
    );
  }
}
