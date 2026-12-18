// The Creative Director dashboard (backend GET /api/creative/overview; every number is counted in backend
// utils/creativeDashboard.js — this file only reads it).

int _i(dynamic v) => (v as num?)?.toInt() ?? 0;
int? _iN(dynamic v) => (v as num?)?.toInt();
double? _dN(dynamic v) => (v as num?)?.toDouble();
String _s(dynamic v) => v?.toString() ?? '';
bool _b(dynamic v) => v == true;
Map<String, dynamic> _m(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Map<String, dynamic>> _l(dynamic v) => ((v as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
List<double> _nums(dynamic v) => ((v as List?) ?? const []).map((e) => (e as num?)?.toDouble() ?? 0).toList();

/// One KPI card: the value (null = nothing to show, e.g. no reach for a rate), the change against the period before (null = nothing
/// to compare with) and a daily sparkline.
class CreativeKpi {
  const CreativeKpi({this.value, this.change, this.spark = const []});
  final double? value;
  final int? change;
  final List<double> spark;
  factory CreativeKpi.fromJson(Map<String, dynamic> j) => CreativeKpi(value: _dN(j['value']), change: _iN(j['change']), spark: _nums(j['spark']));
}

class CreativeKpis {
  const CreativeKpis({
    required this.activeProjects,
    required this.concepts,
    required this.approved,
    required this.published,
    required this.reach,
    required this.engagementRate,
  });
  final CreativeKpi activeProjects, concepts, approved, published, reach, engagementRate;
  factory CreativeKpis.fromJson(Map<String, dynamic> j) => CreativeKpis(
    activeProjects: CreativeKpi.fromJson(_m(j['activeProjects'])),
    concepts: CreativeKpi.fromJson(_m(j['concepts'])),
    approved: CreativeKpi.fromJson(_m(j['approved'])),
    published: CreativeKpi.fromJson(_m(j['published'])),
    reach: CreativeKpi.fromJson(_m(j['reach'])),
    engagementRate: CreativeKpi.fromJson(_m(j['engagementRate'])),
  );
}

class WorkflowStage {
  const WorkflowStage({required this.key, required this.label, required this.points, required this.count, required this.period, required this.parts});
  final String key, label;
  final List<String> points;
  final int count;

  /// true = counts what happened in the range (research, publishing, results, reviews); false = what is waiting at that stage now
  final bool period;
  final List<({String label, int count})> parts;
  factory WorkflowStage.fromJson(Map<String, dynamic> j) => WorkflowStage(
    key: _s(j['key']),
    label: _s(j['label']),
    points: ((j['points'] as List?) ?? const []).map(_s).toList(),
    count: _i(j['count']),
    period: _b(j['period']),
    parts: [for (final p in _l(j['parts'])) (label: _s(p['label']), count: _i(p['count']))],
  );

  /// "2 shoots · 3 posts" — the parts that have something, or the single part as it is.
  String get detail {
    final shown = parts.where((p) => p.count > 0).toList();
    if (shown.isEmpty) return parts.isEmpty ? '' : (period ? 'None this period' : 'Nothing waiting');
    return shown.map((p) => '${p.count} ${p.label}').join(' · ');
  }
}

class CreativeProject {
  const CreativeProject({
    required this.id,
    required this.title,
    required this.brand,
    required this.category,
    required this.status,
    required this.statusLabel,
    required this.stage,
    required this.progress,
    required this.shootDate,
    required this.dueDate,
    required this.coverUrl,
    required this.delayed,
  });
  final String id, title, brand, category, status, statusLabel, stage, shootDate, dueDate, coverUrl;
  final int progress;
  final bool delayed;
  factory CreativeProject.fromJson(Map<String, dynamic> j) => CreativeProject(
    id: _s(j['id']),
    title: _s(j['title']),
    brand: _s(j['brand']),
    category: _s(j['category']),
    status: _s(j['status']),
    statusLabel: _s(j['statusLabel']),
    stage: _s(j['stage']),
    progress: _i(j['progress']),
    shootDate: _s(j['shootDate']),
    dueDate: _s(j['dueDate']),
    coverUrl: _s(j['coverUrl']),
    delayed: _b(j['delayed']),
  );
}

class CalendarPost {
  const CalendarPost({required this.id, required this.title, required this.platform, required this.contentType, required this.status, required this.time});
  final String id, title, platform, contentType, status;

  /// 'HH:MM' (IST), '' for a post planned for the day only
  final String time;
  factory CalendarPost.fromJson(Map<String, dynamic> j) => CalendarPost(
    id: _s(j['id']),
    title: _s(j['title']),
    platform: _s(j['platform']),
    contentType: _s(j['contentType']),
    status: _s(j['status']),
    time: _s(j['time']),
  );
}

class CalendarDay {
  const CalendarDay({required this.day, required this.items});
  final String day;
  final List<CalendarPost> items;
  factory CalendarDay.fromJson(Map<String, dynamic> j) => CalendarDay(day: _s(j['day']), items: [for (final i in _l(j['items'])) CalendarPost.fromJson(i)]);
}

class PerformanceDay {
  const PerformanceDay({required this.day, required this.reach, required this.engagements, required this.views, required this.saves});
  final String day;
  final int reach, engagements, views, saves;
  factory PerformanceDay.fromJson(Map<String, dynamic> j) =>
      PerformanceDay(day: _s(j['day']), reach: _i(j['reach']), engagements: _i(j['engagements']), views: _i(j['views']), saves: _i(j['saves']));
}

class CreativePerformance {
  const CreativePerformance({required this.totals, required this.change, required this.trend});
  final Map<String, int> totals;
  final Map<String, int?> change;
  final List<PerformanceDay> trend;
  factory CreativePerformance.fromJson(Map<String, dynamic> j) => CreativePerformance(
    totals: _m(j['totals']).map((k, v) => MapEntry(k, _i(v))),
    change: _m(j['change']).map((k, v) => MapEntry(k, _iN(v))),
    trend: [for (final d in _l(j['trend'])) PerformanceDay.fromJson(d)],
  );
}

class TopPost {
  const TopPost({
    required this.id,
    required this.title,
    required this.platform,
    required this.contentType,
    required this.thumbUrl,
    required this.permalink,
    required this.reach,
    required this.engagements,
    this.er,
  });
  final String id, title, platform, contentType, thumbUrl, permalink;
  final int reach, engagements;
  final double? er;
  factory TopPost.fromJson(Map<String, dynamic> j) => TopPost(
    id: _s(j['id']),
    title: _s(j['title']),
    platform: _s(j['platform']),
    contentType: _s(j['contentType']),
    thumbUrl: _s(j['thumbUrl']),
    permalink: _s(j['permalink']),
    reach: _i(j['reach']),
    engagements: _i(j['engagements']),
    er: _dN(j['er']),
  );
}

class CreativeTask {
  const CreativeTask({
    required this.id,
    required this.title,
    required this.assignee,
    required this.assigneeId,
    required this.status,
    required this.priority,
    required this.dueDate,
    required this.overdue,
    this.isJob = false,
  });
  final String id, title, assignee, assigneeId, status, priority, dueDate;
  final bool overdue;

  /// Made for an edit job or a work's footage (backend services/taskJobs.js): it moves with that work, so no status menu here.
  final bool isJob;
  factory CreativeTask.fromJson(Map<String, dynamic> j) => CreativeTask(
    id: _s(j['id']),
    title: _s(j['title']),
    assignee: _s(j['assignee']),
    assigneeId: _s(j['assigneeId']),
    status: _s(j['status']),
    priority: _s(j['priority']),
    dueDate: _s(j['dueDate']),
    overdue: _b(j['overdue']),
    isJob: j['job'] is Map,
  );
}

class PendingApproval {
  const PendingApproval({required this.type, required this.id, required this.title, required this.sub, required this.thumbUrl, required this.waitingDays});

  /// 'asset' (a gallery asset in review) or 'post' (a Socials post in review)
  final String type, id, title, sub, thumbUrl;
  final int waitingDays;
  factory PendingApproval.fromJson(Map<String, dynamic> j) => PendingApproval(
    type: _s(j['type']),
    id: _s(j['id']),
    title: _s(j['title']),
    sub: _s(j['sub']),
    thumbUrl: _s(j['thumbUrl']),
    waitingDays: _i(j['waitingDays']),
  );
}

class CreativeMonth {
  const CreativeMonth({required this.month, required this.projectsCompleted, required this.contentPublished, required this.avgApprovalHours});
  final String month;
  final CreativeKpi projectsCompleted, contentPublished, avgApprovalHours;
  factory CreativeMonth.fromJson(Map<String, dynamic> j) => CreativeMonth(
    month: _s(j['month']),
    projectsCompleted: CreativeKpi.fromJson(_m(j['projectsCompleted'])),
    contentPublished: CreativeKpi.fromJson(_m(j['contentPublished'])),
    avgApprovalHours: CreativeKpi.fromJson(_m(j['avgApprovalHours'])),
  );
}

class CreativeOverview {
  const CreativeOverview({
    required this.from,
    required this.to,
    required this.today,
    required this.canManage,
    required this.kpis,
    required this.workflow,
    required this.projects,
    required this.calendarFrom,
    required this.calendar,
    required this.performance,
    required this.top,
    required this.tasks,
    required this.tasksTotal,
    required this.tasksOverdue,
    required this.approvals,
    required this.approvalsTotal,
    required this.month,
  });
  final String from, to, today, calendarFrom;

  /// May approve, send back and assign (the Creative Director, a Marketing manager); leadership only reads.
  final bool canManage;
  final CreativeKpis kpis;
  final List<WorkflowStage> workflow;
  final List<CreativeProject> projects;
  final List<CalendarDay> calendar;
  final CreativePerformance performance;
  final List<TopPost> top;
  final List<CreativeTask> tasks;
  final int tasksTotal, tasksOverdue;
  final List<PendingApproval> approvals;
  final int approvalsTotal;
  final CreativeMonth month;

  factory CreativeOverview.fromJson(Map<String, dynamic> j) {
    final cal = _m(j['calendar']);
    final tasks = _m(j['tasks']);
    final ap = _m(j['approvals']);
    return CreativeOverview(
      from: _s(j['from']),
      to: _s(j['to']),
      today: _s(j['today']),
      canManage: _b(j['canManage']),
      kpis: CreativeKpis.fromJson(_m(j['kpis'])),
      workflow: [for (final s in _l(j['workflow'])) WorkflowStage.fromJson(s)],
      projects: [for (final p in _l(j['projects'])) CreativeProject.fromJson(p)],
      calendarFrom: _s(cal['from']),
      calendar: [for (final d in _l(cal['days'])) CalendarDay.fromJson(d)],
      performance: CreativePerformance.fromJson(_m(j['performance'])),
      top: [for (final t in _l(j['top'])) TopPost.fromJson(t)],
      tasks: [for (final t in _l(tasks['items'])) CreativeTask.fromJson(t)],
      tasksTotal: _i(tasks['total']),
      tasksOverdue: _i(tasks['overdue']),
      approvals: [for (final a in _l(ap['items'])) PendingApproval.fromJson(a)],
      approvalsTotal: _i(ap['total']),
      month: CreativeMonth.fromJson(_m(j['month'])),
    );
  }
}

/// Who a task can be given to, and its categories (backend GET /marketing/team/tasks → canAssign, assignees, categories).
class TaskAssignSetup {
  const TaskAssignSetup({required this.canAssign, required this.assignees, required this.categories});
  final bool canAssign;
  final List<({String id, String name})> assignees;
  final List<({String id, String name})> categories;
  factory TaskAssignSetup.fromJson(Map<String, dynamic> j) => TaskAssignSetup(
    canAssign: _b(j['canAssign']),
    assignees: [for (final a in _l(j['assignees'])) (id: _s(a['id']), name: _s(a['name']))],
    categories: [for (final c in _l(j['categories'])) (id: _s(c['id']), name: _s(c['name']))],
  );
}
