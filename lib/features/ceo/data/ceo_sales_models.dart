// The CEO's sales dashboard (backend GET /api/ceo/sales and /api/ceo/sales/reports — services/ceoSales.js, rules in
// utils/ceoSales.js). Every figure is worked out on the server; the app only shows it.

int _int(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
int? _intOrNull(Object? v) => v == null ? null : (v is num ? v.toInt() : int.tryParse('$v'));
double _num(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
String _str(Object? v) => v == null ? '' : '$v';
List<Map<String, dynamic>> _maps(Object? v) => v is List
    ? [
        for (final e in v)
          if (e is Map) Map<String, dynamic>.from(e),
      ]
    : const [];
Map<String, dynamic> _map(Object? v) => v is Map ? Map<String, dynamic>.from(v) : const {};

/// One row of a bar list: a name, how many, and (sales) their order value.
class CountRow {
  const CountRow({required this.name, required this.count, this.value});
  final String name;
  final int count;
  final double? value;
  factory CountRow.fromJson(Map<String, dynamic> j) =>
      CountRow(name: _str(j['name']), count: _int(j['count']), value: j['value'] == null ? null : _num(j['value']));
}

class SalesTotals {
  const SalesTotals({this.bookings = 0, this.value = 0, this.advance = 0});
  final int bookings;
  final double value, advance;
  factory SalesTotals.fromJson(Map<String, dynamic> j) =>
      SalesTotals(bookings: _int(j['bookings']), value: _num(j['value']), advance: _num(j['advance']));
}

class FunnelStage {
  const FunnelStage({required this.key, required this.label, required this.count});
  final String key, label;
  final int count;
  factory FunnelStage.fromJson(Map<String, dynamic> j) =>
      FunnelStage(key: _str(j['key']), label: _str(j['label']), count: _int(j['count']));
}

class Funnel {
  const Funnel({this.stages = const [], this.lost = 0});
  final List<FunnelStage> stages;
  final int lost;
  factory Funnel.fromJson(Map<String, dynamic> j) =>
      Funnel(stages: _maps(j['stages']).map(FunnelStage.fromJson).toList(), lost: _int(j['lost']));
}

/// A lead waiting for its first contact — where, the event, how hot; never the client's name or number.
class WaitingLead {
  const WaitingLead({
    required this.id,
    this.place = '',
    this.eventType = '',
    this.eventInDays,
    this.priority = '',
    this.source = '',
    this.assignee = '',
    this.waitingMinutes = 0,
    this.late = false,
  });
  final String id, place, eventType, priority, source, assignee;
  final int? eventInDays;
  final int waitingMinutes;
  final bool late;
  factory WaitingLead.fromJson(Map<String, dynamic> j) => WaitingLead(
    id: _str(j['id']),
    place: _str(j['place']),
    eventType: _str(j['eventType']),
    eventInDays: _intOrNull(j['eventInDays']),
    priority: _str(j['priority']),
    source: _str(j['source']),
    assignee: _str(j['assignee']),
    waitingMinutes: _int(j['waitingMinutes']),
    late: j['late'] == true,
  );
}

class CeoSalesOverview {
  const CeoSalesOverview({
    required this.today,
    this.asOf,
    this.newToday = 0,
    this.newYesterday = 0,
    this.replyMedianMinutes,
    this.replyWithinPct,
    this.replyContacted = 0,
    this.targetMinutes = 15,
    this.waitingCount = 0,
    this.oldestWaitingMinutes = 0,
    this.waitingLate = 0,
    this.alertsTotal = 0,
    this.overdueFollowUps = 0,
    this.lostApprovals = 0,
    this.byPlace = const [],
    this.waiting = const [],
    this.funnel = const Funnel(),
    this.week = const SalesTotals(),
    this.lastWeek = const SalesTotals(),
    this.periodKey = 'week',
    this.periodFrom = '',
    this.periodTo = '',
    this.prevFrom = '',
    this.prevTo = '',
    this.periodLabel = 'This week',
    this.prevLabel = 'the same days last week',
    this.filtered = false,
  });
  final String today;
  final DateTime? asOf;
  final int newToday, newYesterday;
  final int? replyMedianMinutes, replyWithinPct;
  final int replyContacted, targetMinutes;
  final int waitingCount, oldestWaitingMinutes, waitingLate;
  final int alertsTotal, overdueFollowUps, lostApprovals;
  final List<CountRow> byPlace;
  final List<WaitingLead> waiting;
  final Funnel funnel;

  /// The sales over the period ([week], named from when it was always the week) and the period before it ([lastWeek]).
  final SalesTotals week, lastWeek;

  /// The period the place list, the funnel and the sales are for (SalesPeriod keys), its IST days, and the one it is compared with.
  final String periodKey, periodFrom, periodTo, prevFrom, prevTo, periodLabel, prevLabel;

  /// The server narrowed the figures by the CEO's filters.
  final bool filtered;

  factory CeoSalesOverview.fromJson(Map<String, dynamic> j) {
    final k = _map(j['kpis']);
    final reply = _map(k['reply']);
    final waiting = _map(k['waiting']);
    final alerts = _map(k['alerts']);
    final sales = _map(j['sales']);
    final p = _map(j['period']);
    String or(String v, String fallback) => v.isEmpty ? fallback : v;
    return CeoSalesOverview(
      today: _str(j['today']),
      asOf: DateTime.tryParse(_str(j['asOf']))?.toLocal(),
      newToday: _int(k['newToday']),
      newYesterday: _int(k['newYesterday']),
      replyMedianMinutes: _intOrNull(reply['medianMinutes']),
      replyWithinPct: _intOrNull(reply['withinPct']),
      replyContacted: _int(reply['contacted']),
      targetMinutes: _intOrNull(reply['targetMinutes']) ?? 15,
      waitingCount: _int(waiting['count']),
      oldestWaitingMinutes: _int(waiting['oldestMinutes']),
      waitingLate: _int(waiting['late']),
      alertsTotal: _int(alerts['total']),
      overdueFollowUps: _int(alerts['overdueFollowUps']),
      lostApprovals: _int(alerts['lostApprovals']),
      byPlace: _maps(j['byPlace']).map(CountRow.fromJson).toList(),
      waiting: _maps(j['waiting']).map(WaitingLead.fromJson).toList(),
      funnel: Funnel.fromJson(_map(j['funnel'])),
      week: SalesTotals.fromJson(_map(sales['week'])),
      lastWeek: SalesTotals.fromJson(_map(sales['lastWeek'])),
      periodKey: or(_str(p['key']), 'week'),
      periodFrom: or(_str(p['from']), _str(j['weekFrom'])),
      periodTo: or(_str(p['to']), _str(j['today'])),
      prevFrom: _str(p['prevFrom']),
      prevTo: _str(p['prevTo']),
      periodLabel: or(_str(p['label']), 'This week'),
      prevLabel: or(_str(p['prevLabel']), 'the same days last week'),
      filtered: j['filtered'] == true,
    );
  }
}

class EventMonth {
  const EventMonth({required this.month, required this.label, required this.year, required this.count});
  final String month, label;
  final int year, count;
  factory EventMonth.fromJson(Map<String, dynamic> j) =>
      EventMonth(month: _str(j['month']), label: _str(j['label']), year: _int(j['year']), count: _int(j['count']));
}

class TeamRow {
  const TeamRow({
    this.id = '',
    required this.name,
    this.leads = 0,
    this.contacted = 0,
    this.qualified = 0,
    this.booked = 0,
    this.conversionPct = 0,
    this.medianReplyMinutes,
  });

  /// The salesperson's user id ('' = nobody assigned).
  final String id;
  final String name;
  final int leads, contacted, qualified, booked;
  final double conversionPct;
  final int? medianReplyMinutes;
  factory TeamRow.fromJson(Map<String, dynamic> j) => TeamRow(
    id: _str(j['id']),
    name: _str(j['name']),
    leads: _int(j['leads']),
    contacted: _int(j['contacted']),
    qualified: _int(j['qualified']),
    booked: _int(j['booked']),
    conversionPct: _num(j['conversionPct']),
    medianReplyMinutes: _intOrNull(j['medianReplyMinutes']),
  );
}

class CeoSalesReports {
  const CeoSalesReports({
    required this.from,
    required this.to,
    this.leads = 0,
    this.booked = 0,
    this.lost = 0,
    this.sales = const SalesTotals(),
    this.eventDays = const [],
    this.team = const [],
    this.targetMinutes = 15,
    this.bySource = const [],
    this.leadTime = const [],
    this.undated = 0,
    this.byRegion = const [],
    this.filtered = false,
  });
  final String from, to;
  final int leads, booked, lost;
  final SalesTotals sales;
  final List<EventMonth> eventDays;
  final List<TeamRow> team;
  final int targetMinutes;
  final List<CountRow> bySource;

  /// Days from the lead to its event, in buckets (leads with an event date).
  final List<CountRow> leadTime;

  /// Leads with no event date (left out of [leadTime]).
  final int undated;
  final List<CountRow> byRegion;

  /// The server narrowed the figures by the CEO's filters.
  final bool filtered;

  factory CeoSalesReports.fromJson(Map<String, dynamic> j) {
    final t = _map(j['totals']);
    final lt = _map(j['leadTime']);
    return CeoSalesReports(
      from: _str(j['from']),
      to: _str(j['to']),
      leads: _int(t['leads']),
      booked: _int(t['booked']),
      lost: _int(t['lost']),
      sales: SalesTotals.fromJson(t),
      eventDays: _maps(j['eventDays']).map(EventMonth.fromJson).toList(),
      team: _maps(j['team']).map(TeamRow.fromJson).toList(),
      targetMinutes: _intOrNull(j['targetMinutes']) ?? 15,
      bySource: _maps(j['bySource']).map(CountRow.fromJson).toList(),
      leadTime: _maps(lt['buckets']).map((b) => CountRow(name: _str(b['label']), count: _int(b['count']))).toList(),
      undated: _int(lt['undated']),
      byRegion: _maps(j['byRegion']).map(CountRow.fromJson).toList(),
      filtered: j['filtered'] == true,
    );
  }
}

/// Working minutes as a person says them: "12 min", "1 h 5 min", "2 d 3 h"; null → "—".
String replyTime(int? minutes) {
  if (minutes == null) return '—';
  if (minutes < 60) return '$minutes min';
  if (minutes < 24 * 60) {
    final h = minutes ~/ 60, m = minutes % 60;
    return m == 0 ? '$h h' : '$h h $m min';
  }
  final d = minutes ~/ (24 * 60), h = (minutes % (24 * 60)) ~/ 60;
  return h == 0 ? '$d d' : '$d d $h h';
}

// ── The CEO's filters (2026-12-04: "need advanced filter and more options") ─────────────────────────────────────────────────

/// A filter value meaning "not set" — no place, nobody assigned, no event type (the server's NONE).
const kSalesNotSet = '__none__';

/// What the CEO can filter by, with the query parameter the server reads (backend utils/ceoSales.js parseSalesFilter).
enum SalesFilterKind {
  place('place', 'Place'),
  source('source', 'Source'),
  salesperson('salesperson', 'Salesperson'),
  eventType('eventType', 'Event type'),
  priority('priority', 'Priority');

  const SalesFilterKind(this.param, this.label);
  final String param, label;

  /// Source, event type and priority belong to a lead: a booking made without a lead passes none of them.
  bool get leadOnly => this == source || this == eventType || this == priority;
}

/// The CEO's filters, for both tabs: each kind a set of values (empty = all). Salespeople are user ids, [names] their names for the
/// chips; [kSalesNotSet] = "not set".
class SalesFilter {
  const SalesFilter({this.values = const {}, this.names = const {}});
  final Map<SalesFilterKind, Set<String>> values;
  final Map<String, String> names;

  Set<String> of(SalesFilterKind k) => values[k] ?? const {};
  int get count => values.values.fold(0, (n, s) => n + s.length);
  bool get isEmpty => count == 0;

  /// A source, event type or priority is chosen — so bookings made without a lead are left out of the sales.
  bool get usesLeadOnly => SalesFilterKind.values.any((k) => k.leadOnly && of(k).isNotEmpty);

  bool has(SalesFilterKind k, String v) => of(k).contains(v);

  SalesFilter withValues(SalesFilterKind k, Set<String> v, {Map<String, String> names = const {}}) =>
      SalesFilter(values: {...values, k: Set.unmodifiable(v)}..removeWhere((_, s) => s.isEmpty), names: {...this.names, ...names});

  /// [v] in or out of kind [k] ([name] = how to show it, for a salesperson).
  SalesFilter toggle(SalesFilterKind k, String v, {String? name}) =>
      withValues(k, has(k, v) ? ({...of(k)}..remove(v)) : {...of(k), v}, names: {v: ?name});

  /// The query parameters (repeated, place[]=…, so a value with a comma in it stays whole).
  Map<String, List<String>> toQuery() => {
    for (final k in SalesFilterKind.values)
      if (of(k).isNotEmpty) '${k.param}[]': (of(k).toList()..sort()),
  };

  /// How a value reads on a chip: a salesperson's name, "Not set" / "Unassigned".
  String labelOf(SalesFilterKind k, String v) {
    if (v == kSalesNotSet) return k == SalesFilterKind.salesperson ? 'Unassigned' : 'Not set';
    if (k == SalesFilterKind.salesperson) return names[v] ?? 'Salesperson';
    return v;
  }

  /// "Place: Kochi, Kozhikode" — one line per kind chosen (the Excel sheet, a screen reader).
  List<String> inWords() => [
    for (final k in SalesFilterKind.values)
      if (of(k).isNotEmpty) '${k.label}: ${[for (final v in of(k)) labelOf(k, v)].join(', ')}',
  ];
}

/// The dashboard's period: today, this week, this month (the default since 2026-12-08), last month, the last 7 or 30 days, or dates the
/// CEO picks — one period for all three tabs.
class SalesPeriod {
  const SalesPeriod(this.key, {this.from, this.to});
  final String key;
  final DateTime? from, to;

  static const week = SalesPeriod('week');
  static const month = SalesPeriod('month');

  /// The quick choices, in menu order.
  static const choices = {
    'today': 'Today',
    'week': 'This week',
    'month': 'This month',
    'last_month': 'Last month',
    '7d': 'Last 7 days',
    '30d': 'Last 30 days',
  };

  bool get isCustom => key == 'custom';

  Map<String, String> toQuery() {
    String ymd(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    return {'period': key, if (isCustom && from != null) 'from': ymd(from!), if (isCustom && to != null) 'to': ymd(to!)};
  }
}

/// The period in a sentence's middle: "this week", "today", "in the last 7 days", "in your dates".
String periodPhrase(String key) => switch (key) {
  'today' => 'today',
  'month' => 'this month',
  'last_month' => 'last month',
  '7d' => 'in the last 7 days',
  '30d' => 'in the last 30 days',
  'custom' => 'in these dates',
  _ => 'this week',
};

/// What the period is compared with, short: "yesterday", "last week", "the 7 days before".
String previousPhrase(String key) => switch (key) {
  'today' => 'yesterday',
  'month' => 'last month',
  'last_month' => 'the month before',
  '7d' => 'the 7 days before',
  '30d' => 'the 30 days before',
  'custom' => 'the days before',
  _ => 'last week',
};

class SalesPerson {
  const SalesPerson(this.id, this.name);
  final String id, name;
}

/// What the filters offer (backend GET /api/ceo/sales/options — from the last year's leads).
class SalesFilterOptions {
  const SalesFilterOptions({
    this.places = const [],
    this.sources = const [],
    this.salespeople = const [],
    this.eventTypes = const [],
    this.priorities = const [],
  });
  final List<String> places, sources, eventTypes, priorities;
  final List<SalesPerson> salespeople;

  factory SalesFilterOptions.fromJson(Map<String, dynamic> j) {
    List<String> strs(Object? v) => v is List ? [for (final e in v) '$e'] : const [];
    return SalesFilterOptions(
      places: strs(j['places']),
      sources: strs(j['sources']),
      salespeople: [for (final m in _maps(j['salespeople'])) SalesPerson(_str(m['id']), _str(m['name']))],
      eventTypes: strs(j['eventTypes']),
      priorities: strs(j['priorities']),
    );
  }

  /// The values offered for kind [k] (a salesperson's id), with "not set" where a lead can lack it.
  List<String> valuesOf(SalesFilterKind k) => switch (k) {
    SalesFilterKind.place => [...places, kSalesNotSet],
    SalesFilterKind.source => sources,
    SalesFilterKind.salesperson => [for (final p in salespeople) p.id],
    SalesFilterKind.eventType => [...eventTypes, kSalesNotSet],
    SalesFilterKind.priority => priorities,
  };

  Map<String, String> get names => {for (final p in salespeople) p.id: p.name};
}

// ── The Overview after the user's mockup (2026-12-08; backend GET /api/ceo/sales/summary) ──────────────────────────────────────────

/// One column of the Overview's charts: a week of the month, a day of the week, a span or a month. [future] = after today (not drawn).
class SummaryBucket {
  const SummaryBucket({
    required this.key,
    required this.label,
    this.from = '',
    this.to = '',
    this.future = false,
    this.leads = 0,
    this.conversions = 0,
    this.conversionPct = 0,
    this.revenue = 0,
  });
  final String key, label, from, to;
  final bool future;
  final int leads, conversions;
  final double conversionPct, revenue;

  factory SummaryBucket.fromJson(Map<String, dynamic> j) => SummaryBucket(
    key: _str(j['key']),
    label: _str(j['label']),
    from: _str(j['from']),
    to: _str(j['to']),
    future: j['future'] == true,
    leads: _int(j['leads']),
    conversions: _int(j['conversions']),
    conversionPct: _num(j['conversionPct']),
    revenue: _num(j['revenue']),
  );
}

/// One of the four lead sources (Instagram, WhatsApp, Profile Awareness, Meta Ad) and its share of the period's leads.
class SourceShare {
  const SourceShare({required this.key, required this.label, this.count = 0, this.pct = 0});
  final String key, label;
  final int count;
  final double pct;

  factory SourceShare.fromJson(Map<String, dynamic> j) =>
      SourceShare(key: _str(j['key']), label: _str(j['label']), count: _int(j['count']), pct: _num(j['pct']));
}

/// A sentence the figures say. [tone]: good | bad | info.
class SalesInsight {
  const SalesInsight(this.tone, this.text);
  final String tone, text;

  factory SalesInsight.fromJson(Map<String, dynamic> j) => SalesInsight(_str(j['tone']), _str(j['text']));
}

/// The month's sales target and how much of it is sold ([expectedPct] = how far through the month).
class SummaryTarget {
  const SummaryTarget({this.amount = 0, this.sold = 0, this.achievedPct = 0, this.expectedPct = 0, this.monthLabel = ''});
  final double amount, sold, achievedPct, expectedPct;
  final String monthLabel;

  factory SummaryTarget.fromJson(Map<String, dynamic> j) => SummaryTarget(
    amount: _num(j['amount']),
    sold: _num(j['sold']),
    achievedPct: _num(j['achievedPct']),
    expectedPct: _num(j['expectedPct']),
    monthLabel: _str(j['monthLabel']),
  );
}

/// The Overview: leads today; leads, conversions and revenue in the period against the one before; the chart's columns; revenue
/// today / this week / this month (each against the same days before); the four lead sources; the month's target; a few sentences.
class CeoSalesSummary {
  const CeoSalesSummary({
    this.today = '',
    this.asOf,
    this.filtered = false,
    this.periodKey = 'month',
    this.periodFrom = '',
    this.periodTo = '',
    this.prevFrom = '',
    this.prevTo = '',
    this.prevLabel = '',
    this.chartFrom = '',
    this.chartTo = '',
    this.leadsToday = 0,
    this.leadsYesterday = 0,
    this.leads = 0,
    this.leadsPrev = 0,
    this.conversions = 0,
    this.conversionsPrev = 0,
    this.conversionPct = 0,
    this.conversionPctPrev = 0,
    this.revenue = 0,
    this.revenuePrev = 0,
    this.buckets = const [],
    this.revToday = 0,
    this.revYesterday = 0,
    this.revWeek = 0,
    this.revWeekBefore = 0,
    this.revMonth = 0,
    this.revMonthBefore = 0,
    this.sources = const [],
    this.target,
    this.insights = const [],
  });

  final String today, periodKey, periodFrom, periodTo, prevFrom, prevTo, prevLabel, chartFrom, chartTo;
  final DateTime? asOf;
  final bool filtered;
  final int leadsToday, leadsYesterday, leads, leadsPrev, conversions, conversionsPrev;
  final double conversionPct, conversionPctPrev, revenue, revenuePrev;
  final List<SummaryBucket> buckets;
  final double revToday, revYesterday, revWeek, revWeekBefore, revMonth, revMonthBefore;
  final List<SourceShare> sources;
  final SummaryTarget? target;
  final List<SalesInsight> insights;

  factory CeoSalesSummary.fromJson(Map<String, dynamic> j) {
    final period = _map(j['period']);
    final chart = _map(j['chart']);
    final k = _map(j['kpis']);
    final rev = _map(j['revenue']);
    final target = j['target'] is Map ? SummaryTarget.fromJson(_map(j['target'])) : null;
    return CeoSalesSummary(
      today: _str(j['today']),
      asOf: DateTime.tryParse(_str(j['asOf']))?.toLocal(),
      filtered: j['filtered'] == true,
      periodKey: _str(period['key']).isEmpty ? 'month' : _str(period['key']),
      periodFrom: _str(period['from']),
      periodTo: _str(period['to']),
      prevFrom: _str(period['prevFrom']),
      prevTo: _str(period['prevTo']),
      prevLabel: _str(period['prevLabel']),
      chartFrom: _str(chart['from']),
      chartTo: _str(chart['to']),
      leadsToday: _int(k['leadsToday']),
      leadsYesterday: _int(k['leadsYesterday']),
      leads: _int(k['leads']),
      leadsPrev: _int(k['leadsPrev']),
      conversions: _int(k['conversions']),
      conversionsPrev: _int(k['conversionsPrev']),
      conversionPct: _num(k['conversionPct']),
      conversionPctPrev: _num(k['conversionPctPrev']),
      revenue: _num(k['revenue']),
      revenuePrev: _num(k['revenuePrev']),
      buckets: [for (final b in _maps(j['buckets'])) SummaryBucket.fromJson(b)],
      revToday: _num(rev['today']),
      revYesterday: _num(rev['yesterday']),
      revWeek: _num(rev['week']),
      revWeekBefore: _num(rev['weekBefore']),
      revMonth: _num(rev['month']),
      revMonthBefore: _num(rev['monthBefore']),
      sources: [for (final s in _maps(j['sources'])) SourceShare.fromJson(s)],
      target: target != null && target.amount > 0 ? target : null,
      insights: [for (final i in _maps(j['insights'])) SalesInsight.fromJson(i)],
    );
  }
}

/// A change in per cent, one decimal — null when there was nothing before.
double? changePct(num now, num before) => before > 0 ? ((now - before) / before * 1000).roundToDouble() / 10 : null;

/// ₹18.5L, ₹1.25Cr, ₹85,000 — money where room is short (lakhs and crores; under a lakh in full).
String rupeesCompact(num v) {
  final a = v.abs(), sign = v < 0 ? '-' : '';
  String trim(String x) => x.endsWith('.0') ? x.substring(0, x.length - 2) : x;
  if (a >= 10000000) return '$sign₹${trim((a / 10000000).toStringAsFixed(a >= 100000000 ? 1 : 2))}Cr';
  if (a >= 100000) return '$sign₹${trim((a / 100000).toStringAsFixed(1))}L';
  final whole = a.round().toString();
  // Indian grouping under a lakh: 85,000 / 9,500
  final grouped = whole.length > 3 ? '${whole.substring(0, whole.length - 3)},${whole.substring(whole.length - 3)}' : whole;
  return '$sign₹$grouped';
}
