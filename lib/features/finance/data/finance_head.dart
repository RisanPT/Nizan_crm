// The Finance Head dashboard's figures (GET /api/finance-head/*, 2026-12-07): the 4 cards, Revenue vs Expenses across the financial
// year (Apr–Mar), Sales Overview and Receivables by day / week / month, and expenses by department. Money is in rupees.

import 'package:intl/intl.dart';

double _d(Object? v) => (v as num?)?.toDouble() ?? 0;
double? _dn(Object? v) => (v as num?)?.toDouble();
int _i(Object? v) => (v as num?)?.toInt() ?? 0;
String _s(Object? v) => v == null ? '' : '$v';
Map<String, dynamic> _m(Object? v) => v is Map ? v.cast<String, dynamic>() : const {};
List<Map<String, dynamic>> _l(Object? v) => v is List ? v.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList() : const [];

/// How much [value] moved from [previous], in % of the previous figure's size (so a balance going further below zero reads as a
/// fall). null when there is nothing to compare with.
double? changePct(double value, double? previous) {
  if (previous == null || previous.abs() < 0.005) return null;
  return (value - previous) / previous.abs() * 100;
}

/// One figure and the one it is compared with (null = nothing to compare).
class FhFigure {
  final double value;
  final double? previous;
  const FhFigure({this.value = 0, this.previous});

  factory FhFigure.fromJson(Map<String, dynamic> j) => FhFigure(value: _d(j['value']), previous: _dn(j['previous']));

  double? get change => changePct(value, previous);
}

/// One month (or quarter) of Revenue vs Expenses.
class FhTrendPoint {
  final String key;
  final String label;
  final String span; // quarters: 'Apr–Jun'
  final double revenue;
  final double expense;

  /// Still to come: nothing to draw.
  final bool future;
  const FhTrendPoint({required this.key, required this.label, this.span = '', this.revenue = 0, this.expense = 0, this.future = false});

  factory FhTrendPoint.fromJson(Map<String, dynamic> j) => FhTrendPoint(
        key: _s(j['key']),
        label: _s(j['label']),
        span: _s(j['span']),
        revenue: _d(j['revenue']),
        expense: _d(j['expense']),
        future: j['future'] == true,
      );
}

class FhSummary {
  /// 'YYYY-MM', the day the figures are read at (today while the month runs, else its last day), and whether it is this month.
  final String month;
  final String anchor;
  final bool current;

  /// Days of the user's own (?from=&to=): [from]–[to] (the last day cut to today), revenue and expenses set against [compare]
  /// ('last month' | 'previous 3 months' | 'previous 10 days' | …), bank and cash against the end of [opening] (the day before).
  final bool custom;
  final String from;
  final String to;
  final String compare;
  final String opening;
  final FhFigure bank;
  final FhFigure cash;
  final FhFigure revenue;
  final FhFigure expenses;

  /// Bank / cash accounts with no balance entered by then (left out of the figure).
  final int accountsMissing;
  final String fyLabel;
  final List<FhTrendPoint> months;
  final List<FhTrendPoint> quarters;
  final double fyRevenue;
  final double fyExpense;

  const FhSummary({
    this.month = '',
    this.anchor = '',
    this.current = true,
    this.custom = false,
    this.from = '',
    this.to = '',
    this.compare = 'last month',
    this.opening = '',
    this.bank = const FhFigure(),
    this.cash = const FhFigure(),
    this.revenue = const FhFigure(),
    this.expenses = const FhFigure(),
    this.accountsMissing = 0,
    this.fyLabel = '',
    this.months = const [],
    this.quarters = const [],
    this.fyRevenue = 0,
    this.fyExpense = 0,
  });

  factory FhSummary.fromJson(Map<String, dynamic> j) {
    final cards = _m(j['cards']);
    final trend = _m(j['trend']);
    final totals = _m(trend['totals']);
    return FhSummary(
      month: _s(j['month']),
      anchor: _s(j['anchor']),
      current: j['current'] != false,
      custom: j['custom'] == true,
      from: _s(j['from']),
      to: _s(j['to']),
      compare: _s(j['compare']).isEmpty ? 'last month' : _s(j['compare']),
      opening: _s(j['opening']),
      bank: FhFigure.fromJson(_m(cards['bank'])),
      cash: FhFigure.fromJson(_m(cards['cash'])),
      revenue: FhFigure.fromJson(_m(cards['revenue'])),
      expenses: FhFigure.fromJson(_m(cards['expenses'])),
      accountsMissing: _i(cards['accountsMissing']),
      fyLabel: _s(_m(trend['fy'])['label']),
      months: _l(trend['months']).map(FhTrendPoint.fromJson).toList(),
      quarters: _l(trend['quarters']).map(FhTrendPoint.fromJson).toList(),
      fyRevenue: _d(totals['revenue']),
      fyExpense: _d(totals['expense']),
    );
  }
}

/// A point of the Sales / Receivables line: a day, a week of the month or a month of the year. [customers] / [collected] are null
/// for one still to come.
class FhBucket {
  final String label;
  final String from;
  final String to;
  final bool future;
  final int? customers;
  final double? collected;
  const FhBucket({required this.label, this.from = '', this.to = '', this.future = false, this.customers, this.collected});

  factory FhBucket.fromJson(Map<String, dynamic> j) => FhBucket(
        label: _s(j['label']),
        from: _s(j['from']),
        to: _s(j['to']),
        future: j['future'] == true,
        customers: (j['customers'] as num?)?.toInt(),
        collected: _dn(j['collected']),
      );
}

class FhSales {
  final int customers;
  final double advance;
  final double packageAmount;
  final double balance;
  const FhSales({this.customers = 0, this.advance = 0, this.packageAmount = 0, this.balance = 0});

  factory FhSales.fromJson(Map<String, dynamic> j) =>
      FhSales(customers: _i(j['customers']), advance: _d(j['advance']), packageAmount: _d(j['packageAmount']), balance: _d(j['balance']));
}

class FhReceivables {
  final int customers;
  final double collected;
  final double balance;
  const FhReceivables({this.customers = 0, this.collected = 0, this.balance = 0});

  factory FhReceivables.fromJson(Map<String, dynamic> j) =>
      FhReceivables(customers: _i(j['customers']), collected: _d(j['collected']), balance: _d(j['balance']));
}

/// Sales Overview and Receivables for one view ('daily' | 'weekly' | 'monthly'), or over days of the user's own ('custom').
class FhActivity {
  final String view;

  /// Days of the user's own: how the line is drawn — 'day' | 'week' | 'month' ('' otherwise).
  final String unit;

  /// What the figures are set against: 'last week' | 'last month' | 'last year'.
  final String compare;
  final List<FhBucket> buckets;
  final FhSales sales;
  final FhSales salesBefore;
  final FhReceivables receivables;
  final FhReceivables receivablesBefore;

  const FhActivity({
    this.view = 'daily',
    this.unit = '',
    this.compare = 'last week',
    this.buckets = const [],
    this.sales = const FhSales(),
    this.salesBefore = const FhSales(),
    this.receivables = const FhReceivables(),
    this.receivablesBefore = const FhReceivables(),
  });

  factory FhActivity.fromJson(Map<String, dynamic> j) {
    final s = _m(j['sales']);
    final r = _m(j['receivables']);
    return FhActivity(
      view: _s(j['view']).isEmpty ? 'daily' : _s(j['view']),
      unit: _s(j['unit']),
      compare: _s(j['compare']).isEmpty ? 'last week' : _s(j['compare']),
      buckets: _l(j['buckets']).map(FhBucket.fromJson).toList(),
      sales: FhSales.fromJson(_m(s['current'])),
      salesBefore: FhSales.fromJson(_m(s['previous'])),
      receivables: FhReceivables.fromJson(_m(r['current'])),
      receivablesBefore: FhReceivables.fromJson(_m(r['previous'])),
    );
  }
}

class FhDepartmentRow {
  final String department;
  final double amount;
  final double pct;
  const FhDepartmentRow({required this.department, this.amount = 0, this.pct = 0});

  factory FhDepartmentRow.fromJson(Map<String, dynamic> j) =>
      FhDepartmentRow(department: _s(j['department']), amount: _d(j['amount']), pct: _d(j['pct']));
}

class FhDepartments {
  final String from;
  final String to;
  final double total;
  final List<FhDepartmentRow> rows;
  const FhDepartments({this.from = '', this.to = '', this.total = 0, this.rows = const []});

  factory FhDepartments.fromJson(Map<String, dynamic> j) => FhDepartments(
        from: _s(j['from']),
        to: _s(j['to']),
        total: _d(j['total']),
        rows: _l(j['rows']).map(FhDepartmentRow.fromJson).toList(),
      );
}

/// 'YYYY-MM-DD' of a calendar day.
String fhDay(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// A range on the dashboard: "5 Oct – 15 Dec 2026", "28 Dec 2025 – 3 Jan 2026", "9 Dec 2026" for one day.
String fhRangeLabel(DateTime start, DateTime end) {
  String f(DateTime d, String p) => DateFormat(p).format(d);
  if (start.year == end.year && start.month == end.month && start.day == end.day) return f(start, 'd MMM yyyy');
  if (start.year == end.year) return '${f(start, 'd MMM')} – ${f(end, 'd MMM yyyy')}';
  return '${f(start, 'd MMM yyyy')} – ${f(end, 'd MMM yyyy')}';
}

/// 'YYYY-MM' of a month.
String fhMonth(int year, int month) => '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}';

/// Money the way the mockup writes it: ₹30.9L, ₹7.64L, ₹-6.35L, ₹1.25Cr, ₹48.5k, ₹900 — about three figures.
String fhMoney(double value) {
  final v = value.abs();
  final sign = value < 0 ? '-' : '';
  String fig(double x) => x >= 100 ? x.toStringAsFixed(0) : x >= 10 ? x.toStringAsFixed(1) : x.toStringAsFixed(2);
  String trim(String s) => s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '') : s;
  if (v >= 1e7) return '₹$sign${trim(fig(v / 1e7))}Cr';
  if (v >= 1e5) return '₹$sign${trim(fig(v / 1e5))}L';
  if (v >= 1e3) return '₹$sign${trim(fig(v / 1e3))}k';
  return '₹$sign${v.toStringAsFixed(0)}';
}
