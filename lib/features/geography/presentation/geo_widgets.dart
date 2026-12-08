import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/geography/data/geography_models.dart';

final _num = NumberFormat.decimalPattern('en_IN');

/// 1441 → "1,441".
String geoNum(int n) => _num.format(n);

IconData geoIcon(String kind) => switch (kind) {
      'zone' => Icons.public_rounded,
      'state' => Icons.flag_outlined,
      'region' => Icons.map_outlined,
      'district' => Icons.location_city_rounded,
      'team' => Icons.groups_outlined,
      _ => Icons.pin_drop_outlined,
    };

/// A white card with the screen's border.
class GeoCard extends StatelessWidget {
  const GeoCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.accent});
  final Widget child;
  final EdgeInsets padding;

  /// A coloured strip on the left (things to fix).
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: crm.border)),
      clipBehavior: Clip.antiAlias,
      // its own surface, so list tiles and ink inside show their ripple
      child: Material(
        type: MaterialType.transparency,
        child: accent == null
            ? Padding(padding: padding, child: child)
            : IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Container(width: 4, color: accent),
                  Expanded(child: Padding(padding: padding, child: child)),
                ]),
              ),
      ),
    );
  }
}

/// A number with its label: "1,441 / Pincodes".
class GeoStat extends StatelessWidget {
  const GeoStat({super.key, required this.label, required this.value, this.note = '', this.icon, this.color});
  final String label, value, note;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final c = color ?? crm.primary;
    return Container(
      constraints: const BoxConstraints(minWidth: 150, maxWidth: 240),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: crm.border)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: c.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 18, color: c),
          ),
          const SizedBox(width: 10),
        ],
        Flexible(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: crm.textPrimary)),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: crm.textSecondary, fontWeight: FontWeight.w600)),
            if (note.isNotEmpty) Text(note, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: crm.textSecondary)),
          ]),
        ),
      ]),
    );
  }
}

/// A small rounded label.
class GeoChip extends StatelessWidget {
  const GeoChip(this.text, {super.key, this.color, this.icon});
  final String text;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final c = color ?? crm.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 13, color: c), const SizedBox(width: 4)],
        Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color == null ? crm.textPrimary : c)),
      ]),
    );
  }
}

/// A section title with an optional action on the right.
class GeoSectionTitle extends StatelessWidget {
  const GeoSectionTitle(this.title, {super.key, this.action});
  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Row(children: [
        Expanded(child: Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: crm.textPrimary))),
        ?action,
      ]),
    );
  }
}

/// Overview › South Zone › Kerala › Kerala North — each step opens that place.
class GeoBreadcrumb extends StatelessWidget {
  const GeoBreadcrumb({super.key, required this.trail, required this.onOpen, this.last = ''});
  final List<GeoNode> trail;
  final ValueChanged<String> onOpen;

  /// A last step that isn't a place ("Things to fix").
  final String last;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    Widget step(String id, String label, {bool current = false}) => InkWell(
          key: Key('geo_crumb_${id.isEmpty ? 'overview' : id}'),
          borderRadius: BorderRadius.circular(6),
          onTap: current ? null : () => onOpen(id),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Text(label, style: TextStyle(fontSize: 13, fontWeight: current ? FontWeight.w800 : FontWeight.w600, color: current ? crm.textPrimary : crm.primary)),
          ),
        );
    final steps = <Widget>[step('', 'Overview', current: trail.isEmpty && last.isEmpty)];
    for (final (i, n) in trail.indexed) {
      steps.add(Icon(Icons.chevron_right_rounded, size: 16, color: crm.textSecondary));
      steps.add(step(n.id, n.name, current: last.isEmpty && i == trail.length - 1));
    }
    if (last.isNotEmpty) {
      steps.add(Icon(Icons.chevron_right_rounded, size: 16, color: crm.textSecondary));
      steps.add(step('_', last, current: true));
    }
    return Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: steps);
  }
}

/// The places under a place, as rows: name, pincodes, bookings, leads (and teams for regions). Tap to open.
class GeoChildRows extends StatelessWidget {
  const GeoChildRows({super.key, required this.nodes, required this.onOpen, required this.wide});
  final List<GeoNode> nodes;
  final ValueChanged<String> onOpen;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    if (nodes.isEmpty) {
      return Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text('Nothing here yet.', style: TextStyle(color: crm.textSecondary)));
    }
    final showTeams = nodes.first.level == GeoLevel.region;
    final head = TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: crm.textSecondary);
    Widget numCell(String s, {Color? color}) => SizedBox(width: 90, child: Text(s, textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.w700, color: color ?? crm.textPrimary)));
    return GeoCard(
      padding: EdgeInsets.zero,
      child: Column(children: [
        if (wide)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: Row(children: [
              Expanded(child: Text(nodes.first.level.label, style: head)),
              SizedBox(width: 90, child: Text('Pincodes', textAlign: TextAlign.right, style: head)),
              SizedBox(width: 90, child: Text('Bookings', textAlign: TextAlign.right, style: head)),
              SizedBox(width: 90, child: Text('Leads', textAlign: TextAlign.right, style: head)),
              if (showTeams) SizedBox(width: 90, child: Text('Teams', textAlign: TextAlign.right, style: head)),
              const SizedBox(width: 28),
            ]),
          ),
        for (final (i, n) in nodes.indexed) ...[
          if (i > 0 || wide) Divider(height: 1, color: crm.border),
          InkWell(
            key: Key('geo_child_${n.id}'),
            onTap: () => onOpen(n.id),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(children: [
                Icon(geoIcon(n.level.name), size: 18, color: n.isActive ? crm.primary : crm.textSecondary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      Text(n.name, style: TextStyle(fontWeight: FontWeight.w700, color: n.isActive ? crm.textPrimary : crm.textSecondary)),
                      if (!n.isActive) const GeoChip('Inactive'),
                      if (showTeams && n.teams.isEmpty && n.counts.pincodes > 0) GeoChip('No artist team', color: crm.warning, icon: Icons.warning_amber_rounded),
                    ]),
                    if (!wide)
                      Text(
                        [
                          '${geoNum(n.counts.pincodes)} pincodes',
                          '${geoNum(n.counts.bookings)} bookings',
                          '${geoNum(n.counts.leads)} leads',
                          if (showTeams) '${n.teams.length} teams',
                        ].join(' · '),
                        style: TextStyle(fontSize: 12, color: crm.textSecondary),
                      ),
                  ]),
                ),
                if (wide) ...[
                  numCell(geoNum(n.counts.pincodes)),
                  numCell(geoNum(n.counts.bookings)),
                  numCell(geoNum(n.counts.leads)),
                  if (showTeams) numCell('${n.teams.length}', color: n.teams.isEmpty ? crm.warning : null),
                ],
                const SizedBox(width: 8),
                Icon(Icons.chevron_right_rounded, color: crm.textSecondary),
              ]),
            ),
          ),
        ],
      ]),
    );
  }
}
