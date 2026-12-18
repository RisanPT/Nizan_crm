import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/utils/file_saver.dart';
import 'package:nizan_crm/core/utils/report_range.dart';
import 'package:nizan_crm/core/widgets/report_range_dialog.dart';
import 'package:nizan_crm/features/crm_report/data/crm_report_models.dart';
import 'package:nizan_crm/features/crm_report/presentation/crm_ops_reports.dart';
import 'package:nizan_crm/features/crm_report/presentation/crm_report_dashboard_tab.dart';
import 'package:nizan_crm/features/crm_report/presentation/crm_report_registers_tab.dart';
import 'package:nizan_crm/features/crm_report/presentation/crm_report_style.dart';
import 'package:nizan_crm/features/crm_report/presentation/crm_report_week_tab.dart';
import 'package:nizan_crm/features/crm_report/services/crm_report_service.dart';

/// The CRM Head's dashboard: the CRM Weekly & Monthly Report (backend /api/crm-report). Three tabs —
///  • Report: the dashboard for a week, a month or chosen dates, with PDF / Excel export;
///  • Weekly form: "Add Weekly CRM Support Data" — save, hand in (Monday, for last week), approve and lock, reopen;
///  • Registers: the eleven row-level registers behind the totals ("Add row" where a row can be typed).
/// The CRM team (members) uses the same screen at /crm/weekly to fill in the form and the registers.
class CrmReportScreen extends ConsumerStatefulWidget {
  /// 0 report · 1 weekly form · 2 registers
  final int initialTab;

  /// A day of the week the weekly form opens on ('' = last week).
  final String initialWeek;

  /// What "today" is — for tests.
  final DateTime? now;
  const CrmReportScreen({super.key, this.initialTab = 0, this.initialWeek = '', this.now});

  @override
  ConsumerState<CrmReportScreen> createState() => _CrmReportScreenState();
}

const _tabNames = ['Report', 'Weekly form', 'Registers'];

class _CrmReportScreenState extends ConsumerState<CrmReportScreen> {
  late DateTime _today = widget.now ?? DateTime.now();
  late CrmPeriod _period = CrmPeriod.month(_today);
  late int _tab = widget.initialTab.clamp(0, 2);
  late String _weekDay = widget.initialWeek.isNotEmpty ? widget.initialWeek : _ymd(_today.subtract(const Duration(days: 7)));
  bool _exporting = false;

  static String _ymd(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _setKind(String kind) async {
    if (kind == 'week' || kind == 'month') {
      setState(() => _period = kind == 'week' ? CrmPeriod.week(_today) : CrmPeriod.month(_today));
      return;
    }
    final r = await showReportRangeDialog(
      context,
      title: 'Which dates?',
      confirmLabel: 'Show',
      initial: ReportRange(from: _today.subtract(const Duration(days: 13)), to: _today),
      presets: const [ReportPreset.last7, ReportPreset.last30, ReportPreset.custom],
      maxDays: 366,
      now: widget.now,
    );
    if (r == null || r.from == null || r.to == null) return;
    final o = r.ordered;
    setState(() => _period = CrmPeriod.custom(o.from!, o.to!));
  }

  Future<void> _export(String format) async {
    setState(() => _exporting = true);
    try {
      final (name, bytes) = await ref.read(crmReportServiceProvider).export(_period, format);
      await saveFileBytes(
        name,
        bytes,
        mime: format == 'pdf' ? 'application/pdf' : 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
      if (mounted) showSuccessSnackBar(context, 'Downloaded $name');
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _editMonthRemark(String current) async {
    final text = await askRcText(
      context,
      title: 'Remark for ${_period.month}',
      initial: current,
      hint: 'What management should know about the month',
      fieldKey: const Key('crm_month_remark_field'),
      confirmKey: const Key('crm_month_remark_save'),
    );
    if (text == null) return;
    try {
      await ref.read(crmReportServiceProvider).saveMonthRemark(_period.month, text);
      ref.invalidate(crmReportDashboardProvider);
      if (mounted) showSuccessSnackBar(context, 'Remark saved');
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    }
  }

  void _refresh() {
    _today = widget.now ?? DateTime.now();
    ref.invalidate(crmReportDashboardProvider);
    ref.invalidate(crmWeekProvider);
    ref.invalidate(crmRegisterProvider);
  }

  @override
  Widget build(BuildContext context) {
    final dash = ref.watch(crmReportDashboardProvider(_period));
    final label = dash.asData?.value.period.s('label') ?? '';
    return Scaffold(
      backgroundColor: RC.bg,
      body: LayoutBuilder(
        builder: (context, c) {
          final narrow = c.maxWidth < 760;
          final pad = narrow ? 12.0 : 24.0;
          return RefreshIndicator(
            color: RC.primary,
            onRefresh: () async => _refresh(),
            child: SingleChildScrollView(
              key: const Key('crm_report_scroll'),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(pad, pad, pad, 40),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1400),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Header(
                        narrow: narrow,
                        periodLabel: label,
                        period: _period,
                        tab: _tab,
                        exporting: _exporting,
                        onKind: (k) => _setKind(k),
                        onStep: (n) => setState(() => _period = _period.step(n)),
                        onExport: _export,
                      ),
                      const SizedBox(height: 14),
                      _Tabs(tab: _tab, onTab: (i) => setState(() => _tab = i)),
                      const SizedBox(height: 16),
                      if (_tab == 0)
                        dash.when(
                          skipLoadingOnReload: true,
                          loading: () => const Padding(
                            padding: EdgeInsets.all(60),
                            child: Center(child: CircularProgressIndicator(color: RC.primary)),
                          ),
                          error: (e, _) => _ErrorCard(error: e, onRetry: () => ref.invalidate(crmReportDashboardProvider)),
                          data: (d) => CrmReportDashboardTab(
                            data: d,
                            onEditMonthRemark: d.canEdit && _period.kind == 'month' ? () => _editMonthRemark(d.monthRemark) : null,
                          ),
                        ),
                      if (_tab == 1)
                        CrmReportWeekTab(
                          day: _weekDay,
                          onWeekChanged: (d) => setState(() => _weekDay = d),
                          onOpenRegisters: () => setState(() {
                            _period = CrmPeriod.week(DateTime.parse(_weekDay));
                            _tab = 2;
                          }),
                        ),
                      if (_tab == 2) CrmReportRegistersTab(period: _period),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The dark band at the top (the PDF's header): the title, the period and its switch, and the export.
class _Header extends StatelessWidget {
  final bool narrow;
  final String periodLabel;
  final CrmPeriod period;
  final int tab;
  final bool exporting;
  final ValueChanged<String> onKind;
  final ValueChanged<int> onStep;
  final ValueChanged<String> onExport;
  const _Header({
    required this.narrow,
    required this.periodLabel,
    required this.period,
    required this.tab,
    required this.exporting,
    required this.onKind,
    required this.onStep,
    required this.onExport,
  });

  @override
  Widget build(BuildContext context) {
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'CRM Weekly & Monthly Report',
          style: rcText(narrow ? 20 : 26, weight: FontWeight.w800, color: Colors.white),
        ),
        const SizedBox(height: 4),
        Text(
          tab == 1 ? 'Team N Makeovers · Weekly CRM support data' : 'Team N Makeovers${periodLabel.isEmpty ? '' : ' · $periodLabel'}',
          style: rcText(13, color: RC.team),
        ),
      ],
    );
    final controls = Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (tab != 1) ...[
          _KindSwitch(kind: period.kind, onKind: onKind),
          Container(
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  key: const Key('crm_report_prev'),
                  tooltip: 'Earlier',
                  onPressed: () => onStep(-1),
                  icon: const Icon(Icons.chevron_left, color: Colors.white),
                ),
                IconButton(
                  key: const Key('crm_report_next'),
                  tooltip: 'Later',
                  onPressed: () => onStep(1),
                  icon: const Icon(Icons.chevron_right, color: Colors.white),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            key: const Key('crm_report_export'),
            tooltip: 'Export',
            enabled: !exporting,
            position: PopupMenuPosition.under,
            onSelected: onExport,
            itemBuilder: (_) => const [
              PopupMenuItem(
                key: Key('crm_report_export_pdf'),
                value: 'pdf',
                child: ListTile(dense: true, leading: Icon(Icons.picture_as_pdf_outlined), title: Text('PDF (A4)')),
              ),
              PopupMenuItem(
                key: Key('crm_report_export_xlsx'),
                value: 'xlsx',
                child: ListTile(dense: true, leading: Icon(Icons.table_chart_outlined), title: Text('Excel (all registers)')),
              ),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(color: RC.team, borderRadius: BorderRadius.circular(10)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  exporting
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: RC.nizan))
                      : const Icon(Icons.download_rounded, size: 18, color: RC.nizan),
                  const SizedBox(width: 8),
                  Text(
                    'Export',
                    style: rcText(13, weight: FontWeight.w700, color: RC.nizan),
                  ),
                ],
              ),
            ),
          ),
        ],
        const CrmOpsReportsButton(),
        _MoreMenu(),
      ],
    );
    return Container(
      key: const Key('crm_report_header'),
      padding: EdgeInsets.all(narrow ? 16 : 24),
      decoration: BoxDecoration(color: RC.nizan, borderRadius: BorderRadius.circular(16)),
      child: narrow
          ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [title, const SizedBox(height: 14), controls])
          : Row(
              children: [
                Expanded(child: title),
                const SizedBox(width: 16),
                Flexible(
                  child: Align(alignment: Alignment.centerRight, child: controls),
                ),
              ],
            ),
    );
  }
}

class _KindSwitch extends StatelessWidget {
  final String kind;
  final ValueChanged<String> onKind;
  const _KindSwitch({required this.kind, required this.onKind});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (k, label) in [('week', 'Week'), ('month', 'Month'), ('custom', 'Custom')])
          InkWell(
            key: Key('crm_report_kind_$k'),
            borderRadius: BorderRadius.circular(8),
            onTap: () => onKind(k),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(color: kind == k ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(8)),
              child: Text(
                label,
                style: rcText(13, weight: FontWeight.w700, color: kind == k ? RC.nizan : Colors.white),
              ),
            ),
          ),
      ],
    ),
  );
}

/// The CRM's other screens, which used to sit on the old dashboard's tabs.
class _MoreMenu extends StatelessWidget {
  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    key: const Key('crm_report_more'),
    tooltip: 'Other CRM screens',
    position: PopupMenuPosition.under,
    onSelected: (path) => context.go(path),
    itemBuilder: (_) => const [
      PopupMenuItem(
        value: '/crm/cases',
        child: ListTile(dense: true, leading: Icon(Icons.support_agent_outlined), title: Text('CRM cases')),
      ),
      PopupMenuItem(
        value: '/crm/my-work',
        child: ListTile(dense: true, leading: Icon(Icons.assignment_ind_outlined), title: Text('My CRM work')),
      ),
      PopupMenuItem(
        value: '/crm/re-engagement',
        child: ListTile(dense: true, leading: Icon(Icons.campaign_outlined), title: Text('Re-engagement')),
      ),
      PopupMenuItem(
        value: '/crm/month-end',
        child: ListTile(dense: true, leading: Icon(Icons.event_note_outlined), title: Text('Month-end review')),
      ),
    ],
    child: Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
      child: const Icon(Icons.more_horiz, color: Colors.white, size: 20),
    ),
  );
}

class _Tabs extends StatelessWidget {
  final int tab;
  final ValueChanged<int> onTab;
  const _Tabs({required this.tab, required this.onTab});

  @override
  // wraps on a narrow phone rather than hiding a tab off the edge
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final (i, name) in _tabNames.indexed)
        InkWell(
          key: Key('crm_report_tab_$i'),
          borderRadius: BorderRadius.circular(22),
          onTap: () => onTab(i),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              color: tab == i ? RC.primary : Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: tab == i ? RC.primary : RC.border),
            ),
            child: Text(
              name,
              style: rcText(13, weight: FontWeight.w700, color: tab == i ? Colors.white : RC.ink),
            ),
          ),
        ),
    ],
  );
}

class _ErrorCard extends StatelessWidget {
  final Object error;
  final VoidCallback onRetry;
  const _ErrorCard({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) => RcCard(
    child: Column(
      children: [
        const Icon(Icons.cloud_off_outlined, color: RC.muted, size: 32),
        const SizedBox(height: 8),
        Text(friendlyErrorMessage(error), textAlign: TextAlign.center, style: rcText(13)),
        const SizedBox(height: 8),
        TextButton(
          onPressed: onRetry,
          child: Text(
            'Try again',
            style: rcText(13, weight: FontWeight.w700, color: RC.primary),
          ),
        ),
      ],
    ),
  );
}
