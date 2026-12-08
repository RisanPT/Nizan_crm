import 'package:flutter/material.dart';

import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/allocation/data/allocation_models.dart';

// The pieces both the allocation sheet (a saved booking) and Add Booking's "Artist" step (a booking being made) show: one team ranked
// for a package — its tier, "Suggested", her slot use, the reason in plain words — and the small notes and day lines around it.

/// The tier's words and colour.
({String label, Color color}) allocTierStyle(CrmTheme crm, String tier) => switch (tier) {
      'continue' => (label: 'Same route', color: crm.success),
      'new_route' => (label: 'New route', color: crm.primary),
      'far' => (label: 'Far', color: crm.warning),
      'extra' => (label: 'EXTRA slot', color: crm.warning),
      _ => (label: 'Not free', color: crm.textSecondary),
    };

/// "12 Dec" from 'YYYY-MM-DD'.
String allocDay(String iso) {
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final p = iso.split('-');
  if (p.length != 3) return iso;
  final m = int.tryParse(p[1]) ?? 1;
  return '${int.tryParse(p[2]) ?? p[2]} ${months[(m - 1).clamp(0, 11)]}';
}

/// "12 Dec · 9:00 AM–11:00 AM · Kozhikode"
String allocDayLine(AllocUnitDay d) => '${allocDay(d.day)} · ${fmtHHMM(d.start)}–${fmtHHMM(d.end)}${d.placeLabel.isEmpty ? '' : ' · ${d.placeLabel}'}';

/// A short note: an icon and a line of text.
class AllocNote extends StatelessWidget {
  const AllocNote({super.key, required this.icon, required this.text, this.color});
  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 15, color: color ?? crm.warning),
        const SizedBox(width: 6),
        Expanded(child: Text(text, style: TextStyle(fontSize: 12.5, color: crm.textPrimary))),
      ]),
    );
  }
}

/// One team ranked for package [unitKey]. [onTap] null → it can't be chosen (not free, or busy saving). [suggested] — the "Suggested"
/// mark (default: the server's top team). [forceable] — a team that is not free but may be chosen anyway (CRM: "assign anyway").
class AllocCandidateTile extends StatelessWidget {
  const AllocCandidateTile({super.key, required this.unitKey, required this.candidate, required this.selected, this.onTap, this.suggested, this.forceable = false});
  final String unitKey;
  final AllocCandidate candidate;
  final bool selected;
  final VoidCallback? onTap;
  final bool? suggested;
  final bool forceable;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final c = candidate;
    final t = allocTierStyle(crm, c.tier);
    final slot = c.slots.isEmpty ? null : c.slots.first;
    final muted = c.blocked && !forceable;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? crm.primary.withValues(alpha: 0.07) : crm.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: Key('alloc_cand_${unitKey}_${c.teamId}'),
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(6, 8, 12, 8),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: selected ? crm.primary : crm.border, width: selected ? 1.6 : 1)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded, color: muted ? crm.border : selected ? crm.primary : crm.textSecondary),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Text(c.teamName, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: c.blocked ? crm.textSecondary : crm.textPrimary)),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(color: t.color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
                      child: Text(t.label, key: Key('alloc_tier_${c.teamId}'), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: t.color)),
                    ),
                    if (suggested ?? c.recommended) Text('Suggested', key: Key('alloc_suggested_${c.teamId}'), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: crm.primary)),
                    if (c.needsApproval) Text("Needs the Artist Head's OK", key: Key('alloc_needs_ok_${c.teamId}'), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: crm.warning)),
                    if (slot != null && slot.of != null && !c.blocked) Text('${slot.half == 'morning' ? 'Morning' : 'Evening'} ${slot.used ?? 0}/${slot.of}', style: TextStyle(fontSize: 11.5, color: crm.textSecondary)),
                  ]),
                  const SizedBox(height: 2),
                  Text(c.reason, key: Key('alloc_reason_text_${c.teamId}'), style: TextStyle(fontSize: 12.5, color: c.blocked ? crm.textSecondary : crm.textPrimary)),
                  for (final d in c.details) Text(d, style: TextStyle(fontSize: 11.5, color: crm.textSecondary)),
                  for (final w in c.warnings) Text(w, style: TextStyle(fontSize: 11.5, color: crm.warning)),
                  if (c.blocked && forceable) Text('Not free — choose only to assign anyway', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: crm.destructive)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
