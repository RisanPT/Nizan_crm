import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/hr/lms/data/lms_models.dart';
import 'package:nizan_crm/features/hr/lms/service/lms_service.dart';
import 'package:nizan_crm/features/hr/lms/presentation/widgets/orientation_pdf_bar.dart';
import 'package:nizan_crm/features/hr/shared/hr_departments.dart';

/// Opens the plan editor; → true when saved. [plan] null = a new plan.
Future<bool> showOrientationPlanEditor(BuildContext context, WidgetRef ref, OrientationPlan? plan) async {
  final deptOptions = hrDepartmentOptions(await readHrDepartments(ref), current: plan?.department ?? '');
  if (!context.mounted) return false;
  final saved = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => OrientationPlanEditor(plan: plan, departments: deptOptions),
  );
  return saved == true;
}

class _SessionRow {
  _SessionRow([OrientationSession? s])
      : time = TextEditingController(text: s?.time ?? ''),
        activity = TextEditingController(text: s?.activity ?? ''),
        facilitator = TextEditingController(text: s?.facilitator ?? '');
  final TextEditingController time;
  final TextEditingController activity;
  final TextEditingController facilitator;
  void dispose() {
    time.dispose();
    activity.dispose();
    facilitator.dispose();
  }
}

class _DayRow {
  _DayRow([OrientationDay? d])
      : title = TextEditingController(text: d?.title ?? ''),
        objective = TextEditingController(text: d?.objective ?? ''),
        signOff = d?.mandatorySignOff ?? true,
        // Older plans have topics only: each topic becomes a session's activity.
        sessions = (d == null)
            ? [_SessionRow()]
            : (d.sessions.isNotEmpty
                ? d.sessions.map(_SessionRow.new).toList()
                : d.topics.map((t) => _SessionRow(OrientationSession(activity: t))).toList());
  final TextEditingController title;
  final TextEditingController objective;
  bool signOff;
  final List<_SessionRow> sessions;
  void dispose() {
    title.dispose();
    objective.dispose();
    for (final s in sessions) {
      s.dispose();
    }
  }
}

class _FollowRow {
  _FollowRow([OrientationFollowUp? f])
      : day = TextEditingController(text: f == null ? '' : '${f.day}'),
        note = TextEditingController(text: f?.note ?? '');
  final TextEditingController day;
  final TextEditingController note;
  void dispose() {
    day.dispose();
    note.dispose();
  }
}

/// Training & LMS → Orientation Plan → New / Edit (2026-12-02). HR sets the
/// department's own days (any number), each with an objective and timed
/// sessions, plus the success checklist and follow-up check-ins.
class OrientationPlanEditor extends ConsumerStatefulWidget {
  const OrientationPlanEditor({super.key, required this.plan, required this.departments, this.pickPdf});
  final OrientationPlan? plan;
  final List<String> departments;
  /// Tests only: stands in for the file picker.
  @visibleForTesting
  final Future<PlatformFile?> Function()? pickPdf;

  @override
  ConsumerState<OrientationPlanEditor> createState() => _OrientationPlanEditorState();
}

class _OrientationPlanEditorState extends ConsumerState<OrientationPlanEditor> {
  late final _role = TextEditingController(text: widget.plan?.roleTitle ?? '');
  late final _trainer = TextEditingController(text: widget.plan?.trainerName ?? 'Department Lead');
  late final _overview = TextEditingController(text: widget.plan?.overview ?? '');
  late final _checklist = TextEditingController(text: (widget.plan?.successChecklist ?? const []).join('\n'));
  late String _dept = hrDepartmentValue(widget.departments, widget.plan?.department ?? '');
  late final List<_DayRow> _days =
      (widget.plan?.days.isNotEmpty ?? false) ? widget.plan!.days.map(_DayRow.new).toList() : [_DayRow()];
  late final List<_FollowRow> _follow = (widget.plan?.followUps ?? const []).map(_FollowRow.new).toList();
  bool _saving = false;
  // The PDF chosen here: uploaded to the plan when HR saves (2026-12-02).
  PlatformFile? _pendingPdf;
  bool _parsing = false;
  // What auto-fill did, shown above the form (2026-12-03).
  String? _fillNote;
  List<String> _fillWarnings = const [];

  bool get _hasContent =>
      _checklist.text.trim().isNotEmpty ||
      _follow.isNotEmpty ||
      _days.any((d) => d.title.text.trim().isNotEmpty || d.sessions.any((s) => s.activity.text.trim().isNotEmpty));

  Future<void> _pickPdf() async {
    final PlatformFile? f;
    if (widget.pickPdf != null) {
      f = await widget.pickPdf!();
    } else {
      final picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: const ['pdf'], withData: true);
      f = picked?.files.firstOrNull;
    }
    if (f == null || f.bytes == null || !mounted) return;
    if (!f.name.toLowerCase().endsWith('.pdf')) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Choose a PDF file')));
      return;
    }
    if (f.size > 20 * 1024 * 1024) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('That PDF is too large (max 20 MB)')));
      return;
    }
    setState(() {
      _pendingPdf = f;
      _parsing = true;
    });
    Map<String, dynamic>? parsed;
    try {
      parsed = await ref.read(lmsServiceProvider).parseOrientationPdf(f.bytes!, f.name);
    } catch (e) {
      // The PDF is still attached; only the auto-fill failed.
      if (mounted) showErrorSnackBar(context, e);
    }
    if (!mounted) return;
    setState(() => _parsing = false);
    if (parsed == null) return;
    final days = (parsed['days'] as List? ?? const []);
    if (days.isEmpty) {
      setState(() {
        _fillNote = 'No days could be read from this PDF — the PDF is attached; fill the days in below.';
        _fillWarnings = (parsed!['warnings'] as List? ?? const []).map((e) => '$e').toList();
      });
      return;
    }
    if (_hasContent) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Fill the plan from this PDF?'),
          content: Text('The days, success checklist and follow-ups below will be replaced with the '
              '${days.length} days read from "${f!.name}". Nothing is saved until you click Save.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep mine')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Replace')),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    _applyParsed(parsed);
  }

  void _applyParsed(Map<String, dynamic> p) {
    final days = (p['days'] as List).whereType<Map>().map((m) => OrientationDay.fromJson(Map<String, dynamic>.from(m))).toList();
    final follow = (p['followUps'] as List? ?? const [])
        .whereType<Map>()
        .map((m) => OrientationFollowUp.fromJson(Map<String, dynamic>.from(m)))
        .toList();
    setState(() {
      for (final d in _days) {
        d.dispose();
      }
      _days
        ..clear()
        ..addAll(days.map(_DayRow.new));
      for (final r in _follow) {
        r.dispose();
      }
      _follow
        ..clear()
        ..addAll(follow.map(_FollowRow.new));
      _checklist.text = (p['successChecklist'] as List? ?? const []).map((e) => '$e').join('\n');
      final role = '${p['roleTitle'] ?? ''}'.trim();
      if (_role.text.trim().isEmpty && role.isNotEmpty) _role.text = role;
      final overview = '${p['overview'] ?? ''}'.trim();
      if (overview.isNotEmpty) _overview.text = overview;
      final sessions = days.fold<int>(0, (n, d) => n + d.sessions.length);
      _fillNote = 'Filled from the PDF: ${days.length} days, $sessions sessions, '
          '${_checklist.text.trim().isEmpty ? 0 : _checklist.text.trim().split('\n').length} checklist items, '
          '${follow.length} follow-ups. Check it, then Save.';
      _fillWarnings = (p['warnings'] as List? ?? const []).map((e) => '$e').toList();
    });
  }

  @override
  void dispose() {
    for (final c in [_role, _trainer, _overview, _checklist]) {
      c.dispose();
    }
    for (final d in _days) {
      d.dispose();
    }
    for (final f in _follow) {
      f.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic> _body() => {
        'roleTitle': _role.text.trim(),
        'department': _dept,
        'trainerName': _trainer.text.trim(),
        'overview': _overview.text.trim(),
        'days': [
          for (final (i, d) in _days.indexed)
            {
              'dayNumber': i + 1,
              'title': d.title.text.trim(),
              'objective': d.objective.text.trim(),
              'mandatorySignOff': d.signOff,
              'sessions': [
                for (final s in d.sessions)
                  if (s.activity.text.trim().isNotEmpty)
                    {'time': s.time.text.trim(), 'activity': s.activity.text.trim(), 'facilitator': s.facilitator.text.trim()},
              ],
            },
        ],
        'successChecklist': _checklist.text.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList(),
        'followUps': [
          for (final f in _follow)
            if (f.note.text.trim().isNotEmpty) {'day': int.tryParse(f.day.text.trim()) ?? 0, 'note': f.note.text.trim()},
        ],
      };

  Future<void> _save() async {
    String? problem;
    if (_role.text.trim().isEmpty) problem = 'Add the job role title';
    if (problem == null && _dept.isEmpty) problem = 'Choose a department';
    if (problem == null && _days.isEmpty) problem = 'Add at least one day';
    if (problem == null && _parsing) problem = 'Wait for the PDF to finish reading';
    if (problem != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(problem)));
      return;
    }
    setState(() => _saving = true);
    try {
      final service = ref.read(lmsServiceProvider);
      final id = await service.saveOrientationPlan(_body(), id: widget.plan?.id);
      final pdf = _pendingPdf;
      if (pdf != null && id != null) {
        try {
          await service.uploadOrientationPdf(id, pdf.bytes!, pdf.name);
        } catch (e) {
          // The plan is saved; only the PDF failed — HR can upload it from the plan row.
          if (mounted) showErrorSnackBar(context, e);
        }
      }
      ref.invalidate(orientationPlansProvider);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showErrorSnackBar(context, e);
      }
    }
  }

  InputDecoration _dec(String hint) => InputDecoration(
        isDense: true,
        hintText: hint,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      );

  Widget _label(CrmTheme crm, String t) => Padding(
        padding: const EdgeInsets.only(bottom: 6, top: 12),
        child: Text(t, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: crm.textPrimary)),
      );

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final isNew = widget.plan == null;
    final size = MediaQuery.sizeOf(context);

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 920, maxHeight: size.height * 0.92),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(isNew ? 'New Orientation Plan' : 'Edit Orientation Plan',
                        style: GoogleFonts.plusJakartaSans(fontSize: 17, fontWeight: FontWeight.w800, color: crm.textPrimary)),
                  ),
                  Text('${_days.length} day${_days.length == 1 ? '' : 's'}',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: crm.primary)),
                  IconButton(onPressed: _saving ? null : () => Navigator.of(context).pop(false), icon: const Icon(Icons.close)),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 4, 22, 22),
                children: [
                  LayoutBuilder(builder: (context, box) {
                    final wide = box.maxWidth >= 640;
                    final role = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      _label(crm, 'Job role'),
                      TextField(controller: _role, decoration: _dec('e.g. Finance Manager')),
                    ]);
                    final dept = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      _label(crm, 'Department'),
                      DropdownButtonFormField<String>(
                        initialValue: _dept.isEmpty ? null : _dept,
                        isExpanded: true,
                        hint: const Text('Choose department'),
                        decoration: _dec(''),
                        items: widget.departments
                            .map((d) => DropdownMenuItem(value: d, child: Text(d, overflow: TextOverflow.ellipsis)))
                            .toList(),
                        onChanged: (v) => setState(() => _dept = v ?? _dept),
                      ),
                    ]);
                    final trainer = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      _label(crm, 'Lead trainer / owner'),
                      TextField(controller: _trainer, decoration: _dec('e.g. HR Department')),
                    ]);
                    return wide
                        ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Expanded(child: role),
                            const SizedBox(width: 12),
                            Expanded(child: dept),
                            const SizedBox(width: 12),
                            Expanded(child: trainer),
                          ])
                        : Column(children: [role, dept, trainer]);
                  }),
                  _label(crm, 'Orientation PDF'),
                  Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: crm.background,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: crm.border),
                      ),
                      child: Row(
                        children: [
                          Icon(_pendingPdf == null ? Icons.picture_as_pdf_outlined : Icons.picture_as_pdf_rounded,
                              color: _pendingPdf == null ? crm.textSecondary : const Color(0xFFB42318), size: 26),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _pendingPdf != null
                                  ? '${_pendingPdf!.name} — uploaded when you save'
                                  : (widget.plan?.hasPdf ?? false)
                                      ? widget.plan!.documentName
                                      : "Choose this role's orientation PDF: the days, sessions, checklist and follow-ups are filled in from it",
                              style: TextStyle(
                                  fontSize: 12.5,
                                  color: _pendingPdf == null && !(widget.plan?.hasPdf ?? false) ? crm.textSecondary : crm.textPrimary),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (_pendingPdf == null && (widget.plan?.hasPdf ?? false))
                            TextButton(
                              onPressed: () => openOrientationPdf(context, ref, widget.plan!.id),
                              child: const Text('Open'),
                            ),
                          if (_pendingPdf != null)
                            IconButton(
                              tooltip: 'Don\'t upload this PDF',
                              onPressed: () => setState(() => _pendingPdf = null),
                              icon: Icon(Icons.close, size: 16, color: crm.destructive),
                            ),
                          if (_parsing)
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 12),
                              child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                            )
                          else
                            FilledButton.tonalIcon(
                              onPressed: _saving ? null : _pickPdf,
                              icon: const Icon(Icons.auto_awesome_outlined, size: 16),
                              label: Text(_pendingPdf == null && !(widget.plan?.hasPdf ?? false)
                                  ? 'Choose PDF & auto-fill'
                                  : 'Replace PDF & auto-fill'),
                            ),
                        ],
                      ),
                    ),
                  if (_fillNote != null)
                    Container(
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: (_fillWarnings.isEmpty ? const Color(0xFF059669) : const Color(0xFFD97706)).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color: (_fillWarnings.isEmpty ? const Color(0xFF059669) : const Color(0xFFD97706)).withValues(alpha: 0.35)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_fillNote!, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: crm.textPrimary)),
                          for (final w in _fillWarnings)
                            Text('• $w', style: const TextStyle(fontSize: 12, color: Color(0xFFB45309))),
                        ],
                      ),
                    ),
                  _label(crm, 'Purpose & framework'),
                  TextField(controller: _overview, maxLines: 4, minLines: 2, decoration: _dec('Purpose, duration, timings, mode, owner and outcome')),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: Text('Days', style: GoogleFonts.plusJakartaSans(fontSize: 15, fontWeight: FontWeight.w800, color: crm.textPrimary)),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: () => setState(() => _days.add(_DayRow())),
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Add day'),
                      ),
                    ],
                  ),
                  for (final (i, d) in _days.indexed) _dayCard(crm, i, d),
                  const SizedBox(height: 18),
                  Text('Success checklist', style: GoogleFonts.plusJakartaSans(fontSize: 15, fontWeight: FontWeight.w800, color: crm.textPrimary)),
                  Text('What the new hire should be able to do by the end — one per line.',
                      style: TextStyle(fontSize: 11.5, color: crm.textSecondary)),
                  const SizedBox(height: 6),
                  TextField(controller: _checklist, maxLines: 8, minLines: 3, decoration: _dec('e.g. Can access accounting software and MIS reports')),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: Text('Follow-up check-ins',
                            style: GoogleFonts.plusJakartaSans(fontSize: 15, fontWeight: FontWeight.w800, color: crm.textPrimary)),
                      ),
                      TextButton.icon(
                        onPressed: () => setState(() => _follow.add(_FollowRow())),
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Add check-in'),
                      ),
                    ],
                  ),
                  if (_follow.isEmpty)
                    Text('None — e.g. Day 15 HR check-in, Day 30 review with management.',
                        style: TextStyle(fontSize: 11.5, color: crm.textSecondary)),
                  for (final (i, f) in _follow.indexed)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 90,
                            child: TextField(controller: f.day, keyboardType: TextInputType.number, decoration: _dec('Day')),
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: TextField(controller: f.note, decoration: _dec('What happens'))),
                          IconButton(
                            tooltip: 'Remove check-in',
                            onPressed: () => setState(() => _follow.removeAt(i).dispose()),
                            icon: Icon(Icons.close, size: 16, color: crm.destructive),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 10, 22, 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(onPressed: _saving ? null : () => Navigator.of(context).pop(false), child: const Text('Cancel')),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    style: FilledButton.styleFrom(backgroundColor: crm.primary),
                    child: _saving
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Text(isNew ? 'Create plan' : 'Save plan'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dayCard(CrmTheme crm, int i, _DayRow d) {
    return Container(
      key: ObjectKey(d),
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: crm.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: crm.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: crm.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6)),
                child: Text('DAY ${i + 1}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: crm.primary)),
              ),
              const SizedBox(width: 10),
              Expanded(child: TextField(controller: d.title, decoration: _dec('Day title, e.g. Monday: Company Welcome'))),
              IconButton(
                tooltip: 'Move up',
                onPressed: i == 0 ? null : () => setState(() => _days.insert(i - 1, _days.removeAt(i))),
                icon: const Icon(Icons.arrow_upward, size: 16),
              ),
              IconButton(
                tooltip: 'Move down',
                onPressed: i == _days.length - 1 ? null : () => setState(() => _days.insert(i + 1, _days.removeAt(i))),
                icon: const Icon(Icons.arrow_downward, size: 16),
              ),
              IconButton(
                tooltip: 'Remove day',
                onPressed: _days.length == 1 ? null : () => setState(() => _days.removeAt(i).dispose()),
                icon: Icon(Icons.delete_outline, size: 18, color: crm.destructive),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(controller: d.objective, decoration: _dec('Objective of the day')),
          Row(
            children: [
              Switch(value: d.signOff, onChanged: (v) => setState(() => d.signOff = v)),
              Text('Trainer sign-off required', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
            ],
          ),
          Text('Sessions', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: crm.textPrimary)),
          for (final (j, s) in d.sessions.indexed)
            Padding(
              key: ObjectKey(s),
              padding: const EdgeInsets.only(top: 6),
              child: LayoutBuilder(builder: (context, box) {
                final remove = IconButton(
                  tooltip: 'Remove session',
                  onPressed: () => setState(() => d.sessions.removeAt(j).dispose()),
                  icon: Icon(Icons.close, size: 16, color: crm.destructive),
                );
                if (box.maxWidth < 560) {
                  return Column(children: [
                    Row(children: [
                      Expanded(child: TextField(controller: s.time, decoration: _dec('Time'))),
                      remove,
                    ]),
                    const SizedBox(height: 4),
                    TextField(controller: s.activity, decoration: _dec('Activity / session')),
                    const SizedBox(height: 4),
                    TextField(controller: s.facilitator, decoration: _dec('Department / facilitator')),
                  ]);
                }
                return Row(
                  children: [
                    SizedBox(width: 130, child: TextField(controller: s.time, decoration: _dec('09:30 – 10:30'))),
                    const SizedBox(width: 6),
                    Expanded(flex: 3, child: TextField(controller: s.activity, decoration: _dec('Activity / session'))),
                    const SizedBox(width: 6),
                    Expanded(flex: 2, child: TextField(controller: s.facilitator, decoration: _dec('Department / facilitator'))),
                    remove,
                  ],
                );
              }),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => d.sessions.add(_SessionRow())),
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Add session'),
            ),
          ),
        ],
      ),
    );
  }
}
