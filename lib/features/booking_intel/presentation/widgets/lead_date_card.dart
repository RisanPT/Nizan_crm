import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/booking_intel/data/booking_intel_models.dart';
import 'package:nizan_crm/features/booking_intel/presentation/widgets/level_style.dart';
import 'package:nizan_crm/features/booking_intel/services/booking_intel_service.dart';
import 'package:nizan_crm/features/sales/data/lead.dart';

/// On a lead's page: how full her date is in her region, free dates near a full one, and the waitlist (booking intelligence). Nothing
/// for a converted / lost lead, one with no real date, or a login that can't see the booking intelligence.
class LeadDateCard extends ConsumerStatefulWidget {
  const LeadDateCard({super.key, required this.lead});
  final Lead lead;

  @override
  ConsumerState<LeadDateCard> createState() => _LeadDateCardState();
}

class _LeadDateCardState extends ConsumerState<LeadDateCard> {
  bool _busy = false;

  Future<void> _waitlist(String day) async {
    setState(() => _busy = true);
    try {
      await ref.read(bookingIntelServiceProvider).setWaitlist(widget.lead.id, day);
      if (mounted) showSuccessSnackBar(context, 'On the waitlist for ${fmtIntelDay(day)} — she is offered the first slot that frees');
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final access = ref.watch(effectiveAccessProvider);
    final q = leadDayQuery(widget.lead);
    if (q == null || !access.canSeeBookingIntel) return const SizedBox.shrink();
    final st = ref.watch(dayStatusProvider(q)).value;
    if (st == null) return const SizedBox.shrink();
    final crm = context.crmColors;
    final tight = st.level == DayLevel.lastSlots || st.level.isFull;
    return Container(
      key: const Key('lead_date_card'),
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: levelColor(crm, st.level).withValues(alpha: 0.6))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text('Her date: ${fmtIntelDayLong(st.day)}', style: TextStyle(fontWeight: FontWeight.w800, color: crm.textPrimary)),
          LevelChip(level: st.level, free: st.free),
          if (st.auspicious.isNotEmpty) Text('★ ${st.auspicious}', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
        ]),
        const SizedBox(height: 4),
        Text(
          '${st.regionKnown ? st.regionName : 'All regions (her region is not known)'}: ${st.free} of ${st.planned} artist slots free · ${daysOutText(st.daysOut)}',
          style: TextStyle(fontSize: 12.5, color: crm.textSecondary),
        ),
        if (st.alternatives.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('Free near it: ${st.alternatives.map((a) => '${fmtIntelDay(a.day)} (${a.free} free)').join(', ')}', key: const Key('lead_date_alternatives'), style: TextStyle(fontSize: 12.5, color: crm.textPrimary)),
          ),
        Wrap(spacing: 4, children: [
          if (tight && access.canActOnBookingIntel)
            TextButton.icon(key: const Key('lead_date_waitlist'), onPressed: _busy ? null : () => _waitlist(st.day), icon: const Icon(Icons.playlist_add_rounded, size: 18), label: const Text('Waitlist')),
          TextButton(onPressed: () => context.go('/booking-intel?tab=leads'), child: const Text('Leads for open dates')),
        ]),
      ]),
    );
  }
}
