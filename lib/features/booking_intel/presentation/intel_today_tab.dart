import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/booking_intel/data/booking_intel_models.dart';
import 'package:nizan_crm/features/booking_intel/presentation/widgets/intel_ui.dart';
import 'package:nizan_crm/features/booking_intel/presentation/widgets/level_style.dart';
import 'package:nizan_crm/features/booking_intel/services/booking_intel_service.dart';

/// TODAY — what to do now, in the Sales guide's order: (1) slots freed late, (2) Hot leads on last-slot dates (close with the advance
/// today), (3) waitlisted leads whose date has a slot again, (4) quiet days and empty slots this week. Each slot shows the leads who want
/// its date with Call · WhatsApp · Offered right there. On top: the money at risk and this month's results.
class IntelTodayTab extends ConsumerStatefulWidget {
  const IntelTodayTab({super.key, required this.canAct, this.onOpenSlots, this.onOpenResults});
  final bool canAct;
  final VoidCallback? onOpenSlots;
  final VoidCallback? onOpenResults;

  @override
  ConsumerState<IntelTodayTab> createState() => _IntelTodayTabState();
}

class _IntelTodayTabState extends ConsumerState<IntelTodayTab> {
  bool _busy = false;

  Future<void> _act(DeadSlotItem s, String action) async {
    String note = '';
    if (action != 'offered') {
      final text = await askIntelNote(context, title: action == 'filler' ? 'What fills it? (trial, shoot, training…)' : 'Add a note', required: true);
      if (text == null) return;
      note = text;
    }
    setState(() => _busy = true);
    try {
      await ref.read(bookingIntelServiceProvider).actOnDeadSlot(s.id, action, note: note);
      ref.invalidate(intelTodayProvider);
      ref.invalidate(deadSlotsProvider);
      if (mounted) showSuccessSnackBar(context, action == 'filler' ? 'Marked as filler work' : 'Marked as offered');
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final async = ref.watch(intelTodayProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(intelTodayProvider)),
      data: (b) {
        final m = b.month;
        final compact = MediaQuery.sizeOf(context).width < 700;
        final kpis = [
          IntelKpi(key: const Key('today_kpi_week'), label: 'At risk · 7 days', value: fmtInr(b.atRisk7, compact: compact), color: crm.destructive, icon: Icons.warning_amber_rounded, width: compact ? 180 : 220),
          IntelKpi(key: const Key('today_kpi_month'), label: 'At risk · 30 days', value: fmtInr(b.atRisk30, compact: compact), color: crm.warning, icon: Icons.event_busy_outlined, width: compact ? 180 : 220),
          IntelKpi(key: const Key('today_kpi_open'), label: 'Dead slots to work', value: '${b.openSlots}', color: crm.primary, icon: Icons.event_seat_outlined, width: compact ? 180 : 200),
          IntelKpi(
            key: const Key('today_kpi_fill'),
            label: 'Filled this month',
            value: m.fillRate == null ? '${m.filled + m.filler}' : '${(m.fillRate! * 100).round()}%',
            sub: m.fillRate == null ? 'nothing settled yet' : '${m.filled} booked · ${m.filler} filler · ${m.expired} lost',
            color: crm.success,
            icon: Icons.task_alt_rounded,
            width: compact ? 180 : 220,
          ),
        ];
        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(intelTodayProvider),
          child: ListView(key: const Key('intel_today'), padding: const EdgeInsets.fromLTRB(16, 12, 16, 32), children: [
            Text('Today, ${DateFormat('EEEE d MMMM').format(DateTime.tryParse(b.today) ?? DateTime.now())}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: crm.textSecondary)),
            const SizedBox(height: 8),
            compact
                ? SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [for (final k in kpis) Padding(padding: const EdgeInsets.only(right: 8), child: k)]))
                : Wrap(spacing: 12, runSpacing: 12, children: kpis),
            const SizedBox(height: 4),
            Row(children: [
              Expanded(child: Text(slotValueNote(b.slotValue), style: TextStyle(fontSize: 11.5, color: crm.textSecondary))),
              if (widget.onOpenResults != null) TextButton(onPressed: widget.onOpenResults, child: const Text('Results')),
            ]),
            const SizedBox(height: 8),
            if (b.isEmpty)
              Container(
                key: const Key('today_clear'),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: crm.border)),
                child: Column(children: [
                  Icon(Icons.verified_rounded, size: 34, color: crm.success),
                  const SizedBox(height: 8),
                  Text('Nothing urgent right now.', style: TextStyle(fontWeight: FontWeight.w800, color: crm.textPrimary)),
                  Text('No slot was freed late, and no day this week is quiet. The later weeks are in Dead slots.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
                  if (widget.onOpenSlots != null) TextButton(onPressed: widget.onOpenSlots, child: const Text('Open Dead slots')),
                ]),
              ),
            if (b.lateFreed.isNotEmpty)
              IntelPanel(
                key: const Key('today_late'),
                title: 'Slots freed late',
                count: b.lateFreed.length,
                hint: 'A booking was cancelled or moved close to its date. Offer it first: the waitlist, then the leads for that date.',
                color: crm.destructive,
                children: [for (final s in b.lateFreed) _slot(crm, s)],
              ),
            if (b.hotLastSlots.isNotEmpty)
              IntelPanel(
                key: const Key('today_hot'),
                title: 'Hot leads on last-slot dates',
                count: b.hotLastSlots.length,
                hint: 'Their date is nearly full. Close today with the advance, before the last slots go.',
                color: crm.warning,
                children: [for (final l in b.hotLastSlots) OpenLeadLine(lead: l)],
              ),
            if (b.waitlistReady.isNotEmpty)
              IntelPanel(
                key: const Key('today_waitlist'),
                title: 'Waitlisted leads with a slot again',
                count: b.waitlistReady.length,
                hint: 'Their date was full; a slot is free now. Call them before anyone else.',
                color: crm.primary,
                children: [for (final l in b.waitlistReady) OpenLeadLine(lead: l, note: 'waitlisted')],
              ),
            if (b.soon.isNotEmpty)
              IntelPanel(
                key: const Key('today_soon'),
                title: 'Quiet days this week',
                count: b.soon.length,
                hint: 'Free artist slots in the next 7 days. Offer them to the leads below, or put a trial, shoot or training in them.',
                color: crm.accent,
                trailing: widget.onOpenSlots == null ? null : TextButton(onPressed: widget.onOpenSlots, child: const Text('All dead slots')),
                children: [for (final s in b.soon) _slot(crm, s)],
              ),
          ]),
        );
      },
    );
  }

  /// A dead slot on the board: date, what, region, money — its leads underneath, ready to call.
  Widget _slot(CrmTheme crm, DeadSlotItem s) {
    final color = deadKindColor(crm, s.kind);
    return Container(
      key: Key('today_slot_${s.id}'),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: crm.border))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 52,
            padding: const EdgeInsets.symmetric(vertical: 4),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
            child: Column(children: [
              Text(DateFormat('EEE').format(DateTime.parse(s.day)).toUpperCase(), style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: crm.textSecondary)),
              Text('${DateTime.parse(s.day).day}', style: TextStyle(fontSize: 18, height: 1.1, fontWeight: FontWeight.w800, color: crm.textPrimary)),
              Text(DateFormat('MMM').format(DateTime.parse(s.day)), style: TextStyle(fontSize: 10.5, color: crm.textSecondary)),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(deadSlotTitle(s), style: TextStyle(fontWeight: FontWeight.w800, color: crm.textPrimary)),
              Text([daysOutText(s.daysOut), deadSlotRegion(s), if (s.waitlisted > 0) '${s.waitlisted} waitlisted'].join(' · '), style: TextStyle(fontSize: 12, color: crm.textSecondary)),
              const SizedBox(height: 4),
              Wrap(spacing: 6, runSpacing: 4, children: [
                if (s.atRisk > 0) IntelBadge(text: '${fmtInr(s.atRisk, compact: true)} at risk', color: crm.destructive),
                IntelBadge(text: s.leadCount == 0 ? 'no leads for this date' : '${s.leadCount} lead${s.leadCount == 1 ? '' : 's'} want${s.leadCount == 1 ? 's' : ''} it', color: s.leadCount == 0 ? crm.textSecondary : crm.success),
                if (s.status == 'offered') IntelBadge(text: 'offered', color: crm.primary),
              ]),
            ]),
          ),
          if (widget.canAct)
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              if (s.status == 'open')
                TextButton(key: Key('today_offered_${s.id}'), onPressed: _busy ? null : () => _act(s, 'offered'), style: TextButton.styleFrom(visualDensity: VisualDensity.compact), child: const Text('Offered')),
              TextButton(key: Key('today_filler_${s.id}'), onPressed: _busy ? null : () => _act(s, 'filler'), style: TextButton.styleFrom(visualDensity: VisualDensity.compact), child: const Text('Filler work')),
            ]),
        ]),
        if (s.leads.isNotEmpty) ...[
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 56),
            child: Column(children: [for (final l in s.leads.take(3)) SlotLeadLine(slot: s, lead: l, canAct: widget.canAct)]),
          ),
          if (s.leadCount > 3)
            Padding(
              padding: const EdgeInsets.only(left: 68, top: 2),
              child: Text('+${s.leadCount - 3} more in Dead slots', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
            ),
        ],
      ]),
    );
  }
}
