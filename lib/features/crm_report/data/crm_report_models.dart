// The CRM Weekly & Monthly Report (backend /api/crm-report, controllers/crmReportController.js): the period asked for, the dashboard's
// figures, the registers and the weekly form. The figures are read straight from the server's JSON through small accessors ([Jx]) — the
// server works every figure out (utils/crmReportFigures.js); the app only shows them.

/// Safe reads from the server's JSON.
extension Jx on Map<String, dynamic> {
  int i(String k) => (this[k] as num?)?.toInt() ?? 0;
  int? iN(String k) => (this[k] as num?)?.toInt();
  double? d(String k) => (this[k] as num?)?.toDouble();
  String s(String k) => this[k]?.toString() ?? '';
  bool b(String k) => this[k] == true;
  Map<String, dynamic> m(String k) => (this[k] as Map?)?.cast<String, dynamic>() ?? const {};
  List<Map<String, dynamic>> l(String k) =>
      ((this[k] as List?) ?? const []).whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();
}

String _ymd(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime _day(String s) => DateTime.tryParse(s) ?? DateTime.now();

/// The period the report shows: a week (any day of it), a month ('YYYY-MM') or a custom from/to.
class CrmPeriod {
  final String kind; // week | month | custom
  final String week;
  final String month;
  final String from;
  final String to;
  const CrmPeriod._(this.kind, {this.week = '', this.month = '', this.from = '', this.to = ''});

  factory CrmPeriod.month(DateTime d) => CrmPeriod._('month', month: _ymd(d).substring(0, 7));
  factory CrmPeriod.week(DateTime d) => CrmPeriod._('week', week: _ymd(_monday(d)));
  factory CrmPeriod.custom(DateTime from, DateTime to) => CrmPeriod._('custom', from: _ymd(from), to: _ymd(to));

  static DateTime _monday(DateTime d) => DateTime(d.year, d.month, d.day).subtract(Duration(days: d.weekday - 1));

  /// The same kind of period one step back (-1) or on (+1).
  CrmPeriod step(int n) {
    if (kind == 'week') return CrmPeriod.week(_day(week).add(Duration(days: 7 * n)));
    if (kind == 'month') {
      final d = _day('$month-01');
      return CrmPeriod.month(DateTime(d.year, d.month + n, 1));
    }
    final f = _day(from);
    final t = _day(to);
    final len = t.difference(f).inDays + 1;
    return CrmPeriod.custom(f.add(Duration(days: len * n)), t.add(Duration(days: len * n)));
  }

  /// The week of this period that a weekly form opens on (a month: its last full week up to today).
  String get weekDay {
    if (kind == 'week') return week;
    final end = kind == 'month' ? DateTime(_day('$month-01').year, _day('$month-01').month + 1, 0) : _day(to);
    final now = DateTime.now();
    return _ymd(end.isAfter(now) ? now : end);
  }

  Map<String, String> toQuery() => {
    'period': kind,
    if (kind == 'week') 'week': week,
    if (kind == 'month') 'month': month,
    if (kind == 'custom') ...{'from': from, 'to': to},
  };

  @override
  bool operator ==(Object other) =>
      other is CrmPeriod && other.kind == kind && other.week == week && other.month == month && other.from == from && other.to == to;
  @override
  int get hashCode => Object.hash(kind, week, month, from, to);
}

/// GET /crm-report/dashboard
class CrmReportDashboard {
  final Map<String, dynamic> figures;
  final List<Map<String, dynamic>> weeks;

  /// Whether the numbers were checked: { level: approved | waiting | draft, line }.
  final Map<String, dynamic> check;

  /// The handed-in weeks whose counts are different now: [{ week, monday, status, items: [{ key, label, was, now }] }].
  final List<Map<String, dynamic>> changes;
  final String monthRemark;
  final String viewer;
  final bool canEdit;
  final bool canApprove;
  final bool isManagement;
  const CrmReportDashboard({
    required this.figures,
    required this.weeks,
    this.check = const {},
    this.changes = const [],
    required this.monthRemark,
    required this.viewer,
    required this.canEdit,
    required this.canApprove,
    required this.isManagement,
  });

  factory CrmReportDashboard.fromJson(Map<String, dynamic> j) => CrmReportDashboard(
    figures: j.m('figures'),
    weeks: j.l('weeks'),
    check: j.m('check'),
    changes: j.l('changes'),
    monthRemark: j.s('monthRemark'),
    viewer: j.s('viewer'),
    canEdit: j.b('canEdit'),
    canApprove: j.b('canApprove'),
    isManagement: j.b('isManagement'),
  );

  Map<String, dynamic> get period => figures.m('period');
}

/// Where a count comes from: the ERP's rows and the rows added by hand (figures.sources[key] / the week's sources[key]).
typedef CountSource = ({int erp, int hand});

/// [sources]: the server's { key: { erp, hand } }. Null when it has none for [key] (a week handed in before the split was kept).
CountSource? countSource(Map<String, dynamic> sources, String key) {
  final s = sources.m(key);
  if (s.isEmpty) return null;
  return (erp: s.i('erp'), hand: s.i('hand'));
}

class RegisterColumn {
  final String key;
  final String label;
  final String type; // date | text | number | bool | select
  final List<String> options;
  final bool crm; // the CRM's own column: typed on a row from the records too
  final bool required;
  final bool management; // only management sets it (the staff request's decision)
  const RegisterColumn({
    required this.key,
    required this.label,
    required this.type,
    this.options = const [],
    this.crm = false,
    this.required = false,
    this.management = false,
  });

  factory RegisterColumn.fromJson(Map<String, dynamic> j) => RegisterColumn(
    key: j.s('key'),
    label: j.s('label'),
    type: j.s('type'),
    options: ((j['options'] as List?) ?? const []).map((e) => e.toString()).toList(),
    crm: j.b('crm'),
    required: j.b('required'),
    management: j.b('management'),
  );
}

class RegisterSpec {
  final String key;
  final String title;
  final bool typed; // rows can be typed by hand ("Add row")
  final bool autoOnly;
  final List<RegisterColumn> columns;
  const RegisterSpec({required this.key, required this.title, required this.typed, required this.autoOnly, required this.columns});

  factory RegisterSpec.fromJson(Map<String, dynamic> j) => RegisterSpec(
    key: j.s('key'),
    title: j.s('title'),
    typed: j.b('typed'),
    autoOnly: j.b('autoOnly'),
    columns: j.l('columns').map(RegisterColumn.fromJson).toList(),
  );
}

class RegisterRow {
  final String id; // a typed row's id, or the note's id ('' = no note yet)
  final String refId; // the record's id ('' = typed by hand)
  final bool auto;
  final String day;
  final Map<String, dynamic> cells;
  final String by;
  final bool locked;
  final String bookingNumber;

  /// A row added by hand: who added it, and why (what the ERP missed).
  final String addedBy;
  final String reason;

  /// A row added by hand that the ERP also has: that row's refId — it is counted once.
  final String dupOf;
  const RegisterRow({
    required this.id,
    required this.refId,
    required this.auto,
    required this.day,
    required this.cells,
    this.by = '',
    this.locked = false,
    this.bookingNumber = '',
    this.addedBy = '',
    this.reason = '',
    this.dupOf = '',
  });

  factory RegisterRow.fromJson(Map<String, dynamic> j) => RegisterRow(
    id: j.s('id'),
    refId: j.s('refId'),
    auto: j.b('auto'),
    day: j.s('day'),
    cells: j.m('cells'),
    by: j.s('by'),
    locked: j.b('locked'),
    bookingNumber: j.m('link').s('bookingNumber'),
    addedBy: j.s('addedBy'),
    reason: j.s('reason'),
    dupOf: j.s('dupOf'),
  );
}

/// GET /crm-report/registers/:key
class RegisterPage {
  final RegisterSpec spec;
  final List<RegisterRow> rows;
  final int total;
  final int page;
  final int pages;
  final bool canEdit;
  final bool canAdd;
  final bool isManagement;
  const RegisterPage({
    required this.spec,
    required this.rows,
    required this.total,
    required this.page,
    required this.pages,
    required this.canEdit,
    required this.canAdd,
    required this.isManagement,
  });

  factory RegisterPage.fromJson(Map<String, dynamic> j) => RegisterPage(
    spec: RegisterSpec.fromJson(j.m('register')),
    rows: j.l('rows').map(RegisterRow.fromJson).toList(),
    total: j.i('total'),
    page: j.i('page'),
    pages: j.i('pages'),
    canEdit: j.b('canEdit'),
    canAdd: j.b('canAdd'),
    isManagement: j.b('isManagement'),
  );
}

class RegisterQuery {
  final String key;
  final CrmPeriod period;
  final int page;
  final String q;

  /// '' every row, 'hand' only the rows added by hand, 'erp' only the ERP's.
  final String source;
  const RegisterQuery(this.key, this.period, {this.page = 1, this.q = '', this.source = ''});
  @override
  bool operator ==(Object other) =>
      other is RegisterQuery && other.key == key && other.period == period && other.page == page && other.q == q && other.source == source;
  @override
  int get hashCode => Object.hash(key, period, page, q, source);
}

/// GET /crm-report/week — one week's form.
class CrmWeekView {
  final Map<String, dynamic> raw;
  const CrmWeekView(this.raw);

  Map<String, dynamic> get week => raw.m('week');
  String get from => week.s('from');
  String get to => week.s('to');
  String get label => week.s('label');
  String get status => raw.s('status'); // draft | submitted | approved
  String get preparedBy => raw.s('preparedBy');
  String get reviewedBy => raw.s('reviewedBy');
  Map<String, dynamic> get figures => raw.m('figures');
  Map<String, dynamic> get records => raw.m('records');
  Map<String, dynamic> get effective => raw.m('effective');
  Map<String, dynamic> get typed => raw.m('typed');

  /// Each count's { erp, hand } (see [countSource]).
  Map<String, dynamic> get sources => raw.m('sources');

  /// Numbers typed over the counts before 2026-12-21 — history, not counted: [{ key, label, typed, records }].
  List<Map<String, dynamic>> get legacy => raw.l('legacy');

  /// A week handed in: the counts that are different now ([{ key, label, was, now }]).
  List<Map<String, dynamic>> get changed => raw.l('changed');

  /// Whether it was checked: { level, line }.
  Map<String, dynamic> get check => raw.m('check');
  Map<String, dynamic> get notes => typed.m('notes');
  Map<String, dynamic> get auto => raw.m('auto');
  Map<String, dynamic> get lists => raw.m('lists');
  List<RegisterRow> list(String k) => lists.l(k).map(RegisterRow.fromJson).toList();
  List<String> get missing => ((raw['missing'] as List?) ?? const []).map((e) => e.toString()).toList();
  List<Map<String, dynamic>> get history => raw.l('history');
  bool get canEdit => raw.b('canEdit');
  bool get canSubmit => raw.b('canSubmit');
  bool get canApprove => raw.b('canApprove');
  bool get canReopen => raw.b('canReopen');
}
