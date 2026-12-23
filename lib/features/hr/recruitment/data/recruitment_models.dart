// Recruitment models — mirror backend JobPost / Candidate / Offer.

const kCandidateStages = <String>['applied', 'screening', 'interview', 'offer', 'hired', 'rejected'];
const kCandidateSources = <String>[
  'website',
  'referral',
  'job_portal',
  'agency',
  'walk-in',
  'social',
  'linkedin',
  'meta',
  'instagram',
  'facebook',
  'campus',
  'other',
];
const kJobPostStatuses = <String>['open', 'on_hold', 'closed'];
const kOfferStatuses = <String>['draft', 'sent', 'accepted', 'declined', 'withdrawn'];

String titleCase(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1).replaceAll('_', ' ');

double _d(dynamic v) => (v as num?)?.toDouble() ?? 0;
int _i(dynamic v) => (v as num?)?.toInt() ?? 0;
DateTime? _date(dynamic v) => (v == null) ? null : DateTime.tryParse(v.toString());
String _idOf(dynamic v) => v is Map ? ((v['_id'] as String?) ?? '') : ((v as String?) ?? '');
String _nameOf(dynamic v) => v is Map ? ((v['name'] as String?) ?? '') : '';

class JobPost {
  final String id;
  final String title;
  final String department;
  final String designationId;
  final String designationName;
  final String location;
  final String type;
  final int openings;
  final String description;
  final String status;
  final int candidateCount;
  /// Interview rounds in order (2026-12-03); the default three when the post has none.
  final List<String> interviewRounds;

  const JobPost({
    required this.id,
    this.title = '',
    this.department = '',
    this.designationId = '',
    this.designationName = '',
    this.location = '',
    this.type = 'full-time',
    this.openings = 1,
    this.description = '',
    this.status = 'open',
    this.candidateCount = 0,
    this.interviewRounds = kDefaultInterviewRounds,
  });

  factory JobPost.fromJson(Map<String, dynamic> j) => JobPost(
        id: j['_id'] as String? ?? j['id'] as String? ?? '',
        title: j['title'] as String? ?? '',
        department: j['department'] as String? ?? '',
        designationId: _idOf(j['designationId']),
        designationName: _nameOf(j['designationId']),
        location: j['location'] as String? ?? '',
        type: j['type'] as String? ?? 'full-time',
        openings: j['openings'] == null ? 1 : _i(j['openings']),
        description: j['description'] as String? ?? '',
        status: j['status'] as String? ?? 'open',
        candidateCount: _i(j['candidateCount']),
        interviewRounds: (j['interviewRounds'] as List?)?.map((e) => e.toString()).where((e) => e.trim().isNotEmpty).toList().nonEmptyOr(kDefaultInterviewRounds) ??
            kDefaultInterviewRounds,
      );
}

class Candidate {
  final String id;
  final String name;
  final String email;
  final String phone;
  final String jobPostId;
  final String jobTitle;
  final String source;
  final String referrer;
  final String stage;
  final int rating;
  final String resumeUrl;
  final String notes;
  /// Interview rounds (2026-12-03): current round (1-based) while in Interview,
  /// 'pending' or 'hold', and every round decision.
  final int interviewRound;
  final String roundStatus;
  final List<RoundDecision> roundHistory;
  /// Walk-in interview (HR metrics): the day HR set, and '' | scheduled | attended | no_show.
  final DateTime? walkInDate;
  final String walkInStatus;

  const Candidate({
    required this.id,
    this.name = '',
    this.email = '',
    this.phone = '',
    this.jobPostId = '',
    this.jobTitle = '',
    this.source = 'website',
    this.referrer = '',
    this.stage = 'applied',
    this.rating = 0,
    this.resumeUrl = '',
    this.notes = '',
    this.interviewRound = 1,
    this.roundStatus = 'pending',
    this.roundHistory = const [],
    this.walkInDate,
    this.walkInStatus = '',
  });

  bool get onHold => stage == 'interview' && roundStatus == 'hold';

  factory Candidate.fromJson(Map<String, dynamic> j) => Candidate(
        id: j['_id'] as String? ?? j['id'] as String? ?? '',
        name: j['name'] as String? ?? '',
        email: j['email'] as String? ?? '',
        phone: j['phone'] as String? ?? '',
        jobPostId: _idOf(j['jobPostId']),
        jobTitle: j['jobTitle'] as String? ?? '',
        source: j['source'] as String? ?? 'website',
        referrer: j['referrer'] as String? ?? '',
        stage: j['stage'] as String? ?? 'applied',
        rating: _i(j['rating']),
        resumeUrl: j['resumeUrl'] as String? ?? '',
        notes: j['notes'] as String? ?? '',
        interviewRound: j['interviewRound'] == null ? 1 : _i(j['interviewRound']).clamp(1, 99),
        roundStatus: j['roundStatus'] as String? ?? 'pending',
        roundHistory: ((j['roundHistory'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => RoundDecision.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        walkInDate: _date(j['walkInDate']),
        walkInStatus: j['walkInStatus'] as String? ?? '',
      );
}

class Offer {
  final String id;
  final String candidateId;
  final String candidateName;
  final String designation;
  final String department;
  final double salary;
  final double basicSalary;
  final double hra;
  final double incentive;
  final String incentiveNote;
  final String reportingTo;
  /// 0 = no probation (2026-12-16).
  final int probationMonths;
  /// Printed as "salary will be revised to …" after probation; 0 = not shown.
  final double salaryAfterProbation;
  /// One per line; a line starting with "- " is a bullet under the heading above.
  final List<String> responsibilities;
  final DateTime? joiningDate;
  final String status;
  final String employeeId;
  final String notes;
  /// Set when an accepted offer's candidate never joined (HR metrics).
  final DateTime? noShowAt;

  const Offer({
    required this.id,
    this.candidateId = '',
    this.candidateName = '',
    this.designation = '',
    this.department = '',
    this.salary = 0,
    this.basicSalary = 0,
    this.hra = 0,
    this.incentive = 0,
    this.incentiveNote = '',
    this.reportingTo = 'HR Manager',
    this.probationMonths = 3,
    this.salaryAfterProbation = 0,
    this.responsibilities = const [],
    this.joiningDate,
    this.status = 'draft',
    this.employeeId = '',
    this.notes = '',
    this.noShowAt,
  });

  /// Computed basic salary: if basicSalary is explicitly set > 0, use it;
  /// otherwise default to salary minus HRA (or full salary if no HRA).
  double get effectiveBasicSalary {
    if (basicSalary > 0) return basicSalary;
    if (hra > 0 && salary >= hra) return salary - hra;
    return salary;
  }

  factory Offer.fromJson(Map<String, dynamic> j) {
    final rawSalary = _d(j['salary']);
    final rawHra = _d(j['hra']);
    final rawBasic = _d(j['basicSalary']);
    final rawResp = j['responsibilities'] as List? ?? [];

    return Offer(
      id: j['_id'] as String? ?? j['id'] as String? ?? '',
      candidateId: _idOf(j['candidateId']),
      candidateName: j['candidateName'] as String? ?? '',
      designation: j['designation'] as String? ?? '',
      department: j['department'] as String? ?? '',
      salary: rawSalary,
      basicSalary: rawBasic > 0 ? rawBasic : (rawHra > 0 ? (rawSalary - rawHra) : rawSalary),
      hra: rawHra,
      incentive: _d(j['incentive']),
      incentiveNote: j['incentiveNote'] as String? ?? '',
      reportingTo: j['reportingTo'] as String? ?? 'HR Manager',
      // Missing on very old offers → 3; 0 now means "no probation".
      probationMonths: j['probationMonths'] == null ? 3 : _i(j['probationMonths']).clamp(0, 24),
      salaryAfterProbation: _d(j['salaryAfterProbation']),
      responsibilities: rawResp.map((e) => e.toString()).toList(),
      joiningDate: _date(j['joiningDate']),
      status: j['status'] as String? ?? 'draft',
      employeeId: _idOf(j['employeeId']),
      notes: j['notes'] as String? ?? '',
      noShowAt: _date(j['noShowAt']),
    );
  }
}

class RoleSkill {
  final String name;
  final double score;

  const RoleSkill({required this.name, this.score = 4.5});

  factory RoleSkill.fromJson(Map<String, dynamic> j) => RoleSkill(
        name: j['name'] as String? ?? '',
        score: _d(j['score']),
      );
}

class JobRole {
  final String id;
  final String roleCode;
  final String designation;
  final String shortTitle;
  final String dept;
  /// Department in the HR Departments master (null on older roles).
  final String? departmentId;
  /// Settings → Roles key a hire into this job gets as their CRM login ('' = self-service).
  final String crmRoleKey;
  final String band;
  final int tier;
  final String? parentId;
  final String reportsTo;
  final String team;
  final int headcount;
  final String purpose;
  final List<String> responsibilities;
  final String deliverables;
  final String exp;
  final String qual;
  final List<RoleSkill> skills;
  final List<String> competencies;
  final bool active;

  const JobRole({
    required this.id,
    this.roleCode = '',
    this.designation = '',
    this.shortTitle = '',
    this.dept = '',
    this.departmentId,
    this.crmRoleKey = '',
    this.band = 'L3',
    this.tier = 5,
    this.parentId,
    this.reportsTo = '',
    this.team = '',
    this.headcount = 1,
    this.purpose = '',
    this.responsibilities = const [],
    this.deliverables = '',
    this.exp = '2-4 yrs',
    this.qual = '',
    this.skills = const [],
    this.competencies = const [],
    this.active = true,
  });

  factory JobRole.fromJson(Map<String, dynamic> j) {
    final rawSkills = j['skills'] as List? ?? [];
    final rawResp = j['responsibilities'] as List? ?? [];
    final rawComp = j['competencies'] as List? ?? [];

    return JobRole(
      id: j['_id'] as String? ?? j['id'] as String? ?? '',
      roleCode: j['roleCode'] as String? ?? '',
      designation: j['designation'] as String? ?? '',
      shortTitle: j['shortTitle'] as String? ?? (j['designation'] as String? ?? ''),
      dept: j['dept'] as String? ?? '',
      departmentId: j['departmentId'] is Map
          ? (j['departmentId']['_id'] as String?)
          : (j['departmentId'] as String?),
      crmRoleKey: j['crmRoleKey'] as String? ?? '',
      band: j['band'] as String? ?? 'L3',
      tier: _i(j['tier']) == 0 ? 5 : _i(j['tier']),
      parentId: j['parentId'] as String?,
      reportsTo: j['reportsTo'] as String? ?? '',
      team: j['team'] as String? ?? '',
      headcount: _i(j['headcount']) == 0 ? 1 : _i(j['headcount']),
      purpose: j['purpose'] as String? ?? '',
      responsibilities: rawResp.map((e) => e.toString()).toList(),
      deliverables: j['deliverables'] as String? ?? '',
      exp: j['exp'] as String? ?? '2-4 yrs',
      qual: j['qual'] as String? ?? '',
      skills: rawSkills.map((e) => RoleSkill.fromJson(e as Map<String, dynamic>)).toList(),
      competencies: rawComp.map((e) => e.toString()).toList(),
      active: j['active'] as bool? ?? true,
    );
  }
}

class HiringPlan {
  final String id;
  final String? roleId;
  final String designation;
  final String department;
  final int openings;
  final String employmentType;
  final String reportingLine;
  final String businessJustification;
  final String jobDescription;
  final String requiredSkills;
  final String experienceBand;
  final String competencies;
  final String status; // 'draft', 'raised', 'approved', 'rejected'
  final DateTime? raisedAt;
  final DateTime? approvedAt;
  final String rejectionReason;

  const HiringPlan({
    required this.id,
    this.roleId,
    this.designation = '',
    this.department = '',
    this.openings = 1,
    this.employmentType = 'Full-time',
    this.reportingLine = '',
    this.businessJustification = '',
    this.jobDescription = '',
    this.requiredSkills = '',
    this.experienceBand = '',
    this.competencies = '',
    this.status = 'draft',
    this.raisedAt,
    this.approvedAt,
    this.rejectionReason = '',
  });

  factory HiringPlan.fromJson(Map<String, dynamic> j) => HiringPlan(
        id: j['_id'] as String? ?? j['id'] as String? ?? '',
        roleId: _idOf(j['roleId']),
        designation: j['designation'] as String? ?? '',
        department: j['department'] as String? ?? '',
        openings: _i(j['openings']) == 0 ? 1 : _i(j['openings']),
        employmentType: j['employmentType'] as String? ?? 'Full-time',
        reportingLine: j['reportingLine'] as String? ?? '',
        businessJustification: j['businessJustification'] as String? ?? '',
        jobDescription: j['jobDescription'] as String? ?? '',
        requiredSkills: j['requiredSkills'] as String? ?? '',
        experienceBand: j['experienceBand'] as String? ?? '',
        competencies: j['competencies'] as String? ?? '',
        status: j['status'] as String? ?? 'draft',
        raisedAt: _date(j['raisedAt']),
        approvedAt: _date(j['approvedAt']),
        rejectionReason: j['rejectionReason'] as String? ?? '',
      );
}

/// Offer letter responsibilities from a job post's JD (2026-12-03). When the JD
/// has a "Responsibilities" heading, the lines under it (up to the next heading
/// such as "Requirements:" / "Benefits:"); otherwise every line. Bullets and
/// numbering are removed.
///
/// 2026-12-16: when the JD is written as headings each followed by 2+ bullet
/// points (like the office offer letters), the structure is kept — headings
/// as plain lines, their points as "- " lines — so the letter prints
/// "1.Heading" with bullets under it. A heading inside the section may end in
/// ":" when bullets follow it.
List<String> responsibilitiesFromJd(String jd) {
  final lines = jd.replaceAll('\r', '').split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
  if (lines.isEmpty) return const [];
  bool isHeading(String l) => l.endsWith(':') && l.length <= 60;
  bool isBullet(String l) => isResponsibilityBullet(l);
  final start = lines.indexWhere((l) => isHeading(l) && RegExp(r'responsibilit|duties|key result', caseSensitive: false).hasMatch(l));
  final stopRx = RegExp(r'requirement|qualification|benefit|skill|experience|eligib|about|perk|salary|compensation|apply|we offer|who you are|education',
      caseSensitive: false);
  final picked = <String>[];
  if (start >= 0) {
    final rest = lines.skip(start + 1).toList();
    for (var i = 0; i < rest.length; i++) {
      final l = rest[i];
      final nextIsBullet = i + 1 < rest.length && isBullet(rest[i + 1]);
      if (isHeading(l) && (stopRx.hasMatch(l) || !nextIsBullet)) break;
      picked.add(l);
    }
  } else {
    picked.addAll(lines.where((l) => !isHeading(l)));
  }
  // Structured = some heading line is followed by at least two bullet lines.
  var structured = false;
  for (var i = 0; i + 2 < picked.length && !structured; i++) {
    structured = !isBullet(picked[i]) && isBullet(picked[i + 1]) && isBullet(picked[i + 2]);
  }
  final out = <String>[];
  for (final l in picked) {
    final bullet = isBullet(l);
    var text = l.replaceFirst(RegExp(r'^(?:[•▪●◦‣*\-–]|\d{1,2}[.)])\s*'), '').trim();
    if (structured && !bullet && text.endsWith(':')) text = text.substring(0, text.length - 1).trim();
    if (text.isEmpty) continue;
    out.add(structured && bullet ? '- $text' : text);
  }
  return out.take(structured ? 80 : 25).toList();
}

/// True for a responsibility line that is a bullet point ("- x", "• x", "● x", "* x", "– x").
bool isResponsibilityBullet(String line) => RegExp(r'^\s*[•▪●◦‣*\-–]\s*').hasMatch(line) && line.trim().length > 1;

/// A numbered heading on the offer letter with its bullet points.
class ResponsibilitySection {
  final String title; // '' = bullets with no heading above them
  final List<String> bullets;
  const ResponsibilitySection(this.title, this.bullets);
}

/// Groups offer responsibilities into numbered headings with bullets
/// (2026-12-16). Lines starting with a bullet mark go under the heading above;
/// every other line starts a new heading (a leading "3." is dropped — the
/// letter numbers them). Old flat lists → one heading per line, no bullets.
List<ResponsibilitySection> responsibilitySections(List<String> lines) {
  final out = <ResponsibilitySection>[];
  for (final raw in lines) {
    final l = raw.trim();
    if (l.isEmpty) continue;
    if (isResponsibilityBullet(l)) {
      final text = l.replaceFirst(RegExp(r'^[•▪●◦‣*\-–]\s*'), '').trim();
      if (text.isEmpty) continue;
      if (out.isEmpty) out.add(ResponsibilitySection('', []));
      out.last.bullets.add(text);
    } else {
      out.add(ResponsibilitySection(l.replaceFirst(RegExp(r'^\d{1,2}\s*[.)]\s*'), '').trim(), []));
    }
  }
  return out;
}

/// "TWO (2) months", "ONE (1) month" — probation wording on the offer letter.
String probationMonthsWords(int months) {
  const words = ['ZERO', 'ONE', 'TWO', 'THREE', 'FOUR', 'FIVE', 'SIX', 'SEVEN', 'EIGHT', 'NINE', 'TEN', 'ELEVEN', 'TWELVE'];
  final w = months >= 0 && months < words.length ? words[months] : '$months';
  return '$w ($months) ${months == 1 ? 'month' : 'months'}';
}

// ── Interview rounds (2026-12-03) ───────────────────────────────────────────

const kDefaultInterviewRounds = <String>['HR screening', 'Practical / Technical', 'Final with management'];

extension _NonEmptyOr on List<String> {
  List<String> nonEmptyOr(List<String> fallback) => isEmpty ? fallback : this;
}

/// One round decision on a candidate: shortlist / hold / reject.
class RoundDecision {
  final int round;
  final String roundName;
  final String decision;
  final int rating;
  final String notes;
  final String byName;
  final DateTime? at;

  const RoundDecision({
    required this.round,
    this.roundName = '',
    this.decision = '',
    this.rating = 0,
    this.notes = '',
    this.byName = '',
    this.at,
  });

  factory RoundDecision.fromJson(Map<String, dynamic> j) => RoundDecision(
        round: _i(j['round']),
        roundName: j['roundName'] as String? ?? '',
        decision: j['decision'] as String? ?? '',
        rating: _i(j['rating']),
        notes: j['notes'] as String? ?? '',
        byName: j['byName'] as String? ?? '',
        at: _date(j['at'])?.toLocal(),
      );
}

/// The rounds that apply to [c]: their job post's, else the default three.
List<String> roundsForCandidate(Candidate c, List<JobPost> posts) {
  final p = posts.where((x) => x.id == c.jobPostId).firstOrNull;
  return p?.interviewRounds ?? kDefaultInterviewRounds;
}

/// "Round 2 of 3 · Practical / Technical" — the round clamped to the post's rounds.
String roundLabel(Candidate c, List<String> rounds) {
  final r = c.interviewRound.clamp(1, rounds.length);
  return 'Round $r of ${rounds.length} · ${rounds[r - 1]}';
}
