import 'package:intl/intl.dart';

// LEAVE COVER — backend /api/leave-cover and /api/leave/emergency (services/leaveCover.js). An artist's leave that falls on her works
// opens one "cover case" per work; the Artist Head / CRM put someone else on it. An EMERGENCY leave (today or tomorrow) does it at once.

String _s(Object? v) => v == null ? '' : '$v';
int _i(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
bool _b(Object? v) => v == true;
double _d(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
List<Map<String, dynamic>> _l(Object? v) => [for (final x in (v as List? ?? const [])) if (x is Map) x.cast<String, dynamic>()];
Map<String, dynamic> _m(Object? v) => v is Map ? v.cast<String, dynamic>() : const <String, dynamic>{};
List<String> _ls(Object? v) => [for (final x in (v as List? ?? const [])) _s(x)];

/// 'YYYY-MM-DD' → 'Tue 8 Dec' (or '' when it isn't a day).
String coverDayText(String day) {
  final d = DateTime.tryParse(day);
  return d == null ? '' : DateFormat('EEE d MMM').format(d);
}

/// 'HH:MM' → '9:30 AM' (or '').
String coverTimeText(String hhmm) {
  final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(hhmm);
  if (m == null) return '';
  final h = int.parse(m.group(1)!);
  return '${h % 12 == 0 ? 12 : h % 12}:${m.group(2)} ${h < 12 ? 'AM' : 'PM'}';
}

/// "Today" / "Tomorrow" / "Tue 8 Dec", against [today] ('YYYY-MM-DD').
String coverDayLabel(String day, String today) {
  final t = DateTime.tryParse(today);
  final d = DateTime.tryParse(day);
  if (t == null || d == null) return coverDayText(day);
  final diff = DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(t.year, t.month, t.day)).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Tomorrow';
  return coverDayText(day);
}

/// 'main artist' / 'assistant'.
String coverRoleText(String role) => role == 'lead' ? 'main artist' : 'assistant';

/// One day of a work: when and where.
class CoverDay {
  const CoverDay({required this.day, this.start = '', this.end = '', this.half = 'morning', this.timeSet = true, this.place = ''});
  final String day, start, end, half, place;
  final bool timeSet;
  factory CoverDay.fromJson(Map<String, dynamic> j) => CoverDay(day: _s(j['day']), start: _s(j['start']), end: _s(j['end']), half: _s(j['half']).isEmpty ? 'morning' : _s(j['half']), timeSet: j['timeSet'] != false, place: _s(j['place']));

  /// "Tue 8 Dec · 9:00 AM – 11:00 AM" (no time when none is set).
  String get text => [coverDayText(day), if (timeSet && start.isNotEmpty) '${coverTimeText(start)} – ${coverTimeText(end)}'].where((x) => x.isNotEmpty).join(' · ');
}

/// A work an artist's leave takes her off (the emergency preview).
class CoverWork {
  const CoverWork({required this.bookingId, required this.bookingNumber, this.customerName = '', this.label = '', this.role = 'lead', this.days = const [], this.otherDays = const []});
  final String bookingId, bookingNumber, customerName, label, role;
  final List<CoverDay> days;
  final List<String> otherDays;
  factory CoverWork.fromJson(Map<String, dynamic> j) => CoverWork(
        bookingId: _s(j['bookingId']),
        bookingNumber: _s(j['bookingNumber']),
        customerName: _s(j['customerName']),
        label: _s(j['label']),
        role: _s(j['role']).isEmpty ? 'lead' : _s(j['role']),
        days: [for (final d in _l(j['days'])) CoverDay.fromJson(d)],
        otherDays: _ls(j['otherDays']),
      );
}

/// A work that needs another artist.
class CoverCase {
  const CoverCase({
    required this.id,
    required this.bookingId,
    required this.bookingNumber,
    this.customerName = '',
    this.label = '',
    this.role = 'lead',
    this.employeeId = '',
    this.employeeName = '',
    this.emergency = false,
    this.leaveReason = '',
    this.leaveFrom = '',
    this.leaveTo = '',
    this.halfDay = 'none',
    this.days = const [],
    this.otherDays = const [],
    this.firstDay = '',
    this.status = 'open',
    this.outcome = '',
    this.coverName = '',
    this.closeNote = '',
    this.decidedByName = '',
    this.openedByName = '',
    this.urgent = false,
    this.missed = false,
    this.clientPhone = '',
    this.clientToldAt,
    this.clientToldByName = '',
    this.fleet = const CoverFleet(),
  });
  final String id, bookingId, bookingNumber, customerName, label, role, employeeId, employeeName, leaveReason, leaveFrom, leaveTo, halfDay, firstDay, status, outcome, coverName, closeNote, decidedByName, openedByName;
  final bool emergency, urgent, missed;
  final List<CoverDay> days;
  final List<String> otherDays;
  final String clientPhone, clientToldByName;
  final DateTime? clientToldAt;
  final CoverFleet fleet;
  bool get isOpen => status == 'open';
  bool get isCovered => status == 'covered';
  bool get clientTold => clientToldAt != null;

  /// The new artist on a covered work (from the Find-cover pick or a change on Manage Booking).
  bool get canTellClient => isCovered && coverName.isNotEmpty && !missed;

  factory CoverCase.fromJson(Map<String, dynamic> j) => CoverCase(
        id: _s(j['id']),
        bookingId: _s(j['bookingId']),
        bookingNumber: _s(j['bookingNumber']),
        customerName: _s(j['customerName']),
        label: _s(j['label']),
        role: _s(j['role']).isEmpty ? 'lead' : _s(j['role']),
        employeeId: _s(j['employeeId']),
        employeeName: _s(j['employeeName']),
        emergency: _b(j['emergency']),
        leaveReason: _s(j['leaveReason']),
        leaveFrom: _s(j['leaveFrom']),
        leaveTo: _s(j['leaveTo']),
        halfDay: _s(j['halfDay']).isEmpty ? 'none' : _s(j['halfDay']),
        days: [for (final d in _l(j['days'])) CoverDay.fromJson(d)],
        otherDays: _ls(j['otherDays']),
        firstDay: _s(j['firstDay']),
        status: _s(j['status']).isEmpty ? 'open' : _s(j['status']),
        outcome: _s(j['outcome']),
        coverName: _s(j['coverName']),
        closeNote: _s(j['closeNote']),
        decidedByName: _s(j['decidedByName']),
        openedByName: _s(j['openedByName']),
        urgent: _b(j['urgent']),
        missed: _b(j['missed']),
        clientPhone: _s(j['clientPhone']),
        clientToldAt: DateTime.tryParse(_s(j['clientToldAt']))?.toLocal(),
        clientToldByName: _s(j['clientToldByName']),
        fleet: CoverFleet.fromJson(_m(j['fleet'])),
      );

  /// The WhatsApp message to the client — the change and the new artist only (never why she is away).
  String clientMessage() {
    final when = [for (final d in days) '${coverDayText(d.day)}${d.timeSet && d.start.isNotEmpty ? ', ${coverTimeText(d.start)}' : ''}'].join(' and ');
    final hello = customerName.trim().isEmpty ? 'Hello' : 'Hello ${customerName.trim()}';
    final what = label.trim().isEmpty ? 'your booking' : 'your ${label.trim()}';
    final as = role == 'lead' ? 'artist' : 'assistant artist';
    return '$hello, this is Team N Makeovers about $what${bookingNumber.isEmpty ? '' : ' (#$bookingNumber)'}${when.isEmpty ? '' : ' on $when'}. '
        'There is a small change in your team: $coverName will be your $as. Everything else stays the same. '
        'Please reply here if you have any questions.';
  }

  /// How it ended, in a few words (the Done list).
  String get outcomeText {
    if (missed) return 'Not covered — the day passed';
    switch (outcome) {
      case 'covered':
        return 'Covered by $coverName${decidedByName.isNotEmpty ? ' · by $decidedByName' : ''}';
      case 'changed_on_booking':
        return coverName.isNotEmpty ? 'Covered by $coverName (changed on the booking)' : closeNote;
      case 'handled':
        return 'Handled: $closeNote${decidedByName.isNotEmpty ? ' · $decidedByName' : ''}';
      case 'leave_cancelled':
        return 'Leave cancelled — no cover needed';
      case 'work_moved':
        return closeNote.isNotEmpty ? closeNote : 'The work moved off her leave days';
      case 'booking_cancelled':
        return closeNote.isNotEmpty ? closeNote : 'The booking was cancelled';
      default:
        return closeNote;
    }
  }
}

/// The trip side of a case: a driver / vehicle on the work (fleet re-checks it when the artist changes).
class CoverFleet {
  const CoverFleet({this.involved = false, this.driverName = '', this.vehicle = '', this.changedAt, this.checkedAt, this.checkedByName = ''});
  final bool involved;
  final String driverName, vehicle, checkedByName;
  final DateTime? changedAt, checkedAt;
  bool get checked => checkedAt != null;

  /// "Rafeek · KL 11 AB 1234 · Innova" (or '').
  String get tripText => [driverName, vehicle].where((x) => x.trim().isNotEmpty).join(' · ');
  factory CoverFleet.fromJson(Map<String, dynamic> j) => CoverFleet(
        involved: _b(j['involved']),
        driverName: _s(j['driverName']),
        vehicle: _s(j['vehicle']),
        changedAt: DateTime.tryParse(_s(j['changedAt']))?.toLocal(),
        checkedAt: DateTime.tryParse(_s(j['checkedAt']))?.toLocal(),
        checkedByName: _s(j['checkedByName']),
      );
}

/// Fleet's re-check list: covered works to re-check (a new artist to pick up) and works still waiting for one.
class CoverFleetList {
  const CoverFleetList({this.cases = const [], this.toCheck = 0, this.waiting = 0});
  final List<CoverCase> cases;
  final int toCheck, waiting;
  int get total => toCheck + waiting;
  factory CoverFleetList.fromJson(Map<String, dynamic> j) {
    final c = _m(j['counts']);
    return CoverFleetList(cases: [for (final x in _l(j['cases'])) CoverCase.fromJson(x)], toCheck: _i(c['toCheck']), waiting: _i(c['waiting']));
  }
}

/// One artist's row in the emergency leave report (and the totals: [name] empty).
class CoverReportRow {
  const CoverReportRow({
    this.employeeId = '',
    this.name = '',
    this.leaves = 0,
    this.days = 0,
    this.lopDays = 0,
    this.payPending = 0,
    this.works = 0,
    this.covered = 0,
    this.handled = 0,
    this.missed = 0,
    this.open = 0,
    this.dropped = 0,
    this.clientTold = 0,
    this.avgCoverMinutes,
    this.lastDay = '',
    this.artists = 0,
  });
  final String employeeId, name, lastDay;
  final int leaves, payPending, works, covered, handled, missed, open, dropped, clientTold;

  /// The totals only: how many artists.
  final int artists;
  final double days, lopDays;
  final double? avgCoverMinutes;
  factory CoverReportRow.fromJson(Map<String, dynamic> j) => CoverReportRow(
        employeeId: _s(j['employeeId']),
        name: _s(j['name']),
        leaves: _i(j['leaves']),
        days: _d(j['days']),
        lopDays: _d(j['lopDays']),
        payPending: _i(j['payPending']),
        works: _i(j['works']),
        covered: _i(j['covered']),
        handled: _i(j['handled']),
        missed: _i(j['missed']),
        open: _i(j['open']),
        dropped: _i(j['dropped']),
        clientTold: _i(j['clientTold']),
        avgCoverMinutes: j['avgCoverMinutes'] is num ? (j['avgCoverMinutes'] as num).toDouble() : null,
        lastDay: _s(j['lastDay']),
        artists: j['artists'] is num ? _i(j['artists']) : 0,
      );
}

class CoverReport {
  const CoverReport({this.from = '', this.to = '', this.totals = const CoverReportRow(), this.artists = const []});
  final String from, to;
  final CoverReportRow totals;
  final List<CoverReportRow> artists;
  factory CoverReport.fromJson(Map<String, dynamic> j) => CoverReport(
        from: _s(j['from']),
        to: _s(j['to']),
        totals: CoverReportRow.fromJson(_m(j['totals'])),
        artists: [for (final a in _l(j['artists'])) CoverReportRow.fromJson(a)],
      );
}

/// '1.5' days → '1.5', 2.0 → '2'.
String coverNum(num v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

/// Minutes → '45 min' / '2 h 10 min' / '1 d 3 h' (or '—').
String coverMinutesText(double? m) {
  if (m == null) return '—';
  final t = m.round();
  if (t < 60) return '$t min';
  if (t < 24 * 60) return '${t ~/ 60} h${t % 60 == 0 ? '' : ' ${t % 60} min'}';
  final h = (t ~/ 60) % 24;
  return '${t ~/ (24 * 60)} d${h == 0 ? '' : ' $h h'}';
}

/// The cover list: the cases, how many are open / urgent, and whether this login may assign.
class CoverList {
  const CoverList({this.cases = const [], this.open = 0, this.urgent = 0, this.canAssign = false});
  final List<CoverCase> cases;
  final int open, urgent;
  final bool canAssign;
  factory CoverList.fromJson(Map<String, dynamic> j) {
    final c = _m(j['counts']);
    return CoverList(cases: [for (final x in _l(j['cases'])) CoverCase.fromJson(x)], open: _i(c['open']), urgent: _i(c['urgent']), canAssign: _b(j['canAssign']));
  }
}

/// The banner's numbers.
class CoverSummary {
  const CoverSummary({this.open = 0, this.urgent = 0, this.firstDay = ''});
  final int open, urgent;
  final String firstDay;
  factory CoverSummary.fromJson(Map<String, dynamic> j) => CoverSummary(open: _i(j['open']), urgent: _i(j['urgent']), firstDay: _s(j['firstDay']));
}

/// A team (its main artist) ranked for a main artist's work — the allocation's own ranking.
class CoverTeamOption {
  const CoverTeamOption({required this.employeeId, required this.name, this.teamName = '', this.tier = 'blocked', this.reason = '', this.warnings = const [], this.recommended = false, this.needsApproval = false});
  final String employeeId, name, teamName, tier, reason;
  final List<String> warnings;
  final bool recommended, needsApproval;
  bool get blocked => tier == 'blocked';
  factory CoverTeamOption.fromJson(Map<String, dynamic> j) => CoverTeamOption(
        employeeId: _s(j['employeeId']),
        name: _s(j['name']),
        teamName: _s(j['teamName']),
        tier: _s(j['tier']).isEmpty ? 'blocked' : _s(j['tier']),
        reason: _s(j['reason']),
        warnings: _ls(j['warnings']),
        recommended: _b(j['recommended']),
        needsApproval: _b(j['needsApproval']),
      );
}

/// Any other artist, with how free she is for the work.
class CoverPerson {
  const CoverPerson({required this.employeeId, required this.name, this.artistRole = 'artist', this.associate = false, this.phone = '', this.status = 'free', this.reason = ''});
  final String employeeId, name, artistRole, phone, status, reason;
  final bool associate;
  bool get blocked => status == 'clash' || status == 'on_leave';
  factory CoverPerson.fromJson(Map<String, dynamic> j) => CoverPerson(
        employeeId: _s(j['employeeId']),
        name: _s(j['name']),
        artistRole: _s(j['artistRole']),
        associate: _b(j['associate']),
        phone: _s(j['phone']),
        status: _s(j['status']).isEmpty ? 'free' : _s(j['status']),
        reason: _s(j['reason']),
      );
}

/// Who is on the work now.
class CoverStaff {
  const CoverStaff({required this.employeeId, required this.name, this.roleType = 'assistant'});
  final String employeeId, name, roleType;
  factory CoverStaff.fromJson(Map<String, dynamic> j) => CoverStaff(employeeId: _s(j['employeeId']), name: _s(j['name']), roleType: _s(j['roleType']));
}

/// Who could cover a case.
class CoverCandidates {
  const CoverCandidates({required this.kase, this.label = '', this.days = const [], this.staff = const [], this.teams = const [], this.people = const [], this.canAssign = false});
  final CoverCase kase;
  final String label;
  final List<CoverDay> days;
  final List<CoverStaff> staff;
  final List<CoverTeamOption> teams;
  final List<CoverPerson> people;
  final bool canAssign;
  factory CoverCandidates.fromJson(Map<String, dynamic> j) {
    final w = _m(j['work']);
    return CoverCandidates(
      kase: CoverCase.fromJson(_m(j['case'])),
      label: _s(w['label']),
      days: [for (final d in _l(w['days'])) CoverDay.fromJson(d)],
      staff: [for (final s in _l(w['staff'])) CoverStaff.fromJson(s)],
      teams: [for (final t in _l(j['teams'])) CoverTeamOption.fromJson(t)],
      people: [for (final p in _l(j['people'])) CoverPerson.fromJson(p)],
      canAssign: _b(j['canAssign']),
    );
  }
}

/// What an emergency leave would take her off (nothing saved yet).
class EmergencyPreview {
  const EmergencyPreview({this.employeeName = '', this.fromDay = '', this.toDay = '', this.halfDay = 'none', this.works = const []});
  final String employeeName, fromDay, toDay, halfDay;
  final List<CoverWork> works;
  factory EmergencyPreview.fromJson(Map<String, dynamic> j) => EmergencyPreview(
        employeeName: _s(_m(j['employee'])['name']),
        fromDay: _s(j['fromDay']),
        toDay: _s(j['toDay']),
        halfDay: _s(j['halfDay']).isEmpty ? 'none' : _s(j['halfDay']),
        works: [for (final w in _l(j['works'])) CoverWork.fromJson(w)],
      );
}

/// The signed-in artist's emergency leave still running, and how her works stand.
class MyCoverLeave {
  const MyCoverLeave({required this.id, this.fromDay = '', this.toDay = '', this.halfDay = 'none', this.open = 0, this.covered = 0});
  final String id, fromDay, toDay, halfDay;
  final int open, covered;
  factory MyCoverLeave.fromJson(Map<String, dynamic> j) => MyCoverLeave(id: _s(j['id']), fromDay: _s(j['fromDay']), toDay: _s(j['toDay']), halfDay: _s(j['halfDay']).isEmpty ? 'none' : _s(j['halfDay']), open: _i(j['open']), covered: _i(j['covered']));
}

/// 'first' / 'second' / 'none' → ' (morning)' / ' (evening)' / ''.
String halfDayText(String halfDay) => halfDay == 'first' ? ' (morning)' : halfDay == 'second' ? ' (evening)' : '';
