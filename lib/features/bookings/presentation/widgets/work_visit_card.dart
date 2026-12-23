import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/state/data_refresh.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/bookings/controllers/booking_provider.dart';
import 'package:nizan_crm/features/bookings/data/booking.dart';
import 'package:nizan_crm/features/bookings/services/work_visit_service.dart';

/// The work day on the artist's card (replaces the old phone-only 3-hour timer):
/// START TRIP → enter the client's arrival code (or Bypass) → the timer counts up on the server → COMPLETE WORK (how the balance
/// was paid) → the client reviews and gets a code → enter it (or Bypass) → closed. On the booking's last day, when every lead is
/// done, the booking itself is marked completed (invoice + detailed review as before).
class WorkVisitCard extends ConsumerStatefulWidget {
  /// The booking itself (it is saved when the work is closed), never one day's view of it (Booking.forArtistDay).
  final Booking booking;

  /// The work day, 'YYYY-MM-DD'.
  final String day;

  const WorkVisitCard({super.key, required this.booking, required this.day});

  /// The day a card without an agenda row stands for: today when it is a work day, else the next work day, else the last one.
  static String dayFor(Booking booking) {
    String key(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final days = booking.workDates.map(key).toList()..sort();
    final today = key(DateTime.now());
    if (days.contains(today)) return today;
    for (final d in days) {
      if (d.compareTo(today) > 0) return d;
    }
    return days.isEmpty ? today : days.last;
  }

  @override
  ConsumerState<WorkVisitCard> createState() => _WorkVisitCardState();
}

class _WorkVisitCardState extends ConsumerState<WorkVisitCard> {
  WorkDayState? _state;
  String _error = '';
  bool _busy = false;
  bool _bookingMarked = false;
  Timer? _tick;
  Timer? _poll;
  final _code = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      final v = _state?.myVisit ?? (_state?.leads.isNotEmpty == true ? _state!.leads.first : null);
      if (mounted && (v?.stage == 'working' || v?.stage == 'on_the_way' || v?.stage == 'review_pending')) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _poll?.cancel();
    _code.dispose();
    super.dispose();
  }

  WorkVisitService get _svc => ref.read(workVisitServiceProvider);

  Future<void> _load() async {
    try {
      final s = await _svc.getDay(widget.booking.id, widget.day);
      if (!mounted) return;
      setState(() {
        _state = s;
        _error = '';
      });
      _schedulePoll();
    } on WorkVisitRefused catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = e is AppException ? e.message : '$e');
    }
  }

  /// While waiting for the client's review, look every 15 s so the stars appear as soon as she submits.
  void _schedulePoll() {
    _poll?.cancel();
    final v = _state?.myVisit;
    if (v != null && v.stage == 'review_pending' && v.review == null) {
      _poll = Timer(const Duration(seconds: 15), () {
        if (mounted) _load();
      });
    }
  }

  Future<void> _run(Future<WorkDayState> Function() step) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final s = await step();
      if (!mounted) return;
      setState(() => _state = s);
      _code.clear();
      if (s.notice.isNotEmpty) _snack(s.notice);
      await _markBookingIfDone(s);
      _schedulePoll();
    } on WorkVisitRefused catch (e) {
      if (!mounted) return;
      if (e.state != null) setState(() => _state = e.state);
      _snack(e.message, error: true);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// A closed day completes that day's work only (each date is its own); last day, every lead done → the booking becomes
  /// completed, through the same save as before (invoice, detailed review).
  Future<void> _markBookingIfDone(WorkDayState s) async {
    if (_bookingMarked) return;
    final closed = {for (final v in s.leads) if (v.closedAt != null) v.leadId};
    if (closed.isEmpty && !s.completeBooking) return;
    final next = widget.booking.completeVisitDay(widget.day, closed, bookingDone: s.completeBooking);
    if (next == null) return;
    _bookingMarked = true;
    try {
      await ref.read(bookingProvider.notifier).updateBooking(next);
      ref.refreshData.inventory();
    } catch (e) {
      _bookingMarked = false;
      if (mounted) showErrorSnackBar(context, e, fallback: 'Work closed, but the booking could not be marked completed. Ask the office.');
    }
  }

  void _snack(String text, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(text),
      backgroundColor: error ? Colors.red.shade700 : null,
    ));
  }

  DateTime get _now => DateTime.now().add(_state?.clockOffset ?? Duration.zero);

  static String _hms(Duration d) {
    if (d.isNegative) d = Duration.zero;
    final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  static String _hm(Duration d) => d.inHours > 0 ? '${d.inHours}h ${d.inMinutes % 60}m' : '${d.inMinutes}m';

  static String _clock(DateTime? t) {
    if (t == null) return '';
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return '$h:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'AM' : 'PM'}';
  }

  // ── sheets ────────────────────────────────────────────────────────────────────────────────────────────────────────────────

  Future<void> _bypass(WorkVisit v, String stage) async {
    final s = _state;
    if (s == null) return;
    final picked = await showModalBottomSheet<(String, String)>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _BypassSheet(reasons: s.bypassReasons, stage: stage),
    );
    if (picked == null) return;
    await _run(() => _svc.bypass(v.id, stage: stage, reason: picked.$1, note: picked.$2));
  }

  Future<void> _complete(WorkVisit v) async {
    final s = _state;
    if (s == null) return;
    final mode = await showModalBottomSheet<String>(
      context: context,
      builder: (_) => _PaymentSheet(modes: s.paymentModes, noCodes: s.noCodes),
    );
    if (mode == null) return;
    await _run(() => _svc.complete(v.id, mode));
  }

  // ── build ─────────────────────────────────────────────────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final s = _state;
    if (s == null) {
      return _box(
        crm,
        color: crm.primary,
        child: _error.isNotEmpty
            ? Row(children: [
                Expanded(child: Text(_error, style: TextStyle(fontSize: 13, color: crm.textSecondary))),
                TextButton(onPressed: _load, child: const Text('Retry')),
              ])
            : const Center(child: Padding(padding: EdgeInsets.all(6), child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)))),
      );
    }
    final mine = s.myVisit;
    if (mine == null) return _others(crm, s);
    return _mine(crm, s, mine);
  }

  Widget _box(CrmTheme crm, {required Color color, required Widget child}) => Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: child,
      );

  Widget _title(String text, Color color, {IconData icon = Icons.timer_outlined}) => Row(children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: color, letterSpacing: 0.3))),
      ]);

  Widget _bigButton(String label, IconData icon, Color color, VoidCallback? onTap) => SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: _busy ? null : onTap,
          icon: _busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Icon(icon, size: 18),
          label: Text(label),
          style: ElevatedButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      );

  Widget _sends(CrmTheme crm, List<VisitSend> sends, String what) {
    if (sends.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final x in sends)
            Text(
              x.ok
                  ? '✓ $what sent by ${x.via == 'email' ? 'email' : 'WhatsApp'} at ${_clock(x.at)}'
                  : '✗ ${x.via == 'email' ? 'Email' : 'WhatsApp'}: ${x.error}',
              style: TextStyle(fontSize: 11.5, color: x.ok ? Colors.green.shade700 : Colors.red.shade700),
            ),
        ],
      ),
    );
  }

  Widget _codeRow(CrmTheme crm, {required String hint, required String button, required bool locked, required VoidCallback onGo}) => Row(
        children: [
          Expanded(
            child: TextField(
              controller: _code,
              enabled: !locked && !_busy,
              keyboardType: TextInputType.number,
              maxLength: 4,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, letterSpacing: 10, fontWeight: FontWeight.w700),
              decoration: InputDecoration(
                counterText: '',
                hintText: hint,
                hintStyle: const TextStyle(fontSize: 13, letterSpacing: 0),
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onSubmitted: (_) => onGo(),
            ),
          ),
          const SizedBox(width: 10),
          ElevatedButton(
            onPressed: _busy || locked ? null : onGo,
            style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14)),
            child: Text(button),
          ),
        ],
      );

  Widget _helpers(WorkVisit v, {required String waLabel, required VoidCallback onWhatsApp, required String stage}) {
    final wait = v.whatsAppWaitSeconds - (_now.difference(_state!.serverNow).inSeconds);
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        TextButton.icon(
          onPressed: _busy || wait > 0 ? null : onWhatsApp,
          icon: const Icon(Icons.chat_outlined, size: 16),
          label: Text(wait > 0 ? '$waLabel (${wait}s)' : waLabel),
        ),
        TextButton.icon(
          onPressed: _busy ? null : () => _bypass(v, stage),
          icon: const Icon(Icons.skip_next_rounded, size: 16),
          label: const Text('Bypass'),
          style: TextButton.styleFrom(foregroundColor: Colors.orange.shade800),
        ),
      ],
    );
  }

  Widget _mine(CrmTheme crm, WorkDayState s, WorkVisit v) {
    switch (v.stage) {
      case 'not_started':
        return _box(crm,
            color: crm.primary,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _title('READY FOR THIS WORK', crm.primary, icon: Icons.directions_car_outlined),
              const SizedBox(height: 6),
              Text(
                s.noCodes
                    ? 'Press when you leave. No client code for this work.'
                    : 'Press when you leave for the client. She gets an arrival code${s.hasEmail ? ' by email' : ''} — ask for it when you reach.',
                style: TextStyle(fontSize: 12.5, color: crm.textSecondary),
              ),
              const SizedBox(height: 10),
              _bigButton('START TRIP', Icons.play_arrow_rounded, Colors.green, () => _run(() => _svc.startTrip(widget.booking.id, widget.day))),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _busy ? null : () => _run(() => _svc.startTrip(widget.booking.id, widget.day, atVenue: true)),
                  child: const Text("I'm already at the venue"),
                ),
              ),
            ]));
      case 'on_the_way':
        return _box(crm,
            color: Colors.blue,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _title('ON THE WAY · since ${_clock(v.tripStartedAt)}', Colors.blue.shade700, icon: Icons.directions_car_filled_outlined),
              _sends(crm, v.arrivalSent, 'Code'),
              if (v.arrivalSent.isNotEmpty && !v.arrivalSent.any((x) => x.ok))
                Container(
                  key: const Key('arrivalCodeNotSent'),
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Colors.red.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
                  child: Text('The client did not get the code. Press "Send code on WhatsApp" below.',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.red.shade700)),
                )
              else if (v.arrivalSent.any((x) => x.ok && x.via == 'email') && !v.arrivalSent.any((x) => x.ok && x.via == 'whatsapp'))
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('She says no email came? Press "Send code on WhatsApp" below.', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
                ),
              const SizedBox(height: 10),
              Text('At the venue, ask the client for her 4-digit arrival code:', style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
              const SizedBox(height: 8),
              _codeRow(crm,
                  hint: 'Arrival code',
                  button: 'VERIFY',
                  locked: v.arrivalLocked,
                  onGo: () => _run(() => _svc.verifyArrival(v.id, _code.text))),
              _helpers(v, waLabel: 'Send code on WhatsApp', stage: 'arrival', onWhatsApp: () => _run(() => _svc.sendArrivalWhatsApp(v.id))),
            ]));
      case 'working':
        final elapsed = v.arrivedAt == null ? Duration.zero : _now.difference(v.arrivedAt!);
        return _box(crm,
            color: Colors.green,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _title('WORK IN PROGRESS', Colors.green.shade700, icon: Icons.brush_outlined),
              const SizedBox(height: 6),
              Center(
                child: Text(_hms(elapsed),
                    style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: crm.textPrimary, fontFeatures: const [FontFeature.tabularFigures()])),
              ),
              Center(
                child: Text(
                  'Started ${_clock(v.arrivedAt)}${v.arrivalBypass != null ? ' · code bypassed (${v.arrivalBypass!.label})' : ''}',
                  style: TextStyle(fontSize: 11.5, color: crm.textSecondary),
                ),
              ),
              const SizedBox(height: 12),
              _bigButton('COMPLETE WORK', Icons.task_alt_rounded, crm.primary, () => _complete(v)),
            ]));
      case 'review_pending':
        final r = v.review;
        return _box(crm,
            color: Colors.purple,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _title(r == null ? "WAITING FOR THE CLIENT'S REVIEW" : 'CLIENT REVIEWED — ENTER HER CODE', Colors.purple.shade700, icon: Icons.star_outline_rounded),
              _sends(crm, v.reviewSent, 'Review link'),
              if (v.paymentLabel.isNotEmpty) Text('Balance: ${v.paymentLabel}', style: TextStyle(fontSize: 11.5, color: crm.textSecondary)),
              const SizedBox(height: 8),
              if (r != null)
                Text('Artist ${'★' * r.artistRating} · Makeup ${'★' * r.makeupRating}${r.note.isNotEmpty ? '\n"${r.note}"' : ''}',
                    style: TextStyle(fontSize: 13, color: crm.textPrimary))
              else
                Text('Ask her to open the link and submit. A code then shows on her screen.', style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
              const SizedBox(height: 8),
              _codeRow(crm,
                  hint: r == null ? 'Waiting for review…' : 'Completion code',
                  button: 'CLOSE',
                  locked: r == null || v.completionLocked,
                  onGo: () => _run(() => _svc.close(v.id, _code.text))),
              _helpers(v, waLabel: 'Send review link on WhatsApp', stage: 'completion', onWhatsApp: () => _run(() => _svc.sendReviewWhatsApp(v.id))),
            ]));
      default: // done
        final worked = v.workMs == null ? null : Duration(milliseconds: v.workMs!);
        final r = v.review;
        return _box(crm,
            color: Colors.green,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _title('WORK CLOSED${worked != null ? ' · worked ${_hm(worked)}' : ''}', Colors.green.shade700, icon: Icons.task_alt_rounded),
              if (r != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('Client: artist ${'★' * r.artistRating}, makeup ${'★' * r.makeupRating}', style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
                ),
              if (v.completionBypass != null)
                Text('Closed by bypass (${v.completionBypass!.label})', style: TextStyle(fontSize: 12, color: Colors.orange.shade800)),
            ]));
    }
  }

  /// Not a lead of this day: see how the leads are doing.
  Widget _others(CrmTheme crm, WorkDayState s) {
    if (s.leads.isEmpty) {
      return _box(crm, color: Colors.orange, child: Text('No lead artist is set for this day yet.', style: TextStyle(fontSize: 12.5, color: crm.textSecondary)));
    }
    String line(WorkVisit v) => switch (v.stage) {
          'not_started' => 'not started',
          'on_the_way' => 'on the way since ${_clock(v.tripStartedAt)}',
          'working' => 'working · ${_hms(_now.difference(v.arrivedAt ?? _now))}',
          'review_pending' => v.review == null ? 'waiting for client review' : 'client reviewed',
          _ => 'closed',
        };
    return _box(crm,
        color: crm.primary,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _title('TODAY\'S WORK', crm.primary),
          const SizedBox(height: 6),
          for (final v in s.leads) Text('${v.leadName}: ${line(v)}', style: TextStyle(fontSize: 12.5, color: crm.textPrimary)),
        ]));
  }
}

class _BypassSheet extends StatefulWidget {
  final List<ChoiceOption> reasons;
  final String stage;
  const _BypassSheet({required this.reasons, required this.stage});

  @override
  State<_BypassSheet> createState() => _BypassSheetState();
}

class _BypassSheetState extends State<_BypassSheet> {
  String _reason = '';
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ok = _reason.isNotEmpty && (_reason != 'other' || _note.text.trim().isNotEmpty);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.stage == 'arrival' ? 'Skip the arrival code' : 'Close without the completion code',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text('Your manager will be told, with the reason.', style: TextStyle(fontSize: 12.5)),
          RadioGroup<String>(
            groupValue: _reason,
            onChanged: (v) => setState(() => _reason = v ?? ''),
            child: Column(children: [
              for (final r in widget.reasons) RadioListTile<String>(value: r.key, title: Text(r.label), dense: true, contentPadding: EdgeInsets.zero),
            ]),
          ),
          TextField(
            controller: _note,
            maxLength: 300,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(labelText: _reason == 'other' ? 'Reason (required)' : 'Note (optional)', border: const OutlineInputBorder()),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: ok ? () => Navigator.pop(context, (_reason, _note.text.trim())) : null,
              child: const Text('BYPASS'),
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentSheet extends StatelessWidget {
  final List<ChoiceOption> modes;
  final bool noCodes;
  const _PaymentSheet({required this.modes, required this.noCodes});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text('How was the balance paid?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              noCodes ? 'This closes the work.' : 'The client then gets the review link. Record the amount in Collections as usual.',
              style: const TextStyle(fontSize: 12.5),
            ),
          ),
          for (final m in modes)
            ListTile(
              leading: Icon(switch (m.key) {
                'cash' => Icons.payments_outlined,
                'upi' => Icons.qr_code_2_rounded,
                'later' => Icons.event_outlined,
                _ => Icons.check_circle_outline,
              }),
              title: Text(m.label),
              onTap: () => Navigator.pop(context, m.key),
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
