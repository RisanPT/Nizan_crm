import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/bookings/services/bridal_details_service.dart';
import 'package:nizan_crm/features/client_chat/data/message.dart' show ChatAttachment;
import 'package:nizan_crm/features/client_chat/presentation/chat_media.dart';
import 'package:nizan_crm/features/crm/presentation/widgets/verification_pill.dart';
import 'package:nizan_crm/presentation/common_widgets/reference_images.dart' show ReferenceImageViewer;
import 'package:url_launcher/url_launcher.dart';

// The bride's details: BridalDetailsCard (Manage Booking — the CRM checks, approves and records voice notes) and BridalWorkCard
// (My Works — her artists see what was approved, listen, and confirm that they checked it).

final _when = DateFormat('d MMM, h:mm a');

Widget _shell(CrmTheme crm, {Key? key, required Widget child, Color? border}) => Container(
      key: key,
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: border ?? crm.border)),
      child: child,
    );

Widget _heading(CrmTheme crm, String text) => Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: Text(text, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: crm.textPrimary)),
    );

class _Answers extends StatelessWidget {
  const _Answers(this.groups);
  final List<BridalGroup> groups;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final g in groups) ...[
        _heading(crm, g.title),
        for (final r in g.rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 120, child: Text(r.label, style: TextStyle(fontSize: 13, color: crm.textSecondary))),
              Expanded(
                child: r.link.isEmpty
                    ? SelectableText(r.value, style: TextStyle(fontSize: 13.5, color: crm.textPrimary))
                    : InkWell(
                        onTap: () async {
                          final ok = await launchUrl(Uri.parse(r.link), mode: LaunchMode.externalApplication).catchError((_) => false);
                          if (!ok && context.mounted) showWarningSnackBar(context, 'Could not open this link.');
                        },
                        child: Row(children: [
                          Icon(Icons.location_on_outlined, size: 16, color: crm.primary),
                          const SizedBox(width: 4),
                          Expanded(child: Text(r.value, style: TextStyle(fontSize: 13.5, color: crm.primary, decoration: TextDecoration.underline))),
                        ]),
                      ),
              ),
            ]),
          ),
      ],
    ]);
  }
}

class _Photos extends StatelessWidget {
  const _Photos(this.photos, {this.onDecide});
  final List<BridalPhoto> photos;
  final void Function(BridalPhoto photo, bool approve)? onDecide;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final urls = [for (final p in photos) p.url];
    return Wrap(spacing: 10, runSpacing: 12, children: [
      for (var i = 0; i < photos.length; i++)
        SizedBox(
          width: 104,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            InkWell(
              onTap: () => ReferenceImageViewer.open(context, urls, i),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network(photos[i].url,
                    width: 104, height: 104, fit: BoxFit.cover, semanticLabel: photos[i].label,
                    errorBuilder: (_, _, _) => Container(width: 104, height: 104, color: crm.border, child: const Icon(Icons.broken_image_outlined))),
              ),
            ),
            const SizedBox(height: 4),
            Text(photos[i].label, style: TextStyle(fontSize: 12, color: crm.textPrimary)),
            if (onDecide != null) ...[
              Text(
                switch (photos[i].status) { 'approved' => 'Approved', 'rejected' => photos[i].reason.isEmpty ? 'Rejected' : 'Rejected: ${photos[i].reason}', _ => 'Waiting' },
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: switch (photos[i].status) { 'approved' => crm.success, 'rejected' => crm.destructive, _ => crm.warning }),
              ),
              Row(children: [
                if (photos[i].status != 'approved')
                  IconButton(tooltip: 'Approve this photo', onPressed: () => onDecide!(photos[i], true), icon: Icon(Icons.check_circle_outline, color: crm.success)),
                if (photos[i].status != 'rejected')
                  IconButton(tooltip: 'Reject this photo', onPressed: () => onDecide!(photos[i], false), icon: Icon(Icons.cancel_outlined, color: crm.destructive)),
              ]),
            ],
          ]),
        ),
    ]);
  }
}

class _Voices extends StatelessWidget {
  const _Voices(this.voices, {this.onDelete});
  final List<BridalVoice> voices;
  final void Function(BridalVoice)? onDelete;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final v in voices)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text([v.dayLabel.isEmpty ? 'Whole booking' : v.dayLabel, if (v.byName.isNotEmpty) v.byName, if (v.at != null) _when.format(v.at!)].join(' · '),
                style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
            const SizedBox(height: 4),
            Row(children: [
              Flexible(child: AudioMessage(attachment: ChatAttachment(url: v.url, type: 'audio', durationMs: v.durationMs), onDark: false)),
              if (onDelete != null) IconButton(tooltip: 'Delete this voice note', onPressed: () => onDelete!(v), icon: const Icon(Icons.delete_outline)),
            ]),
          ]),
        ),
    ]);
  }
}

// ── the CRM ──────────────────────────────────────────────────────────────────────────────────────────────────────────────────

class BridalDetailsCard extends ConsumerStatefulWidget {
  const BridalDetailsCard({super.key, required this.bookingId, this.onExtraPhone});
  final String bookingId;

  /// Her approved extra number, after an approval.
  final ValueChanged<String>? onExtraPhone;

  @override
  ConsumerState<BridalDetailsCard> createState() => _BridalDetailsCardState();
}

class _BridalDetailsCardState extends ConsumerState<BridalDetailsCard> {
  bool _busy = false;

  Future<void> _run(Future<void> Function(BridalDetailsService) f, {String done = ''}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await f(ref.read(bridalDetailsServiceProvider));
      if (mounted && done.isNotEmpty) showSuccessSnackBar(context, done);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        ref.invalidate(bridalDetailsProvider(widget.bookingId));
      }
    }
  }

  Future<void> _approve(BridalDetails d) => _run((s) async {
        final r = await s.approve(widget.bookingId, rev: d.rev, photoIds: [for (final p in d.photos) if (p.status == 'pending') p.id]);
        if (mounted && d.answersWaiting && r.extraPhone.isNotEmpty) widget.onExtraPhone?.call(r.extraPhone);
      }, done: 'Approved. The artists can see it now.');

  Future<void> _decide(BridalPhoto p, bool approve) async {
    var reason = '';
    if (!approve) {
      final r = await showDialog<String>(context: context, builder: (_) => const _RejectDialog());
      if (r == null) return;
      reason = r;
    }
    await _run((s) => s.photo(widget.bookingId, p.id, approve: approve, reason: reason));
  }

  Future<void> _deleteVoice(BridalVoice v) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this voice note?'),
        content: const Text('The artists will not hear it any more.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep it')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
        ],
      ),
    );
    if (yes == true) await _run((s) => s.deleteVoice(widget.bookingId, v.id));
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final async = ref.watch(bridalDetailsProvider(widget.bookingId));
    final note = TextStyle(fontSize: 13, color: crm.textSecondary);
    return _shell(
      crm,
      key: const Key('bridalDetailsCard'),
      child: async.when(
        loading: () => const SizedBox(height: 60, child: Center(child: CircularProgressIndicator())),
        error: (e, _) => Row(children: [
          Expanded(child: Text(friendlyErrorMessage(e), style: note)),
          TextButton(onPressed: () => ref.invalidate(bridalDetailsProvider(widget.bookingId)), child: const Text('Try again')),
        ]),
        data: (d) {
          final filled = d.submittedAt != null;
          final stage = d.waiting ? 'review' : (filled && d.missing.isEmpty ? 'verified' : 'pending');
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text("Bride's details for the artists", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: crm.textPrimary)),
              VerificationPill(stage),
            ]),
            const SizedBox(height: 6),
            if (!filled)
              Text('She has not submitted her booking page yet.${d.photos.isEmpty ? '' : ' She has started adding photos.'}', style: note)
            else if (d.waiting)
              Text('Waiting for your approval. The artists cannot see it yet.', style: note.copyWith(color: crm.warning, fontWeight: FontWeight.w600))
            else if (d.approvedAt != null)
              Text('Approved by ${d.approvedByName} · ${_when.format(d.approvedAt!)}', style: note.copyWith(color: crm.success, fontWeight: FontWeight.w600)),
            if (d.confirmedAt != null) Text('She confirmed the booking details · ${_when.format(d.confirmedAt!)}', style: note),
            if (filled && d.missing.isNotEmpty) Text('Still missing: ${d.missing.join(', ')}', style: note),
            _Answers(d.answers),
            if (d.photos.isNotEmpty) ...[
              _heading(crm, 'Photos (tap one to see it full size)'),
              _Photos(d.photos, onDecide: d.canWrite && !_busy ? _decide : null),
            ],
            if (d.waiting && d.canWrite)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: FilledButton.icon(
                  key: const Key('approveBridalDetails'),
                  onPressed: _busy ? null : () => _approve(d),
                  icon: const Icon(Icons.verified_outlined, size: 18),
                  label: const Text('Approve all and show to artists'),
                ),
              ),
            if (d.requests.isNotEmpty) ...[
              _heading(crm, 'She asked for'),
              for (final r in d.requests.reversed)
                Row(children: [
                  Expanded(child: Text('${r.kind == 'addon' ? 'Add-on' : 'Change'}: ${r.note}', style: TextStyle(fontSize: 13.5, color: crm.textPrimary))),
                  if (r.caseId.isNotEmpty) TextButton(onPressed: () => context.push('/crm/cases/${r.caseId}'), child: const Text('Open case')),
                ]),
            ],
            _heading(crm, 'Voice notes for the artists'),
            if (d.voices.isEmpty) Text('Explain this work in your own voice. The artists hear it in My Works.', style: note),
            _Voices(d.voices, onDelete: d.canWrite && !_busy ? _deleteVoice : null),
            if (d.canWrite) _RecordVoice(bookingId: widget.bookingId, days: d.days),
            if (d.checks.isNotEmpty) ...[
              _heading(crm, 'Checked by artists'),
              for (final c in d.checks)
                Text('${c.current ? '✓' : '•'} ${c.name}${c.current ? '' : ' (must check again, something changed)'}',
                    style: TextStyle(fontSize: 13.5, color: c.current ? crm.success : crm.warning)),
            ],
          ]);
        },
      ),
    );
  }
}

class _RejectDialog extends StatefulWidget {
  const _RejectDialog();
  @override
  State<_RejectDialog> createState() => _RejectDialogState();
}

class _RejectDialogState extends State<_RejectDialog> {
  final _ctrl = TextEditingController();
  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Reject this photo?'),
        content: TextField(
            controller: _ctrl,
            maxLength: 200,
            decoration: const InputDecoration(labelText: 'Reason (the client sees it)', hintText: 'e.g. not clear, please send another')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, _ctrl.text.trim()), child: const Text('Reject')),
        ],
      );
}

/// Record → stop → saved. A note that could not be saved is kept, to try again.
class _RecordVoice extends ConsumerStatefulWidget {
  const _RecordVoice({required this.bookingId, required this.days});
  final String bookingId;
  final List<({String day, String label})> days;
  @override
  ConsumerState<_RecordVoice> createState() => _RecordVoiceState();
}

class _RecordVoiceState extends ConsumerState<_RecordVoice> {
  static const _max = Duration(minutes: 5);
  final _voice = VoiceRecorder();
  Timer? _timer;
  Duration _elapsed = Duration.zero;
  bool _recording = false, _saving = false;
  String _day = '';
  ({Uint8List bytes, RecordedVoice rec, String day})? _unsaved;

  @override
  void dispose() {
    _timer?.cancel();
    if (_recording) {
      _voice.cancel().whenComplete(_voice.dispose);
    } else {
      _voice.dispose();
    }
    super.dispose();
  }

  Future<void> _start() async {
    try {
      if (!await _voice.start()) {
        if (mounted) {
          showWarningSnackBar(context, kIsWeb ? 'Allow the microphone for this site (lock icon in the address bar).' : 'Allow the microphone in Settings to record.');
        }
        return;
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e, fallback: "Couldn't start recording.");
      return;
    }
    if (!mounted) {
      await _voice.cancel();
      return;
    }
    setState(() {
      _recording = true;
      _elapsed = Duration.zero;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _elapsed += const Duration(seconds: 1));
      if (_elapsed >= _max) _finish();
    });
  }

  Future<void> _cancel() async {
    _timer?.cancel();
    await _voice.cancel();
    if (mounted) setState(() => _recording = false);
  }

  Future<void> _finish() async {
    if (!_recording) return;
    _timer?.cancel();
    setState(() {
      _recording = false;
      _saving = true;
    });
    try {
      final rec = await _voice.stop();
      if (rec == null || rec.duration < const Duration(seconds: 1)) {
        await rec?.deleteQuietly();
        if (mounted) showWarningSnackBar(context, 'That was too short. Please speak for a moment.');
        return;
      }
      _unsaved = (bytes: await rec.readBytes(), rec: rec, day: _day);
      await rec.deleteQuietly();
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e, fallback: 'The recording could not be read. Please record again.');
      return;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    await _save();
  }

  Future<void> _save() async {
    final u = _unsaved;
    if (u == null || !mounted) return;
    setState(() => _saving = true);
    try {
      await ref.read(bridalDetailsServiceProvider).addVoice(widget.bookingId, u.bytes,
          fileName: u.rec.fileName, mime: u.rec.mime, durationMs: u.rec.duration.inMilliseconds, day: u.day);
      _unsaved = null;
      if (mounted) {
        showSuccessSnackBar(context, 'Voice note saved. The artists can hear it now.');
        ref.invalidate(bridalDetailsProvider(widget.bookingId));
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    if (_saving) return const Padding(padding: EdgeInsets.all(8), child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)));
    if (_recording) {
      return Wrap(spacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Icon(Icons.fiber_manual_record, color: crm.destructive, size: 18),
        Text('Recording ${formatClock(_elapsed)}', style: TextStyle(fontWeight: FontWeight.w600, color: crm.textPrimary)),
        FilledButton.icon(key: const Key('stopVoice'), onPressed: _finish, icon: const Icon(Icons.stop, size: 18), label: const Text('Stop and save')),
        TextButton(onPressed: _cancel, child: const Text('Cancel')),
      ]);
    }
    if (_unsaved != null) {
      return Wrap(spacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text('Your recording is not saved yet.', style: TextStyle(color: crm.warning)),
        FilledButton(onPressed: _save, child: const Text('Try again')),
        TextButton(onPressed: () => setState(() => _unsaved = null), child: const Text('Discard')),
      ]);
    }
    return Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
      if (widget.days.length > 1)
        DropdownButton<String>(
          value: widget.days.any((d) => d.day == _day) ? _day : '',
          onChanged: (v) => setState(() => _day = v ?? ''),
          items: [const DropdownMenuItem(value: '', child: Text('Whole booking')), for (final d in widget.days) DropdownMenuItem(value: d.day, child: Text(d.label))],
        ),
      OutlinedButton.icon(key: const Key('recordVoice'), onPressed: _start, icon: const Icon(Icons.mic_none, size: 18), label: const Text('Record a voice note')),
    ]);
  }
}

// ── the artists ──────────────────────────────────────────────────────────────────────────────────────────────────────────────

/// Nothing is shown until the CRM approved something or recorded a voice note.
class BridalWorkCard extends ConsumerStatefulWidget {
  const BridalWorkCard({super.key, required this.bookingId});
  final String bookingId;
  @override
  ConsumerState<BridalWorkCard> createState() => _BridalWorkCardState();
}

class _BridalWorkCardState extends ConsumerState<BridalWorkCard> {
  bool _busy = false;

  Future<void> _check(int version) async {
    setState(() => _busy = true);
    try {
      await ref.read(bridalDetailsServiceProvider).check(widget.bookingId, version);
      if (mounted) showSuccessSnackBar(context, 'Thank you. The CRM can see that you checked it.');
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        ref.invalidate(bridalWorkDetailsProvider(widget.bookingId));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final async = ref.watch(bridalWorkDetailsProvider(widget.bookingId));
    return async.when(
      loading: () => const SizedBox.shrink(),
      error: (e, _) => Row(children: [
        Expanded(child: Text(friendlyErrorMessage(e), style: TextStyle(fontSize: 13, color: crm.textSecondary))),
        TextButton(onPressed: () => ref.invalidate(bridalWorkDetailsProvider(widget.bookingId)), child: const Text('Try again')),
      ]),
      data: (d) {
        if (d.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _shell(
            crm,
            key: const Key('bridalWorkCard'),
            border: d.checkedAt == null ? crm.warning : null,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text("Bride's details", style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: crm.textPrimary)),
              if (d.voices.isNotEmpty) ...[_heading(crm, 'Listen first'), _Voices(d.voices)],
              _Answers(d.answers),
              if (d.photos.isNotEmpty) ...[_heading(crm, 'Her photos'), _Photos(d.photos)],
              const SizedBox(height: 12),
              if (d.checkedAt != null)
                Text('✓ You checked this · ${_when.format(d.checkedAt!)}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: crm.success))
              else if (d.canCheck)
                FilledButton.icon(
                  key: const Key('checkBridalDetails'),
                  onPressed: _busy ? null : () => _check(d.version),
                  icon: const Icon(Icons.check, size: 18),
                  label: const Text('I have checked this'),
                ),
            ]),
          ),
        );
      },
    );
  }
}
