import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/booking_intel/data/booking_intel_models.dart';
import 'package:nizan_crm/features/booking_intel/services/booking_intel_service.dart';
import 'package:nizan_crm/features/sales/data/lead.dart';

/// The colour of a level. Words always go with it (a level is never shown by colour alone).
Color levelColor(CrmTheme crm, DayLevel l) => switch (l) {
      DayLevel.quiet => crm.accent,
      DayLevel.open => crm.success,
      DayLevel.filling => crm.primary,
      DayLevel.lastSlots => crm.warning,
      DayLevel.full || DayLevel.overflow => crm.destructive,
      DayLevel.closed || DayLevel.noDate => crm.textSecondary,
    };

final _day = DateFormat('d MMM');
final _dayLong = DateFormat('EEE, d MMM yyyy');

/// '2026-12-14' → "14 Dec".
String fmtIntelDay(String day) {
  final d = DateTime.tryParse(day);
  return d == null ? day : _day.format(d);
}

/// '2026-12-14' → "Mon, 14 Dec 2026".
String fmtIntelDayLong(String day) {
  final d = DateTime.tryParse(day);
  return d == null ? day : _dayLong.format(d);
}

/// "in 12 days", "today", "tomorrow".
String daysOutText(int n) => n <= 0 ? 'today' : n == 1 ? 'tomorrow' : 'in $n days';

String _isoDay(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// The date chip's query for [lead] — null for a converted or lost lead, or one with no real event date (an enquiry date on the day she
/// came in is the form's "today", not her date — backend utils/bookingIntel.js isDatedLead).
DayStatusQuery? leadDayQuery(Lead lead) {
  if (const ['Converted', 'Lost', 'Pending Lost Approval'].contains(lead.status)) return null;
  final e = lead.enquiryDate.toLocal();
  final came = lead.leadDate.toLocal();
  if (DateUtils.isSameDay(e, came)) return null;
  if (DateUtils.dateOnly(e).isBefore(DateUtils.dateOnly(DateTime.now()))) return null;
  return (day: _isoDay(e), regionId: lead.regionId, districtId: lead.districtId, pincode: lead.pincode);
}

/// A small rounded level label: "Last slots · 1 free".
class LevelChip extends StatelessWidget {
  const LevelChip({super.key, required this.level, this.free, this.dense = false});
  final DayLevel level;
  final int? free;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final c = levelColor(crm, level);
    final freeText = free == null || level == DayLevel.noDate || level == DayLevel.closed ? '' : level.isFull ? '' : ' · $free free';
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? 6 : 8, vertical: dense ? 2 : 3),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(20), border: Border.all(color: c.withValues(alpha: 0.5))),
      child: Text('${level.label}$freeText', style: TextStyle(fontSize: dense ? 11 : 12, fontWeight: FontWeight.w700, color: crm.textPrimary)),
    );
  }
}

/// The date chip on a lead: how full her date is in her region (from the booking intelligence). Shows nothing while it loads, when the
/// lead has no date, or when the server can't say.
class DateLevelChip extends ConsumerWidget {
  const DateLevelChip({super.key, required this.query, this.dense = true, this.showAlternatives = false});
  final DayStatusQuery query;
  final bool dense;
  final bool showAlternatives;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (query.day.isEmpty || !ref.watch(effectiveAccessProvider).canSeeBookingIntel) return const SizedBox.shrink();
    final st = ref.watch(dayStatusProvider(query)).value;
    if (st == null) return const SizedBox.shrink();
    final chip = Tooltip(
      message: '${st.regionKnown ? st.regionName : 'All regions'}: ${st.free} of ${st.planned} artist slots free on ${fmtIntelDay(st.day)}${st.auspicious.isNotEmpty ? ' · ${st.auspicious}' : ''}',
      child: LevelChip(key: Key('date_level_${query.day}'), level: st.level, free: st.free, dense: dense),
    );
    if (!showAlternatives || st.alternatives.isEmpty) return chip;
    final crm = context.crmColors;
    return Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
      chip,
      Text('Free near it: ${st.alternatives.take(3).map((a) => '${fmtIntelDay(a.day)} (${a.free})').join(', ')}', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
    ]);
  }
}
