// The reel review panel (backend controllers/reelReviewController.js, /api/reel-reviews): reels rated blind by people of every
// department the Creative Director chooses.

int _i(dynamic v) => (v as num?)?.toInt() ?? 0;
double? _dN(dynamic v) => (v as num?)?.toDouble();
String _s(dynamic v) => v?.toString() ?? '';
bool _b(dynamic v) => v == true;
Map<String, dynamic> _m(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Map<String, dynamic>> _l(dynamic v) => ((v as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
List<String> _ls(dynamic v) => ((v as List?) ?? const []).map(_s).toList();
DateTime? _dt(dynamic v) => DateTime.tryParse(_s(v))?.toLocal();

/// A reel as its reviewer sees it — BLIND: the picture, the look, the month and the parts on it; never who did them, the bride, the
/// day or the place. [id] is its TASK's id (2026-12-17) — it plays through GET /reel-reviews/tasks/:id/media, never the gallery's.
class ReelToReview {
  const ReelToReview({
    required this.id,
    this.mediaType = 'video',
    this.picture = '',
    this.month = '',
    this.tags = const [],
    this.parts = const [],
  });
  final String id, mediaType, picture;

  /// 'YYYY-MM' ('' when not known) — never the day.
  final String month;
  final List<String> tags, parts;
  bool get isVideo => mediaType == 'video';
  factory ReelToReview.fromJson(Map<String, dynamic> j) {
    // an older server sent the day: only its month is kept
    final day = _s(j['day']);
    return ReelToReview(
      id: _s(j['id']),
      mediaType: _s(j['mediaType']).isEmpty ? 'video' : _s(j['mediaType']),
      picture: _s(j['picture']),
      month: _s(j['month']).isNotEmpty ? _s(j['month']) : (day.length >= 7 ? day.substring(0, 7) : ''),
      tags: _ls(j['tags']),
      parts: _ls(j['parts']),
    );
  }
}

/// "Dec 2026" for '2026-12' ('' when not a month).
String monthLabel(String month) {
  final m = RegExp(r'^(\d{4})-(\d{2})$').firstMatch(month);
  final n = int.tryParse(m?.group(2) ?? '') ?? 0;
  if (m == null || n < 1 || n > 12) return '';
  const names = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${names[n - 1]} ${m.group(1)}';
}

/// A reel of the reviewer's own task, to play — BLIND: a short-lived stream address bound to her, never the Dropbox link.
class ReelTaskMedia {
  const ReelTaskMedia({this.mediaType = 'video', this.picture = '', this.stream = ''});
  final String mediaType, picture;

  /// `/marketing/media/stream/<token>` — joined to the API's address to play ('' when there is none).
  final String stream;
  factory ReelTaskMedia.fromJson(Map<String, dynamic> j) =>
      ReelTaskMedia(mediaType: _s(j['mediaType']).isEmpty ? 'video' : _s(j['mediaType']), picture: _s(j['picture']), stream: _s(j['stream']));
}

/// A reviewer's own review of a reel: the overall, a part's stars, the comment.
class PanelRating {
  const PanelRating({this.overall = 0, this.parts = const {}, this.comment = '', this.at, this.editedAt});
  final int overall;
  final Map<String, int> parts;
  final String comment;
  final DateTime? at, editedAt;
  factory PanelRating.fromJson(Map<String, dynamic> j) => PanelRating(
    overall: _i(j['overall']),
    parts: {for (final p in _l(j['parts'])) _s(p['part']): _i(p['stars'])},
    comment: _s(j['comment']),
    at: _dt(j['at']),
    editedAt: _dt(j['editedAt']),
  );
  Map<String, dynamic> toJson() => {
    'overall': overall,
    'parts': [
      for (final e in parts.entries)
        if (e.value > 0) {'part': e.key, 'stars': e.value},
    ],
    'comment': comment.trim(),
  };
}

/// One reel given to the signed-in reviewer: open (to review by [dueAt]) or done.
class ReelTask {
  const ReelTask({
    required this.id,
    this.status = 'open',
    this.dueAt,
    this.dueDay = '',
    this.round = 1,
    this.editable = true,
    this.reel,
    this.review,
  });
  final String id, status, dueDay;
  final DateTime? dueAt;
  final int round;

  /// Hers to give or change: open, or done and still before its due time, of the reel's current round, while on the panel.
  final bool editable;
  final ReelToReview? reel;
  final PanelRating? review;
  bool get open => status == 'open';
  factory ReelTask.fromJson(Map<String, dynamic> j) => ReelTask(
    id: _s(j['id']),
    status: _s(j['status']),
    dueAt: _dt(j['dueAt']),
    dueDay: _s(j['dueDay']),
    round: j['round'] == null ? 1 : _i(j['round']),
    // an older server did not say: as it was, changeable
    editable: j['editable'] != false,
    reel: j['reel'] is Map ? ReelToReview.fromJson(_m(j['reel'])) : null,
    review: j['review'] is Map ? PanelRating.fromJson(_m(j['review'])) : null,
  );
  ReelTask rated(PanelRating r) =>
      ReelTask(id: id, status: 'done', dueAt: dueAt, dueDay: dueDay, round: round, editable: editable, reel: reel, review: r);
}

class ReelTasks {
  const ReelTasks({this.tasks = const [], this.open = 0, this.done = 0});
  final List<ReelTask> tasks;
  final int open, done;
  factory ReelTasks.fromJson(Map<String, dynamic> j) {
    final c = _m(j['counts']);
    return ReelTasks(tasks: [for (final t in _l(j['tasks'])) ReelTask.fromJson(t)], open: _i(c['open']), done: _i(c['done']));
  }
}

// ── who reviews: the Creative Director's ────────────────────────────────────

class PanelSettings {
  const PanelSettings({
    this.mode = 'chosen',
    this.departments = const [],
    this.pickFrom = const [],
    this.perReel = 3,
    this.days = 3,
    this.autoSend = true,
    this.updatedByName = '',
    this.updatedAt,
  });
  final String mode;
  final List<String> departments, pickFrom;
  final int perReel, days;
  final bool autoSend;
  final String updatedByName;
  final DateTime? updatedAt;
  bool get everyone => mode == 'everyone';
  factory PanelSettings.fromJson(Map<String, dynamic> j) => PanelSettings(
    mode: _s(j['mode']).isEmpty ? 'chosen' : _s(j['mode']),
    departments: _ls(j['departments']),
    pickFrom: _ls(j['pickFrom']),
    perReel: j['perReel'] == null ? 3 : _i(j['perReel']),
    days: j['days'] == null ? 3 : _i(j['days']),
    autoSend: j['autoSend'] != false,
    updatedByName: _s(j['updatedByName']),
    updatedAt: _dt(j['updatedAt']),
  );
}

class PanelDepartment {
  const PanelDepartment({required this.key, required this.name, this.staff = 0, this.allowed = 0, this.added = false});
  final String key, name;
  final int staff, allowed;

  /// Added whole ("Only the people I choose").
  final bool added;
  factory PanelDepartment.fromJson(Map<String, dynamic> j) =>
      PanelDepartment(key: _s(j['key']), name: _s(j['name']), staff: _i(j['staff']), allowed: _i(j['allowed']), added: _b(j['added']));
}

/// One staff login, as the panel sees them.
class PanelPerson {
  const PanelPerson({
    required this.id,
    required this.name,
    this.role = '',
    this.dept = '',
    this.deptName = '',
    this.allowed = false,
    this.added = false,
    this.excluded = false,
    this.pausedUntil = '',
    this.open = 0,
    this.done = 0,
    this.expired = 0,
    this.never = '',
  });
  final String id, name, role, dept, deptName;

  /// Why never on the panel, whatever is chosen ("Sees who did each reel" — the Creative Director, admin, management), else ''.
  final String never;

  /// May be picked (paused or not); added one by one; always left out.
  final bool allowed, added, excluded;

  /// 'YYYY-MM-DD' while paused, else ''.
  final String pausedUntil;
  final int open, done, expired;
  bool get paused => pausedUntil.isNotEmpty;
  factory PanelPerson.fromJson(Map<String, dynamic> j) => PanelPerson(
    id: _s(j['id']),
    name: _s(j['name']),
    role: _s(j['role']),
    dept: _s(j['dept']),
    deptName: _s(j['deptName']),
    allowed: _b(j['allowed']),
    added: _b(j['added']),
    excluded: _b(j['excluded']),
    pausedUntil: _s(j['pausedUntil']),
    open: _i(j['open']),
    done: _i(j['done']),
    expired: _i(j['expired']),
    never: _s(j['never']),
  );
}

class ReviewPanel {
  const ReviewPanel({
    this.settings = const PanelSettings(),
    this.departments = const [],
    this.reviewers = const [],
    this.excluded = const [],
    this.pickable = 0,
    this.staff = 0,
  });
  final PanelSettings settings;
  final List<PanelDepartment> departments;
  final List<PanelPerson> reviewers, excluded;

  /// Who can be picked now (on the panel, not paused); every active staff login.
  final int pickable, staff;
  factory ReviewPanel.fromJson(Map<String, dynamic> j) => ReviewPanel(
    settings: PanelSettings.fromJson(_m(j['settings'])),
    departments: [for (final d in _l(j['departments'])) PanelDepartment.fromJson(d)],
    reviewers: [for (final p in _l(j['reviewers'])) PanelPerson.fromJson(p)],
    excluded: [for (final p in _l(j['excluded'])) PanelPerson.fromJson(p)],
    pickable: _i(j['pickable']),
    staff: _i(j['staff']),
  );
  String deptName(String key) => departments
      .firstWhere(
        (d) => d.key == key,
        orElse: () => PanelDepartment(key: key, name: key),
      )
      .name;
}

// ── sending and the results ─────────────────────────────────────────────────

class SendResult {
  const SendResult({this.asked = 0, this.sent = 0, this.reviews = 0, this.short = 0, this.refused = const [], this.reasons = const []});
  final int asked, sent, reviews;

  /// Reviewers asked for but not found (not enough free on the panel).
  final int short;

  /// "Sent — 3 reviews asked for." / "Sent — 2 of 3 reviewers found." / "Not sent."
  String get summary => sent == 0
      ? 'Not sent.'
      : short > 0
      ? 'Sent — $reviews of ${reviews + short} reviewers found.'
      : 'Sent — $reviews review${reviews == 1 ? '' : 's'} asked for.';

  /// Hand-picked people refused, in words ("Nihala P T — credited on this reel").
  final List<String> refused;

  /// Why a reel did not go ("Already sent.").
  final List<String> reasons;
  factory SendResult.fromJson(Map<String, dynamic> j) {
    final results = _l(j['results']);
    return SendResult(
      asked: _i(j['asked']),
      sent: _i(j['sent']),
      reviews: _i(j['reviews']),
      short: _i(j['short']),
      refused: {
        for (final r in results)
          for (final x in _l(r['refused'])) '${_s(x['name'])} — ${_s(x['why'])}',
      }.toList(),
      reasons: {
        for (final r in results)
          if (r['ok'] != true && _s(r['reason']).isNotEmpty) _s(r['reason']),
      }.toList(),
    );
  }
}

class PanelResultReview {
  const PanelResultReview({
    required this.id,
    this.round = 1,
    this.version,
    this.reviewerName = '',
    this.reviewerDept = '',
    this.overall = 0,
    this.parts = const [],
    this.comment = '',
    this.at,
  });
  final String id, reviewerName, reviewerDept, comment;
  final int overall, round;

  /// The reel's file it was given on (null: before the version was kept).
  final int? version;
  final List<({String part, String name, int stars})> parts;
  final DateTime? at;
  factory PanelResultReview.fromJson(Map<String, dynamic> j) => PanelResultReview(
    id: _s(j['id']),
    round: j['round'] == null ? 1 : _i(j['round']),
    version: j['version'] == null ? null : _i(j['version']),
    reviewerName: _s(j['reviewerName']),
    reviewerDept: _s(j['reviewerDept']),
    overall: _i(j['overall']),
    parts: [for (final p in _l(j['parts'])) (part: _s(p['part']), name: _s(p['name']), stars: _i(p['stars']))],
    comment: _s(j['comment']),
    at: _dt(j['at']),
  );
}

class PanelResultReel {
  const PanelResultReel({
    required this.itemId,
    this.picture = '',
    this.title = '',
    this.day = '',
    this.status = '',
    this.round = 1,
    this.version = 1,
    this.credits = const [],
    this.average,
    this.reviews = const [],
  });
  final String itemId, picture, title, day, status;

  /// Its latest round (the [average] is of that round only) and its file now.
  final int round, version;
  final List<({String id, String name, String part})> credits;
  final double? average;
  final List<PanelResultReview> reviews;
  factory PanelResultReel.fromJson(Map<String, dynamic> j) => PanelResultReel(
    itemId: _s(j['itemId']),
    picture: _s(j['picture']),
    title: _s(j['title']),
    day: _s(j['day']),
    status: _s(j['status']),
    round: j['round'] == null ? 1 : _i(j['round']),
    version: j['version'] == null ? 1 : _i(j['version']),
    credits: [for (final c in _l(j['credits'])) (id: _s(c['id']), name: _s(c['name']), part: _s(c['part']))],
    average: _dN(j['average']),
    reviews: [for (final r in _l(j['reviews'])) PanelResultReview.fromJson(r)],
  );
}

class PanelResultPerson {
  const PanelResultPerson({required this.id, this.name = '', this.average, this.reviews = 0, this.byPart = const {}});
  final String id, name;
  final double? average;
  final int reviews;
  final Map<String, double> byPart;
  factory PanelResultPerson.fromJson(Map<String, dynamic> j) => PanelResultPerson(
    id: _s(j['id']),
    name: _s(j['name']),
    average: _dN(j['average']),
    reviews: _i(j['reviews']),
    byPart: {
      for (final e in _m(j['byPart']).entries)
        if (e.value is num) e.key: (e.value as num).toDouble(),
    },
  );
}

class PanelResults {
  const PanelResults({this.reels = const [], this.people = const [], this.total = 0, this.reelsTotal = 0, this.page = 1, this.hasMore = false});

  /// A page of the reels reviewed (the newest review first); [people] (page 1): everyone's stars over every reel's latest round.
  final List<PanelResultReel> reels;
  final List<PanelResultPerson> people;

  /// Every review that matches; every reel that has one.
  final int total, reelsTotal;
  final int page;
  final bool hasMore;
  factory PanelResults.fromJson(Map<String, dynamic> j) {
    final reels = [for (final r in _l(j['reels'])) PanelResultReel.fromJson(r)];
    return PanelResults(
      reels: reels,
      people: [for (final p in _l(j['people'])) PanelResultPerson.fromJson(p)],
      total: _i(j['total']),
      reelsTotal: j['reelsTotal'] == null ? reels.length : _i(j['reelsTotal']),
      page: j['page'] == null ? 1 : _i(j['page']),
      hasMore: _b(j['hasMore']),
    );
  }
}

/// The filters of the results (all optional) and the page of reels (from 1).
typedef PanelResultsQuery = ({String artist, String part, int page});
