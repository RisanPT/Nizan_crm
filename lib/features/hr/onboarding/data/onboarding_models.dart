// Onboarding models — mirror backend/models/Onboarding.js.

DateTime? _date(dynamic v) => (v == null) ? null : DateTime.tryParse(v.toString());

class OnboardingTask {
  final String title;
  final bool done;
  final String owner;
  final DateTime? dueDate;
  final String note;
  /// Ticking this step assigns the department's orientation plan (2026-12-02).
  final bool assignsOrientation;

  const OnboardingTask({
    required this.title,
    this.done = false,
    this.owner = '',
    this.dueDate,
    this.note = '',
    this.assignsOrientation = false,
  });

  factory OnboardingTask.fromJson(Map<String, dynamic> j) => OnboardingTask(
        title: j['title'] as String? ?? '',
        done: j['done'] as bool? ?? false,
        owner: j['owner'] as String? ?? '',
        dueDate: _date(j['dueDate']),
        note: j['note'] as String? ?? '',
        assignsOrientation: j['assignsOrientation'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
        'title': title,
        'done': done,
        'owner': owner,
        'dueDate': dueDate?.toIso8601String(),
        'note': note,
        'assignsOrientation': assignsOrientation,
      };

  OnboardingTask copyWith({bool? done, String? title, String? owner, DateTime? dueDate, String? note}) =>
      OnboardingTask(
        title: title ?? this.title,
        done: done ?? this.done,
        owner: owner ?? this.owner,
        dueDate: dueDate ?? this.dueDate,
        note: note ?? this.note,
        assignsOrientation: assignsOrientation,
      );
}

class OnboardingDocument {
  final String name;
  final String owner;
  final bool required;
  final String status; // 'Received', 'Pending', 'Not required'

  const OnboardingDocument({
    required this.name,
    this.owner = '',
    this.required = true,
    this.status = 'Pending',
  });

  factory OnboardingDocument.fromJson(Map<String, dynamic> j) => OnboardingDocument(
        name: j['name'] as String? ?? '',
        owner: j['owner'] as String? ?? '',
        required: j['required'] as bool? ?? true,
        status: j['status'] as String? ?? 'Pending',
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'owner': owner,
        'required': required,
        'status': status,
      };

  OnboardingDocument copyWith({
    String? name,
    String? owner,
    bool? required,
    String? status,
  }) =>
      OnboardingDocument(
        name: name ?? this.name,
        owner: owner ?? this.owner,
        required: required ?? this.required,
        status: status ?? this.status,
      );
}

class Onboarding {
  final String id;
  final String employeeId;
  final String employeeName;
  final String department;
  final String role;
  final DateTime? joiningDate;
  final String? candidateId;
  final String? offerId;
  final String status; // in_progress | completed
  final DateTime? startedOn;
  final DateTime? completedOn;
  final List<OnboardingTask> tasks;
  final List<OnboardingDocument> documents;
  /// The new hire's orientation progress, when one is assigned (2026-12-02).
  final OnboardingOrientation? orientation;

  const Onboarding({
    required this.id,
    this.employeeId = '',
    this.employeeName = '',
    this.department = '',
    this.role = '',
    this.joiningDate,
    this.candidateId,
    this.offerId,
    this.status = 'in_progress',
    this.startedOn,
    this.completedOn,
    this.tasks = const [],
    this.documents = const [],
    this.orientation,
  });

  int get doneCount => tasks.where((t) => t.done).length;
  double get progressPercentage => tasks.isEmpty ? 0.0 : doneCount / tasks.length;
  int get pendingDocsCount => documents.where((d) => d.status.toLowerCase() == 'pending').length;

  factory Onboarding.fromJson(Map<String, dynamic> j) {
    final emp = j['employeeId'];
    final empMap = emp is Map<String, dynamic> ? emp : null;
    return Onboarding(
      id: j['_id'] as String? ?? j['id'] as String? ?? '',
      employeeId: empMap != null ? (empMap['_id'] as String? ?? '') : (emp as String? ?? ''),
      employeeName: empMap?['name'] as String? ?? j['employeeName'] as String? ?? '',
      department: empMap?['department'] as String? ?? j['department'] as String? ?? '',
      role: empMap?['role'] as String? ?? j['role'] as String? ?? '',
      joiningDate: _date(j['joiningDate']),
      candidateId: j['candidateId'] as String?,
      offerId: j['offerId'] as String?,
      status: j['status'] as String? ?? 'in_progress',
      startedOn: _date(j['startedOn']),
      completedOn: _date(j['completedOn']),
      tasks: ((j['tasks'] as List?) ?? const [])
          .map((e) => OnboardingTask.fromJson(e as Map<String, dynamic>))
          .toList(),
      documents: ((j['documents'] as List?) ?? const [])
          .map((e) => OnboardingDocument.fromJson(e as Map<String, dynamic>))
          .toList(),
      orientation: j['orientation'] is Map
          ? OnboardingOrientation.fromJson(Map<String, dynamic>.from(j['orientation'] as Map))
          : null,
    );
  }
}

/// Orientation progress shown on the new-hire board (2026-12-02).
class OnboardingOrientation {
  final String roleTitle;
  final String status;
  final int signedDays;
  final int totalDays;

  const OnboardingOrientation({this.roleTitle = '', this.status = '', this.signedDays = 0, this.totalDays = 0});

  factory OnboardingOrientation.fromJson(Map<String, dynamic> j) => OnboardingOrientation(
        roleTitle: j['roleTitle'] as String? ?? '',
        status: j['status'] as String? ?? '',
        signedDays: (j['signedDays'] as num?)?.toInt() ?? 0,
        totalDays: (j['totalDays'] as num?)?.toInt() ?? 0,
      );
}

/// An HR-editable onboarding template (2026-12-02). department '' = default.
class OnboardingTemplateStep {
  final String title;
  final bool assignsOrientation;
  const OnboardingTemplateStep({required this.title, this.assignsOrientation = false});

  factory OnboardingTemplateStep.fromJson(Map<String, dynamic> j) =>
      OnboardingTemplateStep(title: j['title'] as String? ?? '', assignsOrientation: j['assignsOrientation'] as bool? ?? false);

  Map<String, dynamic> toJson() => {'title': title, 'assignsOrientation': assignsOrientation};
}

class OnboardingTemplateDoc {
  final String name;
  final bool required;
  const OnboardingTemplateDoc({required this.name, this.required = true});

  factory OnboardingTemplateDoc.fromJson(Map<String, dynamic> j) =>
      OnboardingTemplateDoc(name: j['name'] as String? ?? '', required: j['required'] as bool? ?? true);

  Map<String, dynamic> toJson() => {'name': name, 'required': required};
}

class OnboardingTemplate {
  final String id; // '' = not saved yet (built-in)
  final String department; // '' = the default template
  final List<OnboardingTemplateStep> tasks;
  final List<OnboardingTemplateDoc> documents;
  final String updatedByName;
  final DateTime? updatedAt;

  const OnboardingTemplate({
    this.id = '',
    this.department = '',
    this.tasks = const [],
    this.documents = const [],
    this.updatedByName = '',
    this.updatedAt,
  });

  bool get isDefault => department.trim().isEmpty;

  factory OnboardingTemplate.fromJson(Map<String, dynamic> j) => OnboardingTemplate(
        id: j['_id'] as String? ?? '',
        department: j['department'] as String? ?? '',
        tasks: ((j['tasks'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => OnboardingTemplateStep.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        documents: ((j['documents'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => OnboardingTemplateDoc.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        updatedByName: j['updatedByName'] as String? ?? '',
        updatedAt: _date(j['updatedAt'])?.toLocal(),
      );
}

/// GET /onboarding/templates: the built-in list plus HR's saved templates.
class OnboardingTemplates {
  final OnboardingTemplate builtIn;
  final List<OnboardingTemplate> saved;
  const OnboardingTemplates({required this.builtIn, required this.saved});

  /// The default HR edits: their saved one, else the built-in list.
  OnboardingTemplate get defaultTemplate => saved.where((t) => t.isDefault).firstOrNull ?? builtIn;
  List<OnboardingTemplate> get departmentTemplates => saved.where((t) => !t.isDefault).toList()
    ..sort((a, b) => a.department.toLowerCase().compareTo(b.department.toLowerCase()));

  factory OnboardingTemplates.fromJson(Map<String, dynamic> j) => OnboardingTemplates(
        builtIn: OnboardingTemplate.fromJson(Map<String, dynamic>.from((j['builtIn'] as Map?) ?? const {})),
        saved: ((j['templates'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => OnboardingTemplate.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
}
