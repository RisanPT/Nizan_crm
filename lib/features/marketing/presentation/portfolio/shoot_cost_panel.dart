import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/utils/rupees.dart';
import 'package:nizan_crm/features/marketing/data/portfolio_models.dart';
import 'package:nizan_crm/features/marketing/data/shoot_cost_models.dart';
import 'package:nizan_crm/features/marketing/data/team_models.dart';
import 'package:nizan_crm/features/marketing/presentation/kit/mkt_kit.dart';
import 'package:nizan_crm/features/marketing/services/shoot_cost_service.dart';

// A shoot's COST & APPROVAL (Portfolio Management → a shoot → Cost & Approval): the vendors' agreed amounts (from the plan) + the
// other costs (studio, travel, food, a celebrity's fee…), sent to the Finance Head. A shoot with a cost goes into production only once
// the cost is approved; an approved cost that grows goes back with a reason, the approved amount staying the limit meanwhile.

String _money(int v) => rupees(v.toDouble());
final _day = DateFormat('d MMM yyyy');

/// The colour of a cost state (the chip on the planner and on the shoot).
Color shootCostColor(String state) => switch (state) {
      'approved' => Mkt.good,
      'pending' => Mkt.warn,
      'returned' => Mkt.bad,
      'over' => Mkt.warn,
      _ => Mkt.grey,
    };

class ShootCostPanel extends ConsumerStatefulWidget {
  const ShootCostPanel({super.key, required this.detail});
  final ShootDetail detail;

  @override
  ConsumerState<ShootCostPanel> createState() => _ShootCostPanelState();
}

class _ShootCostPanelState extends ConsumerState<ShootCostPanel> {
  bool _busy = false;

  ShootDetail get d => widget.detail;
  ShootCost get c => d.cost;

  Future<void> _send() async {
    var reason = '';
    if (c.needsReason) {
      final typed = await _askReason(context, c);
      if (typed == null) return;
      reason = typed;
    }
    setState(() => _busy = true);
    try {
      await ref.read(shootCostServiceProvider).send(d.summary.id, reason: reason);
      refreshShootCosts(ref);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sent to the Finance Head.')));
    } on TeamRefusal catch (r) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(r.message)));
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cancelled = d.summary.status == 'cancelled';
    return Column(key: const Key('pf_cost'), crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text('Cost & Approval', style: mktText(12.5, weight: FontWeight.w800))),
        if (c.state != 'none') KeyedSubtree(key: const Key('pf_cost_state'), child: MktChip(c.label, color: shootCostColor(c.state))),
      ]),
      const SizedBox(height: 8),
      if (c.unapprovedProduction)
        _Banner(
          key: const Key('pf_cost_unapproved'),
          color: Mkt.bad,
          icon: Icons.warning_amber_rounded,
          text: 'Work was logged on this shoot before its cost was approved. ${c.waiting ? 'The Finance Head has it now.' : 'Send the cost to the Finance Head.'}',
        ),
      ..._stateBanner(),
      // the parts of the cost
      Wrap(spacing: 8, runSpacing: 8, children: [
        _Figure(key: const Key('pf_cost_vendors'), label: 'Vendors', value: _money(c.vendors)),
        _Figure(key: const Key('pf_cost_other'), label: 'Other costs', value: _money(c.other)),
        _Figure(key: const Key('pf_cost_total'), label: 'Total', value: _money(c.total), strong: true),
        if (c.approved > 0) _Figure(key: const Key('pf_cost_approved'), label: 'Approved', value: _money(c.approved), color: Mkt.good),
      ]),
      const SizedBox(height: 10),
      Text(
        d.vendors.isEmpty ? 'No vendors on the plan — add photographers, jewellery, costume… with their amounts in Edit plan.' : 'Vendor amounts come from the plan (Crew & Logistics) — change them in Edit plan.',
        style: mktText(11, color: Mkt.inkSoft),
      ),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: Text('Other costs (${c.lines.length})', style: mktText(12, weight: FontWeight.w800))),
        if (!cancelled)
          TextButton.icon(
            key: const Key('pf_cost_edit'),
            onPressed: _busy ? null : () => showShootCostEditor(context, ref, detail: d),
            icon: const Icon(Icons.edit_outlined, size: 16),
            label: Text(c.lines.isEmpty ? 'Add costs' : 'Edit costs'),
          ),
      ]),
      if (c.lines.isEmpty)
        Text('Studio, travel, food, props, a celebrity’s fee… add what the shoot needs beyond the vendors.', style: mktText(11.5, color: Mkt.inkSoft))
      else
        for (final (i, l) in c.lines.indexed)
          Padding(
            key: Key('pf_cost_line_$i'),
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              Expanded(
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: l.categoryLabel, style: mktText(12, weight: FontWeight.w700)),
                  if (l.label.isNotEmpty) TextSpan(text: ' · ${l.label}', style: mktText(12, color: Mkt.inkSoft)),
                ])),
              ),
              Text(_money(l.amount), style: mktText(12, weight: FontWeight.w700)),
            ]),
          ),
      const SizedBox(height: 12),
      if (c.canSend && !cancelled)
        FilledButton.icon(
          key: const Key('pf_cost_send'),
          style: FilledButton.styleFrom(backgroundColor: Mkt.primary),
          onPressed: _busy ? null : _send,
          icon: _busy ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.send_rounded, size: 16),
          label: Text(c.needsReason ? 'Send the change to the Finance Head' : 'Send ${_money(c.total)} to the Finance Head'),
        ),
      if (c.state == 'none')
        Text('A shoot with a cost goes into production only once the Finance Head approves it.', key: const Key('pf_cost_rule'), style: mktText(11, color: Mkt.inkSoft)),
      if (c.history.isNotEmpty) ...[
        const SizedBox(height: 14),
        Text('History', style: mktText(12, weight: FontWeight.w800)),
        const SizedBox(height: 4),
        Column(key: const Key('pf_cost_history'), crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final h in c.history.take(6))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  [h.label, if (h.amount > 0) _money(h.amount)].join(' · '),
                  style: mktText(11.5, weight: FontWeight.w700, color: h.action == 'returned' ? Mkt.bad : (h.action == 'approved' ? Mkt.good : Mkt.ink)),
                ),
                Text([if (h.byName.isNotEmpty) h.byName, if (h.at != null) _day.format(h.at!)].join(' · '), style: mktText(10.5, color: Mkt.inkSoft)),
                if (h.note.isNotEmpty) Text('“${h.note}”', style: mktText(11, color: Mkt.inkSoft)),
              ]),
            ),
        ]),
      ],
    ]);
  }

  /// What the state means and what to do next.
  List<Widget> _stateBanner() {
    final dec = c.decision;
    final by = dec == null ? '' : [if (dec.byName.isNotEmpty) dec.byName, if (dec.at != null) _day.format(dec.at!)].join(', ');
    final note = dec == null || dec.note.isEmpty ? '' : ' — “${dec.note}”';
    final Widget? banner = switch (c.state) {
      'pending' => _Banner(
          color: Mkt.warn,
          icon: Icons.hourglass_top_rounded,
          text: 'With the Finance Head: ${_money(c.asked)} asked${c.requestedByName.isEmpty ? '' : ' by ${c.requestedByName}'}${c.requestedAt == null ? '' : ' on ${_day.format(c.requestedAt!)}'}. '
              '${c.approved > 0 ? 'The ${_money(c.approved)} approved earlier stays the limit meanwhile.' : 'The shoot goes into production once it is approved.'} A change you save goes to them as it is.',
        ),
      'returned' => _Banner(
          color: Mkt.bad,
          icon: Icons.undo_rounded,
          text: 'Sent back${by.isEmpty ? '' : ' ($by)'}$note. Change the cost and send it again.${c.approved > 0 ? ' The ${_money(c.approved)} approved earlier still stands.' : ''}',
        ),
      'approved' => _Banner(color: Mkt.good, icon: Icons.verified_outlined, text: '${_money(c.approved)} approved${by.isEmpty ? '' : ' ($by)'}$note.'),
      'over' => _Banner(
          color: Mkt.warn,
          icon: Icons.trending_up_rounded,
          text: 'The cost is ${_money(c.total)} — ${_money(c.total - c.approved)} over the ${_money(c.approved)} approved$note. Bring it within the approved amount, or send the change with a reason.',
        ),
      'draft' => _Banner(color: Mkt.grey, icon: Icons.outbox_outlined, text: 'Not sent yet. The shoot goes into production once the Finance Head approves its cost.'),
      _ => null,
    };
    return banner == null ? const [] : [KeyedSubtree(key: const Key('pf_cost_banner'), child: banner), const SizedBox(height: 10)];
  }
}

class _Banner extends StatelessWidget {
  const _Banner({super.key, required this.color, required this.icon, required this.text});
  final Color color;
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 2),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.09), borderRadius: BorderRadius.circular(10), border: Border.all(color: color.withValues(alpha: 0.25))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: mktText(11.5, color: Mkt.ink))),
        ]),
      );
}

class _Figure extends StatelessWidget {
  const _Figure({super.key, required this.label, required this.value, this.strong = false, this.color});
  final String label, value;
  final bool strong;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 96),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(color: strong ? Mkt.primarySoft : Mkt.bg, borderRadius: BorderRadius.circular(10)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(label, style: mktText(10.5, color: Mkt.inkSoft)),
          Text(value, style: mktText(14, weight: FontWeight.w800, color: color ?? (strong ? Mkt.primary : Mkt.ink))),
        ]),
      );
}

/// Why an approved cost went up — asked before the change is sent. → the reason, or null when cancelled.
Future<String?> _askReason(BuildContext context, ShootCost c) => showDialog<String>(context: context, builder: (_) => _ReasonDialog(cost: c));

/// Owns its text field (disposed with the dialog, after its closing animation).
class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({required this.cost});
  final ShootCost cost;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _ctl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.cost;
    return AlertDialog(
      title: const Text('Why did the cost go up?'),
      content: SizedBox(
        width: 420,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${_money(c.approved)} was approved; the cost is now ${_money(c.total)}. The approved amount stays the limit until the Finance Head decides.', style: mktText(12, color: Mkt.inkSoft)),
          const SizedBox(height: 10),
          TextField(
            key: const Key('pf_cost_reason'),
            controller: _ctl,
            autofocus: true,
            maxLength: 300,
            maxLines: 3,
            minLines: 2,
            decoration: InputDecoration(labelText: 'Reason', hintText: 'e.g. The client wants aerial shots', errorText: _error, border: const OutlineInputBorder()),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          key: const Key('pf_cost_reason_send'),
          onPressed: () {
            if (_ctl.text.trim().length < 3) return setState(() => _error = 'Say why the cost went up.');
            Navigator.pop(context, _ctl.text.trim());
          },
          child: const Text('Send'),
        ),
      ],
    );
  }
}

/// The other cost lines, edited together and saved at once.
Future<void> showShootCostEditor(BuildContext context, WidgetRef ref, {required ShootDetail detail}) =>
    showDialog<void>(context: context, builder: (_) => _CostEditor(detail: detail));

class _Line {
  _Line({this.category = 'studio', String label = '', String amount = ''})
      : label = TextEditingController(text: label),
        amount = TextEditingController(text: amount);
  String category;
  final TextEditingController label, amount;
  void dispose() {
    label.dispose();
    amount.dispose();
  }
}

class _CostEditor extends ConsumerStatefulWidget {
  const _CostEditor({required this.detail});
  final ShootDetail detail;

  @override
  ConsumerState<_CostEditor> createState() => _CostEditorState();
}

class _CostEditorState extends ConsumerState<_CostEditor> {
  late final List<_Line> _lines = [
    for (final l in widget.detail.cost.lines) _Line(category: l.category, label: l.label, amount: '${l.amount}'),
    if (widget.detail.cost.lines.isEmpty) _Line(),
  ];
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  int get _other => _lines.fold(0, (t, l) => t + (parseAmount(l.amount.text)?.round() ?? 0));

  void _remove(int i) {
    final gone = _lines.removeAt(i);
    setState(() {});
    // the row's fields are still on screen this frame
    WidgetsBinding.instance.addPostFrameCallback((_) => gone.dispose());
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      // a line left completely empty is dropped (a half-filled one goes to the server, which says what is missing)
      final body = [
        for (final l in _lines)
          if (l.label.text.trim().isNotEmpty || l.amount.text.trim().isNotEmpty) {'category': l.category, 'label': l.label.text.trim(), 'amount': l.amount.text.trim()},
      ];
      await ref.read(shootCostServiceProvider).saveLines(widget.detail.summary.id, body);
      refreshShootCosts(ref);
      if (mounted) Navigator.pop(context);
    } on TeamRefusal catch (r) {
      if (mounted) setState(() => _error = r.message);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _row(int i, _Line l, bool wide) {
    final category = DropdownButtonFormField<String>(
      key: Key('pf_cost_line_cat_$i'),
      initialValue: l.category,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'For', isDense: true, border: OutlineInputBorder()),
      items: [for (final c in kShootCostCategories) DropdownMenuItem(value: c.$1, child: Text(c.$2, overflow: TextOverflow.ellipsis))],
      onChanged: (v) => setState(() => l.category = v ?? 'other'),
    );
    final label = TextField(key: Key('pf_cost_line_label_$i'), controller: l.label, maxLength: 120, decoration: const InputDecoration(labelText: 'What (optional)', isDense: true, counterText: '', border: OutlineInputBorder()));
    final amount = TextField(
      key: Key('pf_cost_line_amount_$i'),
      controller: l.amount,
      keyboardType: const TextInputType.numberWithOptions(decimal: false),
      onChanged: (_) => setState(() {}),
      decoration: const InputDecoration(labelText: 'Amount ₹', isDense: true, border: OutlineInputBorder()),
    );
    final remove = IconButton(key: Key('pf_cost_line_remove_$i'), tooltip: 'Remove', onPressed: () => _remove(i), icon: const Icon(Icons.close_rounded, size: 18, color: Mkt.inkSoft));
    return Padding(
      key: ObjectKey(l),
      padding: const EdgeInsets.only(bottom: 10),
      child: wide
          ? Row(children: [SizedBox(width: 170, child: category), const SizedBox(width: 8), Expanded(child: label), const SizedBox(width: 8), SizedBox(width: 120, child: amount), remove])
          : Column(children: [
              Row(children: [Expanded(child: category), const SizedBox(width: 8), SizedBox(width: 110, child: amount), remove]),
              const SizedBox(height: 6),
              label,
            ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vendors = widget.detail.cost.vendors;
    return AlertDialog(
      title: const Text('Other costs'),
      content: SizedBox(
        width: 620,
        child: LayoutBuilder(builder: (context, box) {
          final wide = box.maxWidth >= 520;
          return SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Beyond the vendors on the plan (${_money(vendors)}): studio, travel, food, props, a celebrity’s fee…', style: mktText(12, color: Mkt.inkSoft)),
              const SizedBox(height: 12),
              for (final (i, l) in _lines.indexed) _row(i, l, wide),
              TextButton.icon(
                key: const Key('pf_cost_add_line'),
                onPressed: _lines.length >= 30 ? null : () => setState(() => _lines.add(_Line(category: 'other'))),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('Add a line'),
              ),
              const SizedBox(height: 6),
              Text('Other costs ${_money(_other)} · with the vendors ${_money(_other + vendors)}', key: const Key('pf_cost_editor_total'), style: mktText(12.5, weight: FontWeight.w800)),
              if (widget.detail.cost.waiting) Text('The cost is with the Finance Head — what you save goes to them as it is.', style: mktText(11, color: Mkt.inkSoft)),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, key: const Key('pf_cost_error'), style: mktText(12, color: Mkt.bad, weight: FontWeight.w600)),
              ],
            ]),
          );
        }),
      ),
      actions: [
        TextButton(key: const Key('pf_cost_cancel'), onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(key: const Key('pf_cost_save'), onPressed: _saving ? null : _save, child: Text(_saving ? 'Saving…' : 'Save')),
      ],
    );
  }
}
