import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/core/widgets/range_calendar.dart';
import 'package:nizan_crm/features/accounts/controllers/admin_expense_controller.dart';
import 'package:nizan_crm/features/accounts/controllers/collection_controller.dart';
import 'package:nizan_crm/features/accounts/controllers/expense_controller.dart';
import 'package:nizan_crm/features/finance/data/month_end.dart';
import 'package:nizan_crm/features/finance/data/tax_filing.dart';
import 'package:nizan_crm/features/finance/presentation/widgets/month_year_picker.dart';
import 'package:nizan_crm/features/finance/services/bank_account_service.dart';
import 'package:nizan_crm/features/finance/services/month_end_service.dart';
import 'package:nizan_crm/features/finance/services/tax_filing_service.dart';
import 'package:nizan_crm/features/finance/data/bank_account.dart';
import 'package:nizan_crm/features/finance/data/finance_head.dart';
import 'package:nizan_crm/features/finance/presentation/widgets/finance_head_widgets.dart';
import 'package:nizan_crm/features/finance/services/finance_head_service.dart';
import 'package:nizan_crm/features/it/data/project.dart' show PendingProjectCost;
import 'package:nizan_crm/features/it/services/it_service.dart' show pendingProjectCostsProvider;
import 'package:nizan_crm/features/marketing/data/shoot_cost_models.dart' show PendingShootCost;
import 'package:nizan_crm/features/marketing/services/shoot_cost_service.dart' show pendingShootCostsProvider;

String _money(num v) =>
    NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0).format(v);

String _compact(num value) {
  final v = value.abs();
  final sign = value < 0 ? '-' : '';
  if (v >= 10000000) return '$sign₹${(v / 10000000).toStringAsFixed(2)}Cr';
  if (v >= 100000) return '$sign₹${(v / 100000).toStringAsFixed(1)}L';
  if (v >= 1000) return '$sign₹${(v / 1000).toStringAsFixed(1)}k';
  return '$sign₹${v.toStringAsFixed(0)}';
}

String _pct(num v) => '${v.toStringAsFixed(1)}%';

const _amber = Color(0xFFB45309);
const _orange = Color(0xFFC2410C);

/// Finance Head → Dashboard, laid out after the user's mockup (2026-12-07): the month's Bank Balance, Cash in Hand, Total Revenue
/// and Total Expenses against last month; Revenue vs Expenses across the financial year; Sales Overview and Receivables by day,
/// week or month; Department-wise Expenses. "Custom range" (2026-12-15) puts the cards, Sales, Receivables and Departments on days
/// of the user's own, each against the period before. Under them, the cards this screen had before (what needs attention, payments due, bank
/// balances, money owed, budget, GST & TDS, decisions, shortcuts — on the Month-End Review's numbers).
class FinanceHeadDashboardScreen extends ConsumerStatefulWidget {
  const FinanceHeadDashboardScreen({super.key, this.now});

  /// "Today" (tests set it).
  final DateTime? now;

  @override
  ConsumerState<FinanceHeadDashboardScreen> createState() =>
      _FinanceHeadDashboardScreenState();
}

class _FinanceHeadDashboardScreenState
    extends ConsumerState<FinanceHeadDashboardScreen> {
  DateTime get _now => widget.now ?? DateTime.now();
  late int _month = _now.month;
  late int _year = _now.year;

  Period get _key => (month: _month, year: _year);
  String get _monthKey => fhMonth(_year, _month);
  bool get _isThisMonth => _year == _now.year && _month == _now.month;

  /// The day the month is read at: today while it runs, else its last day.
  DateTime get _anchor => _isThisMonth ? DateTime(_now.year, _now.month, _now.day) : DateTime(_year, _month + 1, 0);

  /// Days of the user's own ("Custom range", 2026-12-15): the 4 cards, Sales Overview, Receivables and Department-wise Expenses
  /// read them instead of the month (the financial-year chart and the cards underneath stay on the month). null = the month.
  DateTimeRange? _range;
  ({String from, String to})? get _rangeKey => _range == null ? null : (from: fhDay(_range!.start), to: fhDay(_range!.end));

  Future<void> _pickMonth() async {
    final picked = await showMonthYearPicker(context, month: _month, year: _year);
    if (picked == null || !mounted) return;
    // a month still to come has no figures: this month instead
    final ahead = picked.year > _now.year || (picked.year == _now.year && picked.month > _now.month);
    setState(() {
      _month = ahead ? _now.month : picked.month;
      _year = ahead ? _now.year : picked.year;
      _range = null; // a month picked: the dashboard is that month again
    });
  }

  Future<void> _pickRange() async {
    final today = DateTime(_now.year, _now.month, _now.day);
    final monthEnd = DateTime(_year, _month + 1, 0);
    final picked = await showRangeCalendar(
      context,
      initial: _range ?? DateTimeRange(start: DateTime(_year, _month), end: monthEnd.isAfter(today) ? today : monthEnd),
      lastDate: today,
      title: 'Dashboard dates',
      now: widget.now,
    );
    if (picked == null || !mounted) return;
    final start = DateTime(picked.start.year, picked.start.month, picked.start.day);
    final end = DateTime(picked.end.year, picked.end.month, picked.end.day);
    // at most a year, as the server reads it (its last day at most 366 days after its first)
    if (DateTime.utc(end.year, end.month, end.day).difference(DateTime.utc(start.year, start.month, start.day)).inDays > 366) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Choose a year or less.')));
      return;
    }
    setState(() => _range = DateTimeRange(start: start, end: end));
  }

  void _refresh() {
    ref.invalidate(fhSummaryProvider);
    ref.invalidate(fhActivityProvider);
    ref.invalidate(fhSummaryRangeProvider);
    ref.invalidate(fhActivityRangeProvider);
    ref.invalidate(fhDepartmentsProvider);
    ref.invalidate(monthEndReviewProvider(_key));
    ref.invalidate(taxFilingBoardProvider(_key));
    ref.invalidate(bankAccountsProvider);
    ref.invalidate(openDecisionsProvider);
    ref.invalidate(adminExpenseStatsProvider);
    ref.invalidate(collectionsProvider);
    ref.invalidate(expensesProvider);
    ref.invalidate(pendingProjectCostsProvider);
    ref.invalidate(pendingShootCostsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final review = ref.watch(monthEndReviewProvider(_key));

    return Scaffold(
      backgroundColor: crm.background,
      body: RefreshIndicator(
        onRefresh: () async => _refresh(),
        child: LayoutBuilder(builder: (context, c) {
          final wide = c.maxWidth >= 1000;
          final pad = c.maxWidth < 600 ? 14.0 : 24.0;
          return ListView(
            key: const Key('fh_list'),
            padding: EdgeInsets.fromLTRB(pad, 20, pad, 40),
            children: [
              _header(crm),
              const SizedBox(height: 18),
              _top(wide),
              const SizedBox(height: 16),
              _activity(wide),
              const SizedBox(height: 16),
              FhDepartmentCard(month: DateTime(_year, _month), anchor: _anchor, now: widget.now, range: _range),
              const SizedBox(height: 28),
              if (_range != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    'The cards below are for ${DateFormat('MMMM yyyy').format(DateTime(_year, _month))}.',
                    key: const Key('fh_below_month'),
                    style: TextStyle(fontSize: 13, color: context.crmColors.textSecondary),
                  ),
                ),
              // the cards this screen had before the mockup
              review.when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (e, _) => AppErrorView(
                  error: e,
                  onRetry: () => ref.invalidate(monthEndReviewProvider(_key)),
                ),
                data: (r) => _below(r, wide, c.maxWidth),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _header(CrmTheme crm) {
    final label = DateFormat('MMMM yyyy').format(DateTime(_year, _month));
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: 12,
      spacing: 12,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Finance Head Dashboard',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: crm.primary)),
            const SizedBox(height: 2),
            Text('Financial performance at a glance',
                style: TextStyle(fontSize: 14.5, color: crm.textSecondary)),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton(
              key: const Key('fh_month'),
              onPressed: _pickMonth,
              style: OutlinedButton.styleFrom(
                foregroundColor: crm.textPrimary,
                backgroundColor: crm.surface,
                side: BorderSide(color: crm.border),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.calendar_month_outlined, size: 18, color: crm.primary),
                const SizedBox(width: 10),
                Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(width: 8),
                const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
              ]),
            ),
            _rangeButton(crm),
            IconButton(
              key: const Key('fh_refresh'),
              tooltip: 'Refresh',
              onPressed: _refresh,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
      ],
    );
  }

  /// "Custom range" — or, once one is picked, its days (filled) with a × back to the month.
  Widget _rangeButton(CrmTheme crm) {
    final r = _range;
    if (r == null) {
      return OutlinedButton.icon(
        key: const Key('fh_custom'),
        onPressed: _pickRange,
        style: OutlinedButton.styleFrom(
          foregroundColor: crm.textPrimary,
          backgroundColor: crm.surface,
          side: BorderSide(color: crm.border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        ),
        icon: Icon(Icons.date_range_rounded, size: 18, color: crm.primary),
        label: const Text('Custom range', style: TextStyle(fontWeight: FontWeight.w600)),
      );
    }
    return Material(
      color: crm.primary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        InkWell(
          key: const Key('fh_custom'),
          onTap: _pickRange,
          borderRadius: const BorderRadius.horizontal(left: Radius.circular(10)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.date_range_rounded, size: 18, color: Colors.white),
              const SizedBox(width: 8),
              Text(fhRangeLabel(r.start, r.end), style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.white)),
            ]),
          ),
        ),
        IconButton(
          key: const Key('fh_custom_clear'),
          tooltip: 'Back to the month',
          visualDensity: VisualDensity.compact,
          onPressed: () => setState(() => _range = null),
          icon: const Icon(Icons.close_rounded, size: 18, color: Colors.white),
        ),
      ]),
    );
  }

  // ── The 4 cards and Revenue vs Expenses ──────────────────────────────────
  Widget _top(bool wide) {
    final crm = context.crmColors;
    final rangeKey = _rangeKey;
    final async = rangeKey != null ? ref.watch(fhSummaryRangeProvider(rangeKey)) : ref.watch(fhSummaryProvider(_monthKey));
    return switch (async) {
      AsyncValue(:final value?) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(builder: (context, c) {
              // 4 across as in the mockup on a laptop beside the sidebar (~1,090 px); a narrow card stacks its icon
              final cols = c.maxWidth >= 900 ? 4 : 2;
              final w = (c.maxWidth - 14 * (cols - 1)) / cols;
              final missing = value.accountsMissing;
              // a custom range: revenue and expenses against its previous period, bank and cash against the day before it began
              final flows = value.compare;
              final opening = DateTime.tryParse(value.opening);
              final balances = value.custom && opening != null ? DateFormat('d MMM').format(opening) : flows;
              final cards = [
                FhKpiCard(
                  key: const Key('fh_card_bank'),
                  icon: Icons.account_balance_rounded,
                  tint: fhRed,
                  label: 'Bank Balance',
                  figure: value.bank,
                  against: balances,
                  note: missing > 0 ? '$missing account${missing == 1 ? '' : 's'} had no balance then' : null,
                  onTap: () => context.go('/company-finance/bank-balance'),
                ),
                FhKpiCard(
                  key: const Key('fh_card_cash'),
                  icon: Icons.savings_rounded,
                  tint: fhGreen,
                  label: 'Cash in Hand',
                  figure: value.cash,
                  against: balances,
                  onTap: () => context.go('/company-finance/bank-balance'),
                ),
                FhKpiCard(
                  key: const Key('fh_card_revenue'),
                  icon: Icons.trending_up_rounded,
                  tint: crm.primary,
                  label: 'Total Revenue',
                  figure: value.revenue,
                  against: flows,
                  onTap: () => context.go('/company-finance/profit-loss'),
                ),
                FhKpiCard(
                  key: const Key('fh_card_expenses'),
                  icon: Icons.account_balance_wallet_rounded,
                  tint: fhOrange,
                  label: 'Total Expenses',
                  figure: value.expenses,
                  against: flows,
                  upIsGood: false,
                  onTap: () => context.go('/company-finance/expenses-by-category'),
                ),
              ];
              return Wrap(spacing: 14, runSpacing: 14, children: [for (final k in cards) SizedBox(width: w, child: k)]);
            }),
            const SizedBox(height: 16),
            FhRevenueExpenseCard(summary: value, wide: wide),
          ],
        ),
      AsyncValue(:final error?) => AppErrorView(
          error: error,
          onRetry: () => rangeKey != null ? ref.invalidate(fhSummaryRangeProvider(rangeKey)) : ref.invalidate(fhSummaryProvider(_monthKey)),
        ),
      _ => const Padding(
          padding: EdgeInsets.symmetric(vertical: 60),
          child: Center(child: CircularProgressIndicator()),
        ),
    };
  }

  // ── Sales Overview | Receivables ──────────────────────────────────────────
  Widget _activity(bool wide) {
    final sales = FhActivityCard(key: const Key('fh_sales'), month: _monthKey, receivables: false, range: _rangeKey);
    final recv = FhActivityCard(key: const Key('fh_receivables'), month: _monthKey, receivables: true, range: _rangeKey);
    if (!wide) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [sales, const SizedBox(height: 16), recv]);
    // (no IntrinsicHeight: the tiles and lines measure themselves with LayoutBuilders)
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: sales),
      const SizedBox(width: 16),
      Expanded(child: recv),
    ]);
  }

  // ── The cards from before, under the mockup ───────────────────────────────
  Widget _below(MonthEndReview r, bool wide, double width) {
    Widget pair(Widget a, Widget b) => wide
        ? IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [Expanded(child: a), const SizedBox(width: 16), Expanded(child: b)],
            ),
          )
        : Column(children: [a, const SizedBox(height: 16), b]);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _attention(),
        const SizedBox(height: 16),
        pair(_upcoming(r), _banks()),
        const SizedBox(height: 16),
        pair(_receivables(r), _budget(r)),
        const SizedBox(height: 16),
        pair(_taxFilings(), _decisions()),
        const SizedBox(height: 16),
        _quickLinks(width),
      ],
    );
  }

  // ── Needs your attention ─────────────────────────────────────────────────
  Widget _attention() {
    final crm = context.crmColors;
    final collections = ref.watch(collectionsProvider).value ?? const [];
    final expenses = ref.watch(expensesProvider).value ?? const [];
    final adminStats = ref.watch(adminExpenseStatsProvider).value;
    final tax = ref.watch(taxFilingBoardProvider(_key)).value;
    final decisions = ref.watch(openDecisionsProvider).value ?? const <CeoDecision>[];
    // project budgets and marketing shoot costs waiting for the Finance Head (both on Project budgets)
    final projectCosts = ref.watch(pendingProjectCostsProvider).value ?? const <PendingProjectCost>[];
    final shootCosts = ref.watch(pendingShootCostsProvider).value ?? const <PendingShootCost>[];

    final pendingCol = collections.where((x) => x.status == 'pending').toList();
    final pendingExp = expenses.where((x) => x.status == 'pending').toList();

    final items = [
      _Todo('Collections to verify', pendingCol.length,
          _money(pendingCol.fold<double>(0, (s, x) => s + x.amount)),
          Icons.fact_check_outlined, '/accounts/artist-collections'),
      _Todo('Artist expenses to verify', pendingExp.length,
          _money(pendingExp.fold<double>(0, (s, x) => s + x.amount)),
          Icons.receipt_outlined, '/finance'),
      _Todo('Admin expenses to approve', adminStats?.pendingCount ?? 0,
          _money(adminStats?.pendingAmount ?? 0), Icons.approval_outlined,
          '/accounts/admin-expenses'),
      _Todo('Tax filings overdue', tax?.summaryOverdue ?? 0,
          '${tax?.summaryPending ?? 0} pending this month', Icons.gavel_rounded,
          '/company-finance/tax-filings', urgent: true),
      _Todo('Open CEO decisions', decisions.length, 'Awaiting action',
          Icons.flag_outlined, '/company-finance/decisions'),
      _Todo('Budgets to approve', projectCosts.length + shootCosts.length,
          '${_money(projectCosts.fold<double>(0, (s, x) => s + x.budget) + shootCosts.fold<double>(0, (s, x) => s + x.asked))}'
              ' · ${projectCosts.length} project${projectCosts.length == 1 ? '' : 's'}, ${shootCosts.length} shoot${shootCosts.length == 1 ? '' : 's'}',
          Icons.request_quote_outlined, '/project-budgets'),
    ];

    return _Card(
      title: 'Needs your attention',
      icon: Icons.notifications_active_outlined,
      child: LayoutBuilder(builder: (context, c) {
        // six tiles: two rows of three on a wide screen
        final perRow = c.maxWidth >= 640 ? 3 : 1;
        final w = (c.maxWidth - 12 * (perRow - 1)) / perRow;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final t in items)
              SizedBox(
                width: w,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => context.go(t.route),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: t.count > 0
                          ? (t.urgent ? crm.destructive : crm.primary).withValues(alpha: 0.06)
                          : crm.input,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: t.count > 0
                            ? (t.urgent ? crm.destructive : crm.primary).withValues(alpha: 0.35)
                            : crm.border,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(t.icon, color: t.count > 0 ? (t.urgent ? crm.destructive : crm.primary) : crm.textSecondary),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(t.label,
                                  style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
                              Text(t.count == 0 ? 'All clear' : '${t.count}',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    color: t.count == 0 ? crm.success : crm.textPrimary,
                                  )),
                              if (t.count > 0)
                                Text(t.detail,
                                    style: TextStyle(fontSize: 12, color: crm.textSecondary),
                                    overflow: TextOverflow.ellipsis),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, color: crm.textSecondary),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      }),
    );
  }

  // ── Payments due ─────────────────────────────────────────────────────────
  Widget _upcoming(MonthEndReview r) {
    final crm = context.crmColors;
    final rows = [...r.upcoming]
      ..sort((a, b) => (a.dueDate ?? DateTime(2100)).compareTo(b.dueDate ?? DateTime(2100)));
    return _Card(
      title: 'Payments due',
      icon: Icons.event_note_outlined,
      action: ('Bills', '/accounts/bills'),
      child: rows.isEmpty
          ? _Empty('No upcoming payments.')
          : Column(
              children: [
                for (final p in rows.take(7))
                  _Row(
                    left: p.label,
                    sub: p.dueDate == null ? null : 'Due ${DateFormat('d MMM').format(p.dueDate!)}',
                    right: _money(p.amount),
                    rightColor: p.dueDate != null && p.dueDate!.isBefore(DateTime.now())
                        ? crm.destructive
                        : null,
                  ),
              ],
            ),
    );
  }

  // ── Bank accounts ────────────────────────────────────────────────────────
  Widget _banks() {
    final banks = ref.watch(bankAccountsProvider);
    return _Card(
      title: 'Bank balances',
      icon: Icons.account_balance_outlined,
      action: ('Manage', '/company-finance/bank-balance'),
      child: banks.when(
        loading: () => const LinearProgressIndicator(),
        error: (e, _) => AppErrorView(error: e, compact: true, onRetry: () => ref.invalidate(bankAccountsProvider)),
        data: (b) {
          final active = b.accounts.where((a) => a.active).toList();
          if (active.isEmpty) return _Empty('No bank accounts added yet.');
          // each account's balance NOW (the one the total adds up): the balance entered from the statement plus the ledger's
          // receipts and payments since — the same figure as the Bank & Cash Balance screen
          return Column(
            children: [
              for (final a in active)
                _Row(
                  key: Key('fh_bank_${a.id}'),
                  left: a.name,
                  sub: bankRowNote(a),
                  subColor: bankRowStale(a) ? _amber : null,
                  right: _money(a.currentBalance),
                ),
              _Row(key: const Key('fh_bank_total'), left: 'Total', right: _money(b.totalBalance), bold: true),
            ],
          );
        },
      ),
    );
  }

  // ── Receivables aging ────────────────────────────────────────────────────
  Widget _receivables(MonthEndReview r) {
    final crm = context.crmColors;
    final b = r.arBuckets;
    final buckets = [
      ('Not due', b.notYetDue, crm.textSecondary),
      ('0–30', b.current, crm.success),
      ('31–60', b.days30, _amber),
      ('61–90', b.days60, _orange),
      ('90+', b.days90, crm.destructive),
    ];
    final total = buckets.fold<double>(0, (s, x) => s + x.$2);
    return _Card(
      title: 'Money owed to us',
      icon: Icons.hourglass_top_rounded,
      action: ('Aging', '/company-finance/aging'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (total > 0)
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Row(
                children: [
                  for (final x in buckets)
                    if (x.$2 > 0)
                      Expanded(
                        flex: (x.$2 / total * 1000).round().clamp(1, 1000),
                        child: Container(height: 12, color: x.$3),
                      ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              for (final x in buckets)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 9, height: 9, decoration: BoxDecoration(color: x.$3, shape: BoxShape.circle)),
                  const SizedBox(width: 5),
                  Text('${x.$1}  ${_compact(x.$2)}', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
                ]),
            ],
          ),
          const SizedBox(height: 8),
          _Row(left: 'Collection efficiency', right: _pct(r.collectionEfficiencyPct)),
          if (r.highRisk.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('HIGH-RISK DEBTORS',
                style: TextStyle(fontSize: 11, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: crm.textSecondary)),
            for (final d in r.highRisk.take(4))
              _Row(left: d.name, sub: '${d.daysOverdue} days overdue', right: _money(d.amount), rightColor: crm.destructive),
          ],
        ],
      ),
    );
  }

  // ── Budget vs actual ─────────────────────────────────────────────────────
  Widget _budget(MonthEndReview r) {
    final crm = context.crmColors;
    final rows = [...r.budgetRows]..sort((a, b) => b.variance.compareTo(a.variance));
    return _Card(
      title: 'Budget vs actual',
      icon: Icons.donut_large_outlined,
      action: ('Budget', '/accounts/budget'),
      child: rows.isEmpty
          ? _Empty('No budget set for this month.')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Row(
                  left: 'Total spent',
                  sub: 'of ${_money(r.totalBudget)} budget',
                  right: _money(r.totalActual),
                  rightColor: r.totalActual > r.totalBudget ? crm.destructive : crm.success,
                  bold: true,
                ),
                for (final row in rows.take(6))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(children: [
                          Expanded(child: Text(row.category, style: TextStyle(fontSize: 13, color: crm.textPrimary))),
                          Text('${_compact(row.actual)} / ${_compact(row.budget)}',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: row.actual > row.budget ? crm.destructive : crm.textSecondary,
                              )),
                        ]),
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            minHeight: 6,
                            value: row.budget <= 0 ? 1 : (row.actual / row.budget).clamp(0, 1).toDouble(),
                            backgroundColor: crm.input,
                            color: row.actual > row.budget ? crm.destructive : crm.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }

  // ── Statutory filings ────────────────────────────────────────────────────
  Widget _taxFilings() {
    final crm = context.crmColors;
    final board = ref.watch(taxFilingBoardProvider(_key));
    return _Card(
      title: 'GST & TDS filings',
      icon: Icons.gavel_rounded,
      action: ('Tax filings', '/company-finance/tax-filings'),
      child: board.when(
        loading: () => const LinearProgressIndicator(),
        error: (e, _) => AppErrorView(error: e, compact: true, onRetry: () => ref.invalidate(taxFilingBoardProvider(_key))),
        data: (b) {
          final list = <TaxFiling>[...b.overdue, ...b.filings.where((f) => !b.overdue.any((o) => o.id == f.id))];
          if (list.isEmpty) return _Empty('No filings for this month.');
          return Column(
            children: [
              for (final f in list.take(7))
                _Row(
                  left: f.label,
                  sub: f.dueDate == null ? null : 'Due ${DateFormat('d MMM yyyy').format(f.dueDate!)}',
                  trailing: _Chip(
                    f.isFiled ? 'Filed' : f.isOverdue ? 'Overdue' : 'Pending',
                    f.isFiled ? crm.success : f.isOverdue ? crm.destructive : _amber,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  // ── CEO decisions ────────────────────────────────────────────────────────
  Widget _decisions() {
    final crm = context.crmColors;
    final asyncDecisions = ref.watch(openDecisionsProvider);
    return _Card(
      title: 'Open decisions',
      icon: Icons.flag_outlined,
      action: ('All decisions', '/company-finance/decisions'),
      child: asyncDecisions.when(
        loading: () => const LinearProgressIndicator(),
        error: (e, _) => AppErrorView(error: e, compact: true, onRetry: () => ref.invalidate(openDecisionsProvider)),
        data: (list) {
          if (list.isEmpty) return _Empty('No open decisions.');
          final sorted = [...list]
            ..sort((a, b) => (a.dueDate ?? DateTime(2100)).compareTo(b.dueDate ?? DateTime(2100)));
          return Column(
            children: [
              for (final d in sorted.take(6))
                _Row(
                  left: d.title,
                  sub: [
                    if (d.owner.isNotEmpty) d.owner,
                    if (d.dueDate != null) 'due ${DateFormat('d MMM').format(d.dueDate!)}',
                  ].join(' · '),
                  right: d.amount > 0 ? _money(d.amount) : null,
                  rightColor: d.dueDate != null && d.dueDate!.isBefore(DateTime.now()) ? crm.destructive : null,
                ),
            ],
          );
        },
      ),
    );
  }

  // ── Shortcuts ────────────────────────────────────────────────────────────
  Widget _quickLinks(double width) {
    final crm = context.crmColors;
    const links = [
      ('Month-End Review', Icons.fact_check_outlined, '/company-finance/month-end'),
      ('Profit & Loss', Icons.stacked_line_chart_rounded, '/company-finance/profit-loss'),
      ('Balance Sheet', Icons.account_balance_outlined, '/company-finance/balance-sheet'),
      ('Cash Flow', Icons.waterfall_chart_rounded, '/company-finance/cash-flow'),
      ('Trial Balance', Icons.balance_rounded, '/company-finance/trial-balance'),
      ('Journal', Icons.edit_note_rounded, '/company-finance/journal'),
      ('Ledger', Icons.menu_book_outlined, '/company-finance/ledger'),
      ('Bank Reconciliation', Icons.compare_arrows_rounded, '/company-finance/reconciliation'),
      ('GST', Icons.percent_rounded, '/company-finance/gst'),
      ('TDS', Icons.request_quote_outlined, '/company-finance/tds'),
      ('Accounts Dashboard', Icons.dashboard_outlined, '/accounts/dashboard'),
      ('Finance Reports', Icons.summarize_outlined, '/company-finance/reports'),
    ];
    return _Card(
      title: 'Shortcuts',
      icon: Icons.bolt_rounded,
      child: LayoutBuilder(builder: (context, c) {
        final perRow = c.maxWidth >= 1000 ? 6 : c.maxWidth >= 640 ? 4 : 2;
        final w = (c.maxWidth - 10 * (perRow - 1)) / perRow;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final (label, icon, route) in links)
              SizedBox(
                width: w,
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => context.go(route),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    decoration: BoxDecoration(
                      color: crm.input,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: crm.border),
                    ),
                    child: Row(children: [
                      Icon(icon, size: 18, color: crm.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(label,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: crm.textPrimary)),
                      ),
                    ]),
                  ),
                ),
              ),
          ],
        );
      }),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
//  Building blocks
// ─────────────────────────────────────────────────────────────────────────
class _Todo {
  final String label, detail, route;
  final int count;
  final IconData icon;
  final bool urgent;
  const _Todo(this.label, this.count, this.detail, this.icon, this.route, {this.urgent = false});
}

class _Card extends StatelessWidget {
  final String title;
  final IconData icon;
  final (String, String)? action;
  final Widget child;
  const _Card({required this.title, required this.icon, required this.child, this.action});

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: crm.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: crm.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 36,
            child: Row(children: [
              Icon(icon, size: 18, color: crm.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: crm.textPrimary)),
              ),
              if (action != null)
                TextButton(
                  onPressed: () => context.go(action!.$2),
                  child: Text('${action!.$1} →'),
                ),
            ]),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

/// What a bank row's balance is made of, under its name: "AXIS BANK · 1 Oct balance + 24 entries since" for an account linked to its
/// ledger (it moves by itself), "as of 1 Oct · not linked to a ledger — update the balance" for one that only moves when someone types
/// a new balance.
String bankRowNote(BankAccount a, {DateTime? now}) {
  final day = a.asOf == null ? null : DateFormat('d MMM').format(a.asOf!);
  final n = a.movement?.count ?? 0;
  final how = a.isLinked
      ? (day == null ? (n > 0 ? '$n entr${n == 1 ? 'y' : 'ies'} in its ledger' : '') : (n > 0 ? '$day balance + $n entr${n == 1 ? 'y' : 'ies'} since' : 'as of $day, no entries since'))
      : [if (day != null) 'as of $day', 'not linked to a ledger${bankRowStale(a, now: now) ? ' — update the balance' : ''}'].join(' · ');
  return [if (a.bankName.isNotEmpty) a.bankName, if (how.isNotEmpty) how].join(' · ');
}

/// A balance that cannot be trusted as today's: an account not linked to a ledger whose balance was typed over a week ago (or never).
bool bankRowStale(BankAccount a, {DateTime? now}) =>
    !a.isLinked && (a.asOf == null || (now ?? DateTime.now()).difference(a.asOf!).inDays > 7);

class _Row extends StatelessWidget {
  final String left;
  final String? sub, right;
  final Color? rightColor, subColor;
  final bool bold;
  final Widget? trailing;
  const _Row({super.key, required this.left, this.sub, this.right, this.rightColor, this.subColor, this.bold = false, this.trailing});

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(left,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
                      color: crm.textPrimary,
                    )),
                if (sub != null && sub!.isNotEmpty)
                  Text(sub!, style: TextStyle(fontSize: 12, color: subColor ?? crm.textSecondary)),
              ],
            ),
          ),
          if (right != null)
            Text(right!,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
                  color: rightColor ?? crm.textPrimary,
                )),
          ?trailing,
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final Color color;
  const _Chip(this.label, this.color);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: color)),
      );
}

class _Empty extends StatelessWidget {
  final String message;
  const _Empty(this.message);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Text(message,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: context.crmColors.textSecondary)),
      );
}
