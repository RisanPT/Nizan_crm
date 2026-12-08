// Artist Finance → "Month check" (GET /api/collections/month-check): every work whose balance falls due in the period (on its last
// work day), what the artists should bring back, what they logged and what Accounts verified — the server's rules are in
// backend utils/collectionCheck.js. The state chips, the artist and the search are applied here, on the rows the server sent.

double _d(Object? v) => (v as num?)?.toDouble() ?? 0;
int _i(Object? v) => (v as num?)?.toInt() ?? 0;
String _s(Object? v) => v?.toString() ?? '';
DateTime? _date(Object? v) =>
    v == null ? null : DateTime.tryParse(v.toString())?.toLocal();
Map<String, dynamic> _m(Object? v) =>
    v is Map ? v.cast<String, dynamic>() : const {};
List<Map<String, dynamic>> _l(Object? v) =>
    v is List ? [for (final e in v) _m(e)] : const [];

/// Where a work stands. The order is the order of the chips.
enum CheckState {
  notLogged('not_logged', 'Not logged'),
  waiting('waiting', 'Waiting check'),
  short('short', 'Short'),
  upcoming('upcoming', 'Still to come'),
  settled('settled', 'Settled'),
  nothingDue('nothing_due', 'Nothing to collect');

  final String key;
  final String label;
  const CheckState(this.key, this.label);

  static CheckState from(String k) => CheckState.values.firstWhere(
    (s) => s.key == k,
    orElse: () => CheckState.upcoming,
  );

  /// What Accounts should do about it, in a few words.
  String get hint => switch (this) {
    CheckState.notLogged =>
      'The day has passed and the artist has logged nothing',
    CheckState.waiting => 'Logged by the artist — check and verify',
    CheckState.short => 'Verified, but less than the balance',
    CheckState.upcoming => 'The work is still ahead',
    CheckState.settled => 'The balance is in and verified',
    CheckState.nothingDue => 'Paid in full up front',
  };
}

/// A person on a work (lead or assistant).
class CheckPerson {
  final String employeeId;
  final String name;
  final String roleType;
  const CheckPerson({
    required this.employeeId,
    required this.name,
    this.roleType = 'lead',
  });

  factory CheckPerson.fromJson(Map<String, dynamic> j) => CheckPerson(
    employeeId: _s(j['employeeId']),
    name: _s(j['name']),
    roleType: _s(j['roleType']).isEmpty ? 'lead' : _s(j['roleType']),
  );
}

/// One collection logged against the work.
class CheckCollection {
  final String id;
  final double amount;
  final DateTime? date;
  final String mode;
  final String status;
  final String employeeId;
  final String by;
  final String verifiedByName;
  final bool receipt;
  final String notes;

  const CheckCollection({
    required this.id,
    required this.amount,
    this.date,
    this.mode = 'cash',
    this.status = 'pending',
    this.employeeId = '',
    this.by = '',
    this.verifiedByName = '',
    this.receipt = false,
    this.notes = '',
  });

  bool get isPending => status == 'pending';

  factory CheckCollection.fromJson(Map<String, dynamic> j) => CheckCollection(
    id: _s(j['id']),
    amount: _d(j['amount']),
    date: _date(j['date']),
    mode: _s(j['mode']).isEmpty ? 'cash' : _s(j['mode']),
    status: _s(j['status']).isEmpty ? 'pending' : _s(j['status']),
    employeeId: _s(j['employeeId']),
    by: _s(j['by']),
    verifiedByName: _s(j['verifiedByName']),
    receipt: j['receipt'] == true,
    notes: _s(j['notes']),
  );
}

/// One work (a booking) whose balance falls due in the period.
class CheckRow {
  final String bookingId;
  final String bookingNumber;
  final String customerName;
  final String phone;
  final String service;
  final List<String> days;
  final String dueDay;
  final double price;
  final double discount;
  final double advance;
  final double expected;
  final double pending;
  final double verified;
  final double rejected;
  final double logged;
  final double remaining;
  final double overBy;
  final CheckState state;
  final int daysLate;
  final List<CheckPerson> team;
  final List<CheckPerson> responsible;
  final List<CheckCollection> collections;
  final DateTime? remindedAt;

  const CheckRow({
    required this.bookingId,
    this.bookingNumber = '',
    this.customerName = '',
    this.phone = '',
    this.service = '',
    this.days = const [],
    required this.dueDay,
    this.price = 0,
    this.discount = 0,
    this.advance = 0,
    required this.expected,
    this.pending = 0,
    this.verified = 0,
    this.rejected = 0,
    this.logged = 0,
    this.remaining = 0,
    this.overBy = 0,
    required this.state,
    this.daysLate = 0,
    this.team = const [],
    this.responsible = const [],
    this.collections = const [],
    this.remindedAt,
  });

  List<CheckCollection> get pendingCollections => [
    for (final c in collections)
      if (c.isPending) c,
  ];

  /// The artists to remind: the day has passed and the balance is not all in.
  bool get canRemind =>
      (state == CheckState.notLogged || state == CheckState.short) &&
      responsible.isNotEmpty;

  /// "Asha, Bina" — who should log it ('' = nobody assigned).
  String get responsibleNames =>
      responsible.map((p) => p.name).where((n) => n.isNotEmpty).join(', ');

  bool hasArtist(String employeeId) =>
      team.any((p) => p.employeeId == employeeId) ||
      collections.any((c) => c.employeeId == employeeId);

  factory CheckRow.fromJson(Map<String, dynamic> j) => CheckRow(
    bookingId: _s(j['bookingId']),
    bookingNumber: _s(j['bookingNumber']),
    customerName: _s(j['customerName']),
    phone: _s(j['phone']),
    service: _s(j['service']),
    days: [for (final d in (j['days'] as List? ?? const [])) d.toString()],
    dueDay: _s(j['dueDay']),
    price: _d(j['price']),
    discount: _d(j['discount']),
    advance: _d(j['advance']),
    expected: _d(j['expected']),
    pending: _d(j['pending']),
    verified: _d(j['verified']),
    rejected: _d(j['rejected']),
    logged: _d(j['logged']),
    remaining: _d(j['remaining']),
    overBy: _d(j['overBy']),
    state: CheckState.from(_s(j['state'])),
    daysLate: _i(j['daysLate']),
    team: [for (final p in _l(j['team'])) CheckPerson.fromJson(p)],
    responsible: [
      for (final p in _l(j['responsible'])) CheckPerson.fromJson(p),
    ],
    collections: [
      for (final c in _l(j['collections'])) CheckCollection.fromJson(c),
    ],
    remindedAt: _date(j['remindedAt']),
  );
}

/// The period's figures.
class CheckTotals {
  final int works;
  final double expected;
  final double verified;
  final double pending;
  final double logged;
  final double notLogged;
  final double short;
  final double upcoming;
  final double over;
  final Map<CheckState, int> counts;
  final int pendingCollections;
  final int? verifiedPct;

  const CheckTotals({
    this.works = 0,
    this.expected = 0,
    this.verified = 0,
    this.pending = 0,
    this.logged = 0,
    this.notLogged = 0,
    this.short = 0,
    this.upcoming = 0,
    this.over = 0,
    this.counts = const {},
    this.pendingCollections = 0,
    this.verifiedPct,
  });

  int count(CheckState s) => counts[s] ?? 0;

  factory CheckTotals.fromJson(Map<String, dynamic> j) {
    final c = _m(j['counts']);
    return CheckTotals(
      works: _i(j['works']),
      expected: _d(j['expected']),
      verified: _d(j['verified']),
      pending: _d(j['pending']),
      logged: _d(j['logged']),
      notLogged: _d(j['notLogged']),
      short: _d(j['short']),
      upcoming: _d(j['upcoming']),
      over: _d(j['over']),
      counts: {for (final s in CheckState.values) s: _i(c[s.key])},
      pendingCollections: _i(j['pendingCollections']),
      verifiedPct: (j['verifiedPct'] as num?)?.toInt(),
    );
  }

  /// The figures of [rows] — what the screen shows when it is narrowed to an artist or a search here.
  factory CheckTotals.of(List<CheckRow> rows) {
    double sum(
      double Function(CheckRow r) f, [
      bool Function(CheckRow r)? where,
    ]) => rows.where(where ?? (_) => true).fold(0.0, (s, r) => s + f(r));
    final expected = sum((r) => r.expected);
    final verified = sum((r) => r.verified);
    return CheckTotals(
      works: rows.length,
      expected: expected,
      verified: verified,
      pending: sum((r) => r.pending),
      logged: sum((r) => r.logged),
      notLogged: sum(
        (r) => r.remaining,
        (r) => r.state == CheckState.notLogged,
      ),
      short: sum((r) => r.remaining, (r) => r.state == CheckState.short),
      upcoming: sum((r) => r.remaining, (r) => r.state == CheckState.upcoming),
      over: sum((r) => r.overBy),
      counts: {
        for (final s in CheckState.values)
          s: rows.where((r) => r.state == s).length,
      },
      pendingCollections: rows.fold(
        0,
        (n, r) => n + r.pendingCollections.length,
      ),
      verifiedPct: expected > 0
          ? (verified / expected * 100).round().clamp(0, 100)
          : null,
    );
  }
}

/// One artist's line in "Who has not logged".
class CheckArtist {
  final String employeeId;
  final String name;
  final int works;
  final double expected;
  final double verified;
  final double pending;
  final int notLoggedCount;
  final double notLogged;
  final int shortCount;
  final int waitingCount;

  const CheckArtist({
    required this.employeeId,
    required this.name,
    this.works = 0,
    this.expected = 0,
    this.verified = 0,
    this.pending = 0,
    this.notLoggedCount = 0,
    this.notLogged = 0,
    this.shortCount = 0,
    this.waitingCount = 0,
  });

  factory CheckArtist.fromJson(Map<String, dynamic> j) => CheckArtist(
    employeeId: _s(j['employeeId']),
    name: _s(j['name']),
    works: _i(j['works']),
    expected: _d(j['expected']),
    verified: _d(j['verified']),
    pending: _d(j['pending']),
    notLoggedCount: _i(j['notLoggedCount']),
    notLogged: _d(j['notLogged']),
    shortCount: _i(j['shortCount']),
    waitingCount: _i(j['waitingCount']),
  );
}

/// The whole answer.
class CollectionCheck {
  final String from;
  final String to;
  final String today;
  final CheckTotals totals;
  final List<CheckArtist> byArtist;
  final List<CheckRow> rows;
  final bool truncated;

  const CollectionCheck({
    required this.from,
    required this.to,
    required this.today,
    required this.totals,
    this.byArtist = const [],
    this.rows = const [],
    this.truncated = false,
  });

  factory CollectionCheck.fromJson(Map<String, dynamic> j) => CollectionCheck(
    from: _s(j['from']),
    to: _s(j['to']),
    today: _s(j['today']),
    totals: CheckTotals.fromJson(_m(j['totals'])),
    byArtist: [for (final a in _l(j['byArtist'])) CheckArtist.fromJson(a)],
    rows: [for (final r in _l(j['rows'])) CheckRow.fromJson(r)],
    truncated: j['truncated'] == true,
  );
}

/// The period asked for: IST days, inclusive.
typedef CheckQuery = ({String from, String to});

/// What "Verify all" did.
class BulkVerifyResult {
  final List<String> verified;
  final List<({String id, String reason})> skipped;
  final double amount;
  const BulkVerifyResult({
    this.verified = const [],
    this.skipped = const [],
    this.amount = 0,
  });

  factory BulkVerifyResult.fromJson(Map<String, dynamic> j) => BulkVerifyResult(
    verified: [
      for (final v in (j['verified'] as List? ?? const [])) v.toString(),
    ],
    skipped: [
      for (final s in _l(j['skipped']))
        (id: _s(s['id']), reason: _s(s['reason'])),
    ],
    amount: _d(j['amount']),
  );
}

/// What "Remind" did.
class RemindResult {
  final int reminded;
  final int people;
  final List<({String bookingId, String reason})> skipped;
  const RemindResult({
    this.reminded = 0,
    this.people = 0,
    this.skipped = const [],
  });

  factory RemindResult.fromJson(Map<String, dynamic> j) => RemindResult(
    reminded: _i(j['reminded']),
    people: _i(j['people']),
    skipped: [
      for (final s in _l(j['skipped']))
        (bookingId: _s(s['bookingId']), reason: _s(s['reason'])),
    ],
  );
}
