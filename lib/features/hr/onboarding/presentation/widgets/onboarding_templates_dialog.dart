import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/hr/onboarding/data/onboarding_models.dart';
import 'package:nizan_crm/features/hr/onboarding/service/onboarding_service.dart';
import 'package:nizan_crm/features/hr/shared/hr_departments.dart';

/// HR edits onboarding templates (the server checks the same rule).
bool canEditOnboardingTemplates(WidgetRef ref) {
  final role = (ref.watch(authSessionProvider)?.role ?? '').trim().toLowerCase();
  return const ['admin', 'manager', 'hr'].contains(role) || ref.watch(effectiveAccessProvider).isHrWideFor('onboarding');
}

Future<void> showOnboardingTemplatesDialog(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const OnboardingTemplatesDialog());

/// Onboarding → Templates (2026-12-02): the default template every new hire
/// gets, plus optional per-department templates. Only new onboardings use them.
class OnboardingTemplatesDialog extends ConsumerWidget {
  const OnboardingTemplatesDialog({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final canEdit = canEditOnboardingTemplates(ref);
    final async = ref.watch(onboardingTemplatesProvider);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 720),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.playlist_add_check, color: crm.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Onboarding Templates',
                        style: GoogleFonts.plusJakartaSans(fontSize: 17, fontWeight: FontWeight.w800, color: crm.textPrimary)),
                  ),
                  IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close)),
                ],
              ),
              Text(
                'A new hire gets their department\'s template, or the default one. '
                'Onboardings already running keep their own checklist.',
                style: TextStyle(fontSize: 12.5, color: crm.textSecondary),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: async.when(
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(onboardingTemplatesProvider)),
                  data: (t) {
                    final def = t.defaultTemplate;
                    return ListView(
                      children: [
                        _TemplateTile(
                          template: def,
                          title: 'Default template',
                          subtitle: def.id.isEmpty ? 'Built-in — used until HR saves their own' : _updated(def),
                          canEdit: canEdit,
                          onEdit: () => _edit(context, ref, def, department: ''),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: Text('Department templates',
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: crm.textPrimary)),
                            ),
                            if (canEdit)
                              TextButton.icon(
                                onPressed: () => _addDepartment(context, ref, t),
                                icon: const Icon(Icons.add, size: 16),
                                label: const Text('Add department template'),
                              ),
                          ],
                        ),
                        if (t.departmentTemplates.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Text('None yet — every department uses the default.',
                                style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
                          ),
                        for (final d in t.departmentTemplates)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: _TemplateTile(
                              template: d,
                              title: d.department,
                              subtitle: _updated(d),
                              canEdit: canEdit,
                              onEdit: () => _edit(context, ref, d, department: d.department),
                              onDelete: () => _delete(context, ref, d),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _updated(OnboardingTemplate t) {
    final d = t.updatedAt;
    final when = d == null ? '' : '${d.day}/${d.month}/${d.year}';
    return [if (when.isNotEmpty) 'Updated $when', if (t.updatedByName.isNotEmpty) 'by ${t.updatedByName}'].join(' ');
  }

  Future<void> _addDepartment(BuildContext context, WidgetRef ref, OnboardingTemplates t) async {
    final depts = hrDepartmentOptions(await readHrDepartments(ref))
        .where((n) => !t.departmentTemplates.any((x) => x.department.toLowerCase() == n.toLowerCase()))
        .toList();
    if (!context.mounted) return;
    if (depts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Every department already has a template')));
      return;
    }
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Template for which department?'),
        children: [for (final d in depts) SimpleDialogOption(onPressed: () => Navigator.pop(ctx, d), child: Text(d))],
      ),
    );
    if (picked == null || !context.mounted) return;
    // Starts as a copy of the default, so HR only changes what differs.
    await _edit(context, ref, t.defaultTemplate, department: picked);
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, OnboardingTemplate from, {required String department}) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => OnboardingTemplateEditor(template: from, department: department),
    );
    if (saved == true) ref.invalidate(onboardingTemplatesProvider);
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, OnboardingTemplate t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete the ${t.department} template?'),
        content: const Text('New hires in this department will get the default template. Running onboardings are not changed.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Theme.of(ctx).colorScheme.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await ref.read(onboardingServiceProvider).deleteTemplate(t.id);
      ref.invalidate(onboardingTemplatesProvider);
    } catch (e) {
      if (context.mounted) showErrorSnackBar(context, e);
    }
  }
}

class _TemplateTile extends StatelessWidget {
  const _TemplateTile({
    required this.template,
    required this.title,
    required this.subtitle,
    required this.canEdit,
    required this.onEdit,
    this.onDelete,
  });

  final OnboardingTemplate template;
  final String title;
  final String subtitle;
  final bool canEdit;
  final VoidCallback onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: crm.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: crm.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: crm.textPrimary)),
                    if (subtitle.isNotEmpty) Text(subtitle, style: TextStyle(fontSize: 11.5, color: crm.textSecondary)),
                  ],
                ),
              ),
              if (canEdit) ...[
                OutlinedButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 15),
                  label: const Text('Edit'),
                ),
                if (onDelete != null)
                  IconButton(
                    tooltip: 'Delete template',
                    onPressed: onDelete,
                    icon: Icon(Icons.delete_outline, size: 18, color: crm.destructive),
                  ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Text('Checklist (${template.tasks.length})',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: crm.textPrimary)),
          for (final (i, s) in template.tasks.indexed)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                '${i + 1}. ${s.title}${s.assignsOrientation ? '   · assigns orientation' : ''}',
                style: TextStyle(fontSize: 12, color: crm.textPrimary),
              ),
            ),
          const SizedBox(height: 8),
          Text('Documents (${template.documents.length})',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: crm.textPrimary)),
          for (final d in template.documents)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text('• ${d.name} (${d.required ? 'Required' : 'Optional'})',
                  style: TextStyle(fontSize: 12, color: crm.textSecondary)),
            ),
        ],
      ),
    );
  }
}

/// Edit one template: checklist steps (rename, reorder, delete, mark the step
/// that assigns the orientation) and the documents to collect.
class OnboardingTemplateEditor extends ConsumerStatefulWidget {
  const OnboardingTemplateEditor({super.key, required this.template, required this.department});

  /// The template to start from (for a new department template: the default).
  final OnboardingTemplate template;
  /// '' = the default template.
  final String department;

  @override
  ConsumerState<OnboardingTemplateEditor> createState() => _OnboardingTemplateEditorState();
}

class _Row {
  _Row(String text, this.flag) : ctrl = TextEditingController(text: text);
  final TextEditingController ctrl;
  bool flag; // step: assigns orientation · document: required
}

class _OnboardingTemplateEditorState extends ConsumerState<OnboardingTemplateEditor> {
  late final List<_Row> _steps =
      widget.template.tasks.map((t) => _Row(t.title, t.assignsOrientation)).toList();
  late final List<_Row> _docs = widget.template.documents.map((d) => _Row(d.name, d.required)).toList();
  bool _saving = false;

  @override
  void dispose() {
    for (final r in [..._steps, ..._docs]) {
      r.ctrl.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final steps = _steps
        .where((r) => r.ctrl.text.trim().isNotEmpty)
        .map((r) => OnboardingTemplateStep(title: r.ctrl.text.trim(), assignsOrientation: r.flag))
        .toList();
    if (steps.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add at least one checklist step')));
      return;
    }
    final docs = _docs
        .where((r) => r.ctrl.text.trim().isNotEmpty)
        .map((r) => OnboardingTemplateDoc(name: r.ctrl.text.trim(), required: r.flag))
        .toList();
    setState(() => _saving = true);
    try {
      await ref.read(onboardingServiceProvider).saveTemplate(department: widget.department, tasks: steps, documents: docs);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showErrorSnackBar(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final title = widget.department.isEmpty ? 'Edit default template' : 'Template · ${widget.department}';
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 760),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: GoogleFonts.plusJakartaSans(fontSize: 17, fontWeight: FontWeight.w800, color: crm.textPrimary)),
              const SizedBox(height: 4),
              Text('Use the cap icon to mark the step that books the orientation: ticking that step on a new hire assigns their department\'s orientation plan.',
                  style: TextStyle(fontSize: 12, color: crm.textSecondary)),
              const SizedBox(height: 12),
              Expanded(
                child: ListView(
                  children: [
                    _header(crm, 'Checklist steps', 'Add step', () => setState(() => _steps.add(_Row('', false)))),
                    for (final (i, r) in _steps.indexed)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(
                          children: [
                            SizedBox(width: 22, child: Text('${i + 1}.', style: TextStyle(color: crm.textSecondary))),
                            Expanded(
                              child: TextField(
                                key: ValueKey(r),
                                controller: r.ctrl,
                                decoration: const InputDecoration(isDense: true, border: OutlineInputBorder(), hintText: 'Step'),
                              ),
                            ),
                            IconButton(
                              tooltip: r.flag ? 'Assigns the orientation' : 'Make this the orientation step',
                              onPressed: () => setState(() {
                                final on = !r.flag;
                                for (final x in _steps) {
                                  x.flag = false;
                                }
                                r.flag = on;
                              }),
                              icon: Icon(r.flag ? Icons.school : Icons.school_outlined,
                                  size: 18, color: r.flag ? crm.primary : crm.textSecondary),
                            ),
                            IconButton(
                              tooltip: 'Move up',
                              onPressed: i == 0 ? null : () => setState(() => _steps.insert(i - 1, _steps.removeAt(i))),
                              icon: const Icon(Icons.arrow_upward, size: 16),
                            ),
                            IconButton(
                              tooltip: 'Move down',
                              onPressed: i == _steps.length - 1 ? null : () => setState(() => _steps.insert(i + 1, _steps.removeAt(i))),
                              icon: const Icon(Icons.arrow_downward, size: 16),
                            ),
                            IconButton(
                              tooltip: 'Remove step',
                              onPressed: () => setState(() => _steps.removeAt(i).ctrl.dispose()),
                              icon: Icon(Icons.close, size: 16, color: crm.destructive),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 18),
                    _header(crm, 'Documents to collect', 'Add document', () => setState(() => _docs.add(_Row('', true)))),
                    for (final (i, r) in _docs.indexed)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                key: ValueKey(r),
                                controller: r.ctrl,
                                decoration: const InputDecoration(isDense: true, border: OutlineInputBorder(), hintText: 'Document'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilterChip(
                              label: Text(r.flag ? 'Required' : 'Optional'),
                              selected: r.flag,
                              onSelected: (v) => setState(() => r.flag = v),
                            ),
                            IconButton(
                              tooltip: 'Remove document',
                              onPressed: () => setState(() => _docs.removeAt(i).ctrl.dispose()),
                              icon: Icon(Icons.close, size: 16, color: crm.destructive),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(onPressed: _saving ? null : () => Navigator.of(context).pop(false), child: const Text('Cancel')),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    style: FilledButton.styleFrom(backgroundColor: crm.primary),
                    child: _saving
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Text('Save template'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(CrmTheme crm, String text, String add, VoidCallback onAdd) => Row(
        children: [
          Expanded(child: Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: crm.textPrimary))),
          TextButton.icon(onPressed: onAdd, icon: const Icon(Icons.add, size: 16), label: Text(add)),
        ],
      );
}
