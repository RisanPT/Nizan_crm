// The CEO dashboard (backend GET /api/ceo-books): Zoho-style receivables and payables, cash flow, income and expense, top expenses
// and banking, one fiscal year at a time — and its setup (GET / PUT /api/ceo-books/settings).

double _d(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;
int _i(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
String _s(Object? v) => v == null ? '' : '$v';
Map<String, dynamic> _m(Object? v) => v is Map ? Map<String, dynamic>.from(v) : const {};
List<Map<String, dynamic>> _l(Object? v) => [for (final x in (v as List? ?? const [])) if (x is Map) Map<String, dynamic>.from(x)];

/// The parts of the dashboard the setup can switch off.
const kCeoBooksSections = <(String, String)>[
  ('receivables', 'Receivables & payables'),
  ('quickCreate', 'Quick Create'),
  ('cashFlow', 'Cash Flow'),
  ('incomeExpense', 'Income and Expense'),
  ('topExpenses', 'Top Expenses'),
  ('banking', 'Banking Overview'),
];

class CeoFiscalYear {
  const CeoFiscalYear({required this.fy, required this.from, required this.to, required this.label, this.locked = true, this.current = true});
  final int fy;
  final String from, to, label;
  final bool locked, current;
  factory CeoFiscalYear.fromJson(Map<String, dynamic> j) =>
      CeoFiscalYear(fy: _i(j['fy']), from: _s(j['from']), to: _s(j['to']), label: _s(j['label']), locked: j['locked'] != false, current: j['current'] != false);
}

/// What clients owe (or what is owed to vendors): all of it, overdue, not yet due, how many are overdue.
class CeoDues {
  const CeoDues({this.total = 0, this.overdue = 0, this.notYetDue = 0, this.overdueCount = 0, this.buckets = const {}});
  final double total, overdue, notYetDue;
  final int overdueCount;

  /// overdue by age: current (1–30 days), days30 (31–60), days60 (61–90), days90 (90+)
  final Map<String, double> buckets;
  factory CeoDues.fromJson(Map<String, dynamic> j) => CeoDues(
        total: _d(j['total']),
        overdue: _d(j['overdue']),
        notYetDue: _d(j['notYetDue']),
        overdueCount: _i(j['overdueCount']),
        buckets: _m(j['buckets']).map((k, v) => MapEntry(k, _d(v))),
      );
}

class CeoCashMonth {
  const CeoCashMonth({required this.key, required this.label, this.known = true, this.opening = 0, this.incoming = 0, this.outgoing = 0, this.closing = 0});
  final String key, label;

  /// false: before the bank and cash balances were entered — not drawn, never guessed
  final bool known;
  final double opening, incoming, outgoing, closing;
  factory CeoCashMonth.fromJson(Map<String, dynamic> j) => CeoCashMonth(
        key: _s(j['key']),
        label: _s(j['label']),
        known: j['known'] != false,
        opening: _d(j['opening']),
        incoming: _d(j['in']),
        outgoing: _d(j['out']),
        closing: _d(j['closing']),
      );
}

class CeoCashFlow {
  const CeoCashFlow({this.from = '', this.to = '', this.asOn = '', this.startsOn = '', this.opening = 0, this.incoming = 0, this.outgoing = 0, this.closing = 0, this.months = const []});
  final String from, to;

  /// the first day the cash flow is known (every bank and cash balance entered) — [from] when it is known all year
  final String startsOn;

  /// it starts after the year's first day: the months before are not known
  bool get startsLate => startsOn.isNotEmpty && startsOn.compareTo(from) > 0;

  /// the day the closing balance is of: today in this fiscal year, the year's last day for a past one
  final String asOn;
  final double opening, incoming, outgoing, closing;
  final List<CeoCashMonth> months;
  factory CeoCashFlow.fromJson(Map<String, dynamic> j) => CeoCashFlow(
        from: _s(j['from']),
        to: _s(j['to']),
        asOn: _s(j['asOn']).isEmpty ? _s(j['to']) : _s(j['asOn']),
        startsOn: _s(j['startsOn']).isEmpty ? _s(j['from']) : _s(j['startsOn']),
        opening: _d(j['opening']),
        incoming: _d(j['incoming']),
        outgoing: _d(j['outgoing']),
        closing: _d(j['closing']),
        months: _l(j['months']).map(CeoCashMonth.fromJson).toList(),
      );
}

class CeoIncomeMonth {
  const CeoIncomeMonth({required this.key, required this.label, this.income = 0, this.expense = 0});
  final String key, label;
  final double income, expense;
  factory CeoIncomeMonth.fromJson(Map<String, dynamic> j) => CeoIncomeMonth(key: _s(j['key']), label: _s(j['label']), income: _d(j['income']), expense: _d(j['expense']));
}

class CeoIncomeExpense {
  const CeoIncomeExpense({this.income = 0, this.expense = 0, this.months = const []});
  final double income, expense;
  final List<CeoIncomeMonth> months;
  factory CeoIncomeExpense.fromJson(Map<String, dynamic> j) =>
      CeoIncomeExpense(income: _d(j['income']), expense: _d(j['expense']), months: _l(j['months']).map(CeoIncomeMonth.fromJson).toList());
}

class CeoExpense {
  const CeoExpense({required this.name, this.amount = 0, this.share = 0, this.others = false});
  final String name;
  final double amount, share;
  final bool others;
  factory CeoExpense.fromJson(Map<String, dynamic> j) => CeoExpense(name: _s(j['name']), amount: _d(j['amount']), share: _d(j['share']), others: j['others'] == true);
}

class CeoBooks {
  const CeoBooks({
    this.companyName = '',
    required this.fy,
    this.fyOptions = const [],
    this.sections = const {},
    this.receivables = const CeoDues(),
    this.payables = const CeoDues(),
    this.cashFlow = const CeoCashFlow(),
    this.accrual = const CeoIncomeExpense(),
    this.cash = const CeoIncomeExpense(),
    this.expenseTotal = 0,
    this.expenses = const [],
    this.bank = 0,
    this.cashInHand = 0,
    this.canSetup = false,
    this.expensesFrom = '',
  });

  /// the first day the books hold an expense this year ('' = none) — the company's costs before it were kept outside the ERP
  final String expensesFrom;

  /// the books' expenses begin more than a month into the year
  bool get expensesStartLate {
    final from = DateTime.tryParse(fy.from), first = DateTime.tryParse(expensesFrom);
    return from != null && first != null && first.difference(from).inDays > 31;
  }
  final String companyName;
  final CeoFiscalYear fy;
  final List<CeoFiscalYear> fyOptions;
  final Map<String, bool> sections;
  final CeoDues receivables, payables;
  final CeoCashFlow cashFlow;

  /// income and expense from the books (accrual) / from money in and out (cash)
  final CeoIncomeExpense accrual, cash;
  final double expenseTotal;
  final List<CeoExpense> expenses;
  final double bank, cashInHand;
  final bool canSetup;

  /// Is this part of the dashboard on (the setup)? On unless switched off.
  bool shows(String section) => sections[section] != false;

  factory CeoBooks.fromJson(Map<String, dynamic> j) {
    final ie = _m(j['incomeExpense']);
    final te = _m(j['topExpenses']);
    final bk = _m(j['banking']);
    return CeoBooks(
      companyName: _s(j['companyName']),
      fy: CeoFiscalYear.fromJson(_m(j['fy'])),
      fyOptions: _l(j['fyOptions']).map(CeoFiscalYear.fromJson).toList(),
      sections: _m(j['sections']).map((k, v) => MapEntry(k, v != false)),
      receivables: CeoDues.fromJson(_m(j['receivables'])),
      payables: CeoDues.fromJson(_m(j['payables'])),
      cashFlow: CeoCashFlow.fromJson(_m(j['cashFlow'])),
      accrual: CeoIncomeExpense.fromJson(_m(ie['accrual'])),
      cash: CeoIncomeExpense.fromJson(_m(ie['cash'])),
      expenseTotal: _d(te['total']),
      expenses: _l(te['items']).map(CeoExpense.fromJson).toList(),
      bank: _d(bk['bank']),
      cashInHand: _d(bk['cash']),
      canSetup: j['canSetup'] == true,
      expensesFrom: _s(j['expensesFrom']),
    );
  }
}

class CeoBooksSettings {
  const CeoBooksSettings({this.fyStartMonth = 4, this.lockFy = true, this.companyName = '', this.companyNameDefault = '', this.sections = const {}, this.updatedByName = '', this.canSetup = false});
  final int fyStartMonth;
  final bool lockFy;
  final String companyName, companyNameDefault, updatedByName;
  final Map<String, bool> sections;
  final bool canSetup;
  factory CeoBooksSettings.fromJson(Map<String, dynamic> j) => CeoBooksSettings(
        fyStartMonth: _i(j['fyStartMonth']) == 0 ? 4 : _i(j['fyStartMonth']),
        lockFy: j['lockFy'] != false,
        companyName: _s(j['companyName']),
        companyNameDefault: _s(j['companyNameDefault']),
        sections: _m(j['sections']).map((k, v) => MapEntry(k, v != false)),
        updatedByName: _s(j['updatedByName']),
        canSetup: j['canSetup'] == true,
      );
}

// ── money in words ─────────────────────────────────────────────────────────

/// ₹1,21,36,335.09 — Indian grouping, paise kept (as Zoho shows), a minus before the ₹ sign's number: ₹-33,485.14.
String inrBooks(double v, {bool paise = true}) {
  final neg = v < 0;
  final fixed = v.abs().toStringAsFixed(paise ? 2 : 0);
  final parts = fixed.split('.');
  var whole = parts[0];
  final last3 = whole.length > 3 ? whole.substring(whole.length - 3) : whole;
  var rest = whole.length > 3 ? whole.substring(0, whole.length - 3) : '';
  final groups = <String>[];
  while (rest.length > 2) {
    groups.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) groups.insert(0, rest);
  whole = [...groups, last3].join(',');
  return '₹${neg ? '-' : ''}$whole${paise ? '.${parts[1]}' : ''}';
}

/// The axis: 3M, 1.5M, 750K, 0 — as Zoho marks it.
String axisBooks(double v) {
  final a = v.abs();
  final sign = v < 0 ? '-' : '';
  String trim(double x) => x == x.roundToDouble() ? x.toStringAsFixed(0) : x.toStringAsFixed(1);
  if (a >= 1e7) return '$sign${trim(a / 1e7)}Cr';
  if (a >= 1e6) return '$sign${trim(a / 1e6)}M';
  if (a >= 1e3) return '$sign${trim(a / 1e3)}K';
  return '$sign${trim(a)}';
}
