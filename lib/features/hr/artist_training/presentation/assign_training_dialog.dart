import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/hr/artist_training/data/artist_training_models.dart';
import 'package:nizan_crm/features/hr/artist_training/presentation/artist_training_widgets.dart';
import 'package:nizan_crm/features/hr/artist_training/service/artist_training_service.dart';
import 'package:nizan_crm/features/hr/lms/data/lms_models.dart';
import 'package:nizan_crm/features/hr/lms/service/lms_service.dart';
import 'package:nizan_crm/features/hr/shared/hr_person_picker.dart';
import 'package:nizan_crm/services/employee_service.dart';

/// Assign one training to [personId] — the course ([suggested] first, the first chosen), the trainer, the day and time, a note of what
/// for ([note], editable) and, assigned from a rejected photo / video, that work ([portfolioItemId] — she sees it on My Training). The
/// list and her page are refreshed after.
Future<void> assignArtistTraining(
  BuildContext context,
  WidgetRef ref, {
  required String personId,
  required String name,
  List<AtCourseHint> suggested = const [],
  String note = '',
  String portfolioItemId = '',
}) async {
  final done = await showDialog<bool>(
    context: context,
    builder: (_) => AssignArtistTrainingDialog(
      personId: personId,
      name: name,
      suggested: suggested,
      note: note,
      portfolioItemId: portfolioItemId,
    ),
  );
  if (done != true) return;
  ref.invalidate(artistTrainingProvider);
  ref.invalidate(artistTrainingPersonProvider);
  if (context.mounted) {
    showSuccessSnackBar(context, 'Training assigned to $name');
  }
}

/// "For the rejected video of Amina K (#BK-1): The look is not finished to our standard"
String atNoteFor(AtItem item) {
  final what = item.post.isVideo ? 'video' : 'photo';
  final work = [
    if (item.work.client.isNotEmpty) item.work.client,
    if (item.work.bookingNumber.isNotEmpty) '#${item.work.bookingNumber}',
  ];
  final reasons = [
    for (final r
        in item.post.rejection?.reasons ??
            const <({String key, String label})>[])
      r.label,
  ];
  return [
    'For the rejected $what${work.isEmpty ? '' : ' of ${work.length == 2 ? '${work[0]} (${work[1]})' : work.first}'}',
    if (reasons.isNotEmpty) reasons.join('; '),
  ].join(': ');
}

class AssignArtistTrainingDialog extends ConsumerStatefulWidget {
  const AssignArtistTrainingDialog({
    super.key,
    required this.personId,
    required this.name,
    this.suggested = const [],
    this.note = '',
    this.portfolioItemId = '',
    this.now,
  });
  final String personId, name, note, portfolioItemId;
  final List<AtCourseHint> suggested;
  final DateTime? now;
  @override
  ConsumerState<AssignArtistTrainingDialog> createState() =>
      _AssignArtistTrainingDialogState();
}

class _AssignArtistTrainingDialogState
    extends ConsumerState<AssignArtistTrainingDialog> {
  String? _course;
  String? _trainer;
  late DateTime _date;
  TimeOfDay _time = const TimeOfDay(hour: 10, minute: 0);
  late final TextEditingController _notes;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final n = widget.now ?? DateTime.now();
    _date = DateTime(n.year, n.month, n.day).add(const Duration(days: 1));
    _course = widget.suggested.isNotEmpty ? widget.suggested.first.id : null;
    _notes = TextEditingController(text: widget.note);
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_course == null || _trainer == null) {
      setState(() => _error = 'Choose the course and the trainer.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      String two(int n) => n.toString().padLeft(2, '0');
      await ref
          .read(artistTrainingServiceProvider)
          .assignTraining(
            courseId: _course!,
            trainerId: _trainer!,
            traineeId: widget.personId,
            date: _date,
            time: '${two(_time.hour)}:${two(_time.minute)}',
            notes: _notes.text,
            portfolioItemId: widget.portfolioItemId,
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final courses = ref.watch(coursesProvider);
    final people = ref.watch(employeesProvider);
    final suggestedIds = widget.suggested.map((c) => c.id).toSet();
    final list = [...?courses.value?.where((c) => c.active)]
      ..sort(
        (a, b) =>
            (suggestedIds.contains(a.id) ? 0 : 1) -
            (suggestedIds.contains(b.id) ? 0 : 1),
      );
    // a suggestion that is not in the catalogue any more (only once the catalogue has loaded)
    if (courses.hasValue &&
        _course != null &&
        !list.any((c) => c.id == _course)) {
      _course = null;
    }
    final trainers = [
      for (final e in people.value ?? const [])
        if (e.status != 'inactive' && e.id != widget.personId)
          PickerItem(id: e.id, name: e.name, department: e.department ?? ''),
    ];

    return AlertDialog(
      key: const Key('at_assign_dialog'),
      title: Text('Assign training — ${widget.name}'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (courses.isLoading)
                const LinearProgressIndicator()
              else if (list.isEmpty)
                Text(
                  'There are no courses yet — HR adds them under Training & LMS → Courses & LMS.',
                  style: TextStyle(color: crm.warning),
                )
              else
                DropdownButtonFormField<String>(
                  key: const Key('at_assign_course'),
                  initialValue: _course,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Course',
                    prefixIcon: Icon(Icons.menu_book_outlined),
                  ),
                  items: [
                    for (final Course c in list)
                      DropdownMenuItem(
                        value: c.id,
                        child: Text(
                          suggestedIds.contains(c.id)
                              ? '${c.title}  · suggested'
                              : c.title,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) => setState(() => _course = v),
                ),
              const SizedBox(height: 12),
              PersonPickerField(
                key: const Key('at_assign_trainer'),
                label: 'Trainer',
                icon: Icons.person_outline,
                items: trainers,
                selectedId: _trainer,
                onChanged: (v) => setState(() => _trainer = v),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('at_assign_date'),
                      icon: const Icon(Icons.calendar_today_outlined, size: 16),
                      label: Text(atDateText(_date)),
                      onPressed: () async {
                        final n = widget.now ?? DateTime.now();
                        final d = await showDatePicker(
                          context: context,
                          initialDate: _date,
                          firstDate: DateTime(n.year, n.month, n.day),
                          lastDate: DateTime(n.year + 1, n.month, n.day),
                        );
                        if (d != null) setState(() => _date = d);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('at_assign_time'),
                      icon: const Icon(Icons.schedule_outlined, size: 16),
                      label: Text(_time.format(context)),
                      onPressed: () async {
                        final t = await showTimePicker(
                          context: context,
                          initialTime: _time,
                        );
                        if (t != null) setState(() => _time = t);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('at_assign_notes'),
                controller: _notes,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Note (what for)'),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    _error!,
                    key: const Key('at_assign_error'),
                    style: TextStyle(color: crm.destructive),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('at_assign_save'),
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Assigning…' : 'Assign'),
        ),
      ],
    );
  }
}
