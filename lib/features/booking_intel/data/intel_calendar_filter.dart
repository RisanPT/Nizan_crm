// Booking Intelligence → Calendar: the bookings on each day (GET /api/booking-intel/works) and the filters over them and over the
// days' availability. Pure — test/booking_intel_calendar_filter_test.dart.
//
// The calendar shows two things per day: AVAILABILITY (free artist slots and the day's level — of all regions, one region, or one
// artist's team) and the BOOKINGS that match the filters (one row per package per day). Region, district and artist narrow both; event
// type, status, client type, slot, payment, salesperson, culture, amount and search narrow the bookings; day level and auspicious days
// narrow the days.

import 'package:nizan_crm/features/booking_intel/data/booking_intel_models.dart';

String _s(Object? v) => v == null ? '' : v.toString();
double _d(Object? v) => v is num ? v.toDouble() : double.tryParse(_s(v)) ?? 0;
bool _b(Object? v) => v == true;
List<Map<String, dynamic>> _maps(Object? v) => [for (final x in (v as List? ?? const [])) if (x is Map) x.cast<String, dynamic>()];

/// One package on one day.
class IntelWork {
  const IntelWork({
    required this.id,
    required this.bookingId,
    required this.day,
    this.bookingNumber = '',
    this.client = '',
    this.half = '',
    this.eventType = '',
    this.status = 'pending',
    this.regionId = '',
    this.districtId = '',
    this.teamId = '',
    this.artistIds = const [],
    this.artists = const [],
    this.unassigned = false,
    this.influencer = false,
    this.website = false,
    this.repeat = false,
    this.salesPersonId = '',
    this.culture = '',
    this.amount = 0,
    this.advance = 0,
    this.advanceVerified = false,
    this.owed = 0,
  });

  final String id, bookingId, bookingNumber, client, day, half, eventType, status, regionId, districtId, teamId, salesPersonId, culture;
  final List<String> artistIds, artists;
  final bool unassigned, influencer, website, repeat, advanceVerified;
  final double amount, advance, owed;

  factory IntelWork.fromJson(Map<String, dynamic> j) => IntelWork(
        id: _s(j['id']),
        bookingId: _s(j['bookingId']),
        bookingNumber: _s(j['bookingNumber']),
        client: _s(j['client']),
        day: _s(j['day']),
        half: _s(j['half']),
        eventType: _s(j['eventType']),
        status: _s(j['status']).isEmpty ? 'pending' : _s(j['status']).toLowerCase(),
        regionId: _s(j['regionId']),
        districtId: _s(j['districtId']),
        teamId: _s(j['teamId']),
        artistIds: [for (final a in (j['artistIds'] as List? ?? const [])) _s(a)],
        artists: [for (final a in (j['artists'] as List? ?? const [])) _s(a)],
        unassigned: _b(j['unassigned']),
        influencer: _b(j['influencer']),
        website: _b(j['website']),
        repeat: _b(j['repeat']),
        salesPersonId: _s(j['salesPersonId']),
        culture: _s(j['culture']),
        amount: _d(j['amount']),
        advance: _d(j['advance']),
        advanceVerified: _b(j['advanceVerified']),
        owed: _d(j['owed']),
      );
}

class IntelTeam {
  const IntelTeam({required this.id, required this.name, this.regionId = '', this.people = const []});
  final String id, name, regionId;

  /// (employee id, name) — the main artist first.
  final List<(String, String)> people;
}

/// The works of a date span, with the teams (for the Artist menu), the districts and the salespeople named on them.
class IntelWorks {
  const IntelWorks({this.from = '', this.to = '', this.works = const [], this.teams = const [], this.districts = const [], this.salespeople = const []});
  final String from, to;
  final List<IntelWork> works;
  final List<IntelTeam> teams;

  /// (id, name, regionId).
  final List<(String, String, String)> districts;

  /// (id, name).
  final List<(String, String)> salespeople;

  factory IntelWorks.fromJson(Map<String, dynamic> j) => IntelWorks(
        from: _s(j['from']),
        to: _s(j['to']),
        works: [for (final w in _maps(j['works'])) IntelWork.fromJson(w)],
        teams: [
          for (final t in _maps(j['teams']))
            IntelTeam(id: _s(t['id']), name: _s(t['name']), regionId: _s(t['regionId']), people: [for (final p in _maps(t['people'])) (_s(p['id']), _s(p['name']))]),
        ],
        districts: [for (final d in _maps(j['districts'])) (_s(d['id']), _s(d['name']), _s(d['regionId']))],
        salespeople: [for (final p in _maps(j['salespeople'])) (_s(p['id']), _s(p['name']))],
      );

  /// The team someone is on (main artist or assistant), or null.
  IntelTeam? teamOfPerson(String employeeId) {
    for (final t in teams) {
      if (t.people.any((p) => p.$1 == employeeId)) return t;
    }
    return null;
  }

  IntelTeam? team(String id) {
    for (final t in teams) {
      if (t.id == id) return t;
    }
    return null;
  }

  String personName(String id) {
    for (final t in teams) {
      for (final p in t.people) {
        if (p.$1 == id) return p.$2;
      }
    }
    return 'Artist';
  }

  String districtName(String id) => districts.firstWhere((d) => d.$1 == id, orElse: () => (id, 'District', '')).$2;
  String districtRegion(String id) => districts.firstWhere((d) => d.$1 == id, orElse: () => (id, '', '')).$3;
  String salespersonName(String id) => salespeople.firstWhere((p) => p.$1 == id, orElse: () => (id, 'Someone else')).$2;
}

// ── dates ───────────────────────────────────────────────────────────────────

DateTime intelDayOf(DateTime d) => DateTime(d.year, d.month, d.day);
String intelIso(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// The most days the calendar shows at once (the server's grid limit).
const kIntelMaxDays = 120;

/// Whole days from [from] to [to], both in.
class IntelSpan {
  IntelSpan(DateTime from, DateTime to) : from = intelDayOf(from), to = intelDayOf(to);
  final DateTime from, to;

  int get days => DateTime.utc(to.year, to.month, to.day).difference(DateTime.utc(from.year, from.month, from.day)).inDays + 1;
  bool contains(String isoDay) => isoDay.compareTo(intelIso(from)) >= 0 && isoDay.compareTo(intelIso(to)) <= 0;

  /// The same number of days just before ("vs before").
  IntelSpan get previous => IntelSpan(DateTime(from.year, from.month, from.day - days), DateTime(from.year, from.month, from.day - 1));

  /// Moved back (-1) or on (+1): a whole month stays a whole month; anything else moves by its own length.
  IntelSpan shifted(int dir) {
    final wholeMonth = from.day == 1 && to == DateTime(from.year, from.month + 1, 0);
    if (wholeMonth) {
      final m = DateTime(from.year, from.month + dir, 1);
      return IntelSpan(m, DateTime(m.year, m.month + 1, 0));
    }
    return IntelSpan(DateTime(from.year, from.month, from.day + dir * days), DateTime(to.year, to.month, to.day + dir * days));
  }

  /// At most [kIntelMaxDays] days (the rest is cut off the end).
  IntelSpan get capped => days <= kIntelMaxDays ? this : IntelSpan(from, DateTime(from.year, from.month, from.day + kIntelMaxDays - 1));

  @override
  bool operator ==(Object other) => other is IntelSpan && other.from == from && other.to == to;
  @override
  int get hashCode => Object.hash(from, to);
  @override
  String toString() => 'IntelSpan(${intelIso(from)} – ${intelIso(to)})';
}

enum IntelRange {
  next30('Next 30 days'),
  next60('Next 60 days'),
  next90('Next 90 days'),
  thisMonth('This month'),
  nextMonth('Next month'),
  custom('Pick dates');

  const IntelRange(this.label);
  final String label;

  /// The days this choice covers from [today]; null for "Pick dates" (the picker gives them).
  IntelSpan? spanFrom(DateTime today) {
    final t = intelDayOf(today);
    DateTime plus(int n) => DateTime(t.year, t.month, t.day + n);
    return switch (this) {
      next30 => IntelSpan(t, plus(29)),
      next60 => IntelSpan(t, plus(59)),
      next90 => IntelSpan(t, plus(89)),
      thisMonth => IntelSpan(DateTime(t.year, t.month, 1), DateTime(t.year, t.month + 1, 0)),
      nextMonth => IntelSpan(DateTime(t.year, t.month + 1, 1), DateTime(t.year, t.month + 2, 0)),
      custom => null,
    };
  }
}

/// Which choice [span] is, counted from [today] — "Pick dates" when it is none of them (moved with the arrows, or picked).
IntelRange rangeOfSpan(IntelSpan span, DateTime today) {
  for (final r in IntelRange.values) {
    if (r != IntelRange.custom && r.spanFrom(today) == span) return r;
  }
  return IntelRange.custom;
}

// ── the filters ─────────────────────────────────────────────────────────────

enum IntelClientType {
  regular('Regular'),
  influencer('Influencer'),
  repeat('Repeat client'),
  website('Website request');

  const IntelClientType(this.label);
  final String label;
}

enum IntelPayment {
  any('Any payment'),
  advanceVerified('Advance verified'),
  advanceNotVerified('Advance not verified'),
  balanceDue('Balance to collect'),
  paidInFull('Paid in full');

  const IntelPayment(this.label);
  final String label;
}

enum IntelStaffing {
  any('Any team'),
  noArtist('No artist yet'),
  assigned('Artist assigned');

  const IntelStaffing(this.label);
  final String label;
}

/// The work statuses: (key, label).
const kIntelStatuses = <(String, String)>[
  ('pending', 'Pending'),
  ('confirmed', 'Confirmed'),
  ('completed', 'Completed'),
  ('postponed', 'Postponed'),
  ('cancelled', 'Cancelled'),
];

String intelStatusLabel(String key) {
  for (final s in kIntelStatuses) {
    if (s.$1 == key) return s.$2;
  }
  return key.isEmpty ? 'Pending' : '${key[0].toUpperCase()}${key.substring(1)}';
}

/// The levels a day can be filtered by (not "closed" / "no date").
const kIntelFilterLevels = [DayLevel.quiet, DayLevel.open, DayLevel.filling, DayLevel.lastSlots, DayLevel.full, DayLevel.overflow];

/// The key an event type is matched by: trimmed, lower-case, single spaces.
String intelEventKey(String s) => s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

const _keep = Object();

class IntelCalendarFilter {
  const IntelCalendarFilter({
    this.search = '',
    this.region = '',
    this.districtId = '',
    this.teamId = '',
    this.personId = '',
    this.eventTypes = const {},
    this.statuses = const {},
    this.clientTypes = const {},
    this.halves = const {},
    this.levels = const {},
    this.auspiciousOnly = false,
    this.staffing = IntelStaffing.any,
    this.payment = IntelPayment.any,
    this.salesPersonId = '',
    this.cultures = const {},
    this.amountMin,
    this.amountMax,
  });

  final String search;

  /// '' = all regions, [kUnknownRegion] = places with no region, else a region id.
  final String region;
  final String districtId;

  /// One artist team, or one person ([personId]) — availability is then that team's.
  final String teamId, personId;

  /// [intelEventKey]s.
  final Set<String> eventTypes;
  final Set<String> statuses;
  final Set<IntelClientType> clientTypes;

  /// 'morning' / 'evening'.
  final Set<String> halves;
  final Set<DayLevel> levels;
  final bool auspiciousOnly;
  final IntelStaffing staffing;
  final IntelPayment payment;
  final String salesPersonId;

  /// Lower-case.
  final Set<String> cultures;
  final double? amountMin, amountMax;

  bool get artistOn => teamId.isNotEmpty || personId.isNotEmpty;

  /// How many of the filters behind "Advanced filters" are on.
  int get advancedCount => [
        districtId.isNotEmpty,
        halves.isNotEmpty,
        levels.isNotEmpty,
        auspiciousOnly,
        staffing != IntelStaffing.any,
        payment != IntelPayment.any,
        salesPersonId.isNotEmpty,
        cultures.isNotEmpty,
        amountMin != null || amountMax != null,
      ].where((x) => x).length;

  bool get isClear =>
      search.trim().isEmpty && region.isEmpty && !artistOn && eventTypes.isEmpty && statuses.isEmpty && clientTypes.isEmpty && advancedCount == 0;

  IntelCalendarFilter copyWith({
    String? search,
    String? region,
    String? districtId,
    String? teamId,
    String? personId,
    Set<String>? eventTypes,
    Set<String>? statuses,
    Set<IntelClientType>? clientTypes,
    Set<String>? halves,
    Set<DayLevel>? levels,
    bool? auspiciousOnly,
    IntelStaffing? staffing,
    IntelPayment? payment,
    String? salesPersonId,
    Set<String>? cultures,
    Object? amountMin = _keep,
    Object? amountMax = _keep,
  }) =>
      IntelCalendarFilter(
        search: search ?? this.search,
        region: region ?? this.region,
        districtId: districtId ?? this.districtId,
        teamId: teamId ?? this.teamId,
        personId: personId ?? this.personId,
        eventTypes: eventTypes ?? this.eventTypes,
        statuses: statuses ?? this.statuses,
        clientTypes: clientTypes ?? this.clientTypes,
        halves: halves ?? this.halves,
        levels: levels ?? this.levels,
        auspiciousOnly: auspiciousOnly ?? this.auspiciousOnly,
        staffing: staffing ?? this.staffing,
        payment: payment ?? this.payment,
        salesPersonId: salesPersonId ?? this.salesPersonId,
        cultures: cultures ?? this.cultures,
        amountMin: identical(amountMin, _keep) ? this.amountMin : amountMin as double?,
        amountMax: identical(amountMax, _keep) ? this.amountMax : amountMax as double?,
      );

  /// The team whose slots the calendar shows: the picked team, or the picked person's.
  String teamFor(IntelWorks? w) => teamId.isNotEmpty ? teamId : (personId.isNotEmpty ? (w?.teamOfPerson(personId)?.id ?? '') : '');

  /// The region whose slots the calendar shows: the picked one, else the picked district's.
  String regionFor(IntelWorks? w) {
    if (region.isNotEmpty) return region;
    if (districtId.isNotEmpty) {
      final r = w?.districtRegion(districtId) ?? '';
      return r.isEmpty ? '' : r;
    }
    return '';
  }
}

/// Does every word of [query] appear in the work (client, booking number, event type, artists)?
bool intelWorkMatchesSearch(IntelWork w, String query) {
  final words = query.toLowerCase().split(RegExp(r'\s+')).where((x) => x.isNotEmpty);
  if (words.isEmpty) return true;
  final text = [w.client, w.bookingNumber, w.eventType, ...w.artists].join(' ').toLowerCase();
  return words.every(text.contains);
}

/// Does this work (package on a day) pass the filters?
bool intelWorkMatches(IntelWork w, IntelCalendarFilter f) {
  if (!intelWorkMatchesSearch(w, f.search)) return false;
  if (f.region.isNotEmpty && w.regionId != (f.region == kUnknownRegion ? '' : f.region)) return false;
  if (f.districtId.isNotEmpty && w.districtId != f.districtId) return false;
  if (f.teamId.isNotEmpty && w.teamId != f.teamId) return false;
  if (f.personId.isNotEmpty && !w.artistIds.contains(f.personId)) return false;
  if (f.eventTypes.isNotEmpty && !f.eventTypes.contains(intelEventKey(w.eventType))) return false;
  if (f.statuses.isNotEmpty && !f.statuses.contains(w.status)) return false;
  if (f.clientTypes.isNotEmpty) {
    final kinds = <IntelClientType>{
      if (w.influencer) IntelClientType.influencer,
      if (w.repeat) IntelClientType.repeat,
      if (w.website) IntelClientType.website,
      if (!w.influencer && !w.repeat && !w.website) IntelClientType.regular,
    };
    if (!kinds.any(f.clientTypes.contains)) return false;
  }
  if (f.halves.isNotEmpty && !f.halves.contains(w.half)) return false;
  switch (f.staffing) {
    case IntelStaffing.any:
      break;
    case IntelStaffing.noArtist:
      if (!w.unassigned) return false;
    case IntelStaffing.assigned:
      if (w.unassigned) return false;
  }
  switch (f.payment) {
    case IntelPayment.any:
      break;
    case IntelPayment.advanceVerified:
      if (!w.advanceVerified) return false;
    case IntelPayment.advanceNotVerified:
      if (!(w.advance > 0 && !w.advanceVerified)) return false;
    case IntelPayment.balanceDue:
      if (w.owed <= 0) return false;
    case IntelPayment.paidInFull:
      if (w.owed > 0) return false;
  }
  if (f.salesPersonId.isNotEmpty && w.salesPersonId != f.salesPersonId) return false;
  if (f.cultures.isNotEmpty && !f.cultures.contains(w.culture.trim().toLowerCase())) return false;
  if (f.amountMin != null && w.amount < f.amountMin!) return false;
  if (f.amountMax != null && w.amount > f.amountMax!) return false;
  return true;
}

// ── availability ────────────────────────────────────────────────────────────

/// The thresholds a level is read with — the server's defaults, or the saved settings.
class IntelLevelRule {
  const IntelLevelRule({this.lastSlotsMax = 2, this.lastSlotsShare = 0.2, this.quietShare = 0.6, this.fillingShare = 0.5});
  final int lastSlotsMax;
  final double lastSlotsShare, quietShare, fillingShare;

  factory IntelLevelRule.of(IntelSettings? s) {
    if (s == null) return const IntelLevelRule();
    double share(String k, double d) => s.values[k] is num ? (s.values[k] as num).toDouble() : d;
    return IntelLevelRule(
      lastSlotsMax: s.values['lastSlotsMax'] is num ? (s.values['lastSlotsMax'] as num).toInt() : 2,
      lastSlotsShare: share('lastSlotsShare', 0.2),
      quietShare: share('quietShare', 0.6),
      fillingShare: share('fillingShare', 0.5),
    );
  }

  /// The same rule as the server's levelOf (utils/bookingIntel.js).
  DayLevel levelOf(int planned, int booked) {
    if (planned <= 0) return booked > 0 ? DayLevel.overflow : DayLevel.closed;
    if (booked > planned) return DayLevel.overflow;
    final free = planned - booked;
    if (free == 0) return DayLevel.full;
    final share = free / planned;
    if (free <= lastSlotsMax && share < quietShare) return DayLevel.lastSlots;
    if (share < lastSlotsShare) return DayLevel.lastSlots;
    if (share >= quietShare) return DayLevel.quiet;
    if (share >= fillingShare) return DayLevel.open;
    return DayLevel.filling;
  }
}

/// A day's availability under the filters: one team's slots when an artist / team is picked, else the region's (picked, or the picked
/// district's), else all regions.
RegionDay intelAvailability(IntelDay d, IntelCalendarFilter f, IntelWorks? works, {IntelLevelRule rule = const IntelLevelRule()}) {
  final teamId = f.teamFor(works);
  if (teamId.isNotEmpty) {
    TeamDay? t;
    for (final x in d.teams) {
      if (x.id == teamId) t = x;
    }
    if (t == null) return const RegionDay(level: DayLevel.closed);
    SlotCell cell(int of, int free) => SlotCell(planned: of, booked: of - free, free: free);
    final m = cell(t.morningOf, t.morningFree);
    final e = cell(t.eveningOf, t.eveningFree);
    final total = SlotCell(planned: m.planned + e.planned, booked: m.booked + e.booked, free: m.free + e.free);
    return RegionDay(regionName: t.name, morning: m, evening: e, total: total, level: d.blocked ? DayLevel.closed : rule.levelOf(total.planned, total.booked));
  }
  return d.rowFor(f.regionFor(works));
}

/// Is the day shown under the day filters (its level, auspicious only)?
bool intelDayMatches(IntelDay d, RegionDay row, IntelCalendarFilter f) {
  if (f.auspiciousOnly && d.auspicious.isEmpty) return false;
  if (f.levels.isNotEmpty && !f.levels.contains(row.level)) return false;
  return true;
}

// ── counting ────────────────────────────────────────────────────────────────

/// Bookings by status for the cards: a booking counts once, under the status of its packages (mixed: the first of confirmed,
/// pending, completed, postponed, cancelled).
class IntelCounts {
  const IntelCounts({this.total = 0, this.byStatus = const {}});
  final int total;
  final Map<String, int> byStatus;
  int of(String s) => byStatus[s] ?? 0;
}

IntelCounts intelCount(Iterable<IntelWork> works) {
  const order = ['confirmed', 'pending', 'completed', 'postponed', 'cancelled'];
  final statusesOf = <String, Set<String>>{};
  for (final w in works) {
    (statusesOf[w.bookingId] ??= <String>{}).add(w.status);
  }
  final by = <String, int>{};
  for (final set in statusesOf.values) {
    final s = order.firstWhere(set.contains, orElse: () => set.first);
    by[s] = (by[s] ?? 0) + 1;
  }
  return IntelCounts(total: statusesOf.length, byStatus: by);
}

/// The event types / cultures on the works, for the menus: (key, label, how many), most used first.
List<(String, String, int)> intelEventTypeOptions(Iterable<IntelWork> works) => _options(works.map((w) => w.eventType));
List<(String, String, int)> intelCultureOptions(Iterable<IntelWork> works) {
  final seen = <String>{};
  return _options([for (final w in works) if (seen.add(w.bookingId)) w.culture]);
}

List<(String, String, int)> _options(Iterable<String> values) {
  final count = <String, int>{};
  final label = <String, String>{};
  for (final v in values) {
    final k = intelEventKey(v);
    if (k.isEmpty) continue;
    count[k] = (count[k] ?? 0) + 1;
    label.putIfAbsent(k, () => v.trim().replaceAll(RegExp(r'\s+'), ' '));
  }
  final keys = count.keys.toList()..sort((a, b) => count[b] != count[a] ? count[b]!.compareTo(count[a]!) : a.compareTo(b));
  return [for (final k in keys) (k, label[k]!, count[k]!)];
}
