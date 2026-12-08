import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/core/utils/whatsapp_service.dart';
import 'package:nizan_crm/features/allocation/services/allocation_service.dart' show istDayIso;
import 'package:nizan_crm/features/leave_cover/data/leave_cover.dart';
import 'package:nizan_crm/features/leave_cover/presentation/emergency_leave_dialog.dart';
import 'package:nizan_crm/features/leave_cover/services/leave_cover_service.dart';

/// The red strip on the Allocation Board and the Artist Head's dashboard while works need another artist (an artist on leave) — taps
/// through to Emergency cover. Nothing when there are none, or for a login that may not see the list.
class CoverBanner extends ConsumerWidget {
  const CoverBanner({super.key, this.bottom = 12});
  final double bottom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(coverSummaryProvider).value;
    if (s == null || s.open == 0) return const SizedBox.shrink();
    final crm = context.crmColors;
    final works = s.open == 1 ? '1 work needs' : '${s.open} works need';
    final soon = s.urgent == 0 ? 'An artist is on leave on its day.' : s.urgent == s.open ? 'For today or tomorrow — an artist is on leave.' : '${s.urgent} of them today or tomorrow — an artist is on leave.';
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Material(
        key: const Key('cover_banner'),
        color: crm.destructive.withValues(alpha: 0.08),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: crm.destructive.withValues(alpha: 0.35))),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => context.go('/booking/cover'),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
            child: Row(children: [
              Icon(Icons.person_off_outlined, color: crm.destructive),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('$works another artist', style: TextStyle(fontWeight: FontWeight.w800, color: crm.textPrimary)),
                  Text(soon, style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
                ]),
              ),
              TextButton(onPressed: () => context.go('/booking/cover'), child: const Text('Find cover')),
            ]),
          ),
        ),
      ),
    );
  }
}

/// My Works (Upcoming): the artist's emergency leave still running and how her works stand, and "Can't come?" to report one.
class EmergencyLeaveStrip extends ConsumerWidget {
  const EmergencyLeaveStrip({super.key, this.now});

  /// Tests only: "today".
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final leaves = ref.watch(myCoverProvider).value ?? const <MyCoverLeave>[];
    final today = istDayIso(now ?? DateTime.now());
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        for (final l in leaves)
          Container(
            key: Key('my_emergency_leave_${l.id}'),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: crm.warning.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12), border: Border.all(color: crm.warning.withValues(alpha: 0.4))),
            child: Row(children: [
              Icon(Icons.healing_outlined, color: crm.warning),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    'Emergency leave · ${coverDayLabel(l.fromDay, today)}'
                    '${l.toDay != l.fromDay ? ' to ${coverDayLabel(l.toDay, today)}' : ''}${halfDayText(l.halfDay)}',
                    style: TextStyle(fontWeight: FontWeight.w800, color: crm.textPrimary),
                  ),
                  Text(_status(l), style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
                ]),
              ),
            ]),
          ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            key: const Key('emergency_leave_button'),
            style: TextButton.styleFrom(foregroundColor: crm.destructive, visualDensity: VisualDensity.compact),
            onPressed: () async {
              if (await showEmergencyLeaveDialog(context)) refreshCover(ref);
            },
            icon: const Icon(Icons.sick_outlined, size: 18),
            label: const Text("Can't come? Emergency leave"),
          ),
        ),
      ]),
    );
  }

  static String _status(MyCoverLeave l) {
    final all = l.open + l.covered;
    if (all == 0) return 'No works on those days. Get well soon.';
    if (l.open == 0) return all == 1 ? 'Your work is covered by another artist.' : 'All $all works are covered by other artists.';
    return '${l.open} of $all ${all == 1 ? 'work is' : 'works are'} with the Artist Head to cover — they stay in your list until then.';
  }
}


// ── telling the client ───────────────────────────────────────────────────────

/// Opens WhatsApp to a phone with a ready message (tests replace it). Never sends anything by itself.
final whatsAppOpenerProvider = Provider<Future<void> Function(String phone, String message)>((ref) => WhatsAppService.openChat);

/// "Tell the client": the ready message (editable; the change and the new artist only — never why she is away), opened in the
/// person's own WhatsApp; the case then records that the client was told. True when it was recorded.
Future<bool> showTellClientDialog(BuildContext context, CoverCase kase) async =>
    await showDialog<bool>(context: context, builder: (_) => TellClientDialog(kase: kase)) ?? false;

class TellClientDialog extends ConsumerStatefulWidget {
  const TellClientDialog({super.key, required this.kase});
  final CoverCase kase;
  @override
  ConsumerState<TellClientDialog> createState() => _TellClientDialogState();
}

class _TellClientDialogState extends ConsumerState<TellClientDialog> {
  late final _text = TextEditingController(text: widget.kase.clientMessage());
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final msg = _text.text.trim();
    if (msg.isEmpty) return setState(() => _error = 'Write the message.');
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(whatsAppOpenerProvider)(widget.kase.clientPhone, msg);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'WhatsApp did not open: ${friendlyErrorMessage(e)}';
        });
      }
      return;
    }
    try {
      await ref.read(leaveCoverServiceProvider).clientTold(widget.kase.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('WhatsApp opened — marked "client told".')));
      Navigator.pop(context, true);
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
    final k = widget.kase;
    return AlertDialog(
      title: Text('Tell ${k.customerName.trim().isEmpty ? 'the client' : k.customerName.trim()}'),
      content: SizedBox(
        width: 460,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('WhatsApp ${k.clientPhone} · #${k.bookingNumber}', style: TextStyle(fontSize: 13, color: crm.textSecondary)),
          const SizedBox(height: 10),
          TextField(
            key: const Key('tell_client_text'),
            controller: _text,
            minLines: 4,
            maxLines: 8,
            decoration: InputDecoration(border: const OutlineInputBorder(), errorText: _error),
          ),
          const SizedBox(height: 8),
          Text('It opens in your WhatsApp — check it and press send there. It doesn\'t say why she is away.', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
        ]),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton.icon(
          key: const Key('tell_client_send'),
          onPressed: _busy ? null : _send,
          icon: const Icon(Icons.chat_outlined, size: 18),
          label: const Text('Open WhatsApp'),
        ),
      ],
    );
  }
}

// ── fleet ────────────────────────────────────────────────────────────────────

/// Fleet → Assignments: works with a driver / vehicle whose artist is on leave or was changed. Nothing when there are none, or for a
/// login that may not see it. Taps open the re-check list.
class FleetRecheckBanner extends ConsumerWidget {
  const FleetRecheckBanner({super.key, this.bottom = 12});
  final double bottom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = ref.watch(coverFleetProvider).value;
    if (f == null || f.total == 0) return const SizedBox.shrink();
    final crm = context.crmColors;
    final color = f.toCheck > 0 ? crm.destructive : crm.warning;
    final text = [
      if (f.toCheck > 0) '${f.toCheck} ${f.toCheck == 1 ? 'trip' : 'trips'} to re-check — the artist changed',
      if (f.waiting > 0) '${f.waiting} waiting — the artist is on leave, a new one is being found',
    ].join(' · ');
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Material(
        key: const Key('fleet_recheck_banner'),
        color: color.withValues(alpha: 0.08),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: color.withValues(alpha: 0.35))),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => showFleetRecheckSheet(context),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
            child: Row(children: [
              Icon(Icons.local_shipping_outlined, color: color, size: 22),
              const SizedBox(width: 10),
              Expanded(child: Text(text, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: crm.textPrimary))),
              TextButton(onPressed: () => showFleetRecheckSheet(context), child: const Text('See trips')),
            ]),
          ),
        ),
      ),
    );
  }
}

Future<void> showFleetRecheckSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 720),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => const FractionallySizedBox(heightFactor: 0.8, child: FleetRecheckSheet()),
    );

class FleetRecheckSheet extends ConsumerStatefulWidget {
  const FleetRecheckSheet({super.key});
  @override
  ConsumerState<FleetRecheckSheet> createState() => _FleetRecheckSheetState();
}

class _FleetRecheckSheetState extends ConsumerState<FleetRecheckSheet> {
  final _busy = <String>{};

  Future<void> _checked(CoverCase c) async {
    setState(() => _busy.add(c.id));
    try {
      await ref.read(leaveCoverServiceProvider).fleetChecked(c.id);
      ref.invalidate(coverFleetProvider);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
      ref.invalidate(coverFleetProvider);
    } finally {
      if (mounted) setState(() => _busy.remove(c.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final f = ref.watch(coverFleetProvider);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Trips to re-check', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: crm.textPrimary)),
              Text('An artist on these works is on leave. When a new artist is put on, check who is picked up and where.', style: TextStyle(fontSize: 13, color: crm.textSecondary)),
            ]),
          ),
          IconButton(tooltip: 'Close', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
        ]),
      ),
      const Divider(height: 1),
      Expanded(
        child: f.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(coverFleetProvider)),
          data: (l) => l.cases.isEmpty
              ? Center(child: Text('Nothing to re-check.', style: TextStyle(color: crm.textSecondary)))
              : ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
                  for (final c in l.cases)
                    Container(
                      key: Key('fleet_case_${c.id}'),
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                      decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: crm.border)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('#${c.bookingNumber} · ${c.customerName}', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: crm.textPrimary)),
                        Text([c.label, ...c.days.map((d) => d.text)].where((x) => x.isNotEmpty).join(' · '), style: TextStyle(fontSize: 13, color: crm.textPrimary)),
                        if (c.days.any((d) => d.place.isNotEmpty)) Text(c.days.firstWhere((d) => d.place.isNotEmpty).place, style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
                        if (c.fleet.tripText.isNotEmpty) Text('Trip: ${c.fleet.tripText}', style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
                        const SizedBox(height: 6),
                        Row(children: [
                          Expanded(
                            child: Text(
                              c.isCovered ? '${c.coverName} replaces ${c.employeeName} (${coverRoleText(c.role)}) — pick up ${c.coverName}, not ${c.employeeName}.' : '${c.employeeName} (${coverRoleText(c.role)}) is on leave — don\'t pick her up. A new artist is being found.',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.isCovered ? crm.destructive : crm.warning),
                            ),
                          ),
                          if (c.isCovered)
                            FilledButton.tonal(
                              key: Key('fleet_checked_${c.id}'),
                              onPressed: _busy.contains(c.id) ? null : () => _checked(c),
                              child: const Text('Checked'),
                            ),
                        ]),
                      ]),
                    ),
                ]),
        ),
      ),
    ]);
  }
}
