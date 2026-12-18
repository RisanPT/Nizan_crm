import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:nizan_crm/core/auth/access_control.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/bookings/data/shoot_link.dart';

/// "Shoot plan" on a work whose type is Marketing shoot or Influencer collaboration (Add / Manage Booking): the plan in Marketing's Shoot
/// Planner it is for — one Marketing already made for its day, or "Make a new shoot plan" (the server drafts one from the work for
/// Marketing to finish). The plan then follows the work: its day, time, place and artists. [allowNone] (an influencer collaboration):
/// "No shoot plan" is offered — its default. [locked]: opened from the plan itself (Book the makeup) — not changed.
/// Keys: `${keyPrefix}_shoot_plan` (the box), `${keyPrefix}_shoot_plan_note`, `${keyPrefix}_shoot_plan_open`.
class ShootPlanPicker extends ConsumerWidget {
  const ShootPlanPicker({
    super.key,
    required this.keyPrefix,
    required this.dates,
    this.bookingId = '',
    required this.value,
    required this.onChanged,
    this.locked = false,
    this.enabled = true,
    this.lockedLabel = '',
    this.allowNone = false,
  });

  final String keyPrefix;

  /// The work's days, YYYY-MM-DD.
  final List<String> dates;

  /// An existing booking (Manage Booking): its plan is listed first.
  final String bookingId;

  /// [kNewShootPlan] or a plan's id.
  final String value;
  final ValueChanged<String> onChanged;
  final bool locked;
  final bool enabled;

  /// How a locked plan is named before the list loads ("SH-0042 · Saree editorial").
  final String lockedLabel;

  /// "No shoot plan" is a choice (an influencer collaboration; a marketing shoot always has its plan).
  final bool allowNone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final days = {...dates.where((d) => d.isNotEmpty)}.toList()..sort();
    final async = ref.watch(shootPlanChoicesProvider((dates: days.join(','), bookingId: bookingId)));
    final choices = async.value ?? const ShootPlanChoices();
    final plans = choices.all;
    final listed = plans.any((o) => o.id == value);
    bool special(String v) => v == kNewShootPlan || (allowNone && v == kNoShootPlan);
    // a plan picked earlier that the list no longer has (or not loaded yet) stays as itself when locked; else the default
    final current = special(value) || listed || locked ? value : (allowNone ? kNoShootPlan : kNewShootPlan);
    final items = <DropdownMenuItem<String>>[
      if (allowNone && !locked) const DropdownMenuItem(value: kNoShootPlan, child: Text('No shoot plan', overflow: TextOverflow.ellipsis)),
      if (!locked) const DropdownMenuItem(value: kNewShootPlan, child: Text('Make a new shoot plan', overflow: TextOverflow.ellipsis)),
      for (final o in plans)
        DropdownMenuItem(value: o.id, child: Text([o.label, o.shootDate].where((s) => s.isNotEmpty).join(' · '), overflow: TextOverflow.ellipsis)),
      if (!special(current) && !listed)
        DropdownMenuItem(value: current, child: Text(lockedLabel.isNotEmpty ? lockedLabel : 'This shoot plan', overflow: TextOverflow.ellipsis)),
    ];
    final there = plans.length == 1 ? 'a plan' : 'plans';
    final note = switch (current) {
      kNoShootPlan => plans.isEmpty
          ? 'No shoot plan — make one if your team films it (the plan then follows this work).'
          : 'Marketing has $there that day — pick it if your team films this, or make a new one.',
      kNewShootPlan => plans.isEmpty
          ? 'Marketing gets a draft shoot plan made from this work to finish (brief, outputs, crew).'
          : 'Marketing already has $there that day — pick it, or a new draft is made from this work.',
      _ => "Its day, time, place and artists follow this work; cancelling one cancels both.",
    };
    final canOpen = Access.of(ref.watch(authSessionProvider)).canSeeCreativeWork;
    final openId = special(current) ? null : current;
    return Column(
      key: Key('${keyPrefix}_shoot_plan'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<String>(
          // rebuilt when the plans arrive or the choice moves (initialValue is read once)
          key: ValueKey('${keyPrefix}_shoot_plan_field_${current}_${plans.length}'),
          initialValue: current,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: 'Shoot plan',
            isDense: true,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            prefixIcon: const Icon(Icons.videocam_outlined, size: 20),
          ),
          items: items,
          onChanged: locked || !enabled ? null : (v) => onChanged(v ?? kNewShootPlan),
        ),
        Padding(
          key: Key('${keyPrefix}_shoot_plan_note'),
          padding: const EdgeInsets.only(top: 6, left: 4),
          child: Text(note, style: TextStyle(fontSize: 12, color: crm.textSecondary)),
        ),
        if (canOpen && openId != null && !locked)
          TextButton.icon(
            key: Key('${keyPrefix}_shoot_plan_open'),
            onPressed: () => context.push(shootPlanLink(openId)),
            icon: const Icon(Icons.open_in_new, size: 16),
            label: const Text('Open shoot plan'),
          ),
      ],
    );
  }
}
