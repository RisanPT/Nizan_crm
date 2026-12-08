import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/geography/data/geography_models.dart';
import 'package:nizan_crm/features/geography/presentation/geo_dialogs.dart';
import 'package:nizan_crm/features/geography/presentation/geo_widgets.dart';
import 'package:nizan_crm/features/geography/services/geography_service.dart';

/// One zone, state, region or district: its numbers, its artist teams, and the places (or, for a district, the pincodes) under it.
class GeoNodePane extends ConsumerWidget {
  const GeoNodePane({super.key, required this.tree, required this.node, required this.onOpen, required this.wide, this.pinQuery = ''});
  final GeoTree tree;
  final GeoNode node;
  final ValueChanged<String> onOpen;
  final bool wide;

  /// A district: open its pincode list searching this (from a search hit).
  final String pinQuery;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final trail = tree.trail(node.id);
    final parent = tree.parentOf(node.id);
    final c = node.counts;
    final child = node.level.child;
    final where = parent == null ? 'Not under any ${node.level.parent?.label.toLowerCase() ?? 'place'} — edit it to place it' : 'in ${trail.reversed.skip(1).map((n) => n.name).join(' · ')}';

    final title = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text(node.name, key: const Key('geo_node_title'), style: TextStyle(fontSize: wide ? 26 : 22, fontWeight: FontWeight.w800, color: crm.textPrimary)),
        if (!node.isActive) const GeoChip('Inactive'),
      ]),
      Text('${node.level.label} $where', style: TextStyle(fontSize: 13, color: parent == null && node.level != GeoLevel.zone ? crm.warning : crm.textSecondary)),
    ]);
    final actions = Wrap(spacing: 8, runSpacing: 8, children: [
      OutlinedButton.icon(
        key: const Key('geo_edit'),
        onPressed: () => showGeoLevelDialog(context, level: node.level, tree: tree, node: node),
        icon: const Icon(Icons.edit_outlined, size: 18),
        label: const Text('Edit'),
      ),
      OutlinedButton.icon(
        key: const Key('geo_delete'),
        style: OutlinedButton.styleFrom(foregroundColor: crm.destructive),
        onPressed: () async {
          final gone = await deleteGeoNode(context, ref, node);
          if (gone) onOpen(parent?.id ?? '');
        },
        icon: const Icon(Icons.delete_outline_rounded, size: 18),
        label: const Text('Delete'),
      ),
      if (child != null)
        FilledButton.icon(
          key: const Key('geo_add_child'),
          style: FilledButton.styleFrom(backgroundColor: crm.primary),
          onPressed: () => showGeoLevelDialog(context, level: child, tree: tree, parentId: node.id),
          icon: const Icon(Icons.add_rounded, size: 18),
          label: Text('Add ${child.label.toLowerCase()}'),
        ),
    ]);

    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
      GeoBreadcrumb(trail: trail, onOpen: onOpen),
      const SizedBox(height: 8),
      if (wide) Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: title), actions]) else ...[title, const SizedBox(height: 10), actions],
      const SizedBox(height: 14),
      Wrap(spacing: 10, runSpacing: 10, children: [
        GeoStat(icon: Icons.pin_drop_outlined, label: 'Pincodes', value: geoNum(c.pincodes), note: c.activePincodes == c.pincodes ? 'all active' : '${geoNum(c.activePincodes)} active'),
        if (node.level == GeoLevel.zone) GeoStat(icon: Icons.flag_outlined, label: 'States', value: geoNum(c.states)),
        if (node.level == GeoLevel.zone || node.level == GeoLevel.state) GeoStat(icon: Icons.map_outlined, label: 'Regions', value: geoNum(c.regions)),
        if (node.level != GeoLevel.district) GeoStat(icon: Icons.location_city_rounded, label: 'Districts', value: geoNum(c.districts)),
        GeoStat(icon: Icons.event_available_outlined, label: 'Bookings', value: geoNum(c.bookings), color: crm.success),
        GeoStat(icon: Icons.person_search_outlined, label: 'Leads', value: geoNum(c.leads), color: crm.accent),
      ]),
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text('Bookings and leads: ${tree.periodLabel} — each placed by its pincode.', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
      ),
      const SizedBox(height: 12),
      if (node.level == GeoLevel.region || node.level == GeoLevel.district) _Teams(tree: tree, node: node),
      if (child != null) ...[
        GeoSectionTitle('${child.plural} in ${node.name} (${node.children.length})'),
        GeoChildRows(nodes: node.children, onOpen: onOpen, wide: wide),
      ] else
        GeoPincodeList(key: ValueKey('pins-${node.id}-$pinQuery'), tree: tree, district: node, wide: wide, initialQuery: pinQuery),
    ]);
  }
}

/// The artist teams working in a region (a district: its region's, and who prefers it).
class _Teams extends StatelessWidget {
  const _Teams({required this.tree, required this.node});
  final GeoTree tree;
  final GeoNode node;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final isRegion = node.level == GeoLevel.region;
    final regionName = isRegion ? node.name : (tree.parentOf(node.id)?.name ?? '');
    if (node.teams.isEmpty) {
      return GeoCard(
        key: const Key('geo_no_team'),
        accent: crm.warning,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(regionName.isEmpty ? 'No region, so no artist team' : 'No artist team works in $regionName', style: TextStyle(fontWeight: FontWeight.w800, color: crm.textPrimary)),
          const SizedBox(height: 4),
          Text(
            regionName.isEmpty
                ? 'Put this district under a region (Edit) so its bookings can go to that region\'s teams.'
                : 'Bookings here are never given to an artist automatically. Set the region of the teams that work here in Artist Management.',
            style: TextStyle(fontSize: 13, color: crm.textSecondary),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(onPressed: () => context.go('/artist-management'), icon: const Icon(Icons.groups_outlined, size: 18), label: const Text('Open Artist Management')),
        ]),
      );
    }
    return GeoCard(
      key: const Key('geo_teams'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(isRegion ? 'Artist teams working here (${node.teams.length})' : 'Artist teams of $regionName (${node.teams.length})', style: TextStyle(fontWeight: FontWeight.w800, color: crm.textPrimary)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final t in node.teams) GeoChip(t.lead.isEmpty || t.name.contains(t.lead) ? t.name : '${t.name} · ${t.lead}', icon: Icons.groups_outlined, color: crm.primary),
        ]),
        if (!isRegion && node.preferredBy.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('Prefer this district: ${node.preferredBy.join(', ')}', style: TextStyle(fontSize: 13, color: crm.textSecondary)),
        ],
        const SizedBox(height: 4),
        Text('New works here go to these teams first (automatic allocation stays inside the region).', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
      ]),
    );
  }
}

/// A district's pincodes with their post offices: search, filter, page, select → move / (de)activate; add, edit, delete one.
class GeoPincodeList extends ConsumerStatefulWidget {
  const GeoPincodeList({super.key, required this.tree, required this.district, required this.wide, this.initialQuery = ''});
  final GeoTree tree;
  final GeoNode district;
  final bool wide;
  final String initialQuery;

  @override
  ConsumerState<GeoPincodeList> createState() => _GeoPincodeListState();
}

class _GeoPincodeListState extends ConsumerState<GeoPincodeList> {
  late final _search = TextEditingController(text: widget.initialQuery);
  late String _q = widget.initialQuery;
  String _status = '';
  int _page = 1;
  final Set<String> _picked = {};
  Timer? _debounce;
  bool _busy = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      setState(() {
        _q = v.trim();
        _page = 1;
        _picked.clear();
      });
    });
  }

  Future<void> _run(Future<String> Function() action) async {
    setState(() => _busy = true);
    try {
      final done = await action();
      refreshGeography(ref);
      if (mounted) {
        setState(_picked.clear);
        if (done.isNotEmpty) showSuccessSnackBar(context, done);
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _move(List<String> ids) async {
    final to = await pickGeoDistrict(context, tree: widget.tree, title: ids.length == 1 ? 'Move the pincode to' : 'Move ${ids.length} pincodes to', exceptId: widget.district.id);
    if (to == null || !mounted) return;
    final name = widget.tree.node(to)?.name ?? 'the district';
    await _run(() async => '${await ref.read(geographyServiceProvider).movePincodes(ids, to)} moved to $name');
  }

  Future<void> _setStatus(List<String> ids, String status) =>
      _run(() async => '${await ref.read(geographyServiceProvider).setPincodeStatus(ids, status)} made $status');

  Future<void> _delete(GeoPincodeRow row) async {
    final yes = await confirmGeo(
      context,
      title: 'Delete ${row.code}?',
      message: 'It comes off the list: bookings keep their pincode, but new ones with it no longer get their district on their own. Making it inactive is usually better.',
      action: 'Delete',
      danger: true,
    );
    if (!yes) return;
    await _run(() async {
      await ref.read(geographyServiceProvider).deletePincode(row.id);
      return '${row.code} deleted';
    });
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final key = (districtId: widget.district.id, q: _q, status: _status, page: _page);
    final async = ref.watch(geoPincodesProvider(key));
    final page = async.value;

    final search = SizedBox(
      width: widget.wide ? 280 : double.infinity,
      child: TextField(
        key: const Key('geo_pin_search'),
        controller: _search,
        onChanged: _onSearch,
        decoration: InputDecoration(
          isDense: true,
          prefixIcon: const Icon(Icons.search_rounded, size: 20),
          hintText: 'Pincode or post office',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          suffixIcon: _search.text.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: () {
                    _search.clear();
                    _onSearch('');
                  },
                ),
        ),
      ),
    );
    final filter = DropdownButton<String>(
      key: const Key('geo_pin_status'),
      value: _status,
      underline: const SizedBox.shrink(),
      items: const [
        DropdownMenuItem(value: '', child: Text('All')),
        DropdownMenuItem(value: 'active', child: Text('Active')),
        DropdownMenuItem(value: 'inactive', child: Text('Inactive')),
      ],
      onChanged: (v) => setState(() {
        _status = v ?? '';
        _page = 1;
        _picked.clear();
      }),
    );
    final add = FilledButton.icon(
      key: const Key('geo_add_pincode'),
      style: FilledButton.styleFrom(backgroundColor: crm.primary),
      onPressed: () => showPincodeDialog(context, tree: widget.tree, districtId: widget.district.id),
      icon: const Icon(Icons.add_rounded, size: 18),
      label: const Text('Add pincode'),
    );

    final rows = page?.items ?? const <GeoPincodeRow>[];
    final allPicked = rows.isNotEmpty && rows.every((r) => _picked.contains(r.id));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      GeoSectionTitle('Pincodes in ${widget.district.name} (${geoNum(widget.district.counts.pincodes)})'),
      Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [search, filter, add]),
      const SizedBox(height: 10),
      if (_picked.isNotEmpty)
        Container(
          key: const Key('geo_bulk_bar'),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(color: crm.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12)),
          child: Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text('${_picked.length} selected', style: TextStyle(fontWeight: FontWeight.w800, color: crm.textPrimary)),
            TextButton.icon(key: const Key('geo_bulk_move'), onPressed: _busy ? null : () => _move(_picked.toList()), icon: const Icon(Icons.drive_file_move_outline, size: 18), label: const Text('Move to…')),
            TextButton(key: const Key('geo_bulk_inactive'), onPressed: _busy ? null : () => _setStatus(_picked.toList(), 'inactive'), child: const Text('Make inactive')),
            TextButton(key: const Key('geo_bulk_active'), onPressed: _busy ? null : () => _setStatus(_picked.toList(), 'active'), child: const Text('Make active')),
            TextButton(onPressed: () => setState(_picked.clear), child: const Text('Clear')),
          ]),
        ),
      GeoCard(
        padding: EdgeInsets.zero,
        child: async.when(
          skipLoadingOnReload: true,
          loading: () => const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
          error: (e, _) => AppErrorView(error: e, compact: true, onRetry: () => ref.invalidate(geoPincodesProvider(key))),
          data: (p) => p.items.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(_q.isEmpty && _status.isEmpty ? 'No pincodes in ${widget.district.name} yet.' : 'No pincode matches.', textAlign: TextAlign.center, style: TextStyle(color: crm.textSecondary)),
                )
              : Column(children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 4, 16, 4),
                    child: Row(children: [
                      Checkbox(
                        key: const Key('geo_pin_check_all'),
                        value: allPicked,
                        onChanged: (v) => setState(() => v == true ? _picked.addAll(rows.map((r) => r.id)) : _picked.removeAll(rows.map((r) => r.id))),
                      ),
                      Expanded(child: Text('Pincode · its post office, and the places it also covers', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: crm.textSecondary))),
                    ]),
                  ),
                  for (final r in p.items) ...[
                    Divider(height: 1, color: crm.border),
                    _row(crm, r),
                  ],
                  Divider(height: 1, color: crm.border),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    child: Row(children: [
                      Expanded(
                        child: Text(
                          '${geoNum((p.page - 1) * p.limit + 1)}–${geoNum((p.page - 1) * p.limit + p.items.length)} of ${geoNum(p.total)}',
                          key: const Key('geo_pin_range'),
                          style: TextStyle(fontSize: 12, color: crm.textSecondary),
                        ),
                      ),
                      IconButton(key: const Key('geo_pin_prev'), tooltip: 'Previous', onPressed: p.page > 1 ? () => setState(() => _page = p.page - 1) : null, icon: const Icon(Icons.chevron_left_rounded)),
                      IconButton(key: const Key('geo_pin_next'), tooltip: 'Next', onPressed: p.page < p.totalPages ? () => setState(() => _page = p.page + 1) : null, icon: const Icon(Icons.chevron_right_rounded)),
                    ]),
                  ),
                ]),
        ),
      ),
    ]);
  }

  Widget _row(CrmTheme crm, GeoPincodeRow r) {
    final others = r.otherOffices;
    return Padding(
      key: Key('geo_pin_row_${r.code}'),
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
      child: Row(children: [
        Checkbox(key: Key('geo_pin_check_${r.code}'), value: _picked.contains(r.id), onChanged: (v) => setState(() => v == true ? _picked.add(r.id) : _picked.remove(r.id))),
        SizedBox(width: 72, child: Text(r.code, style: TextStyle(fontWeight: FontWeight.w800, color: r.isActive ? crm.textPrimary : crm.textSecondary, fontFeatures: const [FontFeature.tabularFigures()]))),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.area.isEmpty ? '—' : r.area, style: TextStyle(fontWeight: FontWeight.w600, color: r.isActive ? crm.textPrimary : crm.textSecondary)),
            if (others.isNotEmpty)
              // one pincode = one post office and the villages its branch offices serve
              Text('Also covers: ${others.take(4).join(', ')}${others.length > 4 ? ' +${others.length - 4} more' : ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: crm.textSecondary)),
          ]),
        ),
        if (!r.isActive) const Padding(padding: EdgeInsets.only(right: 4), child: GeoChip('Inactive')),
        PopupMenuButton<String>(
          key: Key('geo_pin_menu_${r.code}'),
          tooltip: 'More',
          onSelected: (v) => switch (v) {
            'edit' => showPincodeDialog(context, tree: widget.tree, districtId: widget.district.id, row: r),
            'move' => _move([r.id]),
            'status' => _setStatus([r.id], r.isActive ? 'inactive' : 'active'),
            _ => _delete(r),
          },
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'edit', child: Text('Edit')),
            const PopupMenuItem(value: 'move', child: Text('Move to another district')),
            PopupMenuItem(value: 'status', child: Text(r.isActive ? 'Make inactive' : 'Make active')),
            const PopupMenuItem(value: 'delete', child: Text('Delete')),
          ],
        ),
      ]),
    );
  }
}
