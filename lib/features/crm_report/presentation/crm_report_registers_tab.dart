import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/crm_report/data/crm_report_models.dart';
import 'package:nizan_crm/features/crm_report/presentation/crm_report_style.dart';
import 'package:nizan_crm/features/crm_report/services/crm_report_service.dart';

/// The Detail Registers (the PDF's pages 8–10): the row-level records behind the totals, for the period shown. Rows from the ERP's own
/// records fill in by themselves (the CRM types only its own columns over them); "Add row" types a row by hand where the register allows.
class CrmReportRegistersTab extends StatelessWidget {
  final CrmPeriod period;
  final List<String> keys;
  const CrmReportRegistersTab({super.key, required this.period, this.keys = kCrmRegisterKeys});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, k) in keys.indexed) ...[if (i > 0) const SizedBox(height: 16), CrmRegisterCard(registerKey: k, period: period)],
    ],
  );
}

/// One register: its table (or, on a phone, one card per row), "Add row", and pages of 50.
class CrmRegisterCard extends ConsumerStatefulWidget {
  final String registerKey;
  final CrmPeriod period;
  const CrmRegisterCard({super.key, required this.registerKey, required this.period});

  @override
  ConsumerState<CrmRegisterCard> createState() => _CrmRegisterCardState();
}

class _CrmRegisterCardState extends ConsumerState<CrmRegisterCard> {
  int _page = 1;

  @override
  void didUpdateWidget(covariant CrmRegisterCard old) {
    super.didUpdateWidget(old);
    if (old.period != widget.period) _page = 1;
  }

  RegisterQuery get _q => RegisterQuery(widget.registerKey, widget.period, page: _page);

  Future<void> _open(RegisterPage page, RegisterRow? row) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => CrmRegisterRowDialog(page: page, row: row),
    );
    if (saved == true) {
      ref.invalidate(crmRegisterProvider);
      ref.invalidate(crmReportDashboardProvider);
      ref.invalidate(crmWeekProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(crmRegisterProvider(_q));
    final page = async.asData?.value;
    final title = page?.spec.title ?? _titles[widget.registerKey] ?? widget.registerKey;
    return RcCard(
      key: Key('crm_register_${widget.registerKey}'),
      title: title,
      trailing: page != null && page.canAdd
          ? OutlinedButton(
              key: Key('crm_register_add_${widget.registerKey}'),
              onPressed: () => _open(page, null),
              style: OutlinedButton.styleFrom(
                foregroundColor: RC.nizan,
                side: const BorderSide(color: RC.primary),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: Text(
                'Add row',
                style: rcText(12, weight: FontWeight.w700, color: RC.nizan),
              ),
            )
          : null,
      child: async.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(20),
          child: Center(child: CircularProgressIndicator(color: RC.primary)),
        ),
        error: (e, _) => Text(friendlyErrorMessage(e), style: rcText(12, color: RC.red)),
        data: (p) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (p.rows.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: RC.bg, borderRadius: BorderRadius.circular(8)),
                child: Text(_emptyText(p), style: rcText(12, color: RC.muted)),
              )
            else
              LayoutBuilder(
                builder: (context, c) =>
                    c.maxWidth >= 720 ? _Table(page: p, onTap: (r) => _open(p, r)) : _Cards(page: p, onTap: (r) => _open(p, r)),
              ),
            if (p.pages > 1)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text('${p.total} rows · page ${p.page} of ${p.pages}', style: rcText(11, color: RC.muted)),
                    IconButton(
                      tooltip: 'Previous page',
                      onPressed: p.page > 1 ? () => setState(() => _page -= 1) : null,
                      icon: const Icon(Icons.chevron_left),
                    ),
                    IconButton(
                      tooltip: 'Next page',
                      onPressed: p.page < p.pages ? () => setState(() => _page += 1) : null,
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _emptyText(RegisterPage p) {
    if (p.spec.key == 'verification' || p.spec.key == 'staff') return 'No rows in this period. Use "Add row" to add one.';
    return 'Nothing in this period.${p.canAdd ? ' Use "Add row" for anything the records missed.' : ''}';
  }
}

const _titles = {
  'support': 'Client support log',
  'trials': 'Trial register and complaints',
  'verification': 'Verification forms',
  'reviews': 'Review updates',
  'bookings': 'Bookings, completions and starting messages',
  'photos': 'Bride photo collection',
  'outsource': 'Outsource assignments',
  'shoots': 'Shoot register',
  'leave': 'Leave register',
  'changes': 'Cancelled and postponed works',
  'staff': 'Staff requirement requests',
};

/// How a cell reads in the table: dates "23 Nov", yes/no, a starting message "Yes, 15 Sep", blanks "-".
String cellText(RegisterColumn c, Map<String, dynamic> cells) {
  final v = cells[c.key];
  if (c.key == 'startMsgOn') return (v ?? '').toString().isEmpty ? 'No' : 'Yes, ${rcDay(v.toString())}';
  if (c.type == 'bool') return v == true ? 'Yes' : 'No';
  if (c.type == 'date') return (v ?? '').toString().isEmpty ? '-' : rcDay(v.toString());
  final s = (v ?? '').toString();
  return s.isEmpty ? '-' : s;
}

/// The register's columns to show (the "date not fixed" flag reads inside "New date").
List<RegisterColumn> _shown(RegisterSpec spec) =>
    spec.columns.where((c) => c.key != 'dateNotFixed' && !(spec.key == 'changes' && c.key == 'changedOn')).toList();

String _cell(RegisterSpec spec, RegisterColumn c, RegisterRow r) {
  if (spec.key == 'changes' && c.key == 'newDate' && (r.cells['newDate'] ?? '').toString().isEmpty) {
    return r.cells['dateNotFixed'] == true ? 'Not fixed' : '-';
  }
  return cellText(c, r.cells);
}

class _Table extends StatelessWidget {
  final RegisterPage page;
  final void Function(RegisterRow) onTap;
  const _Table({required this.page, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cols = _shown(page.spec);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          color: RC.panel,
          child: Row(
            children: [
              for (final c in cols)
                Expanded(
                  child: Text(
                    c.label,
                    style: rcText(12, weight: FontWeight.w700),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              const SizedBox(width: 24),
            ],
          ),
        ),
        for (final r in page.rows)
          InkWell(
            key: Key('crm_register_row_${page.spec.key}_${r.refId.isEmpty ? r.id : r.refId}'),
            onTap: page.canEdit || page.isManagement ? () => onTap(r) : null,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: RC.border)),
              ),
              child: Row(
                children: [
                  for (final c in cols)
                    Expanded(
                      child: Text(_cell(page.spec, c, r), style: rcText(12), maxLines: 2, overflow: TextOverflow.ellipsis),
                    ),
                  SizedBox(width: 24, child: _RowMark(row: r)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Cards extends StatelessWidget {
  final RegisterPage page;
  final void Function(RegisterRow) onTap;
  const _Cards({required this.page, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cols = _shown(page.spec);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final r in page.rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              key: Key('crm_register_row_${page.spec.key}_${r.refId.isEmpty ? r.id : r.refId}'),
              onTap: page.canEdit || page.isManagement ? () => onTap(r) : null,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: RC.bg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: RC.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final c in cols)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 120,
                              child: Text(c.label, style: rcText(11, color: RC.muted)),
                            ),
                            Expanded(
                              child: Text(_cell(page.spec, c, r), style: rcText(12, weight: FontWeight.w600)),
                            ),
                          ],
                        ),
                      ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: _RowMark(row: r),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A lock on a row of an approved week; a pen on a row added by hand (who added it, and why); two sheets on a row added by hand that
/// the ERP also has (it is counted once).
class _RowMark extends StatelessWidget {
  final RegisterRow row;
  const _RowMark({required this.row});
  @override
  Widget build(BuildContext context) {
    if (row.locked) {
      return const Tooltip(
        message: 'Approved week — locked',
        child: Icon(Icons.lock_outline, size: 15, color: RC.muted),
      );
    }
    if (!row.auto && row.dupOf.isNotEmpty) {
      return const Tooltip(
        message: 'Also in the ERP — counted once',
        child: Icon(Icons.copy_all_outlined, size: 15, color: RC.warn),
      );
    }
    if (!row.auto) {
      final who = row.addedBy.isNotEmpty ? row.addedBy : row.by;
      return Tooltip(
        message: ['Added by hand${who.isEmpty ? '' : ' by $who'}', if (row.reason.isNotEmpty) row.reason].join(' — '),
        child: const Icon(Icons.edit_note, size: 16, color: RC.muted),
      );
    }
    return const SizedBox();
  }
}

/// Add a row, or change one: on a row from the records only the CRM's own columns can be typed (the rest are shown); a staff request's
/// decision is management's. A row added by hand to a register the ERP fills says why the ERP missed it (who added it is kept).
class CrmRegisterRowDialog extends ConsumerStatefulWidget {
  final RegisterPage page;
  final RegisterRow? row;
  const CrmRegisterRowDialog({super.key, required this.page, this.row});

  @override
  ConsumerState<CrmRegisterRowDialog> createState() => _CrmRegisterRowDialogState();
}

class _CrmRegisterRowDialogState extends ConsumerState<CrmRegisterRowDialog> {
  late final Map<String, dynamic> _values = {...?widget.row?.cells};
  final Map<String, TextEditingController> _text = {};
  late final TextEditingController _reason = TextEditingController(text: widget.row?.reason ?? '');
  bool _busy = false;

  bool get _isNew => widget.row == null;
  bool get _auto => widget.row?.auto == true;
  bool get _locked => widget.row?.locked == true;

  /// A row added by hand where the ERP also fills the register: it says what the ERP missed.
  bool get _asksWhy => !_auto && kCrmErpAndHandRegisters.contains(widget.page.spec.key);

  bool _editable(RegisterColumn c) {
    if (_locked) return false;
    if (c.management) return widget.page.isManagement;
    if (!widget.page.canEdit) return false;
    if (_auto) return c.crm;
    return true;
  }

  TextEditingController _ctl(RegisterColumn c) =>
      _text.putIfAbsent(c.key, () => TextEditingController(text: (_values[c.key] ?? '').toString()));

  @override
  void dispose() {
    for (final t in _text.values) {
      t.dispose();
    }
    _reason.dispose();
    super.dispose();
  }

  Map<String, dynamic> _collect() {
    final out = <String, dynamic>{};
    for (final c in widget.page.spec.columns) {
      if (!_editable(c)) continue;
      if (c.type == 'text') {
        out[c.key] = _ctl(c).text.trim();
      } else if (c.type == 'number') {
        final t = _ctl(c).text.trim();
        out[c.key] = t.isEmpty ? null : int.tryParse(t) ?? t;
      } else if (_values.containsKey(c.key)) {
        out[c.key] = _values[c.key];
      }
    }
    if (_isNew && widget.page.spec.key == 'staff' && !widget.page.isManagement) out.remove('decision');
    return out;
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final svc = ref.read(crmReportServiceProvider);
    final key = widget.page.spec.key;
    try {
      final cells = _collect();
      final why = _reason.text.trim();
      if (_isNew && _asksWhy && why.isEmpty) {
        showWarningSnackBar(context, 'Say why it is not in the ERP.');
        return;
      }
      if (_isNew) {
        await svc.addRow(key, cells, reason: _asksWhy ? why : '');
      } else if (_auto) {
        await svc.saveNote(key, widget.row!.refId, cells);
      } else {
        await svc.updateRow(key, widget.row!.id, cells, reason: _asksWhy ? why : null);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Remove this row?'),
        content: const Text('The row added by hand is removed from the register and its totals.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Remove')),
        ],
      ),
    );
    if (yes != true) return;
    setState(() => _busy = true);
    try {
      await ref.read(crmReportServiceProvider).deleteRow(widget.page.spec.key, widget.row!.id);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickDate(RegisterColumn c) async {
    final now = DateTime.now();
    final cur = DateTime.tryParse((_values[c.key] ?? '').toString()) ?? now;
    final d = await showDatePicker(context: context, initialDate: cur, firstDate: DateTime(now.year - 3), lastDate: DateTime(now.year + 3));
    if (d != null) setState(() => _values[c.key] = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
  }

  Widget _field(RegisterColumn c) {
    final label = '${c.label}${c.required && !_auto ? ' *' : ''}';
    if (!_editable(c)) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 150,
              child: Text(c.label, style: rcText(12, color: RC.muted)),
            ),
            Expanded(
              child: Text(cellText(c, _values), style: rcText(13, weight: FontWeight.w600)),
            ),
          ],
        ),
      );
    }
    final deco = InputDecoration(labelText: label, isDense: true, border: const OutlineInputBorder());
    final Widget input = switch (c.type) {
      'bool' => SwitchListTile(
        key: Key('crm_row_field_${c.key}'),
        contentPadding: EdgeInsets.zero,
        title: Text(c.label, style: rcText(13)),
        value: _values[c.key] == true,
        activeThumbColor: RC.primary,
        onChanged: (v) => setState(() => _values[c.key] = v),
      ),
      'date' => InkWell(
        key: Key('crm_row_field_${c.key}'),
        onTap: () => _pickDate(c),
        child: InputDecorator(
          decoration: deco.copyWith(
            suffixIcon: (_values[c.key] ?? '').toString().isEmpty
                ? const Icon(Icons.calendar_today_outlined, size: 16)
                : IconButton(
                    tooltip: 'Clear',
                    icon: const Icon(Icons.close, size: 16),
                    onPressed: () => setState(() => _values[c.key] = ''),
                  ),
          ),
          child: Text(
            (_values[c.key] ?? '').toString().isEmpty ? 'Choose a date' : rcDay(_values[c.key].toString(), year: true),
            style: rcText(13),
          ),
        ),
      ),
      'select' => DropdownButtonFormField<String>(
        key: Key('crm_row_field_${c.key}'),
        isExpanded: true,
        initialValue: c.options.contains(_values[c.key]) ? _values[c.key] as String : null,
        decoration: deco,
        items: [
          for (final o in c.options)
            DropdownMenuItem(
              value: o,
              child: Text(o, style: rcText(13)),
            ),
        ],
        onChanged: (v) => setState(() => _values[c.key] = v ?? ''),
      ),
      _ => TextField(
        key: Key('crm_row_field_${c.key}'),
        controller: _ctl(c),
        decoration: deco,
        keyboardType: c.type == 'number' ? TextInputType.number : TextInputType.text,
        maxLines:
            c.type == 'text' &&
                (c.key == 'reason' ||
                    c.key == 'comment' ||
                    c.key == 'action' ||
                    c.key == 'remarks' ||
                    c.key == 'pendingReason' ||
                    c.key == 'complaint')
            ? 3
            : 1,
        minLines: 1,
      ),
    };
    return Padding(padding: const EdgeInsets.only(bottom: 12), child: input);
  }

  @override
  Widget build(BuildContext context) {
    final spec = widget.page.spec;
    final canSave = !_locked && (widget.page.canEdit || widget.page.isManagement);
    return AlertDialog(
      backgroundColor: Colors.white,
      title: Text(_isNew ? 'Add row · ${spec.title}' : spec.title, style: rcText(16, weight: FontWeight.w700)),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_locked)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    'This week is approved and locked. Ask the CRM Head to reopen it to change this row.',
                    style: rcText(12, color: RC.red),
                  ),
                ),
              if (_auto && !_locked)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    'This row comes from the records${widget.row!.bookingNumber.isNotEmpty ? ' (${widget.row!.bookingNumber})' : ''}. You can fill in the CRM\'s own columns.',
                    style: rcText(12, color: RC.muted),
                  ),
                ),
              if (!_isNew && !_auto && widget.row!.dupOf.isNotEmpty)
                Padding(
                  key: const Key('crm_row_dup_note'),
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    'The ERP has this row too, so it is counted once. You can remove this one.',
                    style: rcText(12, color: RC.warn, weight: FontWeight.w600),
                  ),
                ),
              if (!_isNew && !_auto && (widget.row!.addedBy.isNotEmpty || widget.row!.by.isNotEmpty))
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Added by hand by ${widget.row!.addedBy.isNotEmpty ? widget.row!.addedBy : widget.row!.by}.',
                    style: rcText(12, color: RC.muted),
                  ),
                ),
              for (final c in spec.columns) _field(c),
              if (_asksWhy)
                TextField(
                  key: const Key('crm_row_reason'),
                  controller: _reason,
                  enabled: !_locked && widget.page.canEdit,
                  maxLength: 200,
                  maxLines: 2,
                  minLines: 1,
                  decoration: const InputDecoration(
                    labelText: 'Why is it not in the ERP? *',
                    hintText: 'e.g. the client called the office phone',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        if (!_isNew && !_auto && !_locked && widget.page.canEdit)
          TextButton(
            key: const Key('crm_row_delete'),
            onPressed: _busy ? null : _delete,
            child: Text('Remove', style: rcText(13, color: RC.red)),
          ),
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: Text(canSave ? 'Cancel' : 'Close', style: rcText(13)),
        ),
        if (canSave)
          FilledButton(
            key: const Key('crm_row_save'),
            style: FilledButton.styleFrom(backgroundColor: RC.primary),
            onPressed: _busy ? null : _save,
            child: Text(
              _isNew ? 'Add row' : 'Save',
              style: rcText(13, weight: FontWeight.w700, color: Colors.white),
            ),
          ),
      ],
    );
  }
}
