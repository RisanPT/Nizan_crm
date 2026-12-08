import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/core/utils/rupees.dart';
import 'package:nizan_crm/features/marketing/data/shoot_cost_models.dart';
import 'package:nizan_crm/features/marketing/data/team_models.dart' show TeamRefusal;
import 'package:nizan_crm/features/marketing/services/shoot_cost_service.dart';

// Finance → Project budgets → MARKETING SHOOTS: the shoot costs waiting for the Finance Head (the vendors' agreed amounts + the
// other cost lines). Approve as asked or a lower amount, or send back with what to change. A shoot with a cost goes into production
// only once it is approved; a change to an approved cost comes back here with its reason, the earlier amount staying the limit.
// The server decides who may see (Finance, leadership) and who may decide (the Finance Head — never a cost they sent themselves).

String _money(int v) => rupees(v.toDouble());
final _day = DateFormat('d MMM yyyy');
String _shootDay(String ymd) {
  final d = DateTime.tryParse(ymd);
  return d == null ? ymd : _day.format(d);
}

const _amber = Color(0xFFB45309);

class ShootCostQueue extends ConsumerWidget {
  const ShootCostQueue({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final async = ref.watch(pendingShootCostsProvider);
    return Column(key: const Key('sc_queue'), crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(Icons.photo_camera_outlined, size: 18, color: crm.primary),
        const SizedBox(width: 8),
        Expanded(child: Text('Marketing shoots', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: crm.textPrimary))),
        if (async.value case final rows? when rows.isNotEmpty) Text('${rows.length} waiting', key: const Key('sc_count'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: crm.textSecondary)),
      ]),
      Padding(
        padding: const EdgeInsets.only(top: 2, bottom: 10),
        child: Text('A shoot’s vendors and other costs. It goes into production only once its cost is approved.', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
      ),
      async.when(
        loading: () => const Padding(padding: EdgeInsets.symmetric(vertical: 30), child: Center(child: CircularProgressIndicator())),
        error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(pendingShootCostsProvider)),
        data: (rows) => rows.isEmpty
            ? Container(
                key: const Key('sc_empty'),
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 22),
                alignment: Alignment.center,
                child: Text('No shoot cost is waiting.', style: TextStyle(fontSize: 13, color: crm.textSecondary)),
              )
            : Column(children: [for (final r in rows) ...[_ShootCostCard(row: r), const SizedBox(height: 12)]]),
      ),
    ]);
  }
}

class _ShootCostCard extends ConsumerWidget {
  const _ShootCostCard({required this.row});
  final PendingShootCost row;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final r = row;
    final meta = [
      if (r.category.isNotEmpty) r.category,
      'shoot on ${_shootDay(r.shootDate)}',
      if (r.requestedByName.isNotEmpty) 'asked by ${r.requestedByName}',
      if (r.requestedAt != null) _day.format(r.requestedAt!),
    ].join(' · ');
    Widget line(String left, int amount, {String sub = ''}) => Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Text.rich(TextSpan(children: [
                TextSpan(text: left, style: TextStyle(fontSize: 12, color: crm.textPrimary, fontWeight: FontWeight.w600)),
                if (sub.isNotEmpty) TextSpan(text: ' · $sub', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
              ])),
            ),
            const SizedBox(width: 8),
            Text(_money(amount), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: crm.textPrimary)),
          ]),
        );
    Widget heading(String text, int total, Key key) => Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 4),
          child: Row(children: [
            Expanded(child: Text(text, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: crm.textSecondary))),
            Text(_money(total), key: key, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: crm.textSecondary)),
          ]),
        );
    return Container(
      key: Key('sc_card_${r.id}'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: crm.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: crm.textPrimary)),
              Padding(padding: const EdgeInsets.only(top: 2), child: Text(meta, style: TextStyle(fontSize: 12, color: crm.textSecondary))),
              if (r.celebrities.isNotEmpty) Text('★ ${r.celebrities.join(', ')}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFE05D9A))),
            ]),
          ),
          const SizedBox(width: 10),
          Wrap(spacing: 6, runSpacing: 4, alignment: WrapAlignment.end, children: [
            if (r.isChange) _tag('Change', _amber),
            if (r.inProduction) KeyedSubtree(key: Key('sc_in_production_${r.id}'), child: _tag('Already in production', const Color(0xFFE5484D))),
          ]),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _figure(crm, 'Asks for', _money(r.asked), key: Key('sc_asked_${r.id}'))),
          if (r.isChange) Expanded(child: _figure(crm, 'Approved so far', _money(r.approved), key: Key('sc_approved_${r.id}'))),
        ]),
        if (r.vendors.isNotEmpty) ...[
          heading('Vendors', r.vendorsTotal, Key('sc_vendors_${r.id}')),
          for (final v in r.vendors) line(v.name, v.amount, sub: [if (v.type.isNotEmpty) v.type, if (v.service.isNotEmpty) v.service].join(' · ')),
        ],
        if (r.lines.isNotEmpty) ...[
          heading('Other costs', r.otherTotal, Key('sc_other_${r.id}')),
          for (final l in r.lines) line(l.categoryLabel, l.amount, sub: l.label),
        ],
        if (r.isChange && r.changeReason.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            key: Key('sc_reason_${r.id}'),
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: crm.background, borderRadius: BorderRadius.circular(8)),
            child: Text('Why: ${r.changeReason}', style: const TextStyle(fontSize: 12.5)),
          ),
        ],
        const SizedBox(height: 12),
        if (r.canDecide)
          FilledButton.icon(
            key: Key('sc_decide_${r.id}'),
            onPressed: () => showShootCostDecisionDialog(context, ref, row: r),
            icon: const Icon(Icons.fact_check_outlined, size: 16),
            label: const Text('Review & decide'),
          )
        else
          Text('Only the Finance Head decides (never a cost they sent).', key: Key('sc_view_only_${r.id}'), style: TextStyle(fontSize: 12, color: crm.textSecondary)),
      ]),
    );
  }

  Widget _tag(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
      );

  Widget _figure(CrmTheme crm, String label, String value, {Key? key}) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(fontSize: 11.5, color: crm.textSecondary)),
        Text(value, key: key, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: crm.textPrimary)),
      ]);
}

/// The Finance Head's decision on a shoot's cost. → true when decided.
Future<bool?> showShootCostDecisionDialog(BuildContext context, WidgetRef ref, {required PendingShootCost row}) =>
    showDialog<bool>(context: context, builder: (_) => _DecisionDialog(row: row));

class _DecisionDialog extends ConsumerStatefulWidget {
  const _DecisionDialog({required this.row});
  final PendingShootCost row;

  @override
  ConsumerState<_DecisionDialog> createState() => _DecisionDialogState();
}

class _DecisionDialogState extends ConsumerState<_DecisionDialog> {
  bool _approve = true;
  late final _amount = TextEditingController(text: '${widget.row.asked}');
  final _note = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final r = widget.row;
    int? amount;
    if (_approve) {
      amount = parseAmount(_amount.text)?.round();
      if (amount == null || amount <= 0) return setState(() => _error = 'Type the amount to approve.');
      if (amount > r.asked) return setState(() => _error = 'You can approve at most the ${_money(r.asked)} asked.');
    } else if (_note.text.trim().length < 3) {
      return setState(() => _error = 'Say what to change before sending it back.');
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(shootCostServiceProvider).decide(r.id, approve: _approve, amount: _approve && amount != r.asked ? amount : null, note: _note.text, seen: r.asked);
      ref.invalidate(pendingShootCostsProvider);
      if (mounted) Navigator.pop(context, true);
    } on TeamRefusal catch (e) {
      // the cost changed meanwhile, or it was decided by someone else: the list reads again
      if (e.status == 409) ref.invalidate(pendingShootCostsProvider);
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.row;
    final crm = context.crmColors;
    return AlertDialog(
      title: Text('Shoot cost · ${r.title}'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              'Marketing asks for ${_money(r.asked)}${r.isChange ? ' (approved so far: ${_money(r.approved)})' : ''} — vendors ${_money(r.vendorsTotal)}, other costs ${_money(r.otherTotal)}.',
              key: const Key('sc_dialog_summary'),
              style: TextStyle(fontSize: 13, color: crm.textPrimary),
            ),
            if (r.isChange && r.changeReason.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Why: ${r.changeReason}', style: TextStyle(fontSize: 12.5, color: crm.textSecondary))),
            const SizedBox(height: 12),
            SegmentedButton<bool>(
              key: const Key('sc_choice'),
              segments: const [
                ButtonSegment(value: true, label: Text('Approve'), icon: Icon(Icons.check_rounded, size: 16)),
                ButtonSegment(value: false, label: Text('Send back'), icon: Icon(Icons.undo_rounded, size: 16)),
              ],
              selected: {_approve},
              onSelectionChanged: (v) => setState(() {
                _approve = v.first;
                _error = null;
              }),
            ),
            const SizedBox(height: 12),
            if (_approve)
              TextField(
                key: const Key('sc_amount'),
                controller: _amount,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: 'Amount to approve (₹)', helperText: 'At most the ${_money(r.asked)} asked', border: const OutlineInputBorder()),
              ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('sc_note'),
              controller: _note,
              maxLength: 300,
              minLines: 2,
              maxLines: 3,
              decoration: InputDecoration(labelText: _approve ? 'Note (optional)' : 'What to change', border: const OutlineInputBorder()),
            ),
            if (_error != null) Text(_error!, key: const Key('sc_error'), style: const TextStyle(fontSize: 12.5, color: Color(0xFFE5484D), fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(key: const Key('sc_confirm'), onPressed: _busy ? null : _submit, child: Text(_busy ? 'Saving…' : (_approve ? 'Approve' : 'Send back'))),
      ],
    );
  }
}
