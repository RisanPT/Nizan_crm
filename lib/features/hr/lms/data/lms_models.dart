import 'package:nizan_crm/features/hr/lms/data/youtube_link.dart';

// LMS & Orientation models — mirror Course.js, Enrollment.js, OrientationPlan.js, OrientationAssignment.js.

const kCourseCategories = <String>['orientation', 'skills', 'compliance', 'leadership', 'product', 'management', 'other'];

String courseCategoryLabel(String c) => c.isEmpty ? 'Other' : c[0].toUpperCase() + c.substring(1);

double _d(dynamic v) => (v as num?)?.toDouble() ?? 0;
int _i(dynamic v) => (v as num?)?.toInt() ?? 0;
DateTime? _date(dynamic v) => (v == null) ? null : DateTime.tryParse(v.toString());

class Course {
  final String id;
  final String title;
  final String description;
  final String category;
  final String department;
  final String targetRole;
  final String url;
  final double durationHours;
  final bool active;
  // Training & LMS (2026-12-04)
  final String group; // e.g. Operations
  final String subject; // e.g. Face Makeup
  final String durationText; // e.g. "6h 40m"
  final String level;
  final List<CourseModule> modules;
  final String coverUrl;
  final String presentationName;

  bool get hasPresentation => presentationName.isNotEmpty;

  const Course({
    required this.id,
    this.title = '',
    this.description = '',
    this.category = 'skills',
    this.department = 'Technology & Systems (IT)',
    this.targetRole = '',
    this.url = '',
    this.durationHours = 0,
    this.active = true,
    this.group = 'Operations',
    this.subject = '',
    this.durationText = '',
    this.level = 'Beginner to Advanced',
    this.modules = const [],
    this.coverUrl = '',
    this.presentationName = '',
  });

  factory Course.fromJson(Map<String, dynamic> j) => Course(
        id: j['_id'] as String? ?? j['id'] as String? ?? '',
        title: j['title'] as String? ?? '',
        description: j['description'] as String? ?? '',
        category: j['category'] as String? ?? 'skills',
        department: j['department'] as String? ?? 'Technology & Systems (IT)',
        targetRole: j['targetRole'] as String? ?? '',
        url: j['url'] as String? ?? '',
        durationHours: _d(j['durationHours']),
        active: j['active'] as bool? ?? true,
        group: (j['group'] as String?)?.trim().isNotEmpty == true ? j['group'] as String : 'Operations',
        subject: j['subject'] as String? ?? '',
        durationText: j['durationText'] as String? ?? '',
        level: j['level'] as String? ?? 'Beginner to Advanced',
        modules: ((j['modules'] as List?) ?? const [])
            .whereType<Map>()
            .map((m) => CourseModule(title: '${m['title'] ?? ''}', duration: '${m['duration'] ?? ''}', videoUrl: '${m['videoUrl'] ?? ''}'))
            .toList(),
        coverUrl: j['coverUrl'] as String? ?? '',
        presentationName: j['presentationName'] as String? ?? '',
      );
}

class CourseModule {
  final String title;
  final String duration;
  /// The module's video: a Dropbox share link to the file (2026-12-04) or a
  /// YouTube video link (2026-12-17).
  final String videoUrl;
  const CourseModule({required this.title, this.duration = '', this.videoUrl = ''});
  bool get hasVideo => videoUrl.isNotEmpty;
  /// The YouTube video id when the video is on YouTube, else ''.
  String get youtubeId => youtubeVideoId(videoUrl);
  Map<String, dynamic> toJson() => {'title': title, 'duration': duration, 'videoUrl': videoUrl};
}

class Enrollment {
  final String id;
  final String employeeId;
  final String employeeName;
  final String courseId;
  final String courseTitle;
  final String status; // enrolled | in_progress | completed
  final int progress;
  final DateTime? completedOn;

  const Enrollment({
    required this.id,
    this.employeeId = '',
    this.employeeName = '',
    this.courseId = '',
    this.courseTitle = '',
    this.status = 'enrolled',
    this.progress = 0,
    this.completedOn,
  });

  factory Enrollment.fromJson(Map<String, dynamic> j) {
    final emp = j['employeeId'];
    final empMap = emp is Map<String, dynamic> ? emp : null;
    return Enrollment(
      id: j['_id'] as String? ?? j['id'] as String? ?? '',
      employeeId: empMap != null ? (empMap['_id'] as String? ?? '') : (emp as String? ?? ''),
      employeeName: empMap?['name'] as String? ?? j['employeeName'] as String? ?? '',
      courseId: j['courseId'] is Map ? (j['courseId']['_id'] as String? ?? '') : (j['courseId'] as String? ?? ''),
      courseTitle: j['courseTitle'] as String? ?? '',
      status: j['status'] as String? ?? 'enrolled',
      progress: _i(j['progress']),
      completedOn: _date(j['completedOn']),
    );
  }
}

/// One timed session of an orientation day (2026-12-02).
class OrientationSession {
  final String time;
  final String activity;
  final String facilitator;

  const OrientationSession({this.time = '', this.activity = '', this.facilitator = ''});

  factory OrientationSession.fromJson(Map<String, dynamic> j) => OrientationSession(
        time: j['time'] as String? ?? '',
        activity: j['activity'] as String? ?? '',
        facilitator: j['facilitator'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {'time': time, 'activity': activity, 'facilitator': facilitator};
}

List<OrientationSession> _sessions(dynamic v) =>
    (v as List?)?.whereType<Map>().map((e) => OrientationSession.fromJson(Map<String, dynamic>.from(e))).toList() ??
    const [];

class OrientationDay {
  final int dayNumber;
  final String title;
  final List<String> topics;
  final bool mandatorySignOff;
  final String notes;
  /// 2026-12-02: the day's objective and its timed sessions. `topics` is
  /// derived from the sessions by the server.
  final String objective;
  final List<OrientationSession> sessions;

  const OrientationDay({
    required this.dayNumber,
    required this.title,
    this.topics = const [],
    this.mandatorySignOff = true,
    this.notes = '',
    this.objective = '',
    this.sessions = const [],
  });

  factory OrientationDay.fromJson(Map<String, dynamic> j) => OrientationDay(
        dayNumber: _i(j['dayNumber']),
        title: j['title'] as String? ?? '',
        topics: (j['topics'] as List?)?.map((e) => e.toString()).toList() ?? const [],
        mandatorySignOff: j['mandatorySignOff'] as bool? ?? true,
        notes: j['notes'] as String? ?? '',
        objective: j['objective'] as String? ?? '',
        sessions: _sessions(j['sessions']),
      );

  Map<String, dynamic> toJson() => {
        'dayNumber': dayNumber,
        'title': title,
        'topics': topics,
        'mandatorySignOff': mandatorySignOff,
        'notes': notes,
        'objective': objective,
        'sessions': sessions.map((s) => s.toJson()).toList(),
      };
}

/// A check-in after the orientation, e.g. Day 15 HR review (2026-12-02).
class OrientationFollowUp {
  final int day;
  final String note;
  const OrientationFollowUp({required this.day, required this.note});

  factory OrientationFollowUp.fromJson(Map<String, dynamic> j) =>
      OrientationFollowUp(day: _i(j['day']), note: j['note'] as String? ?? '');

  Map<String, dynamic> toJson() => {'day': day, 'note': note};
}

class OrientationPlan {
  final String id;
  final String roleTitle;
  final String department;
  final String trainerName;
  final String overview;
  final String documentUrl;
  final String documentContent;
  /// The department's own orientation PDF (2026-12-02); empty = none uploaded.
  final String documentName;
  final int documentSize;
  final DateTime? documentUploadedAt;
  final String documentUploadedBy;
  final String status;
  final List<OrientationDay> days;
  final List<String> successChecklist;
  final List<OrientationFollowUp> followUps;

  bool get hasPdf => documentName.isNotEmpty && documentUrl.isNotEmpty;

  const OrientationPlan({
    required this.id,
    required this.roleTitle,
    required this.department,
    this.trainerName = 'Department Lead',
    this.overview = '',
    this.documentUrl = '',
    this.documentContent = '',
    this.documentName = '',
    this.documentSize = 0,
    this.documentUploadedAt,
    this.documentUploadedBy = '',
    this.status = 'Active',
    this.days = const [],
    this.successChecklist = const [],
    this.followUps = const [],
  });

  factory OrientationPlan.fromJson(Map<String, dynamic> j) => OrientationPlan(
        id: j['_id'] as String? ?? j['id'] as String? ?? '',
        roleTitle: j['roleTitle'] as String? ?? '',
        department: j['department'] as String? ?? '',
        trainerName: j['trainerName'] as String? ?? 'Department Lead',
        overview: j['overview'] as String? ?? '',
        documentUrl: j['documentUrl'] as String? ?? '',
        documentContent: j['documentContent'] as String? ?? '',
        documentName: j['documentName'] as String? ?? '',
        documentSize: (j['documentSize'] as num?)?.toInt() ?? 0,
        documentUploadedAt: DateTime.tryParse(j['documentUploadedAt'] as String? ?? '')?.toLocal(),
        documentUploadedBy: j['documentUploadedBy'] as String? ?? '',
        status: j['status'] as String? ?? 'Active',
        days: (j['days'] as List?)?.map((e) => OrientationDay.fromJson(e as Map<String, dynamic>)).toList() ?? const [],
        successChecklist: (j['successChecklist'] as List?)?.map((e) => e.toString()).toList() ?? const [],
        followUps: (j['followUps'] as List?)
                ?.whereType<Map>()
                .map((e) => OrientationFollowUp.fromJson(Map<String, dynamic>.from(e)))
                .toList() ??
            const [],
      );

  Map<String, dynamic> toJson() => {
        'roleTitle': roleTitle,
        'department': department,
        'trainerName': trainerName,
        'overview': overview,
        'documentUrl': documentUrl,
        'documentContent': documentContent,
        'status': status,
        'days': days.map((d) => d.toJson()).toList(),
        'successChecklist': successChecklist,
        'followUps': followUps.map((f) => f.toJson()).toList(),
      };
}

class OrientationDayProgress {
  final int dayNumber;
  final String title;
  final List<String> topics;
  final bool signedOff;
  final String signedOffBy;
  final DateTime? signedOffAt;
  final String status; // Signed | In progress | Upcoming | Pending
  final String notes;
  final String objective;
  final List<OrientationSession> sessions;

  const OrientationDayProgress({
    required this.dayNumber,
    required this.title,
    this.topics = const [],
    this.signedOff = false,
    this.signedOffBy = '',
    this.signedOffAt,
    this.status = 'Upcoming',
    this.notes = '',
    this.objective = '',
    this.sessions = const [],
  });

  factory OrientationDayProgress.fromJson(Map<String, dynamic> j) => OrientationDayProgress(
        dayNumber: _i(j['dayNumber']),
        title: j['title'] as String? ?? '',
        topics: (j['topics'] as List?)?.map((e) => e.toString()).toList() ?? const [],
        signedOff: j['signedOff'] as bool? ?? false,
        signedOffBy: j['signedOffBy'] as String? ?? '',
        signedOffAt: _date(j['signedOffAt']),
        status: j['status'] as String? ?? 'Upcoming',
        notes: j['notes'] as String? ?? '',
        objective: j['objective'] as String? ?? '',
        sessions: _sessions(j['sessions']),
      );
}

class OrientationAssignment {
  final String id;
  final String employeeId;
  /// The plan this orientation was assigned from (its PDF opens from here).
  final String planId;
  final String employeeName;
  final String roleTitle;
  final String department;
  final String trainerName;
  final DateTime? startDate;
  final int currentDay;
  final int totalDays;
  final String status; // On track | Due today | Overdue | Completed
  final List<OrientationDayProgress> days;

  const OrientationAssignment({
    required this.id,
    required this.employeeId,
    this.planId = '',
    required this.employeeName,
    required this.roleTitle,
    this.department = '',
    this.trainerName = 'Department Lead',
    this.startDate,
    this.currentDay = 1,
    this.totalDays = 7,
    this.status = 'On track',
    this.days = const [],
  });

  int get signedOffCount => days.where((d) => d.signedOff).length;

  factory OrientationAssignment.fromJson(Map<String, dynamic> j) {
    return OrientationAssignment(
      id: j['_id'] as String? ?? j['id'] as String? ?? '',
      employeeId: j['employeeId'] is Map ? (j['employeeId']['_id'] as String? ?? '') : (j['employeeId'] as String? ?? ''),
      planId: j['planId'] is Map ? (j['planId']['_id'] as String? ?? '') : (j['planId'] as String? ?? ''),
      employeeName: j['employeeName'] as String? ?? '',
      roleTitle: j['roleTitle'] as String? ?? '',
      department: j['department'] as String? ?? '',
      trainerName: j['trainerName'] as String? ?? 'Department Lead',
      startDate: _date(j['startDate']),
      currentDay: _i(j['currentDay']),
      totalDays: _i(j['totalDays']),
      status: j['status'] as String? ?? 'On track',
      days: (j['days'] as List?)?.map((e) => OrientationDayProgress.fromJson(e as Map<String, dynamic>)).toList() ?? const [],
    );
  }
}

// ── Training & LMS (2026-12-04) ─────────────────────────────────────────────

const kTrainingStatuses = <String>['assigned', 'in_training', 'submitted', 'approved'];

String trainingStatusLabel(String s) => switch (s) {
      'assigned' => 'Assigned',
      'in_training' => 'In training',
      'submitted' => 'Submitted',
      'approved' => 'Approved',
      _ => s,
    };

/// The button that moves a training to its next step (null when approved).
String? trainingNextAction(String s) => switch (s) {
      'assigned' => 'Start training',
      'in_training' => 'Submit practical',
      'submitted' => 'Approve',
      _ => null,
    };

/// May the viewer approve [t] or send it back? HR / a head ([canManage] — the Artist Head too, 2026-12-17) — never its trainer
/// (2026-12-08), never its trainee (2026-12-17): the server refuses both, so the buttons are not shown.
bool trainingMayApprove(TrainingRow t, {required bool canManage, required String me}) =>
    canManage && !(me.isNotEmpty && (t.trainerId == me || t.traineeId == me));

/// Result photos change only while the training runs (2026-12-17) — not before it starts, not once it is sent for approval.
bool trainingPhotosEditable(String status) => status == 'in_training';

class TrainingPhoto {
  final String url;
  final DateTime? uploadedAt;
  final String byName;
  const TrainingPhoto({required this.url, this.uploadedAt, this.byName = ''});
}

/// One trainee's training on one course (a row of the training sheet).
class TrainingRow {
  final String id;
  final String courseId;
  final String courseTitle;
  final String subject;
  final String trainerId;
  final String trainerName;
  final String traineeId;
  final String traineeName;
  final DateTime? date;
  final String time;
  final String status;
  final List<TrainingPhoto> photos;
  final String approvedByName;
  final String notes;
  final String pathId;
  /// The "training assigned" WhatsApp to the trainee: '' (never tried / switched off), sent, no_number, invalid_number, failed, unknown.
  final String waStatus;
  final String waError;
  /// The same for the TRAINER's WhatsApp (one per course + slot).
  final String trStatus;
  final String trError;

  const TrainingRow({
    required this.id,
    this.courseId = '',
    this.courseTitle = '',
    this.subject = '',
    this.trainerId = '',
    this.trainerName = '',
    this.traineeId = '',
    this.traineeName = '',
    this.date,
    this.time = '',
    this.status = 'assigned',
    this.photos = const [],
    this.approvedByName = '',
    this.notes = '',
    this.pathId = '',
    this.waStatus = '',
    this.waError = '',
    this.trStatus = '',
    this.trError = '',
  });

  factory TrainingRow.fromJson(Map<String, dynamic> j) => TrainingRow(
        id: j['_id'] as String? ?? '',
        courseId: '${j['courseId'] ?? ''}',
        courseTitle: j['courseTitle'] as String? ?? '',
        subject: j['subject'] as String? ?? '',
        trainerId: '${j['trainerId'] ?? ''}',
        trainerName: j['trainerName'] as String? ?? '',
        traineeId: '${j['traineeId'] ?? ''}',
        traineeName: j['traineeName'] as String? ?? '',
        date: _date(j['date'])?.toLocal(),
        time: j['time'] as String? ?? '',
        status: j['status'] as String? ?? 'assigned',
        photos: ((j['photos'] as List?) ?? const [])
            .whereType<Map>()
            .map((p) => TrainingPhoto(
                  url: '${p['url'] ?? ''}',
                  uploadedAt: _date(p['uploadedAt'])?.toLocal(),
                  byName: '${p['byName'] ?? ''}',
                ))
            .where((p) => p.url.isNotEmpty)
            .toList(),
        approvedByName: j['approvedByName'] as String? ?? '',
        notes: j['notes'] as String? ?? '',
        pathId: '${j['pathId'] ?? ''}',
        waStatus: j['whatsapp'] is Map ? '${(j['whatsapp'] as Map)['status'] ?? ''}' : '',
        waError: j['whatsapp'] is Map ? '${(j['whatsapp'] as Map)['error'] ?? ''}' : '',
        trStatus: j['whatsappTrainer'] is Map ? '${(j['whatsappTrainer'] as Map)['status'] ?? ''}' : '',
        trError: j['whatsappTrainer'] is Map ? '${(j['whatsappTrainer'] as Map)['error'] ?? ''}' : '',
      );
}

/// The ordered courses for a role.
class LearningPath {
  final String id;
  final String title;
  final String role;
  final String description;
  final List<String> courseIds;
  const LearningPath({required this.id, this.title = '', this.role = '', this.description = '', this.courseIds = const []});

  factory LearningPath.fromJson(Map<String, dynamic> j) => LearningPath(
        id: j['_id'] as String? ?? '',
        title: j['title'] as String? ?? '',
        role: j['role'] as String? ?? '',
        description: j['description'] as String? ?? '',
        courseIds: ((j['courseIds'] as List?) ?? const []).map((e) => '$e').toList(),
      );
}
