import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

// The CRM report's "Other points" (2026-12-14) — backend services/brideRecord.js, services/calendarMarks.js, services/calendarExport.js:
//  1. the bride record on her booking (Instagram, outfit / ornaments links, review and photo status, her team, each team or outsource);
//  2. her team on the client card, list row and calendar entry;
//  3. the clash check HR sees before approving a leave;
//  5. the calendar's shoots and approved leave, and the calendar as a PDF / Excel file.

String _s(Object? v) => v == null ? '' : '$v';
List<Map<String, dynamic>> _list(Object? v) => [for (final e in (v as List? ?? const [])) (e as Map).cast<String, dynamic>()];

/// "2026-12-18" → that day (local midnight); null when it is not a day.
DateTime? dayOf(Object? v) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(_s(v));
  if (m == null) return null;
  return DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
}

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

// ── the bride's team ─────────────────────────────────────────────────────────────────────────────────────────────────────────────────

class TeamPerson {
  const TeamPerson({required this.id, required this.name, this.outsource = false});

  final String id;
  final String name;
  final bool outsource;

  factory TeamPerson.fromJson(Map<String, dynamic> j) =>
      TeamPerson(id: _s(j['id']), name: _s(j['name']), outsource: j['outsource'] == true);

  /// "Rani (outsource)".
  String get label => outsource ? '$name (outsource)' : name;
}

/// The parts of a bride's team, in the order a card shows them.
const kBrideParts = ['trial', 'makeup', 'hair', 'draping'];
const kBridePartLabels = {'trial': 'Trial artist', 'makeup': 'Makeup artist', 'hair': 'Hair stylist', 'draping': 'Saree drapist'};
const _shortLabels = {'trial': 'Trial', 'makeup': 'Makeup', 'hair': 'Hair', 'draping': 'Draping', 'others': 'Also'};

class BrideTeam {
  const BrideTeam({this.parts = const {}, this.set = const []});

  /// trial · makeup · hair · draping · others → the people.
  final Map<String, List<TeamPerson>> parts;

  /// The parts the CRM chose by hand (the rest are guessed from the allocation).
  final List<String> set;

  factory BrideTeam.fromJson(Map<String, dynamic>? j) {
    if (j == null) return const BrideTeam();
    return BrideTeam(
      parts: {
        for (final k in [...kBrideParts, 'others']) k: [for (final p in _list(j[k])) TeamPerson.fromJson(p)],
      },
      set: [for (final s in (j['set'] as List? ?? const [])) _s(s)],
    );
  }

  List<TeamPerson> of(String part) => parts[part] ?? const [];

  bool get isEmpty => parts.values.every((l) => l.isEmpty);

  /// "Trial Asha · Makeup Riya · Hair Sana (outsource)" — the same line the server writes; '' when nobody is known.
  String get line => [
    for (final k in [...kBrideParts, 'others'])
      if (of(k).isNotEmpty) '${_shortLabels[k]} ${of(k).map((p) => p.label).join(', ')}',
  ].join(' · ');
}

// ── 1. the bride record ──────────────────────────────────────────────────────────────────────────────────────────────────────────────

class BrideStatus {
  const BrideStatus({required this.state, required this.label, this.stars});

  /// review: none · waiting · expired · given — photos: not_due · pending · received.
  final String state;
  final String label;
  final int? stars;

  factory BrideStatus.fromJson(Map<String, dynamic>? j) =>
      BrideStatus(state: _s(j?['state']), label: _s(j?['label']), stars: (j?['stars'] as num?)?.toInt());
}

class BrideRecord {
  const BrideRecord({
    required this.bookingId,
    this.bookingNumber = '',
    this.bride = '',
    this.instagramId = '',
    this.outfitLink = '',
    this.ornamentsLink = '',
    this.review = const BrideStatus(state: 'none', label: 'Not asked yet'),
    this.photos = const BrideStatus(state: 'not_due', label: 'Not due yet'),
    this.team = const BrideTeam(),
    this.choices = const [],
    this.canEdit = false,
  });

  final String bookingId;
  final String bookingNumber;
  final String bride;
  final String instagramId;
  final String outfitLink;
  final String ornamentsLink;
  final BrideStatus review;
  final BrideStatus photos;
  final BrideTeam team;

  /// Everyone on the booking — who may be named for a part.
  final List<TeamPerson> choices;
  final bool canEdit;

  factory BrideRecord.fromJson(Map<String, dynamic> j) => BrideRecord(
    bookingId: _s(j['bookingId']),
    bookingNumber: _s(j['bookingNumber']),
    bride: _s(j['bride']),
    instagramId: _s(j['instagramId']),
    outfitLink: _s(j['outfitLink']),
    ornamentsLink: _s(j['ornamentsLink']),
    review: BrideStatus.fromJson((j['review'] as Map?)?.cast<String, dynamic>()),
    photos: BrideStatus.fromJson((j['photos'] as Map?)?.cast<String, dynamic>()),
    team: BrideTeam.fromJson((j['team'] as Map?)?.cast<String, dynamic>()),
    choices: [for (final p in _list(j['choices'])) TeamPerson.fromJson(p)],
    canEdit: j['canEdit'] == true,
  );
}

// ── 5. the calendar's shoots and leave ───────────────────────────────────────────────────────────────────────────────────────────────

/// A Marketing shoot's makeup booking, as its shoot carries it on the calendar (it is not a work of its own there): the makeup time, the
/// packages, and whether the Artist Head has given it artists yet (they are on the shoot's crew).
class CalendarShootMakeup {
  const CalendarShootMakeup({required this.bookingId, this.bookingNumber = '', this.time = '', this.service = '', this.needsArtists = false});

  final String bookingId;
  final String bookingNumber;
  final String time;
  final String service;
  final bool needsArtists;

  static CalendarShootMakeup? fromJson(Object? raw) {
    if (raw is! Map || _s(raw['bookingId']).isEmpty) return null;
    final j = raw.cast<String, dynamic>();
    return CalendarShootMakeup(
      bookingId: _s(j['bookingId']),
      bookingNumber: _s(j['bookingNumber']),
      time: _s(j['time']),
      service: _s(j['service']),
      needsArtists: j['needsArtists'] == true,
    );
  }

  /// "Makeup 09:00 – 11:00 · Airbrush"
  String get line => ['Makeup', if (time.isNotEmpty) time].join(' ') + (service.isNotEmpty ? ' · $service' : '');
}

class CalendarShoot {
  const CalendarShoot({
    required this.id,
    required this.date,
    this.title = '',
    this.shootType = '',
    this.status = '',
    this.time = '',
    this.place = '',
    this.crew = const [],
    this.makeup,
  });

  final String id;
  final DateTime date;
  final String title;
  final String shootType;
  final String status;
  final String time;
  final String place;
  final List<({String employeeId, String name, String role})> crew;

  /// A Marketing shoot's makeup booking (null: no makeup booked).
  final CalendarShootMakeup? makeup;

  factory CalendarShoot.fromJson(Map<String, dynamic> j) => CalendarShoot(
    id: _s(j['id']),
    date: dayOf(j['date']) ?? DateTime(1970),
    title: _s(j['title']),
    shootType: _s(j['shootType']),
    status: _s(j['status']),
    time: _s(j['time']),
    place: _s(j['place']),
    crew: [for (final c in _list(j['crew'])) (employeeId: _s(c['employeeId']), name: _s(c['name']), role: _s(c['role']))],
    makeup: CalendarShootMakeup.fromJson(j['makeup']),
  );

  String get crewNames => crew.map((c) => c.name).where((n) => n.isNotEmpty).join(', ');
}

class CalendarLeave {
  const CalendarLeave({
    required this.id,
    required this.employeeId,
    required this.name,
    required this.from,
    required this.to,
    this.role = '',
    this.halfDay = '',
    this.leaveType = '',
    this.reason = '',
  });

  final String id;
  final String employeeId;
  final String name;
  final DateTime from;
  final DateTime to;
  final String role;

  /// '' (a full day) · first · second.
  final String halfDay;

  /// Only HR and management are told the type and reason.
  final String leaveType;
  final String reason;

  factory CalendarLeave.fromJson(Map<String, dynamic> j) {
    final from = dayOf(j['from']) ?? DateTime(1970);
    return CalendarLeave(
      id: _s(j['id']),
      employeeId: _s(j['employeeId']),
      name: _s(j['name']),
      from: from,
      to: dayOf(j['to']) ?? from,
      role: _s(j['role']),
      halfDay: _s(j['halfDay']),
      leaveType: _s(j['leaveType']),
      reason: _s(j['reason']),
    );
  }

  bool covers(DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    return !d.isBefore(from) && !d.isAfter(to);
  }

  String get dayPart => halfDay == 'first' ? 'First half' : (halfDay == 'second' ? 'Second half' : 'Full day');
}

class CalendarMarks {
  const CalendarMarks({this.shoots = const [], this.leave = const [], this.teams = const {}, this.seesWhy = false});

  final List<CalendarShoot> shoots;
  final List<CalendarLeave> leave;

  /// bookingId → her team.
  final Map<String, BrideTeam> teams;
  final bool seesWhy;

  factory CalendarMarks.fromJson(Map<String, dynamic> j) => CalendarMarks(
    shoots: [for (final s in _list(j['shoots'])) CalendarShoot.fromJson(s)],
    leave: [for (final l in _list(j['leave'])) CalendarLeave.fromJson(l)],
    teams: {
      for (final e in ((j['teams'] as Map?) ?? const {}).entries) _s(e.key): BrideTeam.fromJson((e.value as Map?)?.cast<String, dynamic>()),
    },
    seesWhy: j['seesWhy'] == true,
  );
}

// ── 3. a leave's clashes ─────────────────────────────────────────────────────────────────────────────────────────────────────────────

class LeaveClash {
  const LeaveClash({required this.kind, required this.day, required this.title, this.sub = ''});

  /// work · trial · shoot
  final String kind;
  final DateTime day;
  final String title;
  final String sub;
}

class LeaveClashes {
  const LeaveClashes({this.name = '', this.items = const []});

  final String name;
  final List<LeaveClash> items;

  bool get isEmpty => items.isEmpty;

  factory LeaveClashes.fromJson(Map<String, dynamic> j) {
    final items = <LeaveClash>[
      for (final w in _list(j['works']))
        LeaveClash(kind: 'work', day: dayOf(w['day']) ?? DateTime(1970), title: _s(w['client']), sub: _s(w['bookingNumber'])),
      for (final t in _list(j['trials']))
        LeaveClash(
          kind: 'trial',
          day: dayOf(t['day']) ?? DateTime(1970),
          title: _s(t['client']),
          sub: [_s(t['trialNumber']), _s(t['time'])].where((s) => s.isNotEmpty).join(' · '),
        ),
      for (final s in _list(j['shoots']))
        LeaveClash(kind: 'shoot', day: dayOf(s['day']) ?? DateTime(1970), title: _s(s['title']), sub: _s(s['shootType'])),
    ]..sort((a, b) => a.day.compareTo(b.day));
    return LeaveClashes(name: _s(j['name']), items: items);
  }
}

// ── the service ──────────────────────────────────────────────────────────────────────────────────────────────────────────────────────

/// What the calendar export holds.
const kCalendarTypes = ['works', 'trials', 'shoots', 'leave'];
const kCalendarTypeLabels = {'works': 'Works', 'trials': 'Trials', 'shoots': 'Shoots', 'leave': 'Leave'};

class BrideCalendarService {
  BrideCalendarService(this._dio);

  final Dio _dio;

  Map<String, dynamic> _body(Response res) => (res.data as Map).cast<String, dynamic>();

  Future<BrideRecord> brideRecord(String bookingId) async {
    try {
      return BrideRecord.fromJson(_body(await _dio.get('/bride-record/$bookingId')));
    } catch (e) {
      throw AppException(e, action: 'load the bride record');
    }
  }

  /// [body]: instagramId · outfitLink · ornamentsLink · parts {makeup | hair | draping: [ids] | null}; keys left out are not changed.
  Future<BrideRecord> saveBrideRecord(String bookingId, Map<String, dynamic> body) async {
    try {
      return BrideRecord.fromJson(_body(await _dio.put('/bride-record/$bookingId', data: body)));
    } catch (e) {
      throw AppException(e, action: 'save the bride record');
    }
  }

  Future<CalendarMarks> marks(DateTime from, DateTime to) async {
    try {
      return CalendarMarks.fromJson(_body(await _dio.get('/calendar-marks', queryParameters: {'from': dayKey(from), 'to': dayKey(to)})));
    } catch (e) {
      throw AppException(e, action: 'load shoots and leave');
    }
  }

  Future<LeaveClashes> leaveClashes(String leaveId) async {
    try {
      return LeaveClashes.fromJson(_body(await _dio.get('/calendar-marks/leave-clashes/$leaveId')));
    } catch (e) {
      throw AppException(e, action: 'check the leave days');
    }
  }

  /// The calendar as a file → (file name, bytes). [types] ⊆ [kCalendarTypes] (all of them = "all"); [artist] = the calendar's staff filter.
  Future<(String, List<int>)> export({
    required DateTime from,
    required DateTime to,
    required List<String> types,
    required String artist,
    required String format,
  }) async {
    try {
      final res = await _dio.get<List<int>>(
        '/calendar-marks/export',
        queryParameters: {
          'from': dayKey(from),
          'to': dayKey(to),
          'types': types.length == kCalendarTypes.length ? 'all' : types.join(','),
          'artist': artist,
          'format': format,
        },
        options: Options(responseType: ResponseType.bytes, receiveTimeout: const Duration(minutes: 2)),
      );
      final m = RegExp(r'filename="?([^";]+)"?').firstMatch(res.headers.value('content-disposition') ?? '');
      return (m?.group(1) ?? 'Calendar.$format', res.data ?? const <int>[]);
    } catch (e) {
      throw AppException(e, action: 'export the calendar');
    }
  }
}

final brideCalendarServiceProvider = Provider<BrideCalendarService>((ref) => BrideCalendarService(ref.watch(dioProvider)));

final brideRecordProvider = FutureProvider.autoDispose.family<BrideRecord, String>(
  (ref, bookingId) => ref.watch(brideCalendarServiceProvider).brideRecord(bookingId),
);

/// The calendar's shoots, approved leave and work teams for [range] (at most two months).
final calendarMarksProvider = FutureProvider.autoDispose.family<CalendarMarks, ({DateTime from, DateTime to})>(
  (ref, range) => ref.watch(brideCalendarServiceProvider).marks(range.from, range.to),
);
