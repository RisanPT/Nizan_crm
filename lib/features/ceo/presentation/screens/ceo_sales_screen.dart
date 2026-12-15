import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/app_error_view.dart';
import 'package:nizan_crm/core/error/error_snackbar.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/core/utils/report_range.dart';
import 'package:nizan_crm/core/widgets/report_range_dialog.dart';
import 'package:nizan_crm/features/accounts/presentation/widgets/list_common.dart' show rupeesWhole;
import 'package:nizan_crm/features/ceo/data/ceo_sales_models.dart';
import 'package:nizan_crm/features/ceo/presentation/widgets/ceo_sales_overview.dart';
import 'package:nizan_crm/features/ceo/services/ceo_sales_service.dart';
import 'package:nizan_crm/features/ceo/utils/ceo_sales_excel.dart';
import 'package:nizan_crm/features/sales/utils/lead_excel_export.dart' show leadXlsxSaverProvider;

// THE CEO'S SALES DASHBOARD (the Sales tab of the CEO's Home, /ceo) — laid out after the "Agent Console" slides the user sent on 2026-12-04 (Overview: four
// figures, leads by place, who needs a person now, the funnel; Reports: event days booked by month, a table, leads by source, days
// from lead to wedding, bookings by region), in the app's own colours, and with real figures only. The slides' AI-agent parts (agent
// modes, handovers, bot-first vs human-first) have nothing behind them in the CRM: in their places are this week's sales and the
// sales team. Read-only, company-wide; every figure comes from the server (backend services/ceoSales.js).
//
// 2026-12-04, the user: "need advanced filter and more options" → Filters (place, source, salesperson, event type, priority — both
// tabs; a dialog on a laptop, a sheet on a phone), the chosen ones as chips under the header, a tap on a place / source / region bar
// or a salesperson filters by it, the Overview's period (today · this week · this month · last 7 / 30 days · dates you pick), the
// whole waiting list, and ⋮ → Download Excel.

//
// 2026-12-08, the user's mockup ("Dashboard › Sales") → three tabs, one period for all three (this month to start with), the filters
// and the Excel as before: Overview = the mockup (four figures, leads vs conversions, the conversion-rate trend, revenue, the four
// lead sources, insights — widgets/ceo_sales_overview.dart); Lead Analytics = what the Overview was (today's four figures, leads by
// place, who needs a person now, the funnel) with leads by source and days from lead to event; Revenue Analytics = what the Reports
// were (the period's sales, sales by region, event days by month, the sales team).

/// The CEO's sales dashboard: Overview | Lead Analytics | Revenue Analytics.
class CeoSalesScreen extends ConsumerWidget {
  const CeoSalesScreen({super.key});

  /// The tabs, in order (a phone shows them shorter: Overview · Leads · Revenue).
  static const tabs = ['Overview', 'Lead Analytics', 'Revenue Analytics'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final asOf = ref.watch(ceoSalesSummaryProvider).value?.asOf;
    return DefaultTabController(
      length: tabs.length,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 4, 2),
            // a phone has no room for the time beside the tabs: there it is on the refresh button
            child: LayoutBuilder(
              builder: (context, c) {
                final updated = asOf == null ? null : 'Updated ${DateFormat('h:mm a').format(asOf)}';
                final roomy = c.maxWidth >= 560;
                // on a laptop the period sits beside the tabs (as the mockup); narrower, on a row of its own under them
                final inline = c.maxWidth >= 1000;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        // the three tabs as a small switch — it sits under Home's own tabs, so not a second row of tabs; on a narrow
                        // phone it shrinks a little rather than push the buttons off
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: _ViewSwitch(short: !roomy),
                            ),
                          ),
                        ),
                        if (inline) ...[
                          ConstrainedBox(constraints: const BoxConstraints(maxWidth: 340), child: const _PeriodButton()),
                          const SizedBox(width: 10),
                        ],
                        if (updated != null && roomy)
                          Padding(
                            padding: const EdgeInsets.only(right: 2),
                            child: Text(
                              updated,
                              key: const Key('ceoSalesUpdated'),
                              style: TextStyle(fontSize: 12, color: crm.textSecondary),
                            ),
                          ),
                        _FiltersButton(wide: roomy),
                        IconButton(
                          key: const Key('ceoSalesRefresh'),
                          tooltip: updated == null || roomy ? 'Refresh' : '$updated · Refresh',
                          icon: const Icon(Icons.refresh_rounded, size: 20),
                          onPressed: () {
                            ref.invalidate(ceoSalesSummaryProvider);
                            ref.invalidate(ceoSalesOverviewProvider);
                            ref.invalidate(ceoSalesReportsProvider);
                            ref.invalidate(ceoSalesOptionsProvider);
                          },
                        ),
                        const _MoreMenu(),
                      ],
                    ),
                    if (!inline)
                      const Padding(
                        padding: EdgeInsets.only(top: 6, right: 12),
                        child: _PeriodButton(),
                      ),
                  ],
                );
              },
            ),
          ),
          const _ActiveFilters(),
          const Expanded(child: TabBarView(children: [_SummaryTab(), _LeadAnalyticsTab(), _RevenueAnalyticsTab()])),
        ],
      ),
    );
  }
}

/// Overview | Lead Analytics | Revenue Analytics: a switch as wide as its words (a TabBar would stretch across the row), driving the
/// screen's DefaultTabController. [short] = a phone's shorter words.
class _ViewSwitch extends StatelessWidget {
  const _ViewSwitch({this.short = false});
  final bool short;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final tabs = DefaultTabController.of(context);
    final labels = short ? const ['Overview', 'Leads', 'Revenue'] : CeoSalesScreen.tabs;
    return AnimatedBuilder(
      animation: tabs,
      builder: (context, _) => Container(
        key: const Key('ceoSalesTabs'),
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: crm.primary.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(10)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, label) in labels.indexed)
              Semantics(
                button: true,
                selected: tabs.index == i,
                label: CeoSalesScreen.tabs[i],
                excludeSemantics: short,
                child: InkWell(
                  key: Key('ceoSalesTab_$i'),
                  onTap: () => tabs.animateTo(i),
                  borderRadius: BorderRadius.circular(8),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: EdgeInsets.symmetric(horizontal: short ? 12 : 16, vertical: 6),
                    decoration: BoxDecoration(
                      color: tabs.index == i ? crm.surface : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: tabs.index == i ? const [BoxShadow(color: Color(0x1A000000), blurRadius: 3, offset: Offset(0, 1))] : null,
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: tabs.index == i ? FontWeight.w700 : FontWeight.w500,
                        color: tabs.index == i ? crm.primary : crm.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── Filters, the period, ⋮ ────────────────────────────────────────────────────

/// Turns [v] of kind [k] on or off in the CEO's filters ([name] = how a salesperson reads on the chip).
void _toggleFilter(WidgetRef ref, SalesFilterKind k, String v, {String? name}) {
  final n = ref.read(ceoSalesFilterProvider.notifier);
  n.state = n.state.toggle(k, v, name: name);
}

/// What a bar filters by when tapped: its name; "Not set" → [kSalesNotSet] (where a lead can lack it); "Others" → nothing.
String? _filterValueOf(String name, {bool notSet = true}) => switch (name) {
  'Others' => null,
  'Not set' => notSet ? kSalesNotSet : null,
  _ => name,
};

/// "Filters" with how many are on: a labelled button on a laptop, an icon with a count on a phone.
class _FiltersButton extends ConsumerWidget {
  const _FiltersButton({required this.wide});
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final n = ref.watch(ceoSalesFilterProvider).count;
    if (!wide) {
      return IconButton(
        key: const Key('ceoSalesFilters'),
        tooltip: n == 0 ? 'Filters' : 'Filters ($n on)',
        onPressed: () => showSalesFilters(context),
        icon: Badge(
          isLabelVisible: n > 0,
          label: Text('$n'),
          backgroundColor: crm.primary,
          child: const Icon(Icons.tune_rounded, size: 20),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: OutlinedButton.icon(
        key: const Key('ceoSalesFilters'),
        onPressed: () => showSalesFilters(context),
        style: OutlinedButton.styleFrom(
          visualDensity: VisualDensity.compact,
          backgroundColor: n > 0 ? crm.primary.withValues(alpha: 0.08) : null,
          side: BorderSide(color: n > 0 ? crm.primary.withValues(alpha: 0.5) : crm.border),
        ),
        icon: const Icon(Icons.tune_rounded, size: 18),
        label: Text(n == 0 ? 'Filters' : 'Filters · $n'),
      ),
    );
  }
}

/// ⋮ — download all three tabs as Excel, clear the filters, back to this month.
class _MoreMenu extends ConsumerWidget {
  const _MoreMenu();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filtered = ref.watch(ceoSalesFilterProvider).count > 0;
    final otherPeriod = ref.watch(ceoSalesPeriodProvider).key != 'month';
    return PopupMenuButton<String>(
      key: const Key('ceoSalesMore'),
      tooltip: 'More',
      icon: const Icon(Icons.more_vert_rounded, size: 20),
      position: PopupMenuPosition.under,
      onSelected: (v) {
        switch (v) {
          case 'excel':
            _downloadExcel(context, ref);
          case 'clear':
            ref.read(ceoSalesFilterProvider.notifier).state = const SalesFilter();
          case 'month':
            ref.read(ceoSalesPeriodProvider.notifier).state = SalesPeriod.month;
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(
          key: Key('ceoSalesExport'),
          value: 'excel',
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.download_rounded),
            title: Text('Download Excel'),
            subtitle: Text('All three tabs, as filtered'),
          ),
        ),
        PopupMenuItem(
          key: const Key('ceoSalesMenuClear'),
          value: 'clear',
          enabled: filtered,
          child: const ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.filter_alt_off_rounded),
            title: Text('Clear the filters'),
          ),
        ),
        PopupMenuItem(
          key: const Key('ceoSalesMenuMonth'),
          value: 'month',
          enabled: otherPeriod,
          child: const ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.today_rounded),
            title: Text('Back to this month'),
          ),
        ),
      ],
    );
  }
}

/// All three tabs as one Excel workbook, with the filters and the dates they are for.
Future<void> _downloadExcel(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  // keep all three loaded until the file is made (a tab may not have been opened yet)
  final keepSummary = ref.listenManual(ceoSalesSummaryProvider, (_, _) {});
  final keepOverview = ref.listenManual(ceoSalesOverviewProvider, (_, _) {});
  final keepReports = ref.listenManual(ceoSalesReportsProvider, (_, _) {});
  try {
    final s = await ref.read(ceoSalesSummaryProvider.future);
    final o = await ref.read(ceoSalesOverviewProvider.future);
    final r = await ref.read(ceoSalesReportsProvider.future);
    final now = DateTime.now();
    final name = ceoSalesFileName(now);
    await ref.read(leadXlsxSaverProvider)(name, ceoSalesXlsx(s: s, o: o, r: r, filter: ref.read(ceoSalesFilterProvider), at: now));
    messenger?.showSnackBar(SnackBar(content: Text('Saved $name')));
  } catch (e) {
    if (context.mounted) showErrorSnackBar(context, e, fallback: 'Could not make the Excel file.');
  } finally {
    keepSummary.close();
    keepOverview.close();
    keepReports.close();
  }
}

/// The filters that are on, as chips under the header (× takes one off), "Clear all" — on all three tabs.
class _ActiveFilters extends ConsumerWidget {
  const _ActiveFilters();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final f = ref.watch(ceoSalesFilterProvider);
    if (f.isEmpty) return const SizedBox.shrink();
    return Padding(
      key: const Key('ceoSalesActiveFilters'),
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final k in SalesFilterKind.values)
                for (final v in f.of(k))
                  InputChip(
                    key: Key('filterChip_${k.param}_$v'),
                    label: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 230),
                      child: Text('${k.label}: ${f.labelOf(k, v)}', maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    labelStyle: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: crm.primary),
                    backgroundColor: crm.primary.withValues(alpha: 0.08),
                    side: BorderSide(color: crm.primary.withValues(alpha: 0.25)),
                    shape: const StadiumBorder(),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    deleteIcon: const Icon(Icons.close_rounded, size: 16),
                    deleteIconColor: crm.primary,
                    deleteButtonTooltipMessage: 'Remove',
                    onDeleted: () => _toggleFilter(ref, k, v),
                  ),
              TextButton(
                key: const Key('ceoSalesClearFilters'),
                onPressed: () => ref.read(ceoSalesFilterProvider.notifier).state = const SalesFilter(),
                child: const Text('Clear all'),
              ),
            ],
          ),
          if (f.usesLeadOnly)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Source, event type and priority are a lead\'s — bookings made without a lead are left out of the sales.',
                key: const Key('ceoSalesLeadOnlyNote'),
                style: TextStyle(fontSize: 11.5, color: crm.textSecondary),
              ),
            ),
        ],
      ),
    );
  }
}

/// The filters: a dialog on a laptop, a sheet from the bottom on a phone.
Future<void> showSalesFilters(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  if (size.width >= 640) {
    return showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        insetPadding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 600, maxHeight: size.height * 0.85),
          child: const _FilterSheet(),
        ),
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: size.height * 0.88),
      child: const _FilterSheet(),
    ),
  );
}

/// Place, source, salesperson, event type, priority — each a row of chips to tick; "Show results" puts them on.
class _FilterSheet extends ConsumerStatefulWidget {
  const _FilterSheet();

  @override
  ConsumerState<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends ConsumerState<_FilterSheet> {
  late SalesFilter _draft = ref.read(ceoSalesFilterProvider);
  final _opened = <SalesFilterKind>{};

  /// How many chips a long list shows before "+ n more".
  static const _first = 12;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final options = ref.watch(ceoSalesOptionsProvider);
    return Column(
      key: const Key('ceoSalesFilterSheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 8, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Filters',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: crm.textPrimary),
                ),
              ),
              IconButton(tooltip: 'Close', icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.of(context).pop()),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            'All three tabs show only the leads and sales that match. Within a group any one may match.',
            style: TextStyle(fontSize: 12.5, color: crm.textSecondary),
          ),
        ),
        Flexible(
          child: options.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => Padding(
              padding: const EdgeInsets.all(16),
              child: AppErrorView(error: e, onRetry: () => ref.invalidate(ceoSalesOptionsProvider)),
            ),
            data: (opts) => ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
              children: [for (final k in SalesFilterKind.values) _section(k, opts)],
            ),
          ),
        ),
        Divider(height: 1, color: crm.border),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    key: const Key('ceoFiltersClear'),
                    onPressed: _draft.isEmpty ? null : () => setState(() => _draft = const SalesFilter()),
                    child: const Text('Clear all', maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                key: const Key('ceoFiltersApply'),
                onPressed: () {
                  ref.read(ceoSalesFilterProvider.notifier).state = _draft;
                  Navigator.of(context).pop();
                },
                child: Text(_draft.isEmpty ? 'Show everything' : 'Show results'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _section(SalesFilterKind k, SalesFilterOptions opts) {
    final crm = context.crmColors;
    final offered = opts.valuesOf(k);
    final chosen = _draft.of(k);
    final names = {...opts.names, ..._draft.names};
    // what is on but not offered (a region tapped on a chart) shows too, first
    final all = [...chosen.where((v) => !offered.contains(v)), ...offered];
    final head = all.take(_first).toList();
    final long = all.length > _first + 2 && !_opened.contains(k);
    final shown = long ? [...head, ...chosen.where((v) => !head.contains(v))] : all;
    String label(String v) => v == kSalesNotSet
        ? (k == SalesFilterKind.salesperson ? 'Unassigned' : 'Not set')
        : (k == SalesFilterKind.salesperson ? names[v] ?? 'Salesperson' : v);
    return Padding(
      key: Key('ceoFilterSection_${k.param}'),
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 32,
            child: Row(
              children: [
                // the group's name and how many are ticked, cut short rather than push "Clear" off a narrow phone
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          k.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: crm.textPrimary),
                        ),
                      ),
                      if (chosen.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            '${chosen.length} chosen',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: crm.primary),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (chosen.isNotEmpty)
                  TextButton(
                    style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                    onPressed: () => setState(() => _draft = _draft.withValues(k, const {})),
                    child: const Text('Clear'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          if (all.isEmpty)
            Text('Nothing to choose yet.', style: TextStyle(fontSize: 12.5, color: crm.textSecondary))
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final v in shown)
                  FilterChip(
                    key: Key('opt_${k.param}_$v'),
                    label: Text(label(v)),
                    selected: chosen.contains(v),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    onSelected: (_) =>
                        setState(() => _draft = _draft.toggle(k, v, name: k == SalesFilterKind.salesperson ? names[v] : null)),
                  ),
                if (long)
                  ActionChip(
                    key: Key('more_${k.param}'),
                    label: Text('+ ${all.length - shown.length} more'),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    onPressed: () => setState(() => _opened.add(k)),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// The dashboard's period (all three tabs): a button with the quick choices and "Choose dates…" — its dates beside its name.
class _PeriodButton extends ConsumerWidget {
  const _PeriodButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final p = ref.watch(ceoSalesPeriodProvider);
    final label = p.isCustom ? _span(p.from, p.to) : SalesPeriod.choices[p.key] ?? 'This month';
    // the dates the server took the period as (this month → 1 Dec – 31 Dec), once it has answered for this period
    final s = ref.watch(ceoSalesSummaryProvider).value;
    final dates = p.isCustom || s == null || s.periodKey != p.key ? null : _spanOf(s.periodFrom, s.periodTo);
    return PopupMenuButton<String>(
      key: const Key('ceoSalesPeriod'),
      tooltip: 'Show the dashboard for…',
      position: PopupMenuPosition.under,
      onSelected: (k) async {
        if (k != 'custom') {
          ref.read(ceoSalesPeriodProvider.notifier).state = SalesPeriod(k);
          return;
        }
        final picked = await showReportRangeDialog(
          context,
          title: 'Dashboard for',
          confirmLabel: 'Show',
          initial: p.isCustom ? ReportRange(from: p.from, to: p.to) : null,
          maxDays: 400,
          lastDate: DateTime.now(),
        );
        final r = picked?.ordered;
        if (r?.from != null && r?.to != null) {
          ref.read(ceoSalesPeriodProvider.notifier).state = SalesPeriod('custom', from: r!.from, to: r.to);
        }
      },
      itemBuilder: (_) => [
        for (final e in SalesPeriod.choices.entries)
          CheckedPopupMenuItem(key: Key('period_${e.key}'), value: e.key, checked: p.key == e.key, child: Text(e.value)),
        const PopupMenuDivider(),
        CheckedPopupMenuItem(key: const Key('period_custom'), value: 'custom', checked: p.isCustom, child: const Text('Choose dates…')),
      ],
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 7, 6, 7),
        decoration: BoxDecoration(
          color: crm.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: crm.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.calendar_today_rounded, size: 15, color: crm.primary),
            const SizedBox(width: 8),
            // on a narrow phone (or with long dates of your own) the words are cut short rather than run off
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: crm.textPrimary),
              ),
            ),
            if (dates != null) ...[
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  dates,
                  key: const Key('ceoSalesPeriodDates'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: crm.textSecondary),
                ),
              ),
            ],
            Icon(Icons.arrow_drop_down_rounded, color: crm.textSecondary),
          ],
        ),
      ),
    );
  }
}

/// "30 Nov – 4 Dec" (one day → "4 Dec"; another year shown).
String _span(DateTime? a, DateTime? b) {
  if (a == null || b == null) return 'Your dates';
  final f = DateFormat(a.year == b.year ? 'd MMM' : 'd MMM yyyy');
  if (DateUtils.isSameDay(a, b)) return DateFormat('d MMM').format(a);
  return '${f.format(a)} – ${DateFormat(a.year == b.year && b.year == DateTime.now().year ? 'd MMM' : 'd MMM yyyy').format(b)}';
}

String _spanOf(String from, String to) => _span(DateTime.tryParse(from), DateTime.tryParse(to));

/// The period after "came": "in this week", "in the last 7 days" (its own "in" not doubled).
String _inPhrase(String key) {
  final p = periodPhrase(key);
  return p.startsWith('in ') ? p : 'in $p';
}

// ── Overview (the mockup) ─────────────────────────────────────────────────────

class _SummaryTab extends ConsumerWidget {
  const _SummaryTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(ceoSalesSummaryProvider);
    return async.when(
      skipLoadingOnRefresh: true,
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => _Scroll(
        children: [AppErrorView(error: e, onRetry: () => ref.invalidate(ceoSalesSummaryProvider))],
      ),
      data: (s) => RefreshIndicator(
        onRefresh: () async => ref.refresh(ceoSalesSummaryProvider.future),
        child: _Scroll(
          children: [
            // "View Detailed Report" → Revenue Analytics
            CeoSalesOverviewBody(s, onDetails: () => DefaultTabController.of(context).animateTo(2)),
            const SizedBox(height: 12),
            _Note(
              '${s.filtered ? 'Narrowed by your filters (above).' : 'Company-wide.'} ${_spanOf(s.periodFrom, s.periodTo)}, against '
              '${s.prevLabel}${s.prevFrom.isEmpty ? '' : ' (${_spanOf(s.prevFrom, s.prevTo)})'}. A lead counts on the day it came in; '
              'a conversion is a lead of these dates that has been booked. Revenue = bookings on the day they were made (package + '
              'add-ons; cancelled and unconfirmed left out), as on the Sales EOD and the sales targets.',
            ),
          ],
        ),
      ),
    );
  }
}

/// [build] once both the Overview's figures and the reports are in for the period — a spinner till then, the error if either fails.
Widget _withBoth(WidgetRef ref, Widget Function(CeoSalesOverview o, CeoSalesReports r) build) {
  final ao = ref.watch(ceoSalesOverviewProvider), ar = ref.watch(ceoSalesReportsProvider);
  Widget loading() => const Center(child: CircularProgressIndicator());
  Widget error(Object e, StackTrace _) => _Scroll(
    children: [
      AppErrorView(
        error: e,
        onRetry: () {
          ref.invalidate(ceoSalesOverviewProvider);
          ref.invalidate(ceoSalesReportsProvider);
        },
      ),
    ],
  );
  return ao.when(
    skipLoadingOnRefresh: true,
    loading: loading,
    error: error,
    data: (o) => ar.when(
      skipLoadingOnRefresh: true,
      loading: loading,
      error: error,
      data: (r) => RefreshIndicator(
        onRefresh: () => Future.wait([ref.refresh(ceoSalesOverviewProvider.future), ref.refresh(ceoSalesReportsProvider.future)]),
        child: build(o, r),
      ),
    ),
  );
}

// ── Lead Analytics ────────────────────────────────────────────────────────────

class _LeadAnalyticsTab extends ConsumerWidget {
  const _LeadAnalyticsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(ceoSalesFilterProvider);
    return _withBoth(
      ref,
      (o, r) => _Scroll(
        children: [
          // the four figures are always today's; the rest is the period's
          _Columns(minWidth: 210, maxColumns: 4, gap: 12, children: _leadKpis(o)),
          const SizedBox(height: 14),
          _Columns(
            minWidth: 380,
            maxColumns: 2,
            children: [
              _Panel(
                key: const Key('ceoSalesByPlace'),
                title: 'Leads ${periodPhrase(o.periodKey)} by place',
                subtitle: o.byPlace.isEmpty ? null : 'Tap a place to see only it',
                child: o.byPlace.isEmpty
                    ? _Empty('No leads ${periodPhrase(o.periodKey)}${o.filtered ? ' with these filters' : ''}.')
                    : _Bars(
                        rows: [for (final r in o.byPlace) _Bar(r.name, r.count, value: _filterValueOf(r.name))],
                        selected: filter.of(SalesFilterKind.place),
                        onTap: (b) => _toggleFilter(ref, SalesFilterKind.place, b.value!),
                      ),
              ),
              _WaitingPanel(o),
            ],
          ),
          const SizedBox(height: 14),
          _Columns(
            minWidth: 300,
            maxColumns: 3,
            children: [
              _Panel(
                key: const Key('ceoSalesFunnel'),
                title: 'Funnel ${periodPhrase(o.periodKey)}',
                // "came in this week", "came in the last 7 days" — never "came in in"
                subtitle: 'The leads that came ${_inPhrase(o.periodKey)}, by how far they have got',
                trailing: o.funnel.lost > 0 ? _Chip('${o.funnel.lost} lost', _Tone.bad) : null,
                child: _Bars(dense: true, rows: [for (final s in o.funnel.stages) _Bar(s.label, s.count, booked: s.key == 'booked')]),
              ),
              _Panel(
                key: const Key('ceoSalesSources'),
                title: 'Leads by source',
                subtitle: r.bySource.isEmpty ? null : 'Tap a source to see only it',
                child: r.bySource.isEmpty
                    ? _Empty('No leads ${periodPhrase(o.periodKey)}.')
                    : _Bars(
                        rows: [for (final s in r.bySource) _Bar(s.name, s.count, value: _filterValueOf(s.name, notSet: false))],
                        selected: filter.of(SalesFilterKind.source),
                        onTap: (b) => _toggleFilter(ref, SalesFilterKind.source, b.value!),
                      ),
              ),
              _Panel(
                key: const Key('ceoSalesLeadTime'),
                title: 'Days from lead to event',
                subtitle: r.undated > 0 ? '${r.undated} lead${r.undated == 1 ? '' : 's'} gave no event date' : null,
                child: r.leadTime.every((b) => b.count == 0)
                    ? _Empty('No lead ${periodPhrase(o.periodKey)} gave an event date.')
                    : _Bars(rows: [for (final (i, b) in r.leadTime.indexed) _Bar(b.name, b.count, booked: i == r.leadTime.length - 1)]),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Note(
            '${o.filtered ? 'Narrowed by your filters (above).' : 'Company-wide.'} A lead counts on the day it came in. First reply = '
            'working minutes until the first call, message or move out of New, on leads that came in from a form or the website '
            '(the target is set in the Lead Report). Sources are the four the lead form offers; older leads count under the one '
            'their source belongs to.',
          ),
        ],
      ),
    );
  }
}

/// Today's four figures: new leads, the median first reply, who is waiting, the open alerts.
List<Widget> _leadKpis(CeoSalesOverview o) {
  final diff = o.newToday - o.newYesterday;
  final reply = o.replyMedianMinutes;
  return [
    _Kpi(
      key: const Key('kpiNewLeads'),
      label: 'New leads today',
      value: '${o.newToday}',
      chip: diff == 0
          ? const _Chip('Same as yesterday', _Tone.neutral)
          : _Chip('${diff > 0 ? '+' : '−'}${diff.abs()} vs yesterday', diff > 0 ? _Tone.good : _Tone.bad),
    ),
    _Kpi(
      key: const Key('kpiFirstReply'),
      label: 'Median first reply (7 days)',
      value: replyTime(reply),
      chip: _Chip('target ${replyTime(o.targetMinutes)}', reply == null || reply <= o.targetMinutes ? _Tone.good : _Tone.warn),
    ),
    _Kpi(
      key: const Key('kpiWaiting'),
      label: 'Waiting for a first reply',
      value: '${o.waitingCount}',
      chip: o.waitingCount == 0
          ? const _Chip('Nobody waiting', _Tone.good)
          : _Chip('oldest ${replyTime(o.oldestWaitingMinutes)}', o.waitingLate > 0 ? _Tone.warn : _Tone.info),
    ),
    _Kpi(
      key: const Key('kpiAlerts'),
      label: 'Open alerts',
      value: '${o.alertsTotal}',
      chip: o.alertsTotal == 0
          ? const _Chip('All clear', _Tone.good)
          // one chip each, side by side on a laptop and one under the other on a phone (never cut short)
          : Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                if (o.overdueFollowUps > 0) _Chip('${o.overdueFollowUps} follow-up${o.overdueFollowUps == 1 ? '' : 's'} late', _Tone.bad),
                if (o.lostApprovals > 0) _Chip('${o.lostApprovals} lost to approve', _Tone.bad),
              ],
            ),
    ),
  ];
}

/// Who needs a person now: leads from a form or the website still waiting for their first contact, the longest first — the first
/// six, and "Show all" for the rest (the server sends up to 50).
class _WaitingPanel extends StatefulWidget {
  const _WaitingPanel(this.o);
  final CeoSalesOverview o;

  @override
  State<_WaitingPanel> createState() => _WaitingPanelState();
}

class _WaitingPanelState extends State<_WaitingPanel> {
  static const _first = 6;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final o = widget.o;
    final shown = _all ? o.waiting : o.waiting.take(_first).toList();
    return _Panel(
      key: const Key('ceoSalesWaiting'),
      title: 'Needs a person now',
      trailing: o.waitingCount > shown.length
          ? Text('${shown.length} of ${o.waitingCount}', style: TextStyle(fontSize: 12, color: crm.textSecondary))
          : null,
      child: o.waiting.isEmpty
          ? _Empty(
              o.filtered
                  ? 'Nobody with these filters is waiting.'
                  : 'Nobody is waiting — every lead from a form or the website has been contacted.',
            )
          : Column(
              children: [
                for (final (i, w) in shown.indexed) ...[
                  if (i > 0) Divider(height: 14, color: crm.border.withValues(alpha: 0.6)),
                  Row(
                    key: Key('waiting_${w.id}'),
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _waitingTitle(w),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: crm.textPrimary),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              [w.assignee.isEmpty ? 'Nobody assigned' : w.assignee, if (w.source.isNotEmpty) w.source].join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11.5, color: w.assignee.isEmpty ? crm.destructive : crm.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      _waitingChip(w),
                      SizedBox(
                        width: 78,
                        child: Text(
                          replyTime(w.waitingMinutes),
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.fade,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: w.late ? crm.destructive : crm.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                if (o.waiting.length > _first)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      key: const Key('ceoSalesWaitingAll'),
                      onPressed: () => setState(() => _all = !_all),
                      child: Text(_all ? 'Show fewer' : 'Show all ${o.waiting.length}'),
                    ),
                  ),
              ],
            ),
    );
  }

  /// "Malappuram: wedding in 79 days" — where, and when (no names).
  static String _waitingTitle(WaitingLead w) {
    final where = w.place.isEmpty ? 'Place not given' : w.place;
    final what = w.eventType.isEmpty ? 'event' : w.eventType.toLowerCase();
    final when = switch (w.eventInDays) {
      null => 'no date given',
      0 => '$what today',
      1 => '$what tomorrow',
      final d => '$what in $d days',
    };
    return '$where: $when';
  }

  /// What makes it urgent: an event within a month, a hot lead — else where it came from.
  static Widget _waitingChip(WaitingLead w) {
    final d = w.eventInDays;
    if (d != null && d <= 30) return const _Chip('Short notice', _Tone.warn);
    if (w.priority == 'Hot') return const _Chip('Hot', _Tone.bad);
    if (w.priority.isNotEmpty) return _Chip(w.priority, _Tone.info);
    return const _Chip('New', _Tone.info);
  }
}

/// This week's sales against the same days last week (where the slides had the agent switches).
class _WeekSalesPanel extends StatelessWidget {
  const _WeekSalesPanel(this.o);
  final CeoSalesOverview o;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    Widget row(String key, String label, String value, num now, num before, String beforeText) {
      final up = now > before, same = now == before;
      return Padding(
        key: Key(key),
        padding: const EdgeInsets.symmetric(vertical: 6),
        // the label with last week under it, the figure on the right — fits a phone as well as a laptop
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TextStyle(fontSize: 13, color: crm.textSecondary)),
                  const SizedBox(height: 4),
                  _Chip(
                    same ? 'same as ${previousPhrase(o.periodKey)}' : 'vs $beforeText',
                    same ? _Tone.neutral : (up ? _Tone.good : _Tone.bad),
                    icon: same ? null : (up ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              value,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: crm.textPrimary),
            ),
          ],
        ),
      );
    }

    final w = o.week, l = o.lastWeek;
    final before = o.prevFrom.isEmpty ? o.prevLabel : '${o.prevLabel} (${_spanOf(o.prevFrom, o.prevTo)})';
    return _Panel(
      key: const Key('ceoSalesWeek'),
      title: 'Sales ${periodPhrase(o.periodKey)}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          row('weekBookings', 'Bookings made', '${w.bookings}', w.bookings, l.bookings, '${l.bookings}'),
          row('weekValue', 'Order value', rupeesWhole(w.value), w.value, l.value, rupeesWhole(l.value)),
          row('weekAdvance', 'Advance taken', rupeesWhole(w.advance), w.advance, l.advance, rupeesWhole(l.advance)),
          const SizedBox(height: 4),
          Text(
            '${_spanOf(o.periodFrom, o.periodTo)}, against $before. Bookings on the day they were made; package + add-ons; '
            'cancelled and unconfirmed left out.${o.filtered ? ' Narrowed by your filters.' : ''}',
            key: const Key('ceoSalesWeekNote'),
            style: TextStyle(fontSize: 11, color: crm.textSecondary),
          ),
        ],
      ),
    );
  }
}

// ── Revenue Analytics ─────────────────────────────────────────────────────────

class _RevenueAnalyticsTab extends ConsumerWidget {
  const _RevenueAnalyticsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final filter = ref.watch(ceoSalesFilterProvider);
    return _withBoth(ref, (o, r) {
      final maxEvents = r.eventDays.fold<int>(0, (m, e) => math.max(m, e.count));
      return _Scroll(
        children: [
          Text(
            '${_spanOf(r.from, r.to)}: ${r.leads} leads · ${r.booked} booked · ${r.sales.bookings} sale${r.sales.bookings == 1 ? '' : 's'} '
            'worth ${rupeesWhole(r.sales.value)}',
            key: const Key('ceoSalesTotals'),
            style: TextStyle(fontSize: 13, color: crm.textSecondary),
          ),
          const SizedBox(height: 14),
          _Columns(
            minWidth: 380,
            maxColumns: 2,
            children: [
              _WeekSalesPanel(o),
              _Panel(
                key: const Key('ceoSalesRegions'),
                title: 'Sales by region',
                subtitle: r.byRegion.isEmpty ? null : 'Tap a region to see only it',
                child: r.byRegion.isEmpty
                    ? _Empty('No sales ${periodPhrase(o.periodKey)}.')
                    : _Bars(
                        rows: [
                          for (final g in r.byRegion)
                            _Bar(g.name, g.count, note: g.value == null ? null : rupeesWhole(g.value!), value: _filterValueOf(g.name)),
                        ],
                        selected: filter.of(SalesFilterKind.place),
                        onTap: (b) => _toggleFilter(ref, SalesFilterKind.place, b.value!),
                      ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _Columns(
            minWidth: 400,
            maxColumns: 2,
            children: [
              _Panel(
                key: const Key('ceoSalesEventDays'),
                title: 'Event days booked by month',
                subtitle: 'This month and the next six · confirmed works, every day of a booking',
                child: maxEvents == 0 ? const _Empty('Nothing booked for these months yet.') : _MonthBars(r.eventDays, maxEvents),
              ),
              _TeamPanel(r),
            ],
          ),
          const SizedBox(height: 12),
          _Note(
            '${r.filtered ? 'Narrowed by your filters (above). ' : ''}Leads count on the day they came in; sales on the day they were '
            'booked (as on the Sales EOD and targets). Event days are counted from the work dates of confirmed bookings.',
          ),
        ],
      );
    });
  }
}

/// The sales team over the dates: leads, contacted, booked, the share booked, the median first reply. A tap on a row filters by
/// that salesperson.
class _TeamPanel extends ConsumerWidget {
  const _TeamPanel(this.r);
  final CeoSalesReports r;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final chosen = ref.watch(ceoSalesFilterProvider).of(SalesFilterKind.salesperson);
    return _Panel(
      key: const Key('ceoSalesTeam'),
      title: 'Sales team',
      subtitle: 'Leads assigned in these dates · tap a name to see only theirs',
      child: r.team.isEmpty
          ? const _Empty('No leads in these dates.')
          : Builder(
              builder: (context) {
                final narrow = _CellWidth.innerOf(context) < 420;
                TextStyle head = TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: crm.textSecondary);
                TextStyle cell = TextStyle(fontSize: 12.5, color: crm.textPrimary);
                Widget th(String t, {bool left = false}) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                  // a heading shrinks a little rather than break inside a word ("Conversio-n")
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: left ? Alignment.centerLeft : Alignment.centerRight,
                    child: Text(t, maxLines: 1, style: head),
                  ),
                );
                Widget td(String t, {bool left = false, Color? color, FontWeight? weight}) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                  child: Text(
                    t,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: left ? TextAlign.left : TextAlign.right,
                    style: cell.copyWith(color: color, fontWeight: weight),
                  ),
                );
                return Table(
                  key: const Key('ceoSalesTeamTable'),
                  // name · leads · (contacted) · booked · conversion · first reply — the last two a little wider for their headings
                  columnWidths: {
                    0: const FlexColumnWidth(2),
                    for (var i = 1; i < (narrow ? 3 : 4); i++) i: const FlexColumnWidth(1),
                    narrow ? 3 : 4: const FlexColumnWidth(1.25),
                    narrow ? 4 : 5: const FlexColumnWidth(1.2),
                  },
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  children: [
                    TableRow(
                      decoration: BoxDecoration(color: crm.primary.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(6)),
                      children: [
                        th('Salesperson', left: true),
                        th('Leads'),
                        if (!narrow) th('Contacted'),
                        th('Booked'),
                        th(narrow ? 'Conv.' : 'Conversion'),
                        th(narrow ? 'Reply' : 'First reply'),
                      ],
                    ),
                    for (final (i, t) in r.team.indexed)
                      () {
                        final id = t.id.isEmpty ? kSalesNotSet : t.id;
                        final on = chosen.contains(id);
                        // every cell of the row answers a tap: this salesperson in or out of the filters
                        Widget tap(Widget cell) => TableRowInkWell(
                          onTap: () => _toggleFilter(ref, SalesFilterKind.salesperson, id, name: t.name),
                          child: cell,
                        );
                        return TableRow(
                          key: ValueKey('team_${t.name}'),
                          decoration: BoxDecoration(
                            color: on ? crm.primary.withValues(alpha: 0.12) : (i.isOdd ? crm.primary.withValues(alpha: 0.03) : null),
                          ),
                          children: [
                            tap(td(t.name, left: true, weight: on ? FontWeight.w700 : FontWeight.w500, color: on ? crm.primary : null)),
                            tap(td('${t.leads}')),
                            if (!narrow) tap(td('${t.contacted}')),
                            tap(td('${t.booked}')),
                            tap(td('${_pct(t.conversionPct)}%')),
                            tap(
                              td(
                                replyTime(t.medianReplyMinutes),
                                color: t.medianReplyMinutes == null
                                    ? crm.textSecondary
                                    : (t.medianReplyMinutes! <= r.targetMinutes ? crm.success : crm.warning),
                                weight: FontWeight.w600,
                              ),
                            ),
                          ],
                        );
                      }(),
                  ],
                );
              },
            ),
    );
  }

  static String _pct(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
}

/// Event days per month as upright bars, the count over each.
class _MonthBars extends StatelessWidget {
  const _MonthBars(this.months, this.max);
  final List<EventMonth> months;
  final int max;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    const barArea = 150.0;
    return Column(
      children: [
        SizedBox(
          height: barArea + 22,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final m in months)
                Expanded(
                  child: Column(
                    key: Key('eventMonth_${m.month}'),
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        '${m.count}',
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: crm.textPrimary),
                      ),
                      const SizedBox(height: 4),
                      FractionallySizedBox(
                        widthFactor: 0.62,
                        child: Container(
                          height: m.count == 0 ? 2 : math.max(3, barArea * m.count / max),
                          decoration: BoxDecoration(
                            color: m.count == 0 ? crm.border : crm.primary,
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        Divider(height: 1, color: crm.textSecondary.withValues(alpha: 0.5)),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final (i, m) in months.indexed)
              Expanded(
                child: Text(
                  // the year beside the first month and the first January
                  i == 0 || m.label == 'Jan' ? '${m.label} ${'${m.year}'.substring(2)}' : m.label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  style: TextStyle(fontSize: 11.5, color: crm.textSecondary),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

// ── building blocks ───────────────────────────────────────────────────────────

class _Scroll extends StatelessWidget {
  const _Scroll({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
    children: [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1280),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
      ),
    ],
  );
}

/// [children] side by side, as many to a row as fit at [minWidth] each (at most [maxColumns]); the cards of a row as tall as the tallest.
class _Columns extends StatelessWidget {
  const _Columns({required this.children, required this.minWidth, this.maxColumns = 2, this.gap = 14});
  final List<Widget> children;
  final double minWidth, gap;
  final int maxColumns;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      // four figures go two by two on a phone, never one under another
      final fit = ((c.maxWidth + gap) / (minWidth + gap)).floor();
      final int cols = (maxColumns == 4 ? math.max(2, fit) : fit).clamp(1, math.min(maxColumns, children.length)).toInt();
      final cellWidth = (c.maxWidth - gap * (cols - 1)) / cols;
      final rows = <Widget>[];
      for (var i = 0; i < children.length; i += cols) {
        final part = children.sublist(i, math.min(i + cols, children.length));
        if (rows.isNotEmpty) rows.add(SizedBox(height: gap));
        rows.add(
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var j = 0; j < cols; j++) ...[
                  if (j > 0) SizedBox(width: gap),
                  Expanded(
                    child: j < part.length ? _CellWidth(width: cellWidth, child: part[j]) : const SizedBox(),
                  ),
                ],
              ],
            ),
          ),
        );
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
    },
  );
}

/// The width [_Columns] gave a card, so what is inside can fit it without a LayoutBuilder — a row's IntrinsicHeight cannot
/// measure one.
class _CellWidth extends InheritedWidget {
  const _CellWidth({required this.width, required super.child});
  final double width;

  /// The room inside a [_Panel] here (its sides taken off); outside [_Columns], the screen's less a panel's margins.
  static double innerOf(BuildContext context) {
    final w = context.dependOnInheritedWidgetOfExactType<_CellWidth>()?.width ?? MediaQuery.sizeOf(context).width - 32;
    return w - 2 * _Panel.side;
  }

  @override
  bool updateShouldNotify(_CellWidth old) => old.width != width;
}

class _Panel extends StatelessWidget {
  const _Panel({super.key, required this.title, required this.child, this.subtitle, this.trailing});
  final String title;
  final String? subtitle;
  final Widget child;
  final Widget? trailing;

  static const side = 16.0;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Container(
      padding: const EdgeInsets.fromLTRB(side, 14, side, 16),
      decoration: BoxDecoration(
        color: crm.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: crm.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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

class _Kpi extends StatelessWidget {
  const _Kpi({super.key, required this.label, required this.value, required this.chip});
  final String label, value;
  final Widget chip;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: crm.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: crm.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: crm.textSecondary),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: crm.textPrimary),
            ),
          ),
          const Spacer(),
          const SizedBox(height: 8),
          chip,
        ],
      ),
    );
  }
}

enum _Tone { good, warn, bad, info, neutral }

/// A soft pill: green = fine, amber = watch, red = act, the brand colour = for information.
class _Chip extends StatelessWidget {
  const _Chip(this.text, this.tone, {this.icon});
  final String text;
  final _Tone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final base = switch (tone) {
      _Tone.good => crm.success,
      _Tone.warn => crm.warning,
      _Tone.bad => crm.destructive,
      _Tone.info => crm.primary,
      _Tone.neutral => crm.textSecondary,
    };
    final fg = Color.lerp(base, Colors.black, tone == _Tone.warn ? 0.45 : 0.15)!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: base.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 12, color: fg), const SizedBox(width: 3)],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: fg),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bar {
  const _Bar(this.label, this.count, {this.booked = false, this.note, this.value});
  final String label;
  final int count;

  /// What a tap on it filters by (null = it is not a filter: "Others", a funnel stage).
  final String? value;

  /// Drawn in green (the funnel's Booked, the longest lead time).
  final bool booked;

  /// A second figure beside the count (a region's sales value).
  final String? note;
}

/// Rows of label · bar · count, the bars against the biggest. With [onTap], a row with a [_Bar.value] filters by it ([selected] =
/// the values on, drawn bold).
class _Bars extends StatelessWidget {
  const _Bars({required this.rows, this.dense = false, this.onTap, this.selected = const {}});
  final List<_Bar> rows;
  final bool dense;
  final void Function(_Bar bar)? onTap;
  final Set<String> selected;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final max = rows.fold<int>(0, (m, r) => math.max(m, r.count));
    final n = NumberFormat.decimalPattern('en_IN');
    final labelW = math.min(140.0, _CellWidth.innerOf(context) * 0.38);
    final hasNote = rows.any((r) => r.note != null);
    Widget tappable(_Bar r, Widget row) {
      if (onTap == null || r.value == null) return row;
      final on = selected.contains(r.value);
      return Tooltip(
        message: on ? 'Show all again' : 'Show only ${r.label}',
        waitDuration: const Duration(milliseconds: 600),
        child: InkWell(borderRadius: BorderRadius.circular(6), onTap: () => onTap!(r), child: row),
      );
    }

    return Column(
      children: [
        for (final r in rows)
          KeyedSubtree(
            key: Key('bar_${r.label}'),
            child: tappable(
              r,
              Padding(
                padding: EdgeInsets.symmetric(vertical: dense ? 5 : 7),
                child: Row(
                  children: [
                    SizedBox(
                      width: labelW,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: Text(
                          r.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: selected.contains(r.value)
                              ? TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: crm.primary)
                              : TextStyle(fontSize: 13, color: crm.textPrimary),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Container(
                        height: dense ? 9 : 11,
                        decoration: BoxDecoration(color: crm.primary.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(6)),
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: max == 0 ? 0 : (r.count / max).clamp(0.0, 1.0),
                          child: Container(
                            decoration: BoxDecoration(color: r.booked ? crm.success : crm.primary, borderRadius: BorderRadius.circular(6)),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 48,
                      child: Text(
                        n.format(r.count),
                        textAlign: TextAlign.right,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: crm.textPrimary),
                      ),
                    ),
                    if (hasNote)
                      SizedBox(
                        width: 84,
                        child: Text(
                          r.note ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: TextStyle(fontSize: 11.5, color: crm.textSecondary),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Text(text, style: TextStyle(fontSize: 13, color: context.crmColors.textSecondary)),
  );
}

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: TextStyle(fontSize: 11.5, height: 1.35, color: context.crmColors.textSecondary));
}
