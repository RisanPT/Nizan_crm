import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';

// Rejecting an artist's work in the portfolio (backend utils/portfolioRejection.js): the Artist Head's "Reject" dialog, the banner on
// her work with "Send again", and the chip both sides show. While it is open her finished work of it is out of the portfolio for
// everyone else.

String _when(DateTime? d) => d == null ? '' : DateFormat('d MMM').format(d);

/// Rejected = red; sent again = amber; accepted = green.
Color rejectionColor(BuildContext context, WorkRejection r) {
  final crm = context.crmColors;
  return r.rejected ? crm.destructive : r.resubmitted ? crm.warning : crm.success;
}

/// A small chip: "Rejected" / "Sent again" / "Accepted".
class RejectionChip extends StatelessWidget {
  const RejectionChip({super.key, required this.rejection, this.forHead = false});
  final WorkRejection rejection;

  /// The head's words ("Rejected · waiting for her", "Sent again — check it") rather than the artist's.
  final bool forHead;

  @override
  Widget build(BuildContext context) {
    final c = rejectionColor(context, rejection);
    final label = rejection.rejected
        ? (forHead ? 'Rejected · waiting for the artist' : 'Rejected')
        : rejection.resubmitted
            ? (forHead ? 'Sent again — check it' : 'Sent again')
            : 'Accepted';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20), border: Border.all(color: c.withValues(alpha: 0.5))),
      child: Text(rejection.round > 1 && rejection.rejected ? '$label (${_ordinal(rejection.round)} time)' : label, style: TextStyle(color: c, fontSize: 11, fontWeight: FontWeight.w800)),
    );
  }
}

String _ordinal(int n) => switch (n) { 1 => '1st', 2 => '2nd', 3 => '3rd', _ => '${n}th' };

/// The Artist Head rejects [artistName]'s work on [client]'s booking: the reasons (at least one) and a note. → true when it was rejected.
Future<bool> showRejectWorkDialog(BuildContext context, {required String bookingId, required String artistId, required String artistName, String client = ''}) async =>
    await showDialog<bool>(
      context: context,
      builder: (_) => _RejectDialog(bookingId: bookingId, artistId: artistId, artistName: artistName, client: client),
    ) ??
    false;

class _RejectDialog extends ConsumerStatefulWidget {
  const _RejectDialog({required this.bookingId, required this.artistId, required this.artistName, required this.client});
  final String bookingId, artistId, artistName, client;
  @override
  ConsumerState<_RejectDialog> createState() => _RejectDialogState();
}

class _RejectDialogState extends ConsumerState<_RejectDialog> {
  final _note = TextEditingController();
  final _reasons = <String>{};
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_reasons.isEmpty) return setState(() => _error = 'Pick at least one reason, so she knows what to change.');
    if (_reasons.contains('other') && _note.text.trim().length < 3) return setState(() => _error = 'Say what is wrong ("Something else" needs a note).');
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // in the list's order
      final keys = [for (final (k, _) in kRejectionReasons) if (_reasons.contains(k)) k];
      await ref.read(portfolioServiceProvider).rejectWork(widget.bookingId, widget.artistId, reasons: keys, note: _note.text);
      if (mounted) Navigator.pop(context, true);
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
      key: const Key('reject_dialog'),
      title: Text('Reject ${widget.artistName}\'s work'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              '${widget.client.isEmpty ? 'This work' : 'Her work for ${widget.client}'} leaves the portfolio until you accept it. She is told why, adds better photos and sends it again.',
              style: TextStyle(fontSize: 12.5, color: crm.textSecondary),
            ),
            const SizedBox(height: 12),
            const Text('Why', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final (k, label) in kRejectionReasons)
                FilterChip(
                  key: Key('reject_reason_$k'),
                  label: Text(label),
                  selected: _reasons.contains(k),
                  onSelected: _busy ? null : (on) => setState(() => on ? _reasons.add(k) : _reasons.remove(k)),
                ),
            ]),
            const SizedBox(height: 12),
            TextField(
              key: const Key('reject_note'),
              controller: _note,
              maxLength: 500,
              minLines: 2,
              maxLines: 4,
              enabled: !_busy,
              decoration: InputDecoration(labelText: _reasons.contains('other') ? 'What is wrong' : 'Note for her (optional)', hintText: 'e.g. Retake the close-ups in daylight', border: const OutlineInputBorder()),
            ),
            if (_error != null) Text(_error!, key: const Key('reject_error'), style: TextStyle(color: crm.destructive, fontSize: 12.5, fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(
          key: const Key('reject_confirm'),
          style: FilledButton.styleFrom(backgroundColor: crm.destructive),
          onPressed: _busy ? null : _send,
          child: _busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Reject'),
        ),
      ],
    );
  }
}

/// On her work: why it was rejected, by whom, and "Send again" (after adding better photos — or saying what she changed). Once sent,
/// it waits for the Artist Head.
class RejectionBanner extends ConsumerStatefulWidget {
  const RejectionBanner({super.key, required this.work, this.onSent});
  final PortfolioWork work;
  final VoidCallback? onSent;
  @override
  ConsumerState<RejectionBanner> createState() => _RejectionBannerState();
}

class _RejectionBannerState extends ConsumerState<RejectionBanner> {
  bool _busy = false;

  Future<void> _sendAgain() async {
    final note = await showDialog<String>(context: context, builder: (_) => const _ResubmitDialog());
    if (note == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(portfolioServiceProvider).resubmitWork(widget.work.bookingId, note: note);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sent again — the Artist Head will check it.')));
      refreshPortfolioScreens(ref);
      widget.onSent?.call();
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final r = widget.work.rejection;
    if (r == null || !r.open) return const SizedBox.shrink();
    final c = rejectionColor(context, r);
    return Container(
      key: const Key('work_rejection'),
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12), border: Border.all(color: c.withValues(alpha: 0.45))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(r.rejected ? Icons.report_gmailerrorred_rounded : Icons.hourglass_top_rounded, size: 18, color: c),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              r.rejected ? 'Rejected${r.byName.isEmpty ? '' : ' by ${r.byName}'}${r.at == null ? '' : ' · ${_when(r.at)}'}' : 'Sent again${r.resubmittedAt == null ? '' : ' · ${_when(r.resubmittedAt)}'} — waiting for the Artist Head',
              style: TextStyle(fontWeight: FontWeight.w800, color: c),
            ),
          ),
        ]),
        const SizedBox(height: 6),
        for (final reason in r.reasons) Text('• ${reason.label}', style: const TextStyle(fontSize: 13)),
        if (r.note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('"${r.note}"', style: const TextStyle(fontSize: 13, fontStyle: FontStyle.italic))),
        if (r.resubmitted && r.resubmitNote.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('You said: "${r.resubmitNote}"', style: TextStyle(fontSize: 12, color: crm.textSecondary))),
        const SizedBox(height: 6),
        Text(
          r.rejected
              ? 'This work is out of the portfolio for now. Add better photos below (or say what you changed), then send it again.'
              : 'It stays out of the portfolio until it is accepted.',
          style: TextStyle(fontSize: 12, color: crm.textSecondary),
        ),
        if (r.rejected) ...[
          const SizedBox(height: 8),
          FilledButton.icon(
            key: const Key('work_send_again'),
            onPressed: _busy ? null : _sendAgain,
            icon: _busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.send_rounded, size: 18),
            label: const Text('Send again'),
          ),
        ],
      ]),
    );
  }
}

/// "What did you change?" — optional when she added photos (the server checks); → the note, or null when she cancels.
class _ResubmitDialog extends StatefulWidget {
  const _ResubmitDialog();
  @override
  State<_ResubmitDialog> createState() => _ResubmitDialogState();
}

class _ResubmitDialogState extends State<_ResubmitDialog> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        key: const Key('resubmit_dialog'),
        title: const Text('Send it again'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: TextField(
            key: const Key('resubmit_note'),
            controller: _note,
            maxLength: 500,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'What did you change?', helperText: 'Needed only if you did not add new photos.', border: OutlineInputBorder()),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(key: const Key('resubmit_confirm'), onPressed: () => Navigator.pop(context, _note.text.trim()), child: const Text('Send again')),
        ],
      );
}
