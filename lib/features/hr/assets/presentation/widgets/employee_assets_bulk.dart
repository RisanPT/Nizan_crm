import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/hr/assets/data/employee_asset_models.dart';
import 'package:nizan_crm/features/hr/assets/presentation/widgets/employee_asset_detail_fields.dart';
import 'package:nizan_crm/features/hr/assets/presentation/widgets/employee_asset_dialogs.dart';
import 'package:nizan_crm/features/hr/assets/service/employee_asset_service.dart';
import 'package:nizan_crm/features/hr/shared/hr_person_picker.dart';

// Employee assets, several at a time (2026-12-04): issue many products to one
// employee in one go, and return everything an employee still holds. Each
// product stays its own record (returned / lost one by one; exits check them).
// 2026-12-14: each item shows the fields of its category (IMEI, SIM number,
// charger, accessories…); a SIM can be linked to a phone issued in the same go.

int _rowSeq = 0;

class _ItemRow {
  final int uid = ++_rowSeq;
  final item = TextEditingController();
  final serial = TextEditingController();
  final condition = TextEditingController();
  final details = AssetDetailsDraft();
  String category = 'laptop';

  /// Item name to save: typed, else built from the details.
  String get name => item.text.trim().isNotEmpty ? item.text.trim() : details.autoName(category);

  void dispose() {
    item.dispose();
    serial.dispose();
    condition.dispose();
    details.dispose();
  }
}

/// Issue one or more products to an employee. When [employeeId] is given the
/// picker is hidden. → true when at least one item was issued.
Future<bool> showIssueEmployeeAssetsDialog(
  BuildContext context,
  WidgetRef ref, {
  String? employeeId,
  List<PickerItem> people = const [],
}) async {
  final issued = await showDialog<int>(
    context: context,
    builder: (_) => _IssueAssetsDialog(employeeId: employeeId, people: people),
  );
  return (issued ?? 0) > 0;
}

class _IssueAssetsDialog extends ConsumerStatefulWidget {
  const _IssueAssetsDialog({this.employeeId, this.people = const []});
  final String? employeeId;
  final List<PickerItem> people;
  @override
  ConsumerState<_IssueAssetsDialog> createState() => _IssueAssetsDialogState();
}

class _IssueAssetsDialogState extends ConsumerState<_IssueAssetsDialog> {
  late String? _employee = widget.employeeId;
  DateTime _issuedOn = DateTime.now();
  final _notes = TextEditingController();
  final List<_ItemRow> _rows = [_ItemRow()];
  final Map<int, String> _createdIds = {}; // row uid → record id (rows already issued)
  int _issuedSoFar = 0;
  bool _saving = false;
  String? _error;

  bool get _fixed => (widget.employeeId ?? '').isNotEmpty;
  List<_ItemRow> get _filled => _rows.where((r) => r.name.isNotEmpty).toList();

  @override
  void dispose() {
    _notes.dispose();
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  /// Phones / tablets a SIM in this dialog can be put in: the employee's
  /// issued ones, then phone rows of this dialog.
  List<(String, String)> _phoneOptions(_ItemRow self) {
    final out = <(String, String)>[];
    final emp = _employee ?? '';
    if (emp.isNotEmpty) {
      final existing = ref.watch(employeeAssetsForProvider(emp)).asData?.value ?? const <EmployeeAsset>[];
      for (final a in existing) {
        if (a.isIssued && (a.category == 'phone' || a.category == 'tablet')) out.add((a.id, a.item));
      }
    }
    for (final (i, r) in _rows.indexed) {
      if (identical(r, self) || !(r.category == 'phone' || r.category == 'tablet')) continue;
      out.add(('row:${r.uid}', 'Item ${i + 1}${r.name.isNotEmpty ? ': ${r.name}' : ' (this form)'}'));
    }
    return out;
  }

  String _resolveLink(String v) {
    if (!v.startsWith('row:')) return v;
    return _createdIds[int.tryParse(v.substring(4)) ?? -1] ?? '';
  }

  Future<void> _save() async {
    final items = _filled;
    if ((_employee ?? '').isEmpty || items.isEmpty) {
      setState(() => _error = 'Choose the employee and add at least one item');
      return;
    }
    for (final (i, r) in _rows.indexed) {
      if (r.name.isEmpty) continue;
      final problem = r.details.validate(r.category);
      if (problem != null) {
        setState(() => _error = 'Item ${i + 1}: $problem');
        return;
      }
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final svc = ref.read(employeeAssetServiceProvider);
    final failed = <String>[];
    final done = <_ItemRow>[];
    // Devices first, so a SIM issued in the same go can point at its phone.
    final ordered = [...items.where((r) => r.category != 'sim'), ...items.where((r) => r.category == 'sim')];
    for (final r in ordered) {
      try {
        final details = r.details.toJson(r.category);
        if (r.category == 'sim') details['linkedAssetId'] = _resolveLink(r.details.linkedAssetId);
        final id = await svc.issue(
          employeeId: _employee!,
          item: r.name,
          category: r.category,
          serialNo: r.category == 'sim' ? '' : r.serial.text.trim(),
          issuedOn: _issuedOn,
          condition: r.condition.text.trim(),
          notes: _notes.text.trim(),
          details: details,
        );
        _createdIds[r.uid] = id;
        done.add(r);
      } catch (e) {
        failed.add('${r.name}: ${friendlyErrorMessage(e)}');
      }
    }
    _issuedSoFar += done.length;
    invalidateEmployeeAssets(ref, _employee);
    if (!mounted) return;
    if (failed.isEmpty) {
      Navigator.pop(context, _issuedSoFar);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$_issuedSoFar item${_issuedSoFar == 1 ? '' : 's'} issued')));
    } else {
      setState(() {
        _saving = false;
        // Issued rows leave the form so a retry never sends them twice.
        for (final r in done) {
          _rows.remove(r);
          r.dispose();
        }
        if (_rows.isEmpty) _rows.add(_ItemRow());
        _error = '${done.isNotEmpty ? '${done.length} issued. ' : ''}Not issued — ${failed.join('; ')}';
      });
    }
  }

  Widget _rowCard(int i, _ItemRow r) {
    final isSim = r.category == 'sim';
    return Container(
      key: ObjectKey(r),
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('${i + 1}.', style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(width: 8),
          SizedBox(
            width: 150,
            child: DropdownButtonFormField<String>(
              initialValue: r.category,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Category', isDense: true),
              items: kEmployeeAssetCategories
                  .map((c) => DropdownMenuItem(value: c, child: Text(employeeAssetCategoryLabel(c))))
                  .toList(),
              onChanged: _saving ? null : (v) => setState(() => r.category = v ?? 'other'),
            ),
          ),
          const Spacer(),
          if (_rows.length > 1)
            IconButton(
              tooltip: 'Remove item',
              onPressed: _saving ? null : () => setState(() => _rows.removeAt(i).dispose()),
              icon: const Icon(Icons.close, size: 16, color: Color(0xFFDC2626)),
            ),
        ]),
        const SizedBox(height: 8),
        TextField(
          controller: r.item,
          enabled: !_saving,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: isSim || assetHasBrandModel(r.category) ? 'Item name (optional)' : 'Item *',
            hintText: r.details.autoName(r.category).isNotEmpty
                ? r.details.autoName(r.category)
                : (r.category == 'kit' ? 'e.g. Camera lens' : 'e.g. ID card'),
            helperText: isSim || assetHasBrandModel(r.category) ? 'Left empty, it is made from the details below' : null,
            isDense: true,
          ),
        ),
        const SizedBox(height: 8),
        AssetDetailFields(
          key: ValueKey('${r.uid}-${r.category}'),
          category: r.category,
          draft: r.details,
          enabled: !_saving,
          phoneOptions: isSim ? _phoneOptions(r) : const [],
          onChanged: () => setState(() {}),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 10, runSpacing: 8, children: [
          if (!isSim)
            SizedBox(
              width: 220,
              child: TextField(
                controller: r.serial,
                enabled: !_saving,
                decoration: InputDecoration(
                  labelText: (r.category == 'laptop' || r.category == 'desktop') ? 'Serial no. / Device ID' : 'Serial / tag no.',
                  isDense: true,
                ),
              ),
            ),
          SizedBox(
            width: 200,
            child: TextField(
              controller: r.condition,
              enabled: !_saving,
              decoration: const InputDecoration(labelText: 'Condition when issued', hintText: 'e.g. Working', isDense: true),
            ),
          ),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final count = _filled.length;
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 720, maxHeight: MediaQuery.sizeOf(context).height * 0.92),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 18, 10, 4),
            child: Row(children: [
              Expanded(
                child: Text('Issue assets', style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.w800)),
              ),
              IconButton(
                  onPressed: _saving ? null : () => Navigator.pop(context, _issuedSoFar), icon: const Icon(Icons.close)),
            ]),
          ),
          Flexible(
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(22, 4, 22, 8), children: [
              if (!_fixed) ...[
                PersonPickerField(
                  label: 'Employee *',
                  icon: Icons.person_outline,
                  selectedId: _employee,
                  items: widget.people,
                  onChanged: (v) => setState(() => _employee = v),
                ),
                const SizedBox(height: 12),
              ],
              OutlinedButton.icon(
                onPressed: () async {
                  final now = DateTime.now();
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _issuedOn,
                    firstDate: DateTime(now.year - 10),
                    lastDate: DateTime(now.year + 1),
                  );
                  if (d != null) setState(() => _issuedOn = d);
                },
                icon: const Icon(Icons.event_outlined, size: 18),
                label: Text('Issued on: ${fmtAssetDate(_issuedOn)}'),
              ),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: Text('Items (${_rows.length})', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800))),
                TextButton.icon(
                  onPressed: _saving ? null : () => setState(() => _rows.add(_ItemRow())),
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Add another item'),
                ),
              ]),
              for (final (i, r) in _rows.indexed) _rowCard(i, r),
              const SizedBox(height: 12),
              TextField(
                controller: _notes,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Notes (for all items)', border: OutlineInputBorder()),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: const TextStyle(color: Color(0xFFDC2626), fontSize: 12.5)),
              ],
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 4, 22, 16),
            child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(
                  onPressed: _saving ? null : () => Navigator.pop(context, _issuedSoFar), child: const Text('Cancel')),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: kAssetMaroon, foregroundColor: const Color(0xFFF5F3EF)),
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text('Issue ${count > 1 ? '$count items' : 'item'}'),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Mark every item [employeeName] still holds as returned (date + condition).
Future<bool> showReturnAllEmployeeAssetsDialog(
  BuildContext context,
  WidgetRef ref, {
  required String employeeName,
  required List<EmployeeAsset> issued,
}) async {
  if (issued.isEmpty) return false;
  DateTime returnedOn = DateTime.now();
  final condCtrl = TextEditingController(text: 'Good');
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDlg) => AlertDialog(
        title: Text('Return all from $employeeName', style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800)),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('These ${issued.length} item${issued.length == 1 ? '' : 's'} will be marked returned:',
                  style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 6),
              for (final a in issued)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text('• ${a.item}${a.serialNo.isNotEmpty ? ' (${a.serialNo})' : ''}${a.accessories.isNotEmpty ? ' + ${a.accessories.join(', ')}' : ''}',
                      style: const TextStyle(fontSize: 12.5)),
                ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final now = DateTime.now();
                  final d = await showDatePicker(
                    context: ctx,
                    initialDate: returnedOn,
                    firstDate: DateTime(now.year - 10),
                    lastDate: DateTime(now.year + 1),
                  );
                  if (d != null) setDlg(() => returnedOn = d);
                },
                icon: const Icon(Icons.event_outlined, size: 18),
                label: Text('Returned on: ${fmtAssetDate(returnedOn)}'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: condCtrl,
                decoration: const InputDecoration(labelText: 'Condition on return (applies to all)'),
              ),
              const SizedBox(height: 8),
              const Text('Accessories are counted as returned too. Anything missing or damaged? Cancel and use "Mark lost" or return that item on its own.',
                  style: TextStyle(fontSize: 11.5, color: Colors.grey)),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0D9488)),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Return ${issued.length} item${issued.length == 1 ? '' : 's'}'),
          ),
        ],
      ),
    ),
  );
  final cond = condCtrl.text.trim();
  if (ok != true || !context.mounted) return false;
  final svc = ref.read(employeeAssetServiceProvider);
  var done = 0;
  final failed = <String>[];
  for (final a in issued) {
    try {
      await svc.markReturned(a.id, returnedOn: returnedOn, returnCondition: cond);
      done++;
    } catch (e) {
      failed.add(a.item);
    }
  }
  invalidateEmployeeAssets(ref, issued.first.employeeId);
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(failed.isEmpty
          ? '$done item${done == 1 ? '' : 's'} marked returned'
          : '$done returned · could not return: ${failed.join(', ')}'),
    ));
  }
  return done > 0;
}
