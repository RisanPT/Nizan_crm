// Booking intelligence (backend /api/booking-intel, services/bookingIntel.js) — 2026-12-02.
// Each day × region: planned / booked / free artist slots, open dated leads, the level (Quiet … Overflow); dead slots; the
// "Leads for open dates" worklist; settings.

String _s(Object? v) => v == null ? '' : v.toString();
int _i(Object? v) => v is num ? v.toInt() : int.tryParse(_s(v)) ?? 0;
double _d(Object? v) => v is num ? v.toDouble() : double.tryParse(_s(v)) ?? 0;
bool _b(Object? v) => v == true;
List<Map<String, dynamic>> _maps(Object? v) => [for (final x in (v as List? ?? const [])) if (x is Map) x.cast<String, dynamic>()];
DateTime? _date(Object? v) => v == null ? null : DateTime.tryParse(_s(v))?.toLocal();

/// A day's level: how full its artist slots are.
enum DayLevel {
  closed('Closed'),
  quiet('Quiet'),
  open('Open'),
  filling('Filling'),
  lastSlots('Last slots'),
  full('Full'),
  overflow('Overflow'),
  noDate('No date');

  const DayLevel(this.label);
  final String label;

  static DayLevel of(String s) => switch (s) {
        'quiet' => quiet,
        'open' => open,
        'filling' => filling,
        'last_slots' => lastSlots,
        'full' => full,
        'overflow' => overflow,
        'closed' => closed,
        _ => noDate,
      };

  /// Days with no free slot (only a waitlist or another date helps).
  bool get isFull => this == full || this == overflow || this == closed;
}

/// Planned / booked / free artist slots of a half, a day or a region.
class SlotCell {
  const SlotCell({this.planned = 0, this.booked = 0, this.free = 0, this.over = 0});
  final int planned, booked, free, over;
  factory SlotCell.fromJson(Object? v) {
    final j = v is Map ? v.cast<String, dynamic>() : const <String, dynamic>{};
    return SlotCell(planned: _i(j['planned']), booked: _i(j['booked']), free: _i(j['free']), over: _i(j['over']));
  }
}

/// One region on one day (or all regions together).
class RegionDay {
  const RegionDay({
    this.regionId = '',
    this.regionName = '',
    this.morning = const SlotCell(),
    this.evening = const SlotCell(),
    this.total = const SlotCell(),
    this.level = DayLevel.closed,
    this.leads = 0,
    this.weighted = 0,
    this.expected = 0,
    this.lastYear = 0,
  });
  final String regionId, regionName;
  final SlotCell morning, evening, total;
  final DayLevel level;
  final int leads, lastYear;
  final double weighted, expected;

  factory RegionDay.fromJson(Map<String, dynamic> j) => RegionDay(
        regionId: _s(j['regionId']),
        regionName: _s(j['regionName']),
        morning: SlotCell.fromJson(j['morning']),
        evening: SlotCell.fromJson(j['evening']),
        total: SlotCell.fromJson(j['total']),
        level: DayLevel.of(_s(j['level'])),
        leads: _i(j['leads']),
        weighted: _d(j['weighted']),
        expected: _d(j['expected']),
        lastYear: _i(j['lastYear']),
      );
}

/// A team's day: its morning and evening slots.
class TeamDay {
  const TeamDay({required this.id, required this.name, this.regionName = '', this.leave, this.morningOf = 0, this.morningFree = 0, this.eveningOf = 0, this.eveningFree = 0});
  final String id, name, regionName;
  final String? leave;
  final int morningOf, morningFree, eveningOf, eveningFree;
  factory TeamDay.fromJson(Map<String, dynamic> j) {
    final m = (j['morning'] as Map? ?? const {}).cast<String, dynamic>();
    final e = (j['evening'] as Map? ?? const {}).cast<String, dynamic>();
    return TeamDay(
      id: _s(j['id']),
      name: _s(j['name']),
      regionName: _s(j['regionName']),
      leave: j['leave'] == null ? null : _s(j['leave']),
      morningOf: _i(m['of']),
      morningFree: _i(m['free']),
      eveningOf: _i(e['of']),
      eveningFree: _i(e['free']),
    );
  }
}

class IntelDay {
  const IntelDay({
    required this.day,
    this.daysOut = 0,
    this.window = '',
    this.blocked = false,
    this.auspicious = '',
    this.trials = 0,
    this.outsourced = 0,
    this.holds = 0,
    required this.all,
    this.regions = const [],
    this.teams = const [],
  });
  final String day, window, auspicious;
  final int daysOut, trials, outsourced, holds;
  final bool blocked;
  final RegionDay all;
  final List<RegionDay> regions;
  final List<TeamDay> teams;

  DateTime get date => DateTime.parse(day);

  /// The region's row ([kUnknownRegion] = the places with no region), or all regions together when [regionId] is empty / not there.
  RegionDay rowFor(String regionId) {
    if (regionId.isEmpty) return all;
    final want = regionId == kUnknownRegion ? '' : regionId;
    return regions.firstWhere((r) => r.regionId == want, orElse: () => all);
  }

  factory IntelDay.fromJson(Map<String, dynamic> j) => IntelDay(
        day: _s(j['day']),
        daysOut: _i(j['daysOut']),
        window: _s(j['window']),
        blocked: _b(j['blocked']),
        auspicious: j['auspicious'] is Map ? _s((j['auspicious'] as Map)['name']) : '',
        trials: _i(j['trials']),
        outsourced: _i(j['outsourced']),
        holds: _i(j['holds']),
        all: RegionDay.fromJson((j['all'] as Map? ?? const {}).cast<String, dynamic>()),
        regions: [for (final r in _maps(j['regions'])) RegionDay.fromJson(r)],
        teams: [for (final t in _maps(j['teams'])) TeamDay.fromJson(t)],
      );
}

/// The region filter's value for places with no region. "All regions" is the empty value, so the two never clash.
const kUnknownRegion = 'none';

class IntelRegion {
  const IntelRegion({required this.id, required this.name});
  final String id, name;
  String get label => id.isEmpty ? 'Region not known' : (name.isEmpty ? 'Region' : name);

  /// The value a region filter uses: the id, or [kUnknownRegion] for places with no region.
  String get key => id.isEmpty ? kUnknownRegion : id;
}

/// The regions for a filter menu: one entry per region (no repeats), never clashing with "All regions" ('').
List<IntelRegion> regionChoices(Iterable<IntelRegion> regions) {
  final seen = <String>{};
  return [for (final r in regions) if (seen.add(r.key)) r];
}

class IntelGrid {
  const IntelGrid({this.from = '', this.to = '', this.today = '', this.regions = const [], this.days = const []});
  final String from, to, today;
  final List<IntelRegion> regions;
  final List<IntelDay> days;
  factory IntelGrid.fromJson(Map<String, dynamic> j) => IntelGrid(
        from: _s(j['from']),
        to: _s(j['to']),
        today: _s(j['today']),
        regions: [for (final r in _maps(j['regions'])) IntelRegion(id: _s(r['id']), name: _s(r['name']))],
        days: [for (final d in _maps(j['days'])) IntelDay.fromJson(d)],
      );
}

/// The level of one date for a lead's date chip.
class DayStatus {
  const DayStatus({required this.day, this.level = DayLevel.noDate, this.free = 0, this.planned = 0, this.regionName = '', this.regionKnown = false, this.daysOut = 0, this.auspicious = '', this.alternatives = const []});
  final String day, regionName, auspicious;
  final DayLevel level;
  final int free, planned, daysOut;
  final bool regionKnown;
  final List<({String day, DayLevel level, int free})> alternatives;

  factory DayStatus.fromJson(Map<String, dynamic> j) => DayStatus(
        day: _s(j['day']),
        level: DayLevel.of(_s(j['level'])),
        free: _i(j['free']),
        planned: _i(j['planned']),
        regionName: _s(j['regionName']),
        regionKnown: _b(j['regionKnown']),
        daysOut: _i(j['daysOut']),
        auspicious: j['auspicious'] is Map ? _s((j['auspicious'] as Map)['name']) : '',
        alternatives: [for (final a in _maps(j['alternatives'])) (day: _s(a['day']), level: DayLevel.of(_s(a['level'])), free: _i(a['free']))],
      );
}

/// A query for the date chip: the date and where (any of region, district, pincode).
typedef DayStatusQuery = ({String day, String regionId, String districtId, String pincode});
String dayStatusKey(DayStatusQuery q) => '${q.day}|${q.regionId}|${q.districtId}|${q.pincode}';

enum DeadKind {
  lateFreed('Slot freed late'),
  quietDay('Quiet day'),
  teamSlot('Empty team slot');

  const DeadKind(this.label);
  final String label;
  static DeadKind of(String s) => switch (s) { 'late_freed' => lateFreed, 'quiet_day' => quietDay, _ => teamSlot };
  String get api => switch (this) { lateFreed => 'late_freed', quietDay => 'quiet_day', teamSlot => 'team_slot' };
}

class DeadSlotNote {
  const DeadSlotNote({this.at, this.byName = '', this.action = '', this.text = ''});
  final DateTime? at;
  final String byName, action, text;
}

class DeadSlotItem {
  const DeadSlotItem({
    required this.id,
    required this.kind,
    required this.day,
    this.half = '',
    this.daysOut = 0,
    this.window = '',
    this.hot = false,
    this.regionId = '',
    this.regionName = '',
    this.teamName = '',
    this.free = 0,
    this.planned = 0,
    this.status = 'open',
    this.waitlisted = 0,
    this.notes = const [],
    this.atRisk = 0,
    this.leadCount = 0,
    this.anyRegion = false,
    this.leads = const [],
  });
  final String id, day, half, window, regionId, regionName, teamName, status;
  final DeadKind kind;
  final int daysOut, free, planned, waitlisted;
  final bool hot;
  final List<DeadSlotNote> notes;

  /// The money its free slots stand for (free × what one slot is worth); 0 once settled.
  final double atRisk;

  /// How many open leads want this date (±3 days) in its region; [leads] = the first five, for those who may act on them.
  final int leadCount;
  final List<SlotLead> leads;

  /// The slot's region is not known, so leads of every region were matched.
  final bool anyRegion;

  bool get isActive => status == 'open' || status == 'offered';

  factory DeadSlotItem.fromJson(Map<String, dynamic> j) => DeadSlotItem(
        id: _s(j['id']),
        kind: DeadKind.of(_s(j['kind'])),
        day: _s(j['day']),
        half: _s(j['half']),
        daysOut: _i(j['daysOut']),
        window: _s(j['window']),
        hot: _b(j['hot']),
        regionId: _s(j['regionId']),
        regionName: _s(j['regionName']),
        teamName: _s(j['teamName']),
        free: _i(j['free']),
        planned: _i(j['planned']),
        status: _s(j['status']).isEmpty ? 'open' : _s(j['status']),
        waitlisted: _i(j['waitlisted']),
        notes: [for (final n in _maps(j['notes'])) DeadSlotNote(at: _date(n['at']), byName: _s(n['byName']), action: _s(n['action']), text: _s(n['text']))],
        atRisk: _d(j['atRisk']),
        leadCount: _i(j['leadCount']),
        anyRegion: _b(j['anyRegion']),
        leads: [for (final l in _maps(j['leads'])) SlotLead.fromJson(l)],
      );
}

/// A lead who could fill a dead slot: her event within 3 days of it ([daysAway] = her day − the slot's day).
class SlotLead {
  const SlotLead({required this.leadId, this.name = '', this.phone = '', this.whatsapp = '', this.priority = '', this.day = '', this.daysAway = 0, this.offerable = true, this.lastOfferedAt});
  final String leadId, name, phone, whatsapp, priority, day;
  final int daysAway;
  final bool offerable;
  final DateTime? lastOfferedAt;
  factory SlotLead.fromJson(Map<String, dynamic> j) => SlotLead(
        leadId: _s(j['leadId']),
        name: _s(j['name']),
        phone: _s(j['phone']),
        whatsapp: _s(j['whatsapp']),
        priority: _s(j['priority']),
        day: _s(j['day']),
        daysAway: _i(j['daysAway']),
        offerable: j['offerable'] != false,
        lastOfferedAt: _date(j['lastOfferedAt']),
      );
}

/// What one artist slot is worth: the average value of one work over the last 180 days ([learned]), or the fallback.
class SlotValue {
  const SlotValue({this.value = 0, this.from = 0, this.learned = false});
  final double value;
  final int from;
  final bool learned;
  factory SlotValue.fromJson(Object? v) {
    final j = v is Map ? v.cast<String, dynamic>() : const <String, dynamic>{};
    return SlotValue(value: _d(j['value']), from: _i(j['from']), learned: _b(j['learned']));
  }
}

class DeadSlotList {
  const DeadSlotList({this.sweptAt, this.items = const [], this.counts = const {}, this.slotValue = const SlotValue(), this.atRiskTotal = 0, this.regions = const []});
  final DateTime? sweptAt;
  final List<DeadSlotItem> items;
  final Map<DeadKind, int> counts;
  final SlotValue slotValue;
  final double atRiskTotal;

  /// The regions the slots are in: (id, name); '' = region not known.
  final List<(String, String)> regions;
  factory DeadSlotList.fromJson(Map<String, dynamic> j) {
    final c = (j['counts'] as Map? ?? const {}).cast<String, dynamic>();
    return DeadSlotList(
      sweptAt: _date(j['sweptAt']),
      items: [for (final i in _maps(j['items'])) DeadSlotItem.fromJson(i)],
      counts: {for (final k in DeadKind.values) k: _i(c[k.api])},
      slotValue: SlotValue.fromJson(j['slotValue']),
      atRiskTotal: _d(j['atRiskTotal']),
      regions: [for (final r in _maps(j['regions'])) (_s(r['id']), _s(r['name']))],
    );
  }
}

/// This month's dead slots so far: found, filled (booked), filler work, expired, and the fill rate (null while none is settled).
class MonthResults {
  const MonthResults({this.found = 0, this.filled = 0, this.filler = 0, this.expired = 0, this.fillRate});
  final int found, filled, filler, expired;
  final double? fillRate;
  factory MonthResults.fromJson(Object? v) {
    final j = v is Map ? v.cast<String, dynamic>() : const <String, dynamic>{};
    return MonthResults(found: _i(j['found']), filled: _i(j['filled']), filler: _i(j['filler']), expired: _i(j['expired']), fillRate: j['fillRate'] == null ? null : _d(j['fillRate']));
  }
}

/// The Today board: what to do now, in order, and the money at risk.
class TodayBoard {
  const TodayBoard({
    this.today = '',
    this.slotValue = const SlotValue(),
    this.atRisk7 = 0,
    this.atRisk30 = 0,
    this.openSlots = 0,
    this.lateFreed = const [],
    this.soon = const [],
    this.hotLastSlots = const [],
    this.waitlistReady = const [],
    this.month = const MonthResults(),
  });
  final String today;
  final SlotValue slotValue;
  final double atRisk7, atRisk30;
  final int openSlots;
  final List<DeadSlotItem> lateFreed, soon;
  final List<OpenDateLead> hotLastSlots, waitlistReady;
  final MonthResults month;

  bool get isEmpty => lateFreed.isEmpty && soon.isEmpty && hotLastSlots.isEmpty && waitlistReady.isEmpty;

  factory TodayBoard.fromJson(Map<String, dynamic> j) {
    final risk = (j['atRisk'] as Map? ?? const {}).cast<String, dynamic>();
    return TodayBoard(
      today: _s(j['today']),
      slotValue: SlotValue.fromJson(j['slotValue']),
      atRisk7: _d(risk['next7']),
      atRisk30: _d(risk['next30']),
      openSlots: _i(j['openSlots']),
      lateFreed: [for (final i in _maps(j['lateFreed'])) DeadSlotItem.fromJson(i)],
      soon: [for (final i in _maps(j['soon'])) DeadSlotItem.fromJson(i)],
      hotLastSlots: [for (final i in _maps(j['hotLastSlots'])) OpenDateLead.fromJson(i)],
      waitlistReady: [for (final i in _maps(j['waitlistReady'])) OpenDateLead.fromJson(i)],
      month: MonthResults.fromJson(j['month']),
    );
  }
}

/// One week of Results (Monday [week]): dead slots found, filled, filler work, expired, still open; the fill rate.
class WeekResult {
  const WeekResult({required this.week, this.found = 0, this.filled = 0, this.filler = 0, this.expired = 0, this.open = 0, this.fillRate});
  final String week;
  final int found, filled, filler, expired, open;
  final double? fillRate;
  factory WeekResult.fromJson(Map<String, dynamic> j) => WeekResult(
        week: _s(j['week']),
        found: _i(j['found']),
        filled: _i(j['filled']),
        filler: _i(j['filler']),
        expired: _i(j['expired']),
        open: _i(j['open']),
        fillRate: j['fillRate'] == null ? null : _d(j['fillRate']),
      );
}

class IntelResults {
  const IntelResults({this.from = '', this.to = '', this.weeks = const [], this.totals = const WeekResult(week: ''), this.slotValue = const SlotValue(), this.atRiskAhead = 0, this.topOfferers = const []});
  final String from, to;
  final List<WeekResult> weeks;
  final WeekResult totals;
  final SlotValue slotValue;
  final double atRiskAhead;

  /// (name, offers made).
  final List<(String, int)> topOfferers;
  factory IntelResults.fromJson(Map<String, dynamic> j) => IntelResults(
        from: _s(j['from']),
        to: _s(j['to']),
        weeks: [for (final w in _maps(j['weeks'])) WeekResult.fromJson(w)],
        totals: WeekResult.fromJson({...(j['totals'] as Map? ?? const {}).cast<String, dynamic>(), 'week': ''}),
        slotValue: SlotValue.fromJson(j['slotValue']),
        atRiskAhead: _d(j['atRiskAhead']),
        topOfferers: [for (final o in _maps(j['topOfferers'])) (_s(o['name']), _i(o['count']))],
      );
}

/// What makes the numbers wrong: artist teams with no region, regions with booked works but no team.
class IntelHealth {
  const IntelHealth({this.teams = 0, this.teamsNoRegion = const [], this.regionsWithoutTeams = const []});
  final int teams;

  /// (id, name).
  final List<(String, String)> teamsNoRegion;

  /// (id, name, works in the next 30 days).
  final List<(String, String, int)> regionsWithoutTeams;

  bool get ok => teamsNoRegion.isEmpty && regionsWithoutTeams.isEmpty;

  factory IntelHealth.fromJson(Map<String, dynamic> j) => IntelHealth(
        teams: _i(j['teams']),
        teamsNoRegion: [for (final t in _maps(j['teamsNoRegion'])) (_s(t['id']), _s(t['name']))],
        regionsWithoutTeams: [for (final r in _maps(j['regionsWithoutTeams'])) (_s(r['id']), _s(r['name']), _i(r['works']))],
      );
}

/// A row of the "Leads for open dates" worklist.
class OpenDateLead {
  const OpenDateLead({
    required this.leadId,
    required this.name,
    this.phone = '',
    this.whatsapp = '',
    this.priority = '',
    this.status = '',
    required this.day,
    this.daysOut = 0,
    this.window = '',
    this.level = DayLevel.noDate,
    this.free = 0,
    this.planned = 0,
    this.auspicious = '',
    this.regionName = '',
    this.regionKnown = false,
    this.lateFreed = false,
    this.assignedToName = '',
    this.lastOfferedAt,
    this.offerCount = 0,
    this.offerable = true,
    this.waitlisted = const [],
  });
  final String leadId, name, phone, whatsapp, priority, status, day, window, auspicious, regionName, assignedToName;
  final int daysOut, free, planned, offerCount;
  final DayLevel level;
  final bool regionKnown, lateFreed, offerable;
  final DateTime? lastOfferedAt;
  final List<String> waitlisted;

  factory OpenDateLead.fromJson(Map<String, dynamic> j) => OpenDateLead(
        leadId: _s(j['leadId']),
        name: _s(j['name']),
        phone: _s(j['phone']),
        whatsapp: _s(j['whatsapp']),
        priority: _s(j['priority']),
        status: _s(j['status']),
        day: _s(j['day']),
        daysOut: _i(j['daysOut']),
        window: _s(j['window']),
        level: DayLevel.of(_s(j['level'])),
        free: _i(j['free']),
        planned: _i(j['planned']),
        auspicious: _s(j['auspicious']),
        regionName: _s(j['regionName']),
        regionKnown: _b(j['regionKnown']),
        lateFreed: _b(j['lateFreed']),
        assignedToName: _s(j['assignedToName']),
        lastOfferedAt: _date(j['lastOfferedAt']),
        offerCount: _i(j['offerCount']),
        offerable: j['offerable'] != false,
        waitlisted: [for (final w in (j['waitlisted'] as List? ?? const [])) _s(w)],
      );
}

class OpenDateLeads {
  const OpenDateLeads({this.total = 0, this.items = const []});
  final int total;
  final List<OpenDateLead> items;
  factory OpenDateLeads.fromJson(Map<String, dynamic> j) => OpenDateLeads(total: _i(j['total']), items: [for (final i in _maps(j['items'])) OpenDateLead.fromJson(i)]);
}

class IntelSettings {
  const IntelSettings({required this.values, this.learnedRates = const {}, this.learnedFrom = const {}, this.sweptAt, this.canEdit = false, this.updatedByName = ''});
  final Map<String, dynamic> values;
  final Map<String, double> learnedRates;
  final Map<String, int> learnedFrom;
  final DateTime? sweptAt;
  final bool canEdit;
  final String updatedByName;

  num n(String key) => (values[key] as num?) ?? 0;
  bool flag(String key) => values[key] == true;
  Map<String, double> get rates => {for (final e in ((values['rates'] as Map?) ?? const {}).entries) _s(e.key): _d(e.value)};

  factory IntelSettings.fromJson(Map<String, dynamic> j) => IntelSettings(
        values: j,
        learnedRates: {for (final e in ((j['learnedRates'] as Map?) ?? const {}).entries) _s(e.key): _d(e.value)},
        learnedFrom: {for (final e in ((j['learnedFrom'] as Map?) ?? const {}).entries) _s(e.key): _i(e.value)},
        sweptAt: _date(j['sweptAt']),
        canEdit: _b(j['canEdit']),
        updatedByName: _s(j['updatedByName']),
      );
}

class AuspiciousDayItem {
  const AuspiciousDayItem({required this.day, this.name = '', this.note = ''});
  final String day, name, note;
}

class ShadowRow {
  const ShadowRow({required this.day, this.oldFree = 0, this.oldPlanned = 0, this.oldBooked = 0, this.newFree = 0, this.newPlanned = 0, this.newBooked = 0, this.differs = false});
  final String day;
  final int oldFree, oldPlanned, oldBooked, newFree, newPlanned, newBooked;
  final bool differs;
}
