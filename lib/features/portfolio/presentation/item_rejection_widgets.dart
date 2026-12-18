import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';

// ONE photo / video kept out of the gallery as Rejected — for training (backend utils/portfolioRejection.js ITEM_REJECTION_REASONS):
// the Creative Director picks it while adding it (Approved / Rejected + why); the Artist Head, the Creative Director or management mark
// a gallery one later, or put it back. The artist sees hers in her portfolio, marked, with why; the heads see all in Training.

/// Approved (into the gallery) or Rejected (kept out, for training) — with the reasons and a note when rejected.
class ItemOutcomePicker extends StatefulWidget {
  const ItemOutcomePicker({super.key, required this.value, required this.onChanged, this.enabled = true, this.rejectOnly = false});
  final ItemOutcome value;
  final ValueChanged<ItemOutcome> onChanged;
  final bool enabled;

  /// Only the reasons (the "Reject" dialog of a gallery item): no Approved / Rejected choice.
  final bool rejectOnly;

  @override
  State<ItemOutcomePicker> createState() => _ItemOutcomePickerState();
}

class _ItemOutcomePickerState extends State<ItemOutcomePicker> {
  late final _note = TextEditingController(text: widget.value.note);

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _set({bool? rejected, List<String>? reasons}) =>
      widget.onChanged(ItemOutcome(rejected: rejected ?? widget.value.rejected, reasons: reasons ?? widget.value.reasons, note: _note.text));

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final v = widget.value;
    final rejected = widget.rejectOnly || v.rejected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.rejectOnly) ...[
          SegmentedButton<bool>(
            key: const Key('outcome_choice'),
            segments: const [
              ButtonSegment(
                value: false,
                label: Text('Approved', key: Key('outcome_approved')),
                icon: Icon(Icons.check_circle_outline_rounded, size: 18),
              ),
              ButtonSegment(
                value: true,
                label: Text('Rejected — for training', key: Key('outcome_rejected')),
                icon: Icon(Icons.school_outlined, size: 18),
              ),
            ],
            selected: {v.rejected},
            showSelectedIcon: false,
            onSelectionChanged: widget.enabled ? (s) => _set(rejected: s.first) : null,
          ),
          const SizedBox(height: 6),
          Text(
            rejected
                ? 'Kept OUT of the gallery. The artists see it in their portfolio, marked Rejected, with why — the heads see it in Training.'
                : 'Goes into the gallery and the artists\' portfolios.',
            style: TextStyle(fontSize: 12, color: rejected ? crm.destructive : crm.textSecondary),
          ),
        ],
        if (rejected) ...[
          const SizedBox(height: 10),
          const Text('Why', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (k, label) in kItemRejectionReasons)
                FilterChip(
                  key: Key('outcome_reason_$k'),
                  label: Text(label),
                  selected: v.reasons.contains(k),
                  onSelected: widget.enabled
                      ? (on) => _set(
                          reasons: on
                              ? [...v.reasons, k]
                              : [
                                  for (final r in v.reasons)
                                    if (r != k) r,
                                ],
                        )
                      : null,
                ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('outcome_note'),
            controller: _note,
            enabled: widget.enabled,
            maxLength: 500,
            minLines: 1,
            maxLines: 3,
            onChanged: (_) => _set(),
            decoration: InputDecoration(
              labelText: v.reasons.contains('other') ? 'What is wrong' : 'Note for the artist (optional)',
              hintText: 'e.g. Base patchy in the close-ups',
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ],
      ],
    );
  }
}

/// Why a photo / video was kept out: the reasons, the note, who and when. [compact] = one line under a tile.
class ItemRejectionNote extends StatelessWidget {
  const ItemRejectionNote({super.key, required this.rejection, this.compact = false});
  final ItemRejection rejection;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final r = rejection;
    final by = [if (r.byName.isNotEmpty) 'Rejected by ${r.byName}', if (r.at != null) DateFormat('d MMM').format(r.at!)].join(' · ');
    if (compact) {
      return Text(
        r.reasonsText,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 11, color: crm.destructive, fontWeight: FontWeight.w600),
      );
    }
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: crm.destructive.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: crm.destructive.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.school_outlined, size: 16, color: crm.destructive),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  by.isEmpty ? 'Rejected — kept for training' : by,
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: crm.destructive),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          for (final x in r.reasons) Text('• ${x.label}', style: const TextStyle(fontSize: 12.5)),
          if (r.note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text('"${r.note}"', style: const TextStyle(fontSize: 12.5, fontStyle: FontStyle.italic)),
            ),
        ],
      ),
    );
  }
}

/// The heads keep a gallery photo / video out as Rejected (for training), with why → the item as it is now, or null when cancelled.
/// [version]: the file she looked at (an artist's video on the Creative Director's list).
Future<OthersPost?> showRejectItemDialog(BuildContext context, {required String id, String what = 'this', ItemRejection? current, int? version}) =>
    showDialog<OthersPost>(
      context: context,
      builder: (_) => _RejectItemDialog(id: id, what: what, current: current, version: version),
    );

class _RejectItemDialog extends ConsumerStatefulWidget {
  const _RejectItemDialog({required this.id, required this.what, this.current, this.version});
  final String id, what;
  final ItemRejection? current;
  final int? version;
  @override
  ConsumerState<_RejectItemDialog> createState() => _RejectItemDialogState();
}

class _RejectItemDialogState extends ConsumerState<_RejectItemDialog> {
  late ItemOutcome _v = ItemOutcome(
    rejected: true,
    reasons: [for (final r in widget.current?.reasons ?? const <({String key, String label})>[]) r.key],
    note: widget.current?.note ?? '',
  );
  String? _error;
  bool _busy = false;

  Future<void> _send() async {
    final problem = _v.problem;
    if (problem != null) return setState(() => _error = problem);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final it = await ref.read(portfolioServiceProvider).setItemOutcome(widget.id, ItemOutcome(rejected: _v.rejected, reasons: _v.reasons, note: _v.note, version: widget.version));
      if (mounted) Navigator.pop(context, it);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return AlertDialog(
      key: const Key('reject_item_dialog'),
      title: Text(widget.current == null ? 'Reject ${widget.what} — for training' : 'Change why it was rejected'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'It leaves the gallery. The artists see it in their portfolio, marked Rejected, with why; the heads see it in Training.',
                style: TextStyle(fontSize: 12.5, color: crm.textSecondary),
              ),
              const SizedBox(height: 8),
              ItemOutcomePicker(
                value: _v,
                rejectOnly: true,
                enabled: !_busy,
                onChanged: (v) => setState(() => _v = ItemOutcome(rejected: true, reasons: v.reasons, note: v.note)),
              ),
              if (_error != null)
                Text(
                  _error!,
                  key: const Key('reject_item_error'),
                  style: TextStyle(color: crm.destructive, fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          key: const Key('reject_item_confirm'),
          style: FilledButton.styleFrom(backgroundColor: crm.destructive),
          onPressed: _busy ? null : _send,
          child: _busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Reject'),
        ),
      ],
    );
  }
}
