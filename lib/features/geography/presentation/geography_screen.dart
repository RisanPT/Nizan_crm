import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/geography/data/geography_models.dart';
import 'package:nizan_crm/features/geography/presentation/geo_dialogs.dart';
import 'package:nizan_crm/features/geography/presentation/geo_node_pane.dart';
import 'package:nizan_crm/features/geography/presentation/geo_widgets.dart';
import 'package:nizan_crm/features/geography/services/geography_service.dart';

/// GEOGRAPHY (2026-12-02) — Zone › State › Region › District › Pincode in one place. On a wide screen the tree sits on the left and the
/// place picked on the right; on a phone each level opens the next. One search box finds a pincode, a post office or a place; "Things
/// to fix" lists what breaks prices, leads or the artist allocation. Admin, managers and the Services permission (the server checks).
class GeographyScreen extends ConsumerStatefulWidget {
  const GeographyScreen({super.key});

  @override
  ConsumerState<GeographyScreen> createState() => _GeographyScreenState();
}

const _problemsId = '_problems';

class _GeographyScreenState extends ConsumerState<GeographyScreen> {
  String _period = 'fy';

  /// '' = the overview, [_problemsId] = things to fix, else a place's id.
  String _sel = '';

  /// A district opened from a pincode search hit: its list starts searching this.
  String _pinQuery = '';
  final _search = TextEditingController();
  String _q = '';
  Timer? _debounce;
  final Set<String> _collapsed = {};
  final Set<String> _openProblems = {};

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _open(String id, {String pinQuery = ''}) => setState(() {
        _sel = id;
        _pinQuery = pinQuery;
      });

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _q = v.trim());
    });
  }

  void _clearSearch() {
    _debounce?.cancel();
    _search.clear();
    setState(() => _q = '');
  }

  void _openHit(GeoSearchHit h) {
    final id = h.kind == 'pincode' ? (h.path?.districtId ?? '') : h.id;
    if (id.isEmpty) return;
    _clearSearch();
    _open(id, pinQuery: h.kind == 'pincode' ? h.code : '');
  }

  Future<void> _addToList(String code, GeoSuggest s) async {
    try {
      final (added, _) = await ref.read(geographyServiceProvider).addPincodes([(code: code, districtId: s.districtId)]);
      refreshGeography(ref);
      if (mounted) showSuccessSnackBar(context, added > 0 ? '$code added to ${s.districtName}' : '$code is already in the list');
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    }
  }

  Future<void> _moveTo(String id, String code, GeoSuggest s) async {
    try {
      await ref.read(geographyServiceProvider).movePincodes([id], s.districtId);
      refreshGeography(ref);
      if (mounted) showSuccessSnackBar(context, '$code moved to ${s.districtName}');
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final treeAsync = ref.watch(geoTreeProvider(_period));
    return Scaffold(
      backgroundColor: crm.background,
      body: treeAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorView(error: e, onRetry: () => refreshGeography(ref)),
        data: (tree) => LayoutBuilder(builder: (context, c) {
          final wide = c.maxWidth >= 1000;
          final problems = ref.watch(geoProblemsProvider).value;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 8), child: _header(crm, tree, wide: c.maxWidth >= 760)),
            Expanded(
              child: wide
                  ? Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      SizedBox(width: 300, child: _treePanel(crm, tree, problems)),
                      VerticalDivider(width: 1, color: crm.border),
                      Expanded(child: _details(crm, tree, problems, wide)),
                    ])
                  : _details(crm, tree, problems, wide),
            ),
          ]);
        }),
      ),
    );
  }

  // ── header + search ───────────────────────────────────────────────────────────

  Widget _header(CrmTheme crm, GeoTree tree, {required bool wide}) {
    final title = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Geography', style: TextStyle(fontSize: wide ? 28 : 22, fontWeight: FontWeight.w800, color: crm.textPrimary)),
      // (a phone keeps the header short: the list below has the room)
      if (wide) Text('Zones › States › Regions › Districts › Pincodes — where every booking, price and artist team is placed.', style: TextStyle(fontSize: 13, color: crm.textSecondary)),
    ]);
    final actions = Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
      SegmentedButton<String>(
        key: const Key('geo_period'),
        showSelectedIcon: false,
        style: const ButtonStyle(visualDensity: VisualDensity.compact),
        segments: const [
          ButtonSegment(value: 'fy', label: Text('This FY')),
          ButtonSegment(value: '12m', label: Text('12 months')),
          ButtonSegment(value: 'all', label: Text('All time')),
        ],
        selected: {_period},
        onSelectionChanged: (s) => setState(() => _period = s.first),
      ),
      if (wide)
        FilledButton.icon(
          key: const Key('geo_add_zone'),
          style: FilledButton.styleFrom(backgroundColor: crm.primary),
          onPressed: () => showGeoLevelDialog(context, level: GeoLevel.zone, tree: tree),
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('Add zone'),
        )
      else
        IconButton.filled(
          key: const Key('geo_add_zone'),
          tooltip: 'Add zone',
          style: IconButton.styleFrom(backgroundColor: crm.primary),
          onPressed: () => showGeoLevelDialog(context, level: GeoLevel.zone, tree: tree),
          icon: const Icon(Icons.add_rounded),
        ),
    ]);
    final search = TextField(
      key: const Key('geo_search'),
      controller: _search,
      onChanged: _onSearch,
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: crm.surface,
        prefixIcon: const Icon(Icons.search_rounded),
        hintText: 'Search a pincode, post office, district or region',
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: crm.border)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: crm.border)),
        suffixIcon: _search.text.isEmpty ? null : IconButton(key: const Key('geo_search_clear'), icon: const Icon(Icons.close_rounded), onPressed: _clearSearch),
      ),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (wide) Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: title), actions]) else ...[title, const SizedBox(height: 8), actions],
      SizedBox(height: wide ? 12 : 8),
      search,
    ]);
  }

  // ── the tree (wide screens) ───────────────────────────────────────────────────

  Widget _treePanel(CrmTheme crm, GeoTree tree, GeoProblems? problems) {
    Widget row({required Key key, required int depth, required String label, required bool selected, required VoidCallback onTap, IconData? icon, Widget? trailing, bool? expanded, VoidCallback? onToggle, bool dim = false}) {
      return Material(
        color: selected ? crm.primary.withValues(alpha: 0.10) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.fromLTRB(4 + depth * 14.0, 6, 8, 6),
            child: Row(children: [
              SizedBox(
                width: 24,
                child: expanded == null
                    ? null
                    : InkWell(onTap: onToggle, child: Icon(expanded ? Icons.expand_more_rounded : Icons.chevron_right_rounded, size: 18, color: crm.textSecondary)),
              ),
              if (icon != null) ...[Icon(icon, size: 16, color: selected ? crm.primary : crm.textSecondary), const SizedBox(width: 6)],
              Expanded(
                child: Text(label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13.5, fontWeight: selected ? FontWeight.w800 : FontWeight.w600, color: dim ? crm.textSecondary : (selected ? crm.primary : crm.textPrimary))),
              ),
              ?trailing,
            ]),
          ),
        ),
      );
    }

    Widget count(int n, {Color? color}) => Text(geoNum(n), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color ?? crm.textSecondary));

    List<Widget> nodeRows(GeoNode n, int depth) {
      final open = !_collapsed.contains(n.id);
      final hasKids = n.children.isNotEmpty;
      final noTeam = n.level == GeoLevel.region && n.teams.isEmpty && n.counts.pincodes > 0;
      return [
        row(
          key: Key('geo_tree_${n.id}'),
          depth: depth,
          label: n.name,
          icon: geoIcon(n.level.name),
          selected: _sel == n.id,
          dim: !n.isActive,
          onTap: () {
            _clearSearch();
            _open(n.id);
          },
          expanded: hasKids ? open : null,
          onToggle: () => setState(() => open ? _collapsed.add(n.id) : _collapsed.remove(n.id)),
          trailing: noTeam ? Icon(Icons.warning_amber_rounded, size: 16, color: crm.warning) : count(n.counts.pincodes),
        ),
        if (hasKids && open) for (final k in n.children) ...nodeRows(k, depth + 1),
      ];
    }

    final fix = problems?.problems.length ?? 0;
    return ListView(padding: const EdgeInsets.fromLTRB(8, 4, 8, 24), children: [
      row(
        key: const Key('geo_nav_overview'),
        depth: 0,
        label: 'Overview',
        icon: Icons.dashboard_outlined,
        selected: _sel.isEmpty && _q.isEmpty,
        onTap: () {
          _clearSearch();
          _open('');
        },
      ),
      row(
        key: const Key('geo_nav_problems'),
        depth: 0,
        label: 'Things to fix',
        icon: Icons.build_circle_outlined,
        selected: _sel == _problemsId && _q.isEmpty,
        onTap: () {
          _clearSearch();
          _open(_problemsId);
        },
        trailing: fix == 0 ? null : GeoChip('$fix', color: crm.warning),
      ),
      Divider(color: crm.border),
      for (final z in tree.zones) ...nodeRows(z, 0),
      if (tree.unplaced.isNotEmpty) ...[
        Padding(padding: const EdgeInsets.fromLTRB(8, 12, 8, 4), child: Text('NOT PLACED', style: TextStyle(fontSize: 11, letterSpacing: 0.8, fontWeight: FontWeight.w800, color: crm.warning))),
        for (final u in tree.unplaced) ...nodeRows(u, 0),
      ],
    ]);
  }

  // ── the right side ────────────────────────────────────────────────────────────

  Widget _details(CrmTheme crm, GeoTree tree, GeoProblems? problems, bool wide) {
    if (_q.isNotEmpty) return _searchResults(crm);
    if (_sel == _problemsId) return _problemsPane(crm, tree);
    final node = _sel.isEmpty ? null : tree.node(_sel);
    if (node == null) return _overview(crm, tree, problems, wide);
    return GeoNodePane(key: ValueKey('node-${node.id}'), tree: tree, node: node, onOpen: (id) => _open(id), wide: wide, pinQuery: _pinQuery);
  }

  Widget _overview(CrmTheme crm, GeoTree tree, GeoProblems? problems, bool wide) {
    final t = tree.totals;
    final severity = {'high': crm.destructive, 'medium': crm.warning, 'low': crm.textSecondary};
    return ListView(key: const Key('geo_overview'), padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
      Wrap(spacing: 10, runSpacing: 10, children: [
        GeoStat(icon: Icons.pin_drop_outlined, label: 'Pincodes', value: geoNum(t.pincodes), note: t.activePincodes == t.pincodes ? 'all active' : '${geoNum(t.activePincodes)} active', color: crm.destructive),
        GeoStat(icon: Icons.location_city_rounded, label: 'Districts', value: geoNum(t.districts), color: crm.warning),
        GeoStat(icon: Icons.map_outlined, label: 'Regions', value: geoNum(t.regions), color: crm.success),
        GeoStat(icon: Icons.flag_outlined, label: 'States · zones', value: '${t.states} · ${t.zones}'),
        GeoStat(icon: Icons.groups_outlined, label: 'Artist teams', value: geoNum(t.teams), note: t.teamsWithoutRegion == 0 ? 'all have a region' : '${t.teamsWithoutRegion} without a region', color: crm.accent),
        GeoStat(icon: Icons.event_available_outlined, label: 'Bookings', value: geoNum(t.bookings), note: tree.periodShort, color: crm.success),
        GeoStat(icon: Icons.person_search_outlined, label: 'Leads', value: geoNum(t.leads), note: tree.periodShort, color: crm.accent),
      ]),
      if (t.unplacedBookings > 0 || t.unplacedLeads > 0)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            '${[if (t.unplacedBookings > 0) '${geoNum(t.unplacedBookings)} bookings', if (t.unplacedLeads > 0) '${geoNum(t.unplacedLeads)} leads'].join(' and ')} have no pincode or district we know, so they aren\'t counted under any place.',
            style: TextStyle(fontSize: 12, color: crm.textSecondary),
          ),
        ),
      const SizedBox(height: 16),
      GeoCard(
        key: const Key('geo_fix_card'),
        accent: problems == null || problems.problems.isEmpty ? crm.success : crm.warning,
        child: problems == null
            ? Text('Checking for things to fix…', style: TextStyle(color: crm.textSecondary))
            : problems.problems.isEmpty
                ? Row(children: [Icon(Icons.check_circle_rounded, color: crm.success), const SizedBox(width: 8), Text('Nothing to fix', style: TextStyle(fontWeight: FontWeight.w800, color: crm.textPrimary))])
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text('Things to fix (${problems.problems.length})', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: crm.textPrimary))),
                      TextButton(key: const Key('geo_fix_open'), onPressed: () => _open(_problemsId), child: const Text('See all')),
                    ]),
                    for (final p in problems.problems.take(4))
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(children: [
                          Icon(Icons.circle, size: 9, color: severity[p.severity] ?? crm.textSecondary),
                          const SizedBox(width: 8),
                          Expanded(child: Text(p.title, style: TextStyle(color: crm.textPrimary))),
                          Text(geoNum(p.count), style: TextStyle(fontWeight: FontWeight.w800, color: crm.textPrimary)),
                        ]),
                      ),
                  ]),
      ),
      GeoSectionTitle('Zones (${tree.zones.length})'),
      GeoChildRows(nodes: tree.zones, onOpen: (id) => _open(id), wide: wide),
      if (tree.unplaced.isNotEmpty) ...[
        GeoSectionTitle('Not placed (${tree.unplaced.length}) — edit each to put it under its parent'),
        GeoChildRows(nodes: tree.unplaced, onOpen: (id) => _open(id), wide: wide),
      ],
    ]);
  }

  Widget _searchResults(CrmTheme crm) {
    final async = ref.watch(geoSearchProvider(_q));
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(geoSearchProvider(_q))),
      data: (hits) => ListView(key: const Key('geo_results'), padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
        Text(hits.isEmpty ? 'Nothing found for “$_q”.' : '${hits.length} found for “$_q”', style: TextStyle(fontWeight: FontWeight.w700, color: crm.textSecondary)),
        const SizedBox(height: 8),
        for (final h in hits)
          GeoCard(
            key: Key('geo_hit_${h.code.isNotEmpty ? h.code : h.id}'),
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: Icon(geoIcon(h.kind), color: h.inList ? crm.primary : crm.textSecondary),
              title: Text(h.title, style: TextStyle(fontWeight: FontWeight.w700, color: crm.textPrimary)),
              subtitle: Text(h.subtitle, style: TextStyle(color: h.inList ? crm.textSecondary : crm.warning)),
              onTap: h.inList ? () => _openHit(h) : null,
              trailing: h.inList
                  ? Row(mainAxisSize: MainAxisSize.min, children: [if (h.status == 'inactive') const GeoChip('Inactive'), Icon(Icons.chevron_right_rounded, color: crm.textSecondary)])
                  : h.suggest == null
                      ? const GeoChip('Not in our list')
                      : FilledButton.tonal(key: Key('geo_hit_add_${h.code}'), onPressed: () => _addToList(h.code, h.suggest!), child: Text('Add to ${h.suggest!.districtName}')),
            ),
          ),
      ]),
    );
  }

  Widget _problemsPane(CrmTheme crm, GeoTree tree) {
    final async = ref.watch(geoProblemsProvider);
    final severity = {'high': crm.destructive, 'medium': crm.warning, 'low': crm.textSecondary};
    final severityName = {'high': 'Fix first', 'medium': 'Should fix', 'low': 'Tidy up'};
    return async.when(
      skipLoadingOnRefresh: true,
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(geoProblemsProvider)),
      data: (all) => ListView(key: const Key('geo_problems'), padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
        GeoBreadcrumb(trail: const [], onOpen: (id) => _open(id), last: 'Things to fix'),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: Text('Things to fix', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: crm.textPrimary))),
          IconButton(tooltip: 'Check again', onPressed: () => ref.invalidate(geoProblemsProvider), icon: const Icon(Icons.refresh_rounded)),
        ]),
        Text('What makes prices, lead areas or the artist allocation go wrong, most serious first.', style: TextStyle(fontSize: 13, color: crm.textSecondary)),
        const SizedBox(height: 12),
        if (all.problems.isEmpty)
          GeoCard(accent: crm.success, child: Text('Nothing to fix — every district has a region, every region a team, and the pincodes match India Post.', style: TextStyle(color: crm.textPrimary))),
        for (final p in all.problems) _problemCard(crm, p, severity[p.severity] ?? crm.textSecondary, severityName[p.severity] ?? ''),
      ]),
    );
  }

  Widget _problemCard(CrmTheme crm, GeoProblem p, Color color, String sevLabel) {
    final open = _openProblems.contains(p.key);
    final shown = open ? p.items : p.items.take(6).toList();
    final addable = p.key == 'used_pincode_missing' ? [for (final i in p.items) if (i.suggest != null) i] : const <GeoProblemItem>[];
    // a pincode whose district was deleted: India Post's district is always the right home (nothing else to weigh up)
    final movable = p.key == 'pincode_no_district' ? [for (final i in p.items) if (i.suggest != null && i.id.isNotEmpty) i] : const <GeoProblemItem>[];
    return GeoCard(
      key: Key('geo_problem_${p.key}'),
      accent: color,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(p.title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: crm.textPrimary)),
          GeoChip(geoNum(p.count), color: color),
          GeoChip(sevLabel, color: color),
        ]),
        const SizedBox(height: 4),
        Text(p.detail, style: TextStyle(fontSize: 13, color: crm.textSecondary)),
        if (addable.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: FilledButton.tonalIcon(
              key: const Key('geo_fix_add_all'),
              onPressed: () async {
                final yes = await confirmGeo(context, title: 'Add ${addable.length} pincodes?', message: 'Each goes under the district India Post gives it. You can move any of them afterwards.', action: 'Add them');
                if (!yes || !mounted) return;
                try {
                  final (added, _) = await ref.read(geographyServiceProvider).addPincodes([for (final i in addable) (code: i.code, districtId: i.suggest!.districtId)]);
                  refreshGeography(ref);
                  if (mounted) showSuccessSnackBar(context, '$added pincodes added');
                } catch (e) {
                  if (mounted) showErrorSnackBar(context, e);
                }
              },
              icon: const Icon(Icons.playlist_add_rounded, size: 18),
              label: Text('Add all ${addable.length} under India Post\'s district'),
            ),
          ),
        if (movable.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: FilledButton.tonalIcon(
              key: const Key('geo_fix_move_all'),
              onPressed: () async {
                final yes = await confirmGeo(context, title: 'Move ${movable.length} pincodes?', message: 'Each goes under the district India Post gives it. You can move any of them afterwards.', action: 'Move them');
                if (!yes || !mounted) return;
                try {
                  // one call per district
                  final byDistrict = <String, List<String>>{};
                  for (final i in movable) {
                    byDistrict.putIfAbsent(i.suggest!.districtId, () => []).add(i.id);
                  }
                  var moved = 0;
                  for (final e in byDistrict.entries) {
                    moved += await ref.read(geographyServiceProvider).movePincodes(e.value, e.key);
                  }
                  refreshGeography(ref);
                  if (mounted) showSuccessSnackBar(context, '$moved pincodes moved');
                } catch (e) {
                  if (mounted) showErrorSnackBar(context, e);
                }
              },
              icon: const Icon(Icons.drive_file_move_outline, size: 18),
              label: Text('Move all ${movable.length} to India Post\'s district'),
            ),
          ),
        const SizedBox(height: 6),
        for (final i in shown) _problemItem(crm, p, i),
        if (p.items.length > 6)
          TextButton(
            onPressed: () => setState(() => open ? _openProblems.remove(p.key) : _openProblems.add(p.key)),
            child: Text(open ? 'Show fewer' : 'Show all ${p.items.length}${p.count > p.items.length ? ' (of ${geoNum(p.count)})' : ''}'),
          ),
      ]),
    );
  }

  Widget _problemItem(CrmTheme crm, GeoProblem p, GeoProblemItem i) {
    final level = GeoLevel.of(i.kind);
    final openId = level != null ? i.id : (i.path?.districtId ?? '');
    final actions = <Widget>[
      if (p.key == 'used_pincode_missing' && i.suggest != null)
        FilledButton.tonal(key: Key('geo_fix_add_${i.code}'), onPressed: () => _addToList(i.code, i.suggest!), child: Text('Add to ${i.suggest!.districtName}')),
      if ((p.key == 'pincode_other_district' || p.key == 'pincode_no_district') && i.suggest != null && i.id.isNotEmpty)
        FilledButton.tonal(key: Key('geo_fix_move_${i.code}'), onPressed: () => _moveTo(i.id, i.code, i.suggest!), child: Text('Move to ${i.suggest!.districtName}')),
      if (i.kind == 'team') OutlinedButton(onPressed: () => context.go('/artist-management'), child: const Text('Artist Management')),
      if (openId.isNotEmpty) TextButton(key: Key('geo_fix_open_${i.code.isNotEmpty ? i.code : i.id}'), onPressed: () => _open(openId, pinQuery: i.kind == 'pincode' ? i.code : ''), child: const Text('Open')),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 220, maxWidth: 520),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(i.label, style: TextStyle(fontWeight: FontWeight.w700, color: crm.textPrimary)),
            if (i.detail.isNotEmpty) Text(i.detail, style: TextStyle(fontSize: 12, color: crm.textSecondary)),
          ]),
        ),
        ...actions,
      ]),
    );
  }
}
