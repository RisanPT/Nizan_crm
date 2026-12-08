import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/hr/assets/data/employee_asset_models.dart';
import 'package:nizan_crm/features/hr/assets/presentation/widgets/employee_asset_dialogs.dart';
import 'package:nizan_crm/features/hr/assets/service/employee_asset_service.dart';
import 'package:nizan_crm/features/hr/shared/hr_person_picker.dart';

// Employee assets, several at a time (2026-12-04): issue many products to one
// employee in one go, and return everything an employee still holds. Each
// product stays its own record (returned / lost one by one; exits check them).

class _ItemRow {
  final item = TextEditingController();
  final serial = TextEditingController();
  final condition = TextEditingController();
  String category = 'laptop';
  void dispose() {
    item.dispose();
    serial.dispose();
    condition.dispose();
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
  bool _saving = false;
  String? _error;

  bool get _fixed => (widget.employeeId ?? '').isNotEmpty;

  @override
  void dispose() {
    _notes.dispose();
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final items = _rows.where((r) => r.item.text.trim().isNotEmpty).toList();
    if ((_employee ?? '').isEmpty || items.isEmpty) {
      setState(() => _error = 'Choose the employee and add at least one item');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final svc = ref.read(employeeAssetServiceProvider);
    var done = 0;
    final failed = <String>[];
    for (final r in items) {
      try {
        await svc.issue(
          employeeId: _employee!,
          item: r.item.text.trim(),
          category: r.category,
          serialNo: r.serial.text.trim(),
          issuedOn: _issuedOn,
          condition: r.condition.text.trim(),
          notes: _notes.text.trim(),
        );
        done++;
        r.item.clear(); // an issued row is not sent twice if HR saves again
      } catch (e) {
        failed.add('${r.item.text.trim()}: ${friendlyErrorMessage(e)}');
      }
    }
    invalidateEmployeeAssets(ref, _employee);
    if (!mounted) return;
    if (failed.isEmpty) {
      Navigator.pop(context, done);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$done item${done == 1 ? '' : 's'} issued')));
    } else {
      setState(() {
        _saving = false;
        _rows.removeWhere((r) => r.item.text.trim().isEmpty && _rows.length > 1);
        _error = '${done > 0 ? '$done issued. ' : ''}Not issued — ${failed.join('; ')}';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 680, maxHeight: MediaQuery.sizeOf(context).height * 0.92),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 18, 10, 4),
            child: Row(children: [
              Expanded(
                child: Text('Issue assets', style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.w800)),
              ),
              IconButton(onPressed: _saving ? null : () => Navigator.pop(context, 0), icon: const Icon(Icons.close)),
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
              for (final (i, r) in _rows.indexed)
                Container(
                  key: ObjectKey(r),
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Theme.of(context).dividerColor),
                  ),
                  child: Column(children: [
                    Row(children: [
                      Text('${i + 1}.', style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: r.item,
                          onChanged: (_) => setState(() {}), // keeps "Issue N items" current
                          decoration: const InputDecoration(labelText: 'Item * (e.g. Dell Latitude 5420)', isDense: true),
                        ),
                      ),
                      if (_rows.length > 1)
                        IconButton(
                          tooltip: 'Remove item',
                          onPressed: _saving ? null : () => setState(() => _rows.removeAt(i).dispose()),
                          icon: const Icon(Icons.close, size: 16, color: Color(0xFFDC2626)),
                        ),
                    ]),
                    const SizedBox(height: 8),
                    Wrap(spacing: 10, runSpacing: 8, children: [
                      SizedBox(
                        width: 170,
                        child: DropdownButtonFormField<String>(
                          initialValue: r.category,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'Category', isDense: true),
                          items: kEmployeeAssetCategories
                              .map((c) => DropdownMenuItem(value: c, child: Text(employeeAssetCategoryLabel(c))))
                              .toList(),
                          onChanged: (v) => setState(() => r.category = v ?? 'other'),
                        ),
                      ),
                      SizedBox(
                        width: 180,
                        child: TextField(controller: r.serial, decoration: const InputDecoration(labelText: 'Serial / tag no.', isDense: true)),
                      ),
                      SizedBox(
                        width: 200,
                        child: TextField(controller: r.condition, decoration: const InputDecoration(labelText: 'Condition when issued', isDense: true)),
                      ),
                    ]),
                  ]),
                ),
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
              TextButton(onPressed: _saving ? null : () => Navigator.pop(context, 0), child: const Text('Cancel')),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: kAssetMaroon, foregroundColor: const Color(0xFFF5F3EF)),
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text('Issue ${_rows.where((r) => r.item.text.trim().isNotEmpty).length > 1 ? '${_rows.where((r) => r.item.text.trim().isNotEmpty).length} items' : 'item'}'),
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
                  child: Text('• ${a.item}${a.serialNo.isNotEmpty ? ' (${a.serialNo})' : ''}', style: const TextStyle(fontSize: 12.5)),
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
              const Text('Anything missing or damaged? Cancel and use "Mark lost" or return that item on its own.',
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
