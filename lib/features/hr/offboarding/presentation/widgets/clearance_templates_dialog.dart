import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/hr/offboarding/data/offboarding_models.dart';
import 'package:nizan_crm/features/hr/offboarding/service/offboarding_service.dart';
import 'package:nizan_crm/features/hr/shared/hr_departments.dart';

/// HR edits the exit checklist (the server checks the same rule).
bool canEditClearanceTemplates(WidgetRef ref) {
  final role = (ref.watch(authSessionProvider)?.role ?? '').trim().toLowerCase();
  return const ['admin', 'manager', 'hr'].contains(role) || ref.watch(effectiveAccessProvider).isHrWideFor('offboarding');
}

Future<void> showClearanceTemplatesDialog(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const ClearanceTemplatesDialog());

/// Offboarding → Checklist template (2026-12-03): the default exit checklist and
/// optional per-department ones. Only new exits use them.
class ClearanceTemplatesDialog extends ConsumerWidget {
  const ClearanceTemplatesDialog({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final canEdit = canEditClearanceTemplates(ref);
    final async = ref.watch(clearanceTemplatesProvider);

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 720),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Icon(Icons.fact_check_outlined, color: crm.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Exit Checklist Templates',
                      style: GoogleFonts.plusJakartaSans(fontSize: 17, fontWeight: FontWeight.w800, color: crm.textPrimary)),
                ),
                IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close)),
              ]),
              Text(
                'A new exit gets its department\'s checklist, or the default one. Exits already running keep their own. '
                'Items linked to a document tick themselves when that document is issued.',
                style: TextStyle(fontSize: 12.5, color: crm.textSecondary),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: async.when(
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(clearanceTemplatesProvider)),
                  data: (t) => ListView(
                    children: [
                      _Tile(
                        template: t.defaultTemplate,
                        title: 'Default checklist',
                        subtitle: t.defaultTemplate.id.isEmpty
                            ? 'Built-in — used until HR saves their own'
                            : (t.defaultTemplate.updatedByName.isEmpty ? '' : 'Last saved by ${t.defaultTemplate.updatedByName}'),
                        canEdit: canEdit,
                        onEdit: () => _edit(context, ref, t.defaultTemplate, ''),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text('Department checklists',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: crm.textPrimary)),
                          if (canEdit)
                            TextButton.icon(
                              onPressed: () => _addDepartment(context, ref, t),
                              icon: const Icon(Icons.add, size: 16),
                              label: const Text('Add department'),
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
                          child: _Tile(
                            template: d,
                            title: d.department,
                            subtitle: d.updatedByName.isEmpty ? '' : 'Last saved by ${d.updatedByName}',
                            canEdit: canEdit,
                            onEdit: () => _edit(context, ref, d, d.department),
                            onDelete: () => _delete(context, ref, d),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _addDepartment(BuildContext context, WidgetRef ref, ClearanceTemplates t) async {
    final depts = hrDepartmentOptions(await readHrDepartments(ref))
        .where((n) => !t.departmentTemplates.any((x) => x.department.toLowerCase() == n.toLowerCase()))
        .toList();
    if (!context.mounted) return;
    if (depts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Every department already has a checklist')));
      return;
    }
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Checklist for which department?'),
        children: [for (final d in depts) SimpleDialogOption(onPressed: () => Navigator.pop(ctx, d), child: Text(d))],
      ),
    );
    if (picked == null || !context.mounted) return;
    await _edit(context, ref, t.defaultTemplate, picked);
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, ClearanceTemplate from, String department) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => ClearanceTemplateEditor(template: from, department: department),
    );
    if (saved == true) ref.invalidate(clearanceTemplatesProvider);
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, ClearanceTemplate t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete the ${t.department} checklist?'),
        content: const Text('New exits in this department will get the default checklist. Running exits are not changed.'),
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
      await ref.read(offboardingServiceProvider).deleteTemplate(t.id);
      ref.invalidate(clearanceTemplatesProvider);
    } catch (e) {
      if (context.mounted) showErrorSnackBar(context, e);
    }
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.template, required this.title, required this.subtitle, required this.canEdit, required this.onEdit, this.onDelete});
  final ClearanceTemplate template;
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
      decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: crm.border)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: crm.textPrimary)),
                if (subtitle.isNotEmpty) Text(subtitle, style: TextStyle(fontSize: 11.5, color: crm.textSecondary)),
              ]),
            ),
            if (canEdit) ...[
              OutlinedButton.icon(onPressed: onEdit, icon: const Icon(Icons.edit_outlined, size: 15), label: const Text('Edit')),
              if (onDelete != null)
                IconButton(tooltip: 'Delete checklist', onPressed: onDelete, icon: Icon(Icons.delete_outline, size: 18, color: crm.destructive)),
            ],
          ]),
          const SizedBox(height: 8),
          for (final (i, it) in template.items.indexed)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                '${i + 1}. ${it.label}${it.docKey.isNotEmpty ? '   · ticks when the ${kExitDocs[it.docKey]?.toLowerCase()} is issued' : ''}',
                style: TextStyle(fontSize: 12, color: crm.textPrimary),
              ),
            ),
        ],
      ),
    );
  }
}

class _ItemRow {
  _ItemRow(String label, this.docKey) : ctrl = TextEditingController(text: label);
  final TextEditingController ctrl;
  String docKey;
}

/// Edit one exit checklist: items (rename, reorder, delete) and which exit
/// document, if any, ticks each item.
class ClearanceTemplateEditor extends ConsumerStatefulWidget {
  const ClearanceTemplateEditor({super.key, required this.template, required this.department});
  final ClearanceTemplate template;
  final String department; // '' = default

  @override
  ConsumerState<ClearanceTemplateEditor> createState() => _ClearanceTemplateEditorState();
}

class _ClearanceTemplateEditorState extends ConsumerState<ClearanceTemplateEditor> {
  late final List<_ItemRow> _items = widget.template.items.map((i) => _ItemRow(i.label, i.docKey)).toList();
  bool _saving = false;

  @override
  void dispose() {
    for (final r in _items) {
      r.ctrl.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final items = _items
        .where((r) => r.ctrl.text.trim().isNotEmpty)
        .map((r) => ClearanceTemplateItem(label: r.ctrl.text.trim(), docKey: r.docKey))
        .toList();
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add at least one checklist item')));
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(offboardingServiceProvider).saveTemplate(department: widget.department, items: items);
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
    // Each document can tick one item only.
    final usedKeys = {for (final r in _items) if (r.docKey.isNotEmpty) r.docKey};
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 760),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.department.isEmpty ? 'Edit default exit checklist' : 'Exit checklist · ${widget.department}',
                  style: GoogleFonts.plusJakartaSans(fontSize: 17, fontWeight: FontWeight.w800, color: crm.textPrimary)),
              const SizedBox(height: 4),
              Text('Link an item to a document and it ticks itself when HR issues that document from the exit.',
                  style: TextStyle(fontSize: 12, color: crm.textSecondary)),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: Text('Checklist items', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: crm.textPrimary))),
                TextButton.icon(
                  onPressed: () => setState(() => _items.add(_ItemRow('', ''))),
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Add item'),
                ),
              ]),
              Expanded(
                child: ListView(
                  children: [
                    for (final (i, r) in _items.indexed)
                      Padding(
                        key: ObjectKey(r),
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(
                          children: [
                            SizedBox(width: 24, child: Text('${i + 1}.', style: TextStyle(color: crm.textSecondary))),
                            Expanded(
                              flex: 3,
                              child: TextField(
                                controller: r.ctrl,
                                decoration: const InputDecoration(isDense: true, border: OutlineInputBorder(), hintText: 'e.g. ID card returned'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 2,
                              child: DropdownButtonFormField<String>(
                                initialValue: r.docKey,
                                isExpanded: true,
                                decoration: const InputDecoration(isDense: true, border: OutlineInputBorder(), labelText: 'Ticks when'),
                                items: [
                                  const DropdownMenuItem(value: '', child: Text('— ticked by hand', overflow: TextOverflow.ellipsis)),
                                  for (final e in kExitDocs.entries)
                                    if (e.key == r.docKey || !usedKeys.contains(e.key))
                                      DropdownMenuItem(value: e.key, child: Text('${e.value} issued', overflow: TextOverflow.ellipsis)),
                                ],
                                onChanged: (v) => setState(() => r.docKey = v ?? ''),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Move up',
                              onPressed: i == 0 ? null : () => setState(() => _items.insert(i - 1, _items.removeAt(i))),
                              icon: const Icon(Icons.arrow_upward, size: 16),
                            ),
                            IconButton(
                              tooltip: 'Remove item',
                              onPressed: () => setState(() => _items.removeAt(i).ctrl.dispose()),
                              icon: Icon(Icons.close, size: 16, color: crm.destructive),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                TextButton(onPressed: _saving ? null : () => Navigator.of(context).pop(false), child: const Text('Cancel')),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(backgroundColor: crm.primary),
                  child: _saving
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Save checklist'),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}
