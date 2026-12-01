// The Leads list's ADVANCED filters (backend utils/leadFilters.js) and the "most demanded" view (GET /api/leads/demand).
//
// "Event date" = the lead's Date Enquired For: the day the client wants. Days go to the server as plain YYYY-MM-DD (India time there).

String _day(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
String _short(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';
String _money(num v) {
  final s = v.round().toString();
  if (s.length <= 3) return '₹$s';
  final last3 = s.substring(s.length - 3);
  var rest = s.substring(0, s.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  return '₹${parts.join(',')},$last3';
}

/// Booked or not: '' any · 'yes' converted / linked to a booking · 'no' not.
const kLeadBookedStates = {'yes': 'Booked', 'no': 'Not booked'};

/// Follow-up state: '' any · overdue · today · upcoming (open follow-ups) · none (no follow-up date).
const kLeadFollowUpStates = {'overdue': 'Follow-up overdue', 'today': 'Follow-up due today', 'upcoming': 'Follow-up upcoming', 'none': 'No follow-up set'};

class AdvancedLeadFilter {
  const AdvancedLeadFilter({
    this.eventFrom,
    this.eventTo,
    this.priorities = const [],
    this.eventTypes = const [],
    this.district = '',
    this.city = '',
    this.campaignId = '',
    this.campaignLabel = '',
    this.budgetMin,
    this.budgetMax,
    this.booked = '',
    this.followUp = '',
  });

  /// the event date (Date Enquired For), either end open — local days
  final DateTime? eventFrom, eventTo;
  final List<String> priorities, eventTypes;
  final String district, city;

  /// a campaign id, or 'none' (no campaign); [campaignLabel] is only for the chip
  final String campaignId, campaignLabel;
  final int? budgetMin, budgetMax;
  final String booked, followUp;

  bool get isEmpty => parts.isEmpty;

  /// how many filters are on (the button's badge)
  int get count => parts.length;

  /// The query the server reads. Leave [withEventDates] off for the demand view (its own window sets the dates).
  Map<String, dynamic> toQuery({bool withEventDates = true}) => {
        if (withEventDates && eventFrom != null) 'eventFrom': _day(eventFrom!),
        if (withEventDates && eventTo != null) 'eventTo': _day(eventTo!),
        if (priorities.isNotEmpty) 'priority': priorities.join(','),
        if (eventTypes.isNotEmpty) 'eventType': eventTypes.join(','),
        if (district.isNotEmpty) 'district': district,
        if (city.isNotEmpty) 'city': city,
        if (campaignId.isNotEmpty) 'campaign': campaignId,
        'budgetMin': ?budgetMin,
        'budgetMax': ?budgetMax,
        if (booked.isNotEmpty) 'booked': booked,
        if (followUp.isNotEmpty) 'followUp': followUp,
      };

  /// The event dates in words: "14 Dec 2026", "14 Dec 2026 – 20 Dec 2026", "from 14 Dec 2026", "until 20 Dec 2026".
  String get eventDatesLabel {
    if (eventFrom != null && eventTo != null) {
      return _day(eventFrom!) == _day(eventTo!) ? _short(eventFrom!) : '${_short(eventFrom!)} – ${_short(eventTo!)}';
    }
    if (eventFrom != null) return 'from ${_short(eventFrom!)}';
    if (eventTo != null) return 'until ${_short(eventTo!)}';
    return '';
  }

  /// One removable chip per filter that is on: (key for [without], words).
  List<(String, String)> get parts => [
        if (eventFrom != null || eventTo != null) ('event', 'Event: $eventDatesLabel'),
        if (priorities.isNotEmpty) ('priority', priorities.join(' / ')),
        if (eventTypes.isNotEmpty) ('eventType', eventTypes.join(' / ')),
        if (district.isNotEmpty) ('district', 'District: $district'),
        if (city.isNotEmpty) ('city', 'City: $city'),
        if (campaignId.isNotEmpty) ('campaign', campaignId == 'none' ? 'No campaign' : 'Campaign: ${campaignLabel.isEmpty ? 'chosen' : campaignLabel}'),
        if (budgetMin != null || budgetMax != null)
          (
            'budget',
            budgetMin != null && budgetMax != null
                ? 'Budget ${_money(budgetMin!)} – ${_money(budgetMax!)}'
                : budgetMin != null
                    ? 'Budget from ${_money(budgetMin!)}'
                    : 'Budget up to ${_money(budgetMax!)}',
          ),
        if (booked.isNotEmpty) ('booked', kLeadBookedStates[booked] ?? booked),
        if (followUp.isNotEmpty) ('followUp', kLeadFollowUpStates[followUp] ?? followUp),
      ];

  /// The same filters without one of them (its chip's ✕).
  AdvancedLeadFilter without(String key) => AdvancedLeadFilter(
        eventFrom: key == 'event' ? null : eventFrom,
        eventTo: key == 'event' ? null : eventTo,
        priorities: key == 'priority' ? const [] : priorities,
        eventTypes: key == 'eventType' ? const [] : eventTypes,
        district: key == 'district' ? '' : district,
        city: key == 'city' ? '' : city,
        campaignId: key == 'campaign' ? '' : campaignId,
        campaignLabel: key == 'campaign' ? '' : campaignLabel,
        budgetMin: key == 'budget' ? null : budgetMin,
        budgetMax: key == 'budget' ? null : budgetMax,
        booked: key == 'booked' ? '' : booked,
        followUp: key == 'followUp' ? '' : followUp,
      );

  /// The same filters with the event dates set (a demand row picked).
  AdvancedLeadFilter withEventDates(DateTime? from, DateTime? to) => AdvancedLeadFilter(
        eventFrom: from,
        eventTo: to,
        priorities: priorities,
        eventTypes: eventTypes,
        district: district,
        city: city,
        campaignId: campaignId,
        campaignLabel: campaignLabel,
        budgetMin: budgetMin,
        budgetMax: budgetMax,
        booked: booked,
        followUp: followUp,
      );

  static bool _sameList(List<String> a, List<String> b) => a.length == b.length && [for (var i = 0; i < a.length; i++) a[i] == b[i]].every((x) => x);

  @override
  bool operator ==(Object other) =>
      other is AdvancedLeadFilter &&
      _day(eventFrom ?? DateTime(1)) == _day(other.eventFrom ?? DateTime(1)) &&
      _day(eventTo ?? DateTime(1)) == _day(other.eventTo ?? DateTime(1)) &&
      _sameList(priorities, other.priorities) &&
      _sameList(eventTypes, other.eventTypes) &&
      district == other.district &&
      city == other.city &&
      campaignId == other.campaignId &&
      budgetMin == other.budgetMin &&
      budgetMax == other.budgetMax &&
      booked == other.booked &&
      followUp == other.followUp;

  @override
  int get hashCode => Object.hash(
        eventFrom == null ? null : _day(eventFrom!),
        eventTo == null ? null : _day(eventTo!),
        Object.hashAll(priorities),
        Object.hashAll(eventTypes),
        district,
        city,
        campaignId,
        budgetMin,
        budgetMax,
        booked,
        followUp,
      );
}

// ── the most demanded ────────────────────────────────────────────────────────

int _i(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
String _s(Object? v) => v == null ? '' : v.toString();

/// One event date (or place, or month) and how many leads ask for it.
class LeadDemandRow {
  const LeadDemandRow({required this.key, required this.label, this.leads = 0, this.open = 0, this.hot = 0, this.converted = 0, this.lost = 0, this.works, this.topPlaces = const []});

  /// YYYY-MM-DD, YYYY-MM, or the place (lower case)
  final String key, label;
  final int leads, open, hot, converted, lost;

  /// works already booked that day / month (null for a place)
  final int? works;
  final List<(String, int)> topPlaces;

  factory LeadDemandRow.fromJson(Map<String, dynamic> j) => LeadDemandRow(
        key: _s(j['key']),
        label: _s(j['label']),
        leads: _i(j['leads']),
        open: _i(j['open']),
        hot: _i(j['hot']),
        converted: _i(j['converted']),
        lost: _i(j['lost']),
        works: j['works'] == null ? null : _i(j['works']),
        topPlaces: [
          for (final p in (j['topPlaces'] as List? ?? const []).whereType<Map>()) (_s(p['place']), _i(p['leads'])),
        ],
      );

  /// The event days of this row (a date, or a whole month) — null for a place.
  (DateTime, DateTime)? get eventDays {
    final d = RegExp(r'^(\d{4})-(\d{2})(?:-(\d{2}))?$').firstMatch(key);
    if (d == null) return null;
    final y = int.parse(d.group(1)!), m = int.parse(d.group(2)!);
    if (d.group(3) != null) {
      final day = DateTime(y, m, int.parse(d.group(3)!));
      return (day, day);
    }
    return (DateTime(y, m, 1), DateTime(y, m + 1, 0));
  }
}

/// The window as a whole: every lead with a chosen event date in it, and every live work booked in it.
class LeadDemandTotals {
  const LeadDemandTotals({this.leads = 0, this.open = 0, this.hot = 0, this.converted = 0, this.lost = 0, this.works = 0});
  final int leads, open, hot, converted, lost, works;
  factory LeadDemandTotals.fromJson(Map<String, dynamic> j) =>
      LeadDemandTotals(leads: _i(j['leads']), open: _i(j['open']), hot: _i(j['hot']), converted: _i(j['converted']), lost: _i(j['lost']), works: _i(j['works']));
}

class LeadDemand {
  const LeadDemand({
    this.by = 'date',
    this.from = '',
    this.to = '',
    this.rows = const [],
    this.dated = 0,
    this.undated = 0,
    this.noPlace = 0,
    this.totals = const LeadDemandTotals(),
    this.trend = const [],
  });
  final String by, from, to;
  final List<LeadDemandRow> rows;

  /// leads with an event date chosen in the window; [undated] = left at the day they came in (not counted)
  final int dated, undated, noPlace;
  final LeadDemandTotals totals;

  /// leads per event day (per month on the Months view), oldest first — the summary card's line
  final List<(String, int)> trend;

  factory LeadDemand.fromJson(Map<String, dynamic> j) => LeadDemand(
        by: _s(j['by']).isEmpty ? 'date' : _s(j['by']),
        from: _s(j['from']),
        to: _s(j['to']),
        rows: [for (final r in (j['rows'] as List? ?? const []).whereType<Map>()) LeadDemandRow.fromJson(Map<String, dynamic>.from(r))],
        dated: _i(j['dated']),
        undated: _i(j['undated']),
        noPlace: _i(j['noPlace']),
        totals: j['totals'] is Map ? LeadDemandTotals.fromJson(Map<String, dynamic>.from(j['totals'] as Map)) : const LeadDemandTotals(),
        trend: [for (final t in (j['trend'] as List? ?? const []).whereType<Map>()) (_s(t['key']), _i(t['leads']))],
      );

  /// The line of the summary card: [points] values across the window, each the leads of its slice (days summed into weeks when the
  /// window is long, so the line reads as a shape and not as noise). Empty when nothing is dated.
  List<double> trendLine({int points = 24}) {
    if (trend.isEmpty) return const [];
    if (by == 'month' || trend.length <= points) return [for (final t in trend) t.$2.toDouble()];
    final start = DateTime.tryParse(from), end = DateTime.tryParse(to);
    if (start == null || end == null) return [for (final t in trend) t.$2.toDouble()];
    final span = end.difference(start).inDays + 1;
    final out = List<double>.filled(points, 0);
    for (final (key, n) in trend) {
      final d = DateTime.tryParse(key);
      if (d == null) continue;
      final i = ((d.difference(start).inDays) * points / span).floor().clamp(0, points - 1);
      out[i] += n;
    }
    return out;
  }
}

/// What the demand view asks for: grouped [by] date / place / month, event dates [from]..[to] (YYYY-MM-DD).
typedef LeadDemandWindow = ({String by, String from, String to});

/// The demand view's windows: (label, days from today to start, days long).
const kLeadDemandWindows = <(String, int, int)>[
  ('Next 30 days', 0, 30),
  ('Next 90 days', 0, 90),
  ('Next 6 months', 0, 182),
  ('Next 12 months', 0, 365),
  ('Past 90 days', -90, 91),
];

/// A window as the server reads it, from [today].
LeadDemandWindow demandWindowOf(String by, (String, int, int) w, DateTime today) {
  final start = DateTime(today.year, today.month, today.day + w.$2);
  final end = DateTime(start.year, start.month, start.day + w.$3 - 1);
  return (by: by, from: _day(start), to: _day(end));
}
