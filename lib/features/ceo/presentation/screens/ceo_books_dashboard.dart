import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/routing/app_router.dart' show isRouteAllowed;
import 'package:nizan_crm/features/ceo/data/ceo_books_models.dart';
import 'package:nizan_crm/features/ceo/presentation/widgets/ceo_books_charts.dart';
import 'package:nizan_crm/features/ceo/services/ceo_books_service.dart';

/// The CEO dashboard, Zoho-style: receivables and payables, Quick Create (for those who may create), Cash Flow, Income and Expense,
/// Top Expenses and Banking — one fiscal year (locked to this one unless the setup unlocks it). Phone, fold (open or closed) and laptop.
class CeoBooksDashboard extends ConsumerWidget {
  const CeoBooksDashboard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(ceoBooksProvider);
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(ceoBooksProvider);
        await ref.read(ceoBooksProvider.future).then<void>((_) {}, onError: (_) {});
      },
      child: async.when(
        loading: () => ListView(children: const [SizedBox(height: 160), Center(child: CircularProgressIndicator())]),
        error: (e, _) => ListView(padding: const EdgeInsets.all(16), children: [AppErrorView(error: e, onRetry: () => ref.invalidate(ceoBooksProvider))]),
        data: (b) => _Body(b: b),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.b});
  final CeoBooks b;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(effectiveAccessProvider);
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      final pad = w < 600 ? 14.0 : 22.0;
      final inner = (w - pad * 2).clamp(0.0, 1240.0);
      final twoCol = inner >= 1080; // a laptop: the charts two by two; a phone or an open fold: one under the other
      const gap = 16.0;
      final colW = twoCol ? (inner - gap) / 2 : inner;

      final quick = [
        ('quick_booking', Icons.person_outline_rounded, 'New\nCustomer', '/booking/add'),
        ('quick_invoice', Icons.description_outlined, 'New\nInvoice', '/accounts/invoices'),
        ('quick_bill', Icons.receipt_long_outlined, 'New\nBill', '/accounts/bills'),
        ('quick_expense', Icons.request_quote_outlined, 'New\nExpense', '/accounts/admin-expenses'),
      ].where((q) => !access.isCeo && isRouteAllowed(q.$4, access)).toList();

      Widget section(Widget child) => Container(
            width: double.infinity,
            color: Colors.white,
            padding: EdgeInsets.fromLTRB(pad, 18, pad, 20),
            child: Center(child: SizedBox(width: inner, child: child)),
          );
      const divider = SizedBox(height: 10, child: ColoredBox(color: Color(0xFFF0F1F6)));

      final cash = _CashFlowSection(b: b);
      final income = _IncomeSection(b: b);
      final top = _TopExpensesSection(b: b);
      final banking = _BankingSection(b: b, narrow: inner < 520);

      final blocks = <Widget>[
        if (b.shows('receivables')) section(_DuesSection(b: b, wide: inner >= 600)),
        if (b.shows('quickCreate') && quick.isNotEmpty) section(_QuickCreate(items: quick)),
        if (twoCol) ...[
          if (b.shows('cashFlow') || b.shows('incomeExpense'))
            section(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (b.shows('cashFlow')) SizedBox(width: colW, child: cash),
              if (b.shows('cashFlow') && b.shows('incomeExpense')) const SizedBox(width: gap),
              if (b.shows('incomeExpense')) SizedBox(width: colW, child: income),
            ])),
          if (b.shows('topExpenses') || b.shows('banking'))
            section(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (b.shows('topExpenses')) SizedBox(width: colW, child: top),
              if (b.shows('topExpenses') && b.shows('banking')) const SizedBox(width: gap),
              if (b.shows('banking')) SizedBox(width: colW, child: banking),
            ])),
        ] else ...[
          if (b.shows('cashFlow')) section(cash),
          if (b.shows('incomeExpense')) section(income),
          if (b.shows('topExpenses')) section(top),
          if (b.shows('banking')) section(banking),
        ],
      ];
      return ListView(
        key: const Key('ceo_books_list'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          _Header(b: b, pad: pad, inner: inner),
          for (final (i, x) in blocks.indexed) ...[if (i > 0) divider, x],
          if (blocks.isEmpty)
            Padding(padding: const EdgeInsets.all(32), child: Text('Every section is switched off in the setup.', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade600))),
        ],
      );
    });
  }
}

// ── pieces ───────────────────────────────────────────────────────────────────

class _Header extends ConsumerWidget {
  const _Header({required this.b, required this.pad, required this.inner});
  final CeoBooks b;
  final double pad, inner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final narrow = inner < 520;
    final name = Text(
      b.companyName.toUpperCase(),
      key: const Key('ceo_books_company'),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: narrow ? 16 : 18, fontWeight: FontWeight.w600, color: BooksPalette.ink, letterSpacing: 0.2, height: 1.25),
    );
    final lock = b.fy.locked
        ? Tooltip(
            message: 'The dashboard shows this fiscal year only (the setup locks it)',
            child: Container(
              key: const Key('ceo_books_locked'),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(color: BooksPalette.blueSoft, borderRadius: BorderRadius.circular(20)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.lock_outline_rounded, size: 14, color: BooksPalette.blue),
                const SizedBox(width: 4),
                Text(b.fy.label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: BooksPalette.blue)),
              ]),
            ),
          )
        : null;
    final setup = b.canSetup
        ? IconButton(
            key: const Key('ceo_books_setup'),
            tooltip: 'Dashboard setup',
            onPressed: () => showCeoBooksSetup(context, ref),
            icon: const Icon(Icons.tune_rounded, color: BooksPalette.ink),
          )
        : null;
    return Container(
      color: Colors.white,
      padding: EdgeInsets.fromLTRB(pad, 14, pad - 6, 10),
      child: Center(
        child: SizedBox(
          width: inner + 6,
          child: narrow
              // a phone (the fold's cover screen): the name whole, the year under it
              ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      name,
                      if (lock != null) ...[const SizedBox(height: 6), lock],
                    ]),
                  ),
                  ?setup,
                ])
              : Row(children: [
                  Expanded(child: name),
                  if (lock != null) ...[const SizedBox(width: 8), lock],
                  ?setup,
                ]),
        ),
      ),
    );
  }
}

/// A section's name, Zoho-style: a line icon and wide letters; the fiscal year on the right.
class _SectionTitle extends ConsumerWidget {
  const _SectionTitle({required this.icon, required this.title, required this.b});
  final IconData icon;
  final String title;
  final CeoBooks b;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Row(children: [
        Icon(icon, size: 20, color: BooksPalette.ink),
        const SizedBox(width: 8),
        Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, letterSpacing: 1.3, color: BooksPalette.ink))),
        const SizedBox(width: 8),
        _FyPicker(b: b),
      ]);
}

class _FyPicker extends ConsumerWidget {
  const _FyPicker({required this.b});
  final CeoBooks b;

  String _name(CeoFiscalYear y) {
    if (y.fy == b.fyOptions.firstOrNull?.fy) return 'This Fiscal Year';
    if (b.fyOptions.length > 1 && y.fy == b.fyOptions[1].fy) return 'Previous Fiscal Year';
    return y.label;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final box = BoxDecoration(border: Border.all(color: const Color(0xFFD5DAE3)), borderRadius: BorderRadius.circular(8));
    final label = Text(_name(b.fy), style: const TextStyle(fontSize: 13.5, color: BooksPalette.ink));
    if (b.fy.locked || b.fyOptions.length < 2) {
      return Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: box, child: label);
    }
    return PopupMenuButton<int>(
      key: const Key('ceo_books_fy'),
      tooltip: 'Fiscal year',
      onSelected: (fy) => ref.read(ceoBooksFyProvider.notifier).state = fy,
      itemBuilder: (_) => [for (final y in b.fyOptions) CheckedPopupMenuItem(value: y.fy, checked: y.fy == b.fy.fy, child: Text('${_name(y)}${_name(y) == y.label ? '' : '  (${y.label})'}'))],
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
        decoration: box,
        child: Row(mainAxisSize: MainAxisSize.min, children: [label, const Icon(Icons.keyboard_arrow_down_rounded, size: 20)]),
      ),
    );
  }
}

/// Total Receivables / Total Payables (each opens to its overdue and not-yet-due), and the overdue invoices and bills.
class _DuesSection extends ConsumerWidget {
  const _DuesSection({required this.b, required this.wide});
  final CeoBooks b;
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final aging = isRouteAllowed('/company-finance/aging', ref.watch(effectiveAccessProvider));
    final totals = Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(color: BooksPalette.blueSoft, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _DuesLine(key: const Key('ceo_receivables'), title: 'Total Receivables', d: b.receivables),
        const SizedBox(height: 14),
        _DuesLine(key: const Key('ceo_payables'), title: 'Total Payables', d: b.payables),
      ]),
    );
    Widget overdue(String k, int n, String what) => Material(
          color: const Color(0xFFFCEDED),
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            key: Key(k),
            borderRadius: BorderRadius.circular(16),
            onTap: aging ? () => context.go('/company-finance/aging') : null,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('$n', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: BooksPalette.ink)),
                    const SizedBox(height: 2),
                    Text(what, style: const TextStyle(fontSize: 14, color: Color(0xFF5B6170))),
                  ]),
                ),
                if (aging) const Icon(Icons.chevron_right_rounded, color: BooksPalette.ink),
              ]),
            ),
          ),
        );
    final cards = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      overdue('ceo_overdue_invoices', b.receivables.overdueCount, 'Overdue Invoices'),
      const SizedBox(height: 12),
      overdue('ceo_overdue_bills', b.payables.overdueCount, 'Overdue Bills'),
    ]);
    if (!wide) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [totals, const SizedBox(height: 12), cards]);
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(flex: 7, child: totals),
        const SizedBox(width: 14),
        Expanded(flex: 5, child: cards),
      ]),
    );
  }
}

class _DuesLine extends StatefulWidget {
  const _DuesLine({super.key, required this.title, required this.d});
  final String title;
  final CeoDues d;
  @override
  State<_DuesLine> createState() => _DuesLineState();
}

class _DuesLineState extends State<_DuesLine> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    Widget row(String label, double v, {Color? color}) => Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(children: [
            Expanded(child: Text(label, style: TextStyle(fontSize: 13, color: color ?? BooksPalette.muted))),
            Text(inrBooks(v), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color ?? BooksPalette.ink)),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(widget.title, style: const TextStyle(fontSize: 14.5, color: Color(0xFF4B5160))),
      const SizedBox(height: 4),
      InkWell(
        onTap: () => setState(() => _open = !_open),
        borderRadius: BorderRadius.circular(6),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(inrBooks(d.total), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: BooksPalette.ink)))),
          const SizedBox(width: 6),
          Icon(_open ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, color: BooksPalette.ink),
        ]),
      ),
      if (_open)
        Padding(
          padding: const EdgeInsets.only(top: 4, right: 4),
          child: Column(children: [
            row('Current (not yet due)', d.notYetDue),
            row('Overdue', d.overdue, color: d.overdue > 0 ? BooksPalette.red : null),
            if (d.overdue > 0) ...[
              row('   1 – 30 days', d.buckets['current'] ?? 0),
              row('   31 – 60 days', d.buckets['days30'] ?? 0),
              row('   61 – 90 days', d.buckets['days60'] ?? 0),
              row('   Over 90 days', d.buckets['days90'] ?? 0),
            ],
          ]),
        ),
    ]);
  }
}

class _QuickCreate extends StatelessWidget {
  const _QuickCreate({required this.items});
  final List<(String, IconData, String, String)> items;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Row(children: [
          Icon(Icons.bolt_rounded, size: 20, color: BooksPalette.ink),
          SizedBox(width: 6),
          Text('Quick Create', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, letterSpacing: 1.3, color: BooksPalette.ink)),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          for (final (key, icon, label, route) in items)
            Expanded(
              child: InkWell(
                key: Key(key),
                borderRadius: BorderRadius.circular(12),
                onTap: () => context.go(route),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(color: BooksPalette.panel, borderRadius: BorderRadius.circular(12)),
                      child: Icon(icon, color: BooksPalette.blue, size: 26),
                    ),
                    const SizedBox(height: 8),
                    Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13.5, color: BooksPalette.ink, height: 1.25)),
                  ]),
                ),
              ),
            ),
        ]),
      ]);
}

String _ddmmyyyy(String day) => day.length == 10 ? '${day.substring(8, 10)}/${day.substring(5, 7)}/${day.substring(0, 4)}' : day;

/// A plain-words note under a figure: what the ERP's books do and do not hold.
class _Note extends StatelessWidget {
  const _Note({super.key, required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(color: const Color(0xFFFFF7E6), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFFF5D9A0))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.info_outline_rounded, size: 17, color: Color(0xFFB7791F)),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 12.5, color: Color(0xFF7A5A1C), height: 1.35))),
        ]),
      );
}

class _ExpensesNote extends StatelessWidget {
  const _ExpensesNote({super.key, required this.b});
  final CeoBooks b;
  @override
  Widget build(BuildContext context) => _Note(
        text: 'The books hold expenses from ${_ddmmyyyy(b.expensesFrom)}. Costs paid before that (or never entered — salaries not marked paid, rent) are not in these figures.',
      );
}

class _CashFlowSection extends StatelessWidget {
  const _CashFlowSection({required this.b});
  final CeoBooks b;

  @override
  Widget build(BuildContext context) {
    final f = b.cashFlow;
    Widget line(String label, double v, Color color, Key key) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(children: [
            Expanded(child: Text(label, style: TextStyle(fontSize: 14.5, color: color))),
            Text(inrBooks(v), key: key, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: BooksPalette.ink)),
          ]),
        );
    return Column(key: const Key('ceo_cash_flow'), crossAxisAlignment: CrossAxisAlignment.start, children: [
      _SectionTitle(icon: Icons.ssid_chart_rounded, title: 'Cash Flow', b: b),
      const SizedBox(height: 16),
      CeoCashFlowChart(flow: f),
      if (f.startsLate)
        _Note(
          key: const Key('ceo_cash_starts_late'),
          text: 'The bank and cash balances were entered from ${_ddmmyyyy(f.startsOn)}, so the cash flow starts there. Earlier months are not guessed.',
        ),
      const SizedBox(height: 14),
      line('Cash as on ${_ddmmyyyy(f.startsOn)}', f.opening, BooksPalette.ink, const Key('ceo_cash_opening')),
      line('+ Incoming', f.incoming, BooksPalette.green, const Key('ceo_cash_in')),
      line('- Outgoing', f.outgoing, BooksPalette.red, const Key('ceo_cash_out')),
      line('= Cash as on ${_ddmmyyyy(f.asOn)}', f.closing, BooksPalette.blue, const Key('ceo_cash_closing')),
    ]);
  }
}

class _IncomeSection extends StatefulWidget {
  const _IncomeSection({required this.b});
  final CeoBooks b;
  @override
  State<_IncomeSection> createState() => _IncomeSectionState();
}

class _IncomeSectionState extends State<_IncomeSection> {
  bool _cash = false;

  @override
  Widget build(BuildContext context) {
    final b = widget.b;
    final data = _cash ? b.cash : b.accrual;
    Widget mode(String label, bool on, VoidCallback tap) => InkWell(
          key: Key('ceo_ie_${label.toLowerCase()}'),
          onTap: tap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(color: on ? Colors.white : null, borderRadius: BorderRadius.circular(8), border: on ? Border.all(color: BooksPalette.ink, width: 1.2) : null),
            child: Text(label, style: const TextStyle(fontSize: 14, color: BooksPalette.ink)),
          ),
        );
    Widget total(String label, double v, Color color, Key key) => Expanded(
          child: Column(children: [
            Text(label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: color)),
            const SizedBox(height: 4),
            FittedBox(fit: BoxFit.scaleDown, child: Text(inrBooks(v), key: key, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: BooksPalette.ink))),
          ]),
        );
    return Column(key: const Key('ceo_income_expense'), crossAxisAlignment: CrossAxisAlignment.start, children: [
      _SectionTitle(icon: Icons.donut_large_rounded, title: 'Income and Expense', b: b),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: const Color(0xFFF2F4F8), borderRadius: BorderRadius.circular(10), border: Border.all(color: BooksPalette.line)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          mode('Accrual', !_cash, () => setState(() => _cash = false)),
          mode('Cash', _cash, () => setState(() => _cash = true)),
        ]),
      ),
      const SizedBox(height: 16),
      CeoIncomeExpenseChart(key: ValueKey(_cash), data: data),
      const SizedBox(height: 16),
      Row(children: [
        total('Income', data.income, BooksPalette.blue, const Key('ceo_ie_income')),
        total('Expense', data.expense, BooksPalette.amber, const Key('ceo_ie_expense')),
      ]),
      if (b.expensesStartLate) _ExpensesNote(b: b, key: const Key('ceo_ie_expenses_note')),
    ]);
  }
}

class _TopExpensesSection extends StatelessWidget {
  const _TopExpensesSection({required this.b});
  final CeoBooks b;

  @override
  Widget build(BuildContext context) => Column(key: const Key('ceo_top_expenses'), crossAxisAlignment: CrossAxisAlignment.start, children: [
        _SectionTitle(icon: Icons.pie_chart_outline_rounded, title: 'Top Expenses', b: b),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
          decoration: BoxDecoration(color: BooksPalette.panel, borderRadius: BorderRadius.circular(14)),
          child: Column(children: [
            const Text('Total Expenses', style: TextStyle(fontSize: 15, color: Color(0xFF5B6170))),
            const SizedBox(height: 4),
            FittedBox(fit: BoxFit.scaleDown, child: Text(inrBooks(b.expenseTotal), key: const Key('ceo_expense_total'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: BooksPalette.ink))),
          ]),
        ),
        if (b.expensesStartLate) _ExpensesNote(b: b),
        const SizedBox(height: 18),
        CeoExpenseBar(items: b.expenses),
        const SizedBox(height: 8),
        if (b.expenses.isEmpty)
          const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Text('No expense in this fiscal year yet.', style: TextStyle(color: BooksPalette.muted)))
        else
          for (final (i, e) in b.expenses.indexed)
            Padding(
              key: Key('ceo_expense_$i'),
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  margin: const EdgeInsets.only(top: 4, right: 12),
                  width: 13,
                  height: 13,
                  decoration: BoxDecoration(color: BooksPalette.expenses[i % BooksPalette.expenses.length], borderRadius: BorderRadius.circular(3)),
                ),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(e.name, style: const TextStyle(fontSize: 15, color: BooksPalette.ink)),
                    const SizedBox(height: 2),
                    Text('${e.share.toStringAsFixed(2)}%', style: const TextStyle(fontSize: 13.5, color: BooksPalette.muted)),
                  ]),
                ),
                const SizedBox(width: 8),
                Text(inrBooks(e.amount), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: BooksPalette.ink)),
              ]),
            ),
      ]);
}

class _BankingSection extends ConsumerWidget {
  const _BankingSection({required this.b, required this.narrow});
  final CeoBooks b;
  final bool narrow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canOpen = isRouteAllowed('/company-finance/bank-balance', ref.watch(effectiveAccessProvider));
    Widget card(String k, IconData icon, String label, double v) => Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFFD8DEE8))),
          child: InkWell(
            key: Key(k),
            borderRadius: BorderRadius.circular(16),
            onTap: canOpen ? () => context.go('/company-finance/bank-balance') : null,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(width: 42, height: 42, decoration: BoxDecoration(color: BooksPalette.panel, borderRadius: BorderRadius.circular(10)), child: Icon(icon, size: 22, color: BooksPalette.ink)),
                const SizedBox(height: 18),
                Text(label, style: const TextStyle(fontSize: 14.5, color: Color(0xFF4B5160))),
                const SizedBox(height: 4),
                FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(inrBooks(v), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: v < 0 ? BooksPalette.red : BooksPalette.ink))),
              ]),
            ),
          ),
        );
    final bank = card('ceo_bank_balance', Icons.account_balance_outlined, 'Bank Balance', b.bank);
    final cash = card('ceo_cash_in_hand', Icons.payments_outlined, 'Cash In Hand', b.cashInHand);
    return Column(key: const Key('ceo_banking'), crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Row(children: [
        Icon(Icons.account_balance_rounded, size: 20, color: BooksPalette.ink),
        SizedBox(width: 8),
        Text('Banking Overview', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, letterSpacing: 1.3, color: BooksPalette.ink)),
      ]),
      const SizedBox(height: 16),
      if (narrow) ...[SizedBox(width: double.infinity, child: bank), const SizedBox(height: 12), SizedBox(width: double.infinity, child: cash)] else Row(children: [Expanded(child: bank), const SizedBox(width: 14), Expanded(child: cash)]),
    ]);
  }
}

// ── the setup ────────────────────────────────────────────────────────────────

const _monthNames = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

/// The CEO dashboard's setup: the company name at its top, the month the fiscal year starts, the fiscal-year lock and the sections.
Future<void> showCeoBooksSetup(BuildContext context, WidgetRef ref) => showDialog<void>(context: context, builder: (_) => const _SetupDialog());

class _SetupDialog extends ConsumerStatefulWidget {
  const _SetupDialog();
  @override
  ConsumerState<_SetupDialog> createState() => _SetupDialogState();
}

class _SetupDialogState extends ConsumerState<_SetupDialog> {
  final _name = TextEditingController();
  int _start = 4;
  bool _lock = true;
  Map<String, bool> _sections = {for (final (k, _) in kCeoBooksSections) k: true};
  bool _loaded = false, _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _take(CeoBooksSettings s) {
    if (_loaded) return;
    _loaded = true;
    _name.text = s.companyName;
    _start = s.fyStartMonth;
    _lock = s.lockFy;
    _sections = {for (final (k, _) in kCeoBooksSections) k: s.sections[k] != false};
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(ceoBooksServiceProvider).saveSettings(fyStartMonth: _start, lockFy: _lock, companyName: _name.text.trim(), sections: _sections);
      ref.invalidate(ceoBooksSettingsProvider);
      ref.read(ceoBooksFyProvider.notifier).state = null; // back to this fiscal year
      ref.invalidate(ceoBooksProvider);
      if (mounted) {
        Navigator.of(context).pop();
        showSuccessSnackBar(context, 'Dashboard setup saved');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showErrorSnackBar(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(ceoBooksSettingsProvider);
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 720),
        child: async.when(
          loading: () => const SizedBox(height: 200, child: Center(child: CircularProgressIndicator())),
          error: (e, _) => Padding(padding: const EdgeInsets.all(16), child: AppErrorView(error: e, onRetry: () => ref.invalidate(ceoBooksSettingsProvider))),
          data: (s) {
            _take(s);
            return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 8, 4),
                child: Row(children: [
                  const Icon(Icons.tune_rounded, color: BooksPalette.blue),
                  const SizedBox(width: 10),
                  const Expanded(child: Text('Dashboard setup', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
                  IconButton(tooltip: 'Close', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close_rounded)),
                ]),
              ),
              const Divider(height: 1),
              Flexible(
                child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 14, 20, 8), children: [
                  TextField(
                    key: const Key('ceo_setup_name'),
                    controller: _name,
                    maxLength: 120,
                    decoration: InputDecoration(labelText: 'Company name at the top', hintText: s.companyNameDefault, helperText: 'Empty: ${s.companyNameDefault}'),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<int>(
                    key: const Key('ceo_setup_start'),
                    initialValue: _start,
                    decoration: const InputDecoration(labelText: 'The fiscal year starts in'),
                    items: [for (var m = 1; m <= 12; m++) DropdownMenuItem(value: m, child: Text(_monthNames[m - 1]))],
                    onChanged: (v) => setState(() => _start = v ?? 4),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    key: const Key('ceo_setup_lock'),
                    contentPadding: EdgeInsets.zero,
                    value: _lock,
                    onChanged: (v) => setState(() => _lock = v),
                    title: const Text('Lock to this fiscal year', style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(_lock ? 'Every figure is this fiscal year\'s; no other year can be picked.' : 'This fiscal year first; the two before it can be picked.'),
                  ),
                  const Divider(),
                  const Padding(padding: EdgeInsets.only(top: 4, bottom: 2), child: Text('Sections', style: TextStyle(fontWeight: FontWeight.w800))),
                  for (final (k, label) in kCeoBooksSections)
                    SwitchListTile(
                      key: Key('ceo_setup_$k'),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: _sections[k] ?? true,
                      onChanged: (v) => setState(() => _sections = {..._sections, k: v}),
                      title: Text(label),
                      subtitle: k == 'quickCreate' ? const Text('Shown to those who may create; never to the CEO') : null,
                    ),
                  if (s.updatedByName.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Last set by ${s.updatedByName}', style: const TextStyle(fontSize: 12, color: BooksPalette.muted))),
                ]),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    key: const Key('ceo_setup_save'),
                    onPressed: _saving ? null : _save,
                    icon: _saving ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Save'),
                  ),
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}
