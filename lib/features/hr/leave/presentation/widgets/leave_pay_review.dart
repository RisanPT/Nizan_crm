// HR's pay review of emergency leaves (Leave → Requests): "N emergency leaves to review for pay", each with "Review pay" — from her
// balance of a paid leave type (as many days as it covers, the rest loss of pay) or all loss of pay, with a note.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/hr/leave/presentation/widgets/leave_common.dart' show refreshLeaveData;
import 'package:nizan_crm/features/hr/leave/service/pay_review_service.dart';

String _day(String iso) {
  final d = DateTime.tryParse(iso);
  return d == null ? '' : DateFormat('d MMM').format(d);
}

String payReviewWhen(PayReviewLeave l) => l.fromDay == l.toDay || l.toDay.isEmpty ? _day(l.fromDay) : '${_day(l.fromDay)} – ${_day(l.toDay)}';

/// The strip above the requests: nothing when no emergency leave waits (or for a login off the leave desk).
class PayReviewStrip extends ConsumerStatefulWidget {
  const PayReviewStrip({super.key});
  @override
  ConsumerState<PayReviewStrip> createState() => _PayReviewStripState();
}

class _PayReviewStripState extends ConsumerState<PayReviewStrip> {
  bool _open = true;

  @override
  Widget build(BuildContext context) {
    final l = ref.watch(payReviewsProvider('pending')).value;
    if (l == null || l.leaves.isEmpty) return const SizedBox.shrink();
    final crm = context.crmColors;
    return Container(
      key: const Key('pay_review_strip'),
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: crm.destructive.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: crm.destructive.withValues(alpha: 0.3)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
            child: Row(children: [
              Icon(Icons.payments_outlined, color: crm.destructive, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${l.pending} emergency ${l.pending == 1 ? 'leave' : 'leaves'} to review for pay',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: crm.textPrimary),
                ),
              ),
              Icon(_open ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: crm.textSecondary),
            ]),
          ),
        ),
        if (_open)
          for (final x in l.leaves)
            Container(
              key: Key('pay_review_${x.id}'),
              padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
              decoration: BoxDecoration(border: Border(top: BorderSide(color: crm.destructive.withValues(alpha: 0.15)))),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${x.employeeName} · ${payReviewWhen(x)} · ${payDays(x.days)}', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: crm.textPrimary)),
                    Text(
                      [
                        if (x.reason.isNotEmpty) x.reason,
                        if (x.works > 0) '${x.covered} of ${x.works} ${x.works == 1 ? 'work' : 'works'} covered' else 'no works those days',
                        if (x.reportedByName.isNotEmpty && x.reportedByName != x.employeeName) 'reported by ${x.reportedByName}',
                      ].join(' · '),
                      style: TextStyle(fontSize: 12.5, color: crm.textSecondary),
                    ),
                  ]),
                ),
                FilledButton.tonal(
                  key: Key('pay_review_open_${x.id}'),
                  onPressed: () async {
                    final msg = await showDialog<String>(context: context, builder: (_) => PayReviewDialog(leave: x));
                    if (msg == null || !context.mounted) return;
                    refreshLeaveData(ref, desk: true);
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
                  },
                  child: const Text('Review pay'),
                ),
              ]),
            ),
      ]),
    );
  }
}

/// The pay review of one emergency leave. → the server's message when saved, else null.
class PayReviewDialog extends ConsumerStatefulWidget {
  const PayReviewDialog({super.key, required this.leave});
  final PayReviewLeave leave;
  @override
  ConsumerState<PayReviewDialog> createState() => _PayReviewDialogState();
}

class _PayReviewDialogState extends ConsumerState<PayReviewDialog> {
  final _note = TextEditingController();

  /// a leave type id, or 'lop'
  String? _choice;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final c = _choice;
    if (c == null) return setState(() => _error = 'Choose how it is paid.');
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final msg = await ref.read(payReviewServiceProvider).review(widget.leave.id, mode: c == 'lop' ? 'lop' : 'balance', leaveTypeId: c == 'lop' ? null : c, note: _note.text);
      if (mounted) Navigator.pop(context, msg.isEmpty ? 'Pay review saved.' : msg);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = friendlyErrorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final l = widget.leave;
    final o = ref.watch(payOptionsProvider(l.id));
    return AlertDialog(
      title: Text('Pay — ${l.employeeName}\'s emergency leave'),
      content: SizedBox(
        width: 480,
        child: o.when(
          loading: () => const SizedBox(height: 120, child: Center(child: CircularProgressIndicator())),
          error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(payOptionsProvider(l.id))),
          data: (d) {
            final n = d.workingDays.length.toDouble() * (l.days < 1 && l.days > 0 ? 0.5 : 1);
            final lopOk = d.unpaidTypeName != null;
            return SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  '${payReviewWhen(l)} · ${payDays(l.days)}${d.workingDays.length != l.days.ceil() ? ' (${d.workingDays.length} working)' : ''}${l.reason.isEmpty ? '' : ' · ${l.reason}'}',
                  style: TextStyle(fontSize: 13, color: crm.textSecondary),
                ),
                if (l.done)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('Reviewed before: ${l.outcomeText}${l.reviewedByName.isEmpty ? '' : ' · ${l.reviewedByName}'}', style: TextStyle(fontSize: 12.5, color: crm.warning)),
                  ),
                const SizedBox(height: 12),
                Text('FROM HER BALANCE', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 0.6, color: crm.textSecondary)),
                const SizedBox(height: 4),
                RadioGroup<String>(
                  groupValue: _choice,
                  onChanged: (v) => setState(() {
                    _choice = v;
                    _error = null;
                  }),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    for (final t in d.types)
                      RadioListTile<String>(
                        key: Key('pay_option_${t.leaveTypeId}'),
                        value: t.leaveTypeId,
                        enabled: !(t.lopDays > 0 && !lopOk),
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(
                          t.unlimited
                              ? 'No limit — all ${payDays(t.paidDays)} paid'
                              : '${payNum(t.available ?? 0)} left → ${t.paidDays > 0 ? '${payDays(t.paidDays)} paid' : 'nothing paid'}${t.lopDays > 0 ? ', ${payDays(t.lopDays)} loss of pay' : ''}',
                          style: TextStyle(color: t.lopDays > 0 ? crm.warning : crm.textSecondary),
                        ),
                      ),
                    const SizedBox(height: 6),
                    Align(alignment: Alignment.centerLeft, child: Text('OR', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 0.6, color: crm.textSecondary))),
                    RadioListTile<String>(
                      key: const Key('pay_option_lop'),
                      value: 'lop',
                      enabled: lopOk,
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: const Text('Loss of pay', style: TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(lopOk ? 'All ${payDays(n)} unpaid (${d.unpaidTypeName})' : 'There is no unpaid (LWP) leave type — add one in Leave → Settings first.', style: TextStyle(color: lopOk ? crm.textSecondary : crm.destructive)),
                    ),
                  ]),
                ),
                const SizedBox(height: 8),
                TextField(
                  key: const Key('pay_review_note'),
                  controller: _note,
                  maxLines: 2,
                  decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'Note (optional)', hintText: 'e.g. Doctor\'s note seen'),
                ),
                if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, key: const Key('pay_review_error'), style: TextStyle(color: crm.destructive, fontSize: 13))),
                const SizedBox(height: 6),
                Text('She is told. Payroll and her balance read it at once.', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
              ]),
            );
          },
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(key: const Key('pay_review_save'), onPressed: _busy || !o.hasValue ? null : _save, child: const Text('Save')),
      ],
    );
  }
}
