// My Training (backend GET /api/lms/training/mine, services/myTraining.js): the signed-in employee's own trainings — an artist's above
// all: what was set, when, with whom, the course's outline and, when it was assigned from a rejected photo / video she was on, that work
// — and the open ones they give as the trainer.
import 'package:nizan_crm/features/hr/artist_training/data/artist_training_models.dart';

String _s(Object? v) => v == null ? '' : '$v';
int _i(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
bool _b(Object? v) => v == true || v == 'true';
List<Map<String, dynamic>> _l(Object? v) => [
  for (final x in (v is List ? v : const []))
    if (x is Map) Map<String, dynamic>.from(x),
];
Map<String, dynamic>? _mOrNull(Object? v) =>
    v is Map ? Map<String, dynamic>.from(v) : null;

/// The steps a training goes through, in order (the backend's TRAINING_STATUSES).
const kMyTrainingSteps = ['Assigned', 'In training', 'Submitted', 'Approved'];

class MyCourseModule {
  const MyCourseModule({
    this.index = 0,
    this.title = '',
    this.duration = '',
    this.hasVideo = false,
  });
  final int index;
  final String title, duration;
  final bool hasVideo;
  factory MyCourseModule.fromJson(Map<String, dynamic> j) => MyCourseModule(
    index: _i(j['index']),
    title: _s(j['title']),
    duration: _s(j['duration']),
    hasVideo: _b(j['hasVideo']),
  );
}

/// The course as the trainee reads it: what it is and its modules.
class MyCourse {
  const MyCourse({
    this.id = '',
    this.title = '',
    this.subject = '',
    this.description = '',
    this.level = '',
    this.duration = '',
    this.cover = '',
    this.hasPresentation = false,
    this.modules = const [],
  });
  final String id, title, subject, description, level, duration, cover;
  final bool hasPresentation;
  final List<MyCourseModule> modules;
  bool get hasOutline =>
      description.isNotEmpty ||
      modules.isNotEmpty ||
      level.isNotEmpty ||
      duration.isNotEmpty;
  factory MyCourse.fromJson(Map<String, dynamic> j) => MyCourse(
    id: _s(j['id']),
    title: _s(j['title']),
    subject: _s(j['subject']),
    description: _s(j['description']),
    level: _s(j['level']),
    duration: _s(j['duration']),
    cover: _s(j['cover']),
    hasPresentation: _b(j['hasPresentation']),
    modules: [for (final m in _l(j['modules'])) MyCourseModule.fromJson(m)],
  );
}

class MyTraining {
  const MyTraining({
    required this.id,
    this.courseTitle = '',
    this.subject = '',
    this.day = '',
    this.time = '',
    this.timeText = '',
    this.status = 'assigned',
    this.statusLabel = 'Assigned',
    this.step = 0,
    this.trainerName = '',
    this.traineeName = '',
    this.notes = '',
    this.photos = const [],
    this.approvedDay = '',
    this.approvedByName = '',
    this.assignedDay = '',
    this.when = '',
    this.course,
    this.work,
  });
  final String id, courseTitle, subject, day, time, timeText, status;
  final String statusLabel, trainerName, traineeName, notes;
  final String approvedDay, approvedByName, assignedDay;

  /// 0 Assigned · 1 In training · 2 Submitted · 3 Approved
  final int step;
  final List<String> photos;

  /// 'today' | 'upcoming' | 'past' (its day has gone by) | '' (no day)
  final String when;
  final MyCourse? course;

  /// The rejected photo / video it was assigned for (only one she was on).
  final AtItem? work;
  bool get isDone => status == 'approved';

  factory MyTraining.fromJson(Map<String, dynamic> j) {
    final course = _mOrNull(j['course']);
    final work = _mOrNull(j['work']);
    return MyTraining(
      id: _s(j['id']),
      courseTitle: _s(j['courseTitle']),
      subject: _s(j['subject']),
      day: _s(j['day']),
      time: _s(j['time']),
      timeText: _s(j['timeText']),
      status: _s(j['status']).isEmpty ? 'assigned' : _s(j['status']),
      statusLabel: _s(j['statusLabel']).isEmpty
          ? 'Assigned'
          : _s(j['statusLabel']),
      step: _i(j['step']).clamp(0, 3),
      trainerName: _s(j['trainerName']),
      traineeName: _s(j['traineeName']),
      notes: _s(j['notes']),
      photos: [
        for (final p in (j['photos'] is List ? j['photos'] as List : const []))
          if (_s(p).isNotEmpty) _s(p),
      ],
      approvedDay: _s(j['approvedDay']),
      approvedByName: _s(j['approvedByName']),
      assignedDay: _s(j['assignedDay']),
      when: _s(j['when']),
      course: course == null ? null : MyCourse.fromJson(course),
      work: work == null ? null : AtItem.fromJson(work),
    );
  }
}

/// One session of an orientation day (time · what · who runs it).
class MyOrientationSession {
  const MyOrientationSession({
    this.time = '',
    this.activity = '',
    this.facilitator = '',
  });
  final String time, activity, facilitator;
  factory MyOrientationSession.fromJson(Map<String, dynamic> j) =>
      MyOrientationSession(
        time: _s(j['time']),
        activity: _s(j['activity']),
        facilitator: _s(j['facilitator']),
      );
}

/// One day of a new joiner's orientation plan.
class MyOrientationDay {
  const MyOrientationDay({
    this.dayNumber = 0,
    this.title = '',
    this.objective = '',
    this.topics = const [],
    this.sessions = const [],
    this.state = 'upcoming',
    this.signedOffBy = '',
    this.signedOffDay = '',
    this.notes = '',
  });
  final int dayNumber;
  final String title, objective, signedOffBy, signedOffDay, notes;
  final List<String> topics;
  final List<MyOrientationSession> sessions;

  /// 'signed' | 'current' (today's day of the plan) | 'pending' (an earlier day not signed off yet) | 'upcoming'
  final String state;
  factory MyOrientationDay.fromJson(Map<String, dynamic> j) => MyOrientationDay(
    dayNumber: _i(j['dayNumber']),
    title: _s(j['title']),
    objective: _s(j['objective']),
    topics: [
      for (final t in (j['topics'] is List ? j['topics'] as List : const []))
        if (_s(t).isNotEmpty) _s(t),
    ],
    sessions: [
      for (final s in _l(j['sessions'])) MyOrientationSession.fromJson(s),
    ],
    state: _s(j['state']).isEmpty ? 'upcoming' : _s(j['state']),
    signedOffBy: _s(j['signedOffBy']),
    signedOffDay: _s(j['signedOffDay']),
    notes: _s(j['notes']),
  );
}

/// A new joiner's orientation plan, as she reads it (read-only — HR signs the days off).
class MyOrientation {
  const MyOrientation({
    required this.id,
    this.roleTitle = '',
    this.department = '',
    this.trainerName = '',
    this.startDay = '',
    this.currentDay = 1,
    this.totalDays = 0,
    this.signedDays = 0,
    this.status = '',
    this.done = false,
    this.days = const [],
  });
  final String id, roleTitle, department, trainerName, startDay, status;
  final int currentDay, totalDays, signedDays;
  final bool done;
  final List<MyOrientationDay> days;
  factory MyOrientation.fromJson(Map<String, dynamic> j) => MyOrientation(
    id: _s(j['id']),
    roleTitle: _s(j['roleTitle']),
    department: _s(j['department']),
    trainerName: _s(j['trainerName']),
    startDay: _s(j['startDay']),
    currentDay: _i(j['currentDay']) < 1 ? 1 : _i(j['currentDay']),
    totalDays: _i(j['totalDays']),
    signedDays: _i(j['signedDays']),
    status: _s(j['status']),
    done: _b(j['done']),
    days: [for (final d in _l(j['days'])) MyOrientationDay.fromJson(d)],
  );
}

class MyTrainingReport {
  const MyTrainingReport({
    this.linked = true,
    this.today = '',
    this.open = const [],
    this.done = const [],
    this.giving = const [],
    this.orientations = const [],
  });

  /// false: the login has no employee record (nothing can be set for it).
  final bool linked;
  final String today;

  /// Still to do (soonest first — one whose day has gone by first) / done (latest first).
  final List<MyTraining> open, done;

  /// The open trainings they give as the trainer.
  final List<MyTraining> giving;

  /// Their own orientation plan(s) as a new joiner (newest first).
  final List<MyOrientation> orientations;
  bool get isEmpty =>
      open.isEmpty && done.isEmpty && giving.isEmpty && orientations.isEmpty;

  factory MyTrainingReport.fromJson(Map<String, dynamic> j) {
    final taking = _mOrNull(j['taking']) ?? const {};
    return MyTrainingReport(
      linked: j['linked'] != false,
      today: _s(j['today']),
      open: [for (final t in _l(taking['open'])) MyTraining.fromJson(t)],
      done: [for (final t in _l(taking['done'])) MyTraining.fromJson(t)],
      giving: [for (final t in _l(j['giving'])) MyTraining.fromJson(t)],
      orientations: [
        for (final o in _l(j['orientations'])) MyOrientation.fromJson(o),
      ],
    );
  }
}
