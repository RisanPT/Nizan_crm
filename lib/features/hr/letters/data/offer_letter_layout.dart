// The offer letter as movable sections (2026-12-23). HR edits these in
// OfferLetterEditor; generateOfferLetterPdf prints them. Mirrors
// OfferLetterTemplate.js.
import 'dart:convert';

import 'package:intl/intl.dart';
import 'package:nizan_crm/features/hr/recruitment/data/recruitment_models.dart';

enum LetterSectionKind {
  text('Text'),
  responsibilities('Responsibilities'),
  salary('Salary table'),
  signatures('Signatures');

  const LetterSectionKind(this.label);
  final String label;

  static LetterSectionKind parse(Object? v) =>
      values.firstWhere((k) => k.name == v, orElse: () => LetterSectionKind.text);
}

/// Space between the lines and points of a section.
enum LetterSpacing {
  compact('Tight', 1.2, 2),
  normal('Normal', 2.2, 3.5),
  wide('Wide', 4, 9);

  const LetterSpacing(this.label, this.line, this.paragraph);
  final String label;
  final double line;
  final double paragraph;

  static LetterSpacing parse(Object? v) => values.firstWhere((k) => k.name == v, orElse: () => LetterSpacing.normal);
}

/// One line of the signature block: company side and candidate side.
class SignatureRow {
  const SignatureRow({this.left = '', this.right = '', this.boldLeft = false, this.boldRight = false});
  final String left;
  final String right;
  final bool boldLeft;
  final bool boldRight;

  factory SignatureRow.fromJson(Map<String, dynamic> j) => SignatureRow(
        left: j['left']?.toString() ?? '',
        right: j['right']?.toString() ?? '',
        boldLeft: j['boldLeft'] == true,
        boldRight: j['boldRight'] == true,
      );

  Map<String, dynamic> toJson() => {'left': left, 'right': right, 'boldLeft': boldLeft, 'boldRight': boldRight};

  SignatureRow copyWith({String? left, String? right, bool? boldLeft, bool? boldRight}) => SignatureRow(
        left: left ?? this.left,
        right: right ?? this.right,
        boldLeft: boldLeft ?? this.boldLeft,
        boldRight: boldRight ?? this.boldRight,
      );
}

class LetterSection {
  const LetterSection({
    required this.id,
    this.kind = LetterSectionKind.text,
    this.title = '',
    this.body = '',
    this.rows = const [],
    this.spaceBefore = 0,
    this.spacing = LetterSpacing.normal,
    this.pageBreakBefore = false,
    this.onlyWithProbation = false,
  });

  final String id;
  final LetterSectionKind kind;

  /// Printed as the bold underlined heading; '' = no heading.
  final String title;

  /// Quill Delta JSON (text sections only).
  final String body;
  final List<SignatureRow> rows;

  /// Points of empty space above the section.
  final int spaceBefore;
  final LetterSpacing spacing;
  final bool pageBreakBefore;

  /// Left out when the offer has no probation.
  final bool onlyWithProbation;

  static const maxSpace = 300;

  factory LetterSection.fromJson(Map<String, dynamic> j) => LetterSection(
        id: j['id']?.toString() ?? '',
        kind: LetterSectionKind.parse(j['kind']),
        title: j['title']?.toString() ?? '',
        body: j['body']?.toString() ?? '',
        rows: [
          for (final r in (j['rows'] as List? ?? const []))
            if (r is Map) SignatureRow.fromJson(Map<String, dynamic>.from(r)),
        ],
        spaceBefore: ((j['spaceBefore'] as num?)?.round() ?? 0).clamp(0, maxSpace),
        spacing: LetterSpacing.parse(j['spacing']),
        pageBreakBefore: j['pageBreakBefore'] == true,
        onlyWithProbation: j['onlyWithProbation'] == true,
      );

  static List<LetterSection> listFrom(Object? raw) => [
        for (final s in (raw is List ? raw : const []))
          if (s is Map) LetterSection.fromJson(Map<String, dynamic>.from(s)),
      ];

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'title': title,
        'body': body,
        if (kind == LetterSectionKind.signatures) 'rows': [for (final r in rows) r.toJson()],
        'spaceBefore': spaceBefore,
        'spacing': spacing.name,
        'pageBreakBefore': pageBreakBefore,
        'onlyWithProbation': onlyWithProbation,
      };

  LetterSection copyWith({
    String? id,
    String? title,
    String? body,
    List<SignatureRow>? rows,
    int? spaceBefore,
    LetterSpacing? spacing,
    bool? pageBreakBefore,
    bool? onlyWithProbation,
  }) =>
      LetterSection(
        id: id ?? this.id,
        kind: kind,
        title: title ?? this.title,
        body: body ?? this.body,
        rows: rows ?? this.rows,
        spaceBefore: (spaceBefore ?? this.spaceBefore).clamp(0, maxSpace),
        spacing: spacing ?? this.spacing,
        pageBreakBefore: pageBreakBefore ?? this.pageBreakBefore,
        onlyWithProbation: onlyWithProbation ?? this.onlyWithProbation,
      );

  /// Name in the editor list: the heading, else the first words of the text.
  String get displayName {
    if (title.trim().isNotEmpty) return title.trim().replaceAll(RegExp(r'\s*:-?$'), '');
    if (kind != LetterSectionKind.text) return kind.label;
    for (final l in letterLines(body)) {
      final t = l.text.trim();
      if (t.isNotEmpty) return t.length > 60 ? '${t.substring(0, 60)}…' : t;
    }
    return 'Empty text';
  }
}

// ── Formatted text ──────────────────────────────────────────────────────────

class LetterRun {
  const LetterRun(this.text, this.attrs);
  final String text;
  final Map<String, dynamic> attrs;
}

class LetterLine {
  const LetterLine(this.runs, this.attrs);
  final List<LetterRun> runs;

  /// Line formatting: list, align, header, indent.
  final Map<String, dynamic> attrs;
  String get text => runs.map((r) => r.text).join();
}

List<dynamic> letterOps(String body) {
  if (body.trim().isEmpty) return const [];
  try {
    final v = jsonDecode(body);
    // Text only: a pasted picture cannot be printed.
    return v is List ? v.where((o) => o is Map && o['insert'] is String).toList() : const [];
  } catch (_) {
    return const [];
  }
}

/// Splits a Quill Delta into lines; a line's formatting sits on its line break.
List<LetterLine> letterLines(String body) {
  final out = <LetterLine>[];
  var runs = <LetterRun>[];
  for (final op in letterOps(body)) {
    final attrs = op['attributes'] is Map ? Map<String, dynamic>.from(op['attributes'] as Map) : const <String, dynamic>{};
    final parts = (op['insert'] as String).split('\n');
    for (var i = 0; i < parts.length; i++) {
      if (parts[i].isNotEmpty) runs.add(LetterRun(parts[i], attrs));
      if (i < parts.length - 1) {
        out.add(LetterLine(runs, attrs));
        runs = [];
      }
    }
  }
  if (runs.isNotEmpty) out.add(LetterLine(runs, const {}));
  return out;
}

// ── Details filled from the offer ───────────────────────────────────────────

/// {{key}} → what HR sees in the "Insert detail" menu. Written in capitals
/// ({{NAME}}) the value prints in capitals.
const kLetterDetails = <String, String>{
  'NAME': 'Candidate name (capitals)',
  'name': 'Candidate name',
  'designation': 'Designation',
  'department': 'Department',
  'issue_date': 'Issue date',
  'joining_date': 'Joining date',
  'reporting_to': 'Reports to',
  'salary': 'Net salary',
  'probation': 'Probation period',
  'salary_after_probation': 'Salary after probation',
};

final _detailRx = RegExp(r'\{\{\s*([A-Za-z_]+)\s*\}\}');

String letterAmount(double v) => NumberFormat('#,##,##0').format(v.round());

Map<String, String> letterDetailValues(Offer offer, DateTime issued) {
  final d = DateFormat('dd/MM/yyyy');
  final probation = offer.probationMonths > 0;
  return {
    'name': offer.candidateName,
    'designation': offer.designation,
    'department': offer.department,
    'issue_date': d.format(issued),
    'joining_date': d.format(offer.joiningDate ?? issued.add(const Duration(days: 1))),
    'reporting_to': offer.reportingTo.isNotEmpty ? offer.reportingTo : 'HR Manager',
    'salary': letterAmount(offer.salary),
    'probation': probation ? probationMonthsWords(offer.probationMonths) : '',
    'salary_after_probation': probation && offer.salaryAfterProbation > 0 ? letterAmount(offer.salaryAfterProbation) : '',
  };
}

/// Fills {{details}}; an unknown one stays as typed.
String fillLetterDetails(String text, Map<String, String> values) => text.replaceAllMapped(_detailRx, (m) {
      final key = m[1]!;
      final v = values[key.toLowerCase()];
      if (v == null) return m[0]!;
      return key == key.toUpperCase() ? v.toUpperCase() : v;
    });

/// A line about probation is left out of an offer that has none, and so is one
/// whose "salary after probation" was not given.
bool skipLetterLine(LetterLine line, Map<String, String> values) {
  final text = line.text;
  if (values['probation']!.isEmpty && RegExp(r'^\s*probation period\s*:', caseSensitive: false).hasMatch(text)) return true;
  return _detailRx.allMatches(text).any((m) {
    final k = m[1]!.toLowerCase();
    return (k == 'probation' || k == 'salary_after_probation') && values[k]!.isEmpty;
  });
}

/// Problems HR should see before saving; empty = fine.
List<String> letterProblems(List<LetterSection> sections) {
  final out = <String>[];
  final odd = <String>{};
  final unknown = <String>{};
  void check(String text) {
    odd.addAll(unprintableIn(text));
    // Also catches a detail broken by formatting only half of it.
    final left = text.replaceAllMapped(_detailRx, (m) {
      if (!kLetterDetails.containsKey(m[1]!.toLowerCase())) unknown.add(m[0]!);
      return '';
    });
    if (left.contains('{{') || left.contains('}}')) unknown.add(left.contains('{{') ? '{{' : '}}');
  }

  for (final s in sections) {
    check(s.title);
    for (final r in s.rows) {
      check(r.left);
      check(r.right);
    }
    for (final l in letterLines(s.body)) {
      l.runs.map((r) => r.text).forEach(check);
    }
  }
  if (unknown.isNotEmpty) out.add('Not a known detail: ${unknown.join(', ')}. Use "Insert detail".');
  if (odd.isNotEmpty) out.add('These characters cannot be printed and will show as "?": ${odd.take(8).join(' ')}');
  bool has(LetterSectionKind k) => sections.any((s) => s.kind == k);
  if (!has(LetterSectionKind.salary)) out.add('The letter has no salary table.');
  if (!has(LetterSectionKind.signatures)) out.add('The letter has no signatures.');
  return out;
}

/// Makes text safe for the letter's font (Latin letters only).
String letterPdfText(String text) {
  const swap = {
    '–': '-', '—': '-', '‑': '-', '•': '*', '‘': "'", '’': "'", '“': '"', '”': '"', '…': '...',
    '₹': 'Rs. ', '\t': '    ', '\u00a0': ' ', '\u2002': ' ', '\u2003': ' ', '\u2009': ' ', '\u202f': ' ',
    '\u200b': '', '\u200c': '', '\u200d': '', '\ufeff': '', '\r': '',
  };
  final b = StringBuffer();
  for (final r in text.runes) {
    final c = String.fromCharCode(r);
    b.write(swap[c] ?? (_printable(r) ? c : '?'));
  }
  return b.toString();
}

bool _printable(int r) => (r >= 0x20 && r <= 0x7e) || (r >= 0xa1 && r <= 0xff);

Set<String> unprintableIn(String text) => {
      for (final r in text.runes)
        if (r != 0x3f && letterPdfText(String.fromCharCode(r)) == '?') String.fromCharCode(r),
    };

// ── Standard layout (HR's reference letter) ─────────────────────────────────

/// Builds a Delta from lines where **double stars** mark bold.
String _delta(List<String> lines, {Map<String, dynamic>? line, Map<String, dynamic> run = const {}}) {
  final ops = <Map<String, dynamic>>[];
  for (final l in lines) {
    final parts = l.split('**');
    for (var i = 0; i < parts.length; i++) {
      if (parts[i].isEmpty) continue;
      final attrs = {...run, if (i.isOdd) 'bold': true};
      ops.add({'insert': parts[i], if (attrs.isNotEmpty) 'attributes': attrs});
    }
    ops.add({'insert': '\n', if (line != null && l.isNotEmpty) 'attributes': line});
  }
  return jsonEncode(ops);
}

String _join(String a, String b) => jsonEncode([...jsonDecode(a) as List, ...jsonDecode(b) as List]);

/// The letter printed until HR saves its own template.
List<LetterSection> standardOfferLetterSections() {
  const bullet = {'list': 'bullet'};
  return [
    LetterSection(
      id: 'title',
      body: _delta(const ['EMPLOYMENT OFFER LETTER'],
          line: const {'header': 1, 'align': 'center'}, run: const {'bold': true, 'underline': true}),
    ),
    LetterSection(
      id: 'intro',
      spaceBefore: 28,
      spacing: LetterSpacing.wide,
      body: _join(
        _delta(const ['**ISSUE DATE:** {{issue_date}}', '', 'Dear **{{NAME}},**', '']),
        _delta(const [
          'We are pleased to offer you the position of **{{designation}}** at **Nizan Beauty Ventures Pvt Ltd** '
              'effective on **{{joining_date}}**. In this role, you will report directly to the **{{reporting_to}}** '
              'and will be responsible for the following key areas:',
        ], line: const {'align': 'justify'}),
      ),
    ),
    const LetterSection(
      id: 'responsibilities',
      kind: LetterSectionKind.responsibilities,
      title: 'RESPONSIBILITIES:',
      spaceBefore: 20,
    ),
    const LetterSection(id: 'salary', kind: LetterSectionKind.salary, title: 'Salary Structure:-', pageBreakBefore: true),
    LetterSection(
      id: 'probation',
      title: 'PROBATION PERIOD',
      spaceBefore: 16,
      onlyWithProbation: true,
      body: _delta(const [
        'You will be placed under a probationary period of **{{probation}}** commencing from your date of joining. '
            'During this period, your performance and suitability for the role will be evaluated.',
      ]),
    ),
    LetterSection(
      id: 'policies',
      title: 'POLICIES AND TERMS AND CONDITIONS',
      spaceBefore: 14,
      body: _delta(const [
        '**Probation Period:** Initial evaluation phase for new hires',
        '**Work Schedule:** Standard working hours, overtime policy, and flexibility guidelines',
        '**Professional Conduct:** Expectations for behavior towards clients, colleagues and vendors, including professionalism, dress code and social media use.',
        '**Anti-Harassment & Discrimination:** Commitment to a safe and respectful workplace',
        '**Confidentiality:** Protection of client data and company information',
      ], line: bullet),
    ),
    LetterSection(
      id: 'wedding',
      title: 'Wedding Industry Specific Policies',
      spaceBefore: 14,
      body: _delta(const [
        '**Client Communication:** Maintain clear, professional communication, respect boundaries, and manage client expectations',
        '**Conflict Resolution:** Handle difficult situations calmly and de-escalate client issues professionally',
        '**Vendor Management:** Work with vendors in a professional manner and maintain positive relationships',
        '**Appearance & Attire:** Follow neat and professional dress standards during events',
        '**Discretion:** Maintain strict confidentiality of client and wedding details',
        '**Social Media During Events:** Use social media only with proper permission from clients/company',
      ], line: bullet),
    ),
    LetterSection(
      id: 'additional',
      title: 'Additional Policies:-',
      pageBreakBefore: true,
      spacing: LetterSpacing.wide,
      body: _delta(const [
        '**Leave Policy -** Employees are entitled to one paid leave per month; any additional leave will be treated as Loss of Pay (LOP).',
        '**Attendance & Login Policy -** Daily Time Box login is mandatory; failure to log work attendance will be considered Loss of Pay (LOP).',
        "**Annual Increment Policy -** Yearly salary increments are granted based on individual performance and the company's approved increment structure.",
        '**Work Performance & Professional Conduct Policy -** Employees are expected to complete assigned tasks within deadlines and maintain professional conduct; failure to do so may result in disciplinary action.',
        '**Termination Policy -** The company reserves the right to terminate employment without a notice period in cases of serious misconduct, policy violations, or actions that adversely affect the organization.',
      ], line: bullet),
    ),
    const LetterSection(
      id: 'signatures',
      kind: LetterSectionKind.signatures,
      spaceBefore: 30,
      rows: [
        SignatureRow(left: 'SINCERELY,', right: 'Acknowledge by'),
        SignatureRow(left: 'CEO', boldLeft: true),
        SignatureRow(left: 'FEENIYA NIZAN', right: '{{NAME}}', boldLeft: true, boldRight: true),
        SignatureRow(left: 'Nizan Beauty Ventures Pvt Ltd', right: '{{DESIGNATION}}'),
      ],
    ),
  ];
}
