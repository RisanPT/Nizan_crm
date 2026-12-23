// Offboarding models — mirror backend/models/Offboarding.js.

const kOffboardingReasons = <String>['resignation', 'termination', 'retirement', 'end_of_contract', 'absconding', 'other'];

String offboardingReasonLabel(String r) {
  switch (r) {
    case 'resignation':
      return 'Resignation';
    case 'termination':
      return 'Termination';
    case 'retirement':
      return 'Retirement';
    case 'end_of_contract':
      return 'End of contract';
    case 'absconding':
      return 'Absconding';
    default:
      return 'Other';
  }
}

double _d(dynamic v) => (v as num?)?.toDouble() ?? 0;
DateTime? _date(dynamic v) => (v == null) ? null : DateTime.tryParse(v.toString())?.toLocal();

/// Exit documents HR issues from an exit (2026-12-03). A checklist item linked
/// to one (docKey) is ticked when the document is issued.
const kExitDocs = <String, String>{
  'final_payslip': 'Final payslip',
  'experience_letter': 'Experience & relieving certificate',
  'salary_certificate': 'Salary certificate',
  'settlement_statement': 'Full & final settlement statement',
};

class ClearanceItem {
  final String label;
  final bool cleared;
  final String owner;
  final String docKey; // '' or a kExitDocs key
  const ClearanceItem({required this.label, this.cleared = false, this.owner = '', this.docKey = ''});

  factory ClearanceItem.fromJson(Map<String, dynamic> j) => ClearanceItem(
        label: j['label'] as String? ?? '',
        cleared: j['cleared'] as bool? ?? false,
        owner: j['owner'] as String? ?? '',
        docKey: j['docKey'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {'label': label, 'cleared': cleared, 'owner': owner, 'docKey': docKey};

  ClearanceItem copyWith({bool? cleared}) =>
      ClearanceItem(label: label, cleared: cleared ?? this.cleared, owner: owner, docKey: docKey);
}

class IssuedExitDoc {
  final String key;
  final DateTime? issuedAt;
  final String issuedByName;
  const IssuedExitDoc({required this.key, this.issuedAt, this.issuedByName = ''});

  factory IssuedExitDoc.fromJson(Map<String, dynamic> j) => IssuedExitDoc(
        key: j['key'] as String? ?? '',
        issuedAt: _date(j['issuedAt']),
        issuedByName: j['issuedByName'] as String? ?? '',
      );
}

class Offboarding {
  final String id;
  final String employeeId;
  final String employeeName;
  final String department;
  final String reason;
  final DateTime? lastWorkingDay;
  final String status; // in_progress | completed
  final List<ClearanceItem> clearanceItems;
  final double finalSettlementAmount;
  final bool settlementPaid;
  final bool experienceLetterIssued;
  final String notes;
  final List<IssuedExitDoc> issuedDocs;

  /// When [key] was issued, or null. The experience letter also counts the old flag.
  IssuedExitDoc? issued(String key) {
    final hit = issuedDocs.where((d) => d.key == key).firstOrNull;
    if (hit != null) return hit;
    if (key == 'experience_letter' && experienceLetterIssued) return const IssuedExitDoc(key: 'experience_letter');
    return null;
  }

  const Offboarding({
    required this.id,
    this.employeeId = '',
    this.employeeName = '',
    this.department = '',
    this.reason = 'resignation',
    this.lastWorkingDay,
    this.status = 'in_progress',
    this.clearanceItems = const [],
    this.finalSettlementAmount = 0,
    this.settlementPaid = false,
    this.experienceLetterIssued = false,
    this.notes = '',
    this.issuedDocs = const [],
  });

  int get clearedCount => clearanceItems.where((c) => c.cleared).length;

  factory Offboarding.fromJson(Map<String, dynamic> j) {
    final emp = j['employeeId'];
    final empMap = emp is Map<String, dynamic> ? emp : null;
    return Offboarding(
      id: j['_id'] as String? ?? j['id'] as String? ?? '',
      employeeId: empMap != null ? (empMap['_id'] as String? ?? '') : (emp as String? ?? ''),
      employeeName: empMap?['name'] as String? ?? j['employeeName'] as String? ?? '',
      department: empMap?['department'] as String? ?? j['department'] as String? ?? '',
      reason: j['reason'] as String? ?? 'resignation',
      lastWorkingDay: _date(j['lastWorkingDay']),
      status: j['status'] as String? ?? 'in_progress',
      clearanceItems: ((j['clearanceItems'] as List?) ?? const [])
          .map((e) => ClearanceItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      finalSettlementAmount: _d(j['finalSettlementAmount']),
      settlementPaid: j['settlementPaid'] as bool? ?? false,
      experienceLetterIssued: j['experienceLetterIssued'] as bool? ?? false,
      notes: j['notes'] as String? ?? '',
      issuedDocs: ((j['issuedDocs'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => IssuedExitDoc.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

const offboardingReasons = kOffboardingReasons;

/// GET /api/offboarding/:id/settlement — prorated unpaid salary for the exit
/// month (1st → last working day, calendar days). Owner rule: nothing else
/// (no leave encashment, gratuity or recoveries).
class OffboardingSettlement {
  final int year;
  final int month;
  final int daysInMonth;
  final int daysWorked;
  final double baseSalary;
  final double allowances;
  final double proratedBase;
  final double proratedAllowances;
  final double amount;
  final String lastWorkingDay; // YYYY-MM-DD
  final bool payrollLocked;
  final bool canCreateSlip;
  final String? existingSlipStatus;
  final double? existingSlipNet;
  /// The exit month's salary slip as stored (for the final payslip PDF).
  final Map<String, dynamic>? slipJson;
  final List<String> warnings;

  const OffboardingSettlement({
    required this.year,
    required this.month,
    required this.daysInMonth,
    required this.daysWorked,
    required this.baseSalary,
    required this.allowances,
    required this.proratedBase,
    required this.proratedAllowances,
    required this.amount,
    required this.lastWorkingDay,
    this.payrollLocked = false,
    this.canCreateSlip = false,
    this.existingSlipStatus,
    this.existingSlipNet,
    this.slipJson,
    this.warnings = const [],
  });

  factory OffboardingSettlement.fromJson(Map<String, dynamic> j) {
    final slip = j['existingSlip'];
    final slipMap = slip is Map<String, dynamic> ? slip : null;
    return OffboardingSettlement(
      year: (j['year'] as num?)?.toInt() ?? 0,
      month: (j['month'] as num?)?.toInt() ?? 0,
      daysInMonth: (j['daysInMonth'] as num?)?.toInt() ?? 0,
      daysWorked: (j['daysWorked'] as num?)?.toInt() ?? 0,
      baseSalary: _d(j['baseSalary']),
      allowances: _d(j['allowances']),
      proratedBase: _d(j['proratedBase']),
      proratedAllowances: _d(j['proratedAllowances']),
      amount: _d(j['amount']),
      lastWorkingDay: j['lastWorkingDay']?.toString() ?? '',
      payrollLocked: j['payrollLocked'] as bool? ?? false,
      canCreateSlip: j['canCreateSlip'] as bool? ?? false,
      existingSlipStatus: slipMap?['status'] as String?,
      existingSlipNet: slipMap == null ? null : _d(slipMap['netAmount']),
      slipJson: j['slip'] is Map ? Map<String, dynamic>.from(j['slip'] as Map) : null,
      warnings: ((j['warnings'] as List?) ?? const []).map((e) => e.toString()).toList(),
    );
  }
}

/// HR-editable exit checklist template (2026-12-03). department '' = default.
class ClearanceTemplateItem {
  final String label;
  final String docKey;
  const ClearanceTemplateItem({required this.label, this.docKey = ''});

  factory ClearanceTemplateItem.fromJson(Map<String, dynamic> j) =>
      ClearanceTemplateItem(label: j['label'] as String? ?? '', docKey: j['docKey'] as String? ?? '');

  Map<String, dynamic> toJson() => {'label': label, 'docKey': docKey};
}

class ClearanceTemplate {
  final String id; // '' = built-in, not saved
  final String department;
  final List<ClearanceTemplateItem> items;
  final String updatedByName;
  const ClearanceTemplate({this.id = '', this.department = '', this.items = const [], this.updatedByName = ''});

  bool get isDefault => department.trim().isEmpty;

  factory ClearanceTemplate.fromJson(Map<String, dynamic> j) => ClearanceTemplate(
        id: j['_id'] as String? ?? '',
        department: j['department'] as String? ?? '',
        items: ((j['items'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => ClearanceTemplateItem.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        updatedByName: j['updatedByName'] as String? ?? '',
      );
}

class ClearanceTemplates {
  final ClearanceTemplate builtIn;
  final List<ClearanceTemplate> saved;
  const ClearanceTemplates({required this.builtIn, required this.saved});

  ClearanceTemplate get defaultTemplate => saved.where((t) => t.isDefault).firstOrNull ?? builtIn;
  List<ClearanceTemplate> get departmentTemplates => saved.where((t) => !t.isDefault).toList()
    ..sort((a, b) => a.department.toLowerCase().compareTo(b.department.toLowerCase()));

  factory ClearanceTemplates.fromJson(Map<String, dynamic> j) => ClearanceTemplates(
        builtIn: ClearanceTemplate.fromJson(Map<String, dynamic>.from((j['builtIn'] as Map?) ?? const {})),
        saved: ((j['templates'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => ClearanceTemplate.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
}
