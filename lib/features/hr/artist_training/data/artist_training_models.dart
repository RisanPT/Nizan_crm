// HRMS → Artist Training (backend GET /api/lms/artist-training, controllers/artistTrainingController.js): every photo / video kept out
// of the gallery as Rejected — for training, the artists and assistants on that work with their details, and whether each has had a
// training since it was rejected.
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';

String _s(Object? v) => v == null ? '' : '$v';
int _i(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
bool _b(Object? v) => v == true || v == 'true';
List<Map<String, dynamic>> _l(Object? v) => [
  for (final x in (v is List ? v : const []))
    if (x is Map) Map<String, dynamic>.from(x),
];
Map<String, dynamic> _m(Object? v) =>
    v is Map ? Map<String, dynamic>.from(v) : const {};

/// The period asked for ('YYYY-MM-DD' both ends).
typedef AtPeriod = ({String from, String to});

/// The list's filters: type '' | 'video' | 'image'; reason '' | a rejection reason key; person '' | an employee id; untrained = only
/// the ones somebody on has had no training since.
typedef AtFilter = ({
  String type,
  String reason,
  String person,
  bool untrained,
});

const AtFilter atNoFilter = (
  type: '',
  reason: '',
  person: '',
  untrained: false,
);

/// Last [days] days up to today, as the server reads them.
AtPeriod atLastDays(int days, {DateTime? now}) {
  final t = now ?? DateTime.now();
  final today = DateTime(t.year, t.month, t.day);
  String key(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  return (from: key(today.subtract(Duration(days: days - 1))), to: key(today));
}

/// A training given to her.
class AtTraining {
  const AtTraining({
    required this.id,
    required this.courseTitle,
    this.trainerName = '',
    this.day = '',
    this.time = '',
    this.status = 'assigned',
    this.statusLabel = '',
    this.notes = '',
  });
  final String id,
      courseTitle,
      trainerName,
      day,
      time,
      status,
      statusLabel,
      notes;
  bool get isFinished => status == 'approved';
  factory AtTraining.fromJson(Map<String, dynamic> j) => AtTraining(
    id: _s(j['id']),
    courseTitle: _s(j['courseTitle']),
    trainerName: _s(j['trainerName']),
    day: _s(j['day']),
    time: _s(j['time']),
    status: _s(j['status']).isEmpty ? 'assigned' : _s(j['status']),
    statusLabel: _s(j['statusLabel']),
    notes: _s(j['notes']),
  );
  static AtTraining? maybe(Object? j) =>
      j is Map ? AtTraining.fromJson(Map<String, dynamic>.from(j)) : null;
}

/// An artist / assistant on a rejected work: who she is, how to reach her, and her training since that rejection.
class AtPerson {
  const AtPerson({
    required this.id,
    required this.name,
    this.artistRole = '',
    this.roleLabel = '',
    this.employeeCode = '',
    this.department = '',
    this.phone = '',
    this.photo = '',
    this.joined = '',
    this.active = true,
    this.limited = false,
    this.training,
    this.trainingState = 'none',
  });
  final String id,
      name,
      artistRole,
      roleLabel,
      employeeCode,
      department,
      phone,
      photo,
      joined;
  final bool active;

  /// Not one of the viewer's people (a department head; someone of another department on the same work): the server sends her name
  /// and part only — no code, phone or details page, and no training to assign (2026-12-17).
  final bool limited;

  /// none = no training since the rejection; open = one assigned / running; done = finished one.
  final String trainingState;
  final AtTraining? training;
  bool get isAssistant => artistRole == 'assistant';
  factory AtPerson.fromJson(Map<String, dynamic> j) => AtPerson(
    id: _s(j['id']),
    name: _s(j['name']),
    artistRole: _s(j['artistRole']),
    roleLabel: _s(j['roleLabel']),
    employeeCode: _s(j['employeeCode']),
    department: _s(j['department']),
    phone: _s(j['phone']),
    photo: _s(j['photo']),
    joined: _s(j['joined']),
    active: j['active'] != false,
    limited: j['limited'] == true,
    training: AtTraining.maybe(j['training']),
    trainingState: _s(j['trainingState']).isEmpty
        ? 'none'
        : _s(j['trainingState']),
  );
}

/// The work a rejected photo / video shows.
class AtWork {
  const AtWork({
    this.bookingId = '',
    this.bookingNumber = '',
    this.client = '',
    this.day = '',
  });
  final String bookingId, bookingNumber, client, day;
  factory AtWork.fromJson(Map<String, dynamic> j) => AtWork(
    bookingId: _s(j['bookingId']),
    bookingNumber: _s(j['bookingNumber']),
    client: _s(j['client']),
    day: _s(j['day']),
  );
}

/// One rejected photo / video: the file as the gallery shows it ([post] — it plays and opens like one), the work, the people on it.
class AtItem {
  const AtItem({
    required this.post,
    required this.work,
    this.people = const [],
    this.untrained = false,
    this.addedByName = '',
  });
  final OthersPost post;
  final AtWork work;
  final List<AtPerson> people;

  /// Somebody on it has had no training since it was rejected.
  final bool untrained;
  final String addedByName;
  String get id => post.id;
  List<String> get reasonKeys => [
    for (final r
        in post.rejection?.reasons ?? const <({String key, String label})>[])
      r.key,
  ];
  factory AtItem.fromJson(Map<String, dynamic> j) {
    final work = AtWork.fromJson(_m(j['work']));
    final people = [for (final p in _l(j['people'])) AtPerson.fromJson(p)];
    return AtItem(
      post: OthersPost.fromJson({
        ...j,
        'source': 'dropbox',
        'permalink': j['link'],
        'rejected': true,
        'client': work.client,
        'artists': [
          for (final p in people) {'id': p.id, 'name': p.name},
        ],
      }),
      work: work,
      people: people,
      untrained: _b(j['untrained']),
      addedByName: _s(j['addedByName']),
    );
  }
}

class AtCount {
  const AtCount({required this.key, required this.label, this.count = 0});
  final String key, label;
  final int count;
  factory AtCount.fromJson(Map<String, dynamic> j) =>
      AtCount(key: _s(j['key']), label: _s(j['label']), count: _i(j['count']));
}

/// Someone on the period's rejected work, for the person filter.
class AtPersonCount {
  const AtPersonCount({
    required this.id,
    required this.name,
    this.roleLabel = '',
    this.count = 0,
    this.trainingState = 'none',
  });
  final String id, name, roleLabel, trainingState;
  final int count;
  factory AtPersonCount.fromJson(Map<String, dynamic> j) => AtPersonCount(
    id: _s(j['id']),
    name: _s(j['name']),
    roleLabel: _s(j['roleLabel']),
    count: _i(j['count']),
    trainingState: _s(j['trainingState']).isEmpty
        ? 'none'
        : _s(j['trainingState']),
  );
}

/// A course that teaches what a rejection reason points at.
class AtCourseHint {
  const AtCourseHint({
    required this.id,
    required this.title,
    this.subject = '',
    this.reason = '',
  });
  final String id, title, subject, reason;
  factory AtCourseHint.fromJson(Map<String, dynamic> j) => AtCourseHint(
    id: _s(j['id']),
    title: _s(j['title']),
    subject: _s(j['subject']),
    reason: _s(j['reason']),
  );
}

class AtTotals {
  const AtTotals({
    this.rejected = 0,
    this.videos = 0,
    this.photos = 0,
    this.people = 0,
    this.artists = 0,
    this.assistants = 0,
    this.untrained = 0,
    this.trainingOpen = 0,
    this.trained = 0,
  });
  final int rejected,
      videos,
      photos,
      people,
      artists,
      assistants,
      untrained,
      trainingOpen,
      trained;
  factory AtTotals.fromJson(Map<String, dynamic> j) => AtTotals(
    rejected: _i(j['rejected']),
    videos: _i(j['videos']),
    photos: _i(j['photos']),
    people: _i(j['people']),
    artists: _i(j['artists']),
    assistants: _i(j['assistants']),
    untrained: _i(j['untrained']),
    trainingOpen: _i(j['trainingOpen']),
    trained: _i(j['trained']),
  );
}

/// The screen's answer: the rejected photos / videos (filtered, newest first) and the period's figures, reasons and people.
class ArtistTrainingReport {
  const ArtistTrainingReport({
    required this.from,
    required this.to,
    this.items = const [],
    this.total = 0,
    this.totals = const AtTotals(),
    this.reasons = const [],
    this.people = const [],
    this.coursesByReason = const {},
  });
  final String from, to;
  final List<AtItem> items;
  final int total;
  final AtTotals totals;
  final List<AtCount> reasons;
  final List<AtPersonCount> people;
  final Map<String, List<AtCourseHint>> coursesByReason;

  /// The courses for these reasons, no repeats (the first reason's first).
  List<AtCourseHint> coursesFor(Iterable<String> reasons) {
    final seen = <String>{};
    return [
      for (final r in reasons)
        for (final c in coursesByReason[r] ?? const <AtCourseHint>[])
          if (seen.add(c.id)) c,
    ];
  }

  factory ArtistTrainingReport.fromJson(Map<String, dynamic> j) =>
      ArtistTrainingReport(
        from: _s(j['from']),
        to: _s(j['to']),
        items: [for (final x in _l(j['items'])) AtItem.fromJson(x)],
        total: _i(j['total']),
        totals: AtTotals.fromJson(_m(j['totals'])),
        reasons: [for (final x in _l(j['reasons'])) AtCount.fromJson(x)],
        people: [for (final x in _l(j['people'])) AtPersonCount.fromJson(x)],
        coursesByReason: {
          for (final e in _m(j['coursesByReason']).entries)
            e.key: [for (final c in _l(e.value)) AtCourseHint.fromJson(c)],
        },
      );
}

/// Whether her rejections dropped after her last finished training.
class AtImprovement {
  const AtImprovement({
    required this.state,
    this.course = '',
    this.status = '',
    this.day = '',
    this.since = '',
    this.days = 0,
    this.before = 0,
    this.after = 0,
    this.verdict = '',
  });

  /// open | too_early | done
  final String state, course, status, day, since, verdict;
  final int days, before, after;
  factory AtImprovement.fromJson(Map<String, dynamic> j) => AtImprovement(
    state: _s(j['state']),
    course: _s(j['course']),
    status: _s(j['status']),
    day: _s(j['day']),
    since: _s(j['since']),
    days: _i(j['days']),
    before: _i(j['before']),
    after: _i(j['after']),
    verdict: _s(j['verdict']),
  );
  static AtImprovement? maybe(Object? j) =>
      j is Map ? AtImprovement.fromJson(Map<String, dynamic>.from(j)) : null;
}

/// One artist / assistant: her details, her rejected work, her trainings.
class ArtistTrainingPerson {
  const ArtistTrainingPerson({
    required this.from,
    required this.to,
    required this.person,
    this.rejected = 0,
    this.videos = 0,
    this.photos = 0,
    this.reasons = const [],
    this.items = const [],
    this.trainings = const [],
    this.trainingState = 'none',
    this.improvement,
    this.suggested = const [],
  });
  final String from, to;
  final AtPerson person;
  final int rejected, videos, photos;
  final List<AtCount> reasons;
  final List<AtItem> items;
  final List<AtTraining> trainings;

  /// After her latest rejection: none | open | done.
  final String trainingState;
  final AtImprovement? improvement;
  final List<AtCourseHint> suggested;
  factory ArtistTrainingPerson.fromJson(Map<String, dynamic> j) {
    final c = _m(j['counts']);
    return ArtistTrainingPerson(
      from: _s(j['from']),
      to: _s(j['to']),
      person: AtPerson.fromJson(_m(j['person'])),
      rejected: _i(c['rejected']),
      videos: _i(c['videos']),
      photos: _i(c['photos']),
      reasons: [for (final x in _l(j['reasons'])) AtCount.fromJson(x)],
      items: [for (final x in _l(j['items'])) AtItem.fromJson(x)],
      trainings: [for (final x in _l(j['trainings'])) AtTraining.fromJson(x)],
      trainingState: _s(j['trainingState']).isEmpty
          ? 'none'
          : _s(j['trainingState']),
      improvement: AtImprovement.maybe(j['improvement']),
      suggested: [for (final x in _l(j['suggested'])) AtCourseHint.fromJson(x)],
    );
  }
}
