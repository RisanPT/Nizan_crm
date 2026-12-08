// The Geography screen's data (backend /api/geography, services/geographyAdmin.js) — 2026-12-02.
// Zone › State › Region › District › Pincode as one tree with its numbers; search hits; things to fix; a district's pincodes.

String _s(Object? v) => v == null ? '' : v.toString();
int _i(Object? v) => v is num ? v.toInt() : int.tryParse(_s(v)) ?? 0;
List<Map<String, dynamic>> _maps(Object? v) => [for (final x in (v as List? ?? const [])) if (x is Map) x.cast<String, dynamic>()];
List<String> _strings(Object? v) => [for (final x in (v as List? ?? const [])) _s(x)];

/// The four levels above a pincode, top to bottom.
enum GeoLevel {
  zone('Zone', 'zones', ''),
  state('State', 'states', 'zoneId'),
  region('Region', 'regions', 'stateId'),
  district('District', 'districts', 'regionId');

  const GeoLevel(this.label, this.path, this.parentKey);
  final String label;

  /// The API path (/api/zones …).
  final String path;

  /// The field the server reads the parent from when saving (a district's is its region).
  final String parentKey;

  GeoLevel? get parent => index == 0 ? null : GeoLevel.values[index - 1];
  GeoLevel? get child => index == GeoLevel.values.length - 1 ? null : GeoLevel.values[index + 1];
  String get plural => switch (this) { zone => 'Zones', state => 'States', region => 'Regions', district => 'Districts' };

  static GeoLevel? of(String s) => switch (s) { 'zone' => zone, 'state' => state, 'region' => region, 'district' => district, _ => null };
}

class GeoCounts {
  const GeoCounts({this.pincodes = 0, this.activePincodes = 0, this.bookings = 0, this.leads = 0, this.states = 0, this.regions = 0, this.districts = 0});
  final int pincodes, activePincodes, bookings, leads, states, regions, districts;

  factory GeoCounts.fromJson(Map<String, dynamic> j) => GeoCounts(
        pincodes: _i(j['pincodes']),
        activePincodes: _i(j['activePincodes']),
        bookings: _i(j['bookings']),
        leads: _i(j['leads']),
        states: _i(j['states']),
        regions: _i(j['regions']),
        districts: _i(j['districts']),
      );
}

/// An artist team working in a region: "Team Irfana" led by Irfana.
class GeoTeamRef {
  const GeoTeamRef({required this.id, required this.name, this.lead = ''});
  final String id, name, lead;
  factory GeoTeamRef.fromJson(Map<String, dynamic> j) => GeoTeamRef(id: _s(j['id']), name: _s(j['name']), lead: _s(j['lead']));
}

/// One place in the tree — a zone, state, region or district — with its children and numbers.
class GeoNode {
  const GeoNode({
    required this.level,
    required this.id,
    required this.name,
    this.status = 'active',
    this.parentId = '',
    this.counts = const GeoCounts(),
    this.children = const [],
    this.teams = const [],
    this.preferredBy = const [],
  });

  final GeoLevel level;
  final String id, name, status, parentId;
  final GeoCounts counts;
  final List<GeoNode> children;

  /// The artist teams of the region (for a district: of its region).
  final List<GeoTeamRef> teams;

  /// A district: the teams that list it as a preferred place.
  final List<String> preferredBy;

  bool get isActive => status != 'inactive';

  static GeoNode parse(GeoLevel level, Map<String, dynamic> j) {
    final childKey = switch (level) { GeoLevel.zone => 'states', GeoLevel.state => 'regions', GeoLevel.region => 'districts', GeoLevel.district => '' };
    final parentKey = switch (level) { GeoLevel.zone => '', GeoLevel.state => 'zoneId', GeoLevel.region => 'stateId', GeoLevel.district => 'regionId' };
    return GeoNode(
      level: level,
      id: _s(j['id']),
      name: _s(j['name']),
      status: _s(j['status']).isEmpty ? 'active' : _s(j['status']),
      parentId: parentKey.isEmpty ? '' : _s(j[parentKey]),
      counts: GeoCounts.fromJson((j['counts'] as Map? ?? const {}).cast<String, dynamic>()),
      children: childKey.isEmpty ? const [] : [for (final c in _maps(j[childKey])) GeoNode.parse(level.child!, c)],
      teams: [for (final t in _maps(j['teams'])) GeoTeamRef.fromJson(t)],
      preferredBy: _strings(j['preferredBy']),
    );
  }
}

class GeoTotals {
  const GeoTotals({
    this.zones = 0,
    this.states = 0,
    this.regions = 0,
    this.districts = 0,
    this.pincodes = 0,
    this.activePincodes = 0,
    this.pincodesWithoutDistrict = 0,
    this.bookings = 0,
    this.leads = 0,
    this.unplacedBookings = 0,
    this.unplacedLeads = 0,
    this.teams = 0,
    this.teamsWithoutRegion = 0,
  });
  final int zones, states, regions, districts, pincodes, activePincodes, pincodesWithoutDistrict, bookings, leads, unplacedBookings, unplacedLeads, teams, teamsWithoutRegion;

  factory GeoTotals.fromJson(Map<String, dynamic> j) => GeoTotals(
        zones: _i(j['zones']),
        states: _i(j['states']),
        regions: _i(j['regions']),
        districts: _i(j['districts']),
        pincodes: _i(j['pincodes']),
        activePincodes: _i(j['activePincodes']),
        pincodesWithoutDistrict: _i(j['pincodesWithoutDistrict']),
        bookings: _i(j['bookings']),
        leads: _i(j['leads']),
        unplacedBookings: _i(j['unplacedBookings']),
        unplacedLeads: _i(j['unplacedLeads']),
        teams: _i(j['teams']),
        teamsWithoutRegion: _i(j['teamsWithoutRegion']),
      );
}

/// The whole tree. [unplaced] — levels whose parent was deleted (shown apart, to be put somewhere).
class GeoTree {
  GeoTree({required this.periodKey, required this.periodLabel, required this.totals, required this.zones, required this.unplaced}) {
    void walk(GeoNode n, GeoNode? parent) {
      _byId[n.id] = n;
      if (parent != null) _parentOf[n.id] = parent;
      for (final c in n.children) {
        walk(c, n);
      }
    }

    for (final z in zones) {
      walk(z, null);
    }
    for (final u in unplaced) {
      walk(u, null);
    }
  }

  final String periodKey, periodLabel;

  /// "this FY" / "last 12 months" / "all time" — under a number.
  String get periodShort => switch (periodKey) { '12m' => 'last 12 months', 'all' => 'all time', _ => 'this FY' };
  final GeoTotals totals;
  final List<GeoNode> zones;
  final List<GeoNode> unplaced;
  final Map<String, GeoNode> _byId = {};
  final Map<String, GeoNode> _parentOf = {};

  GeoNode? node(String id) => _byId[id];
  GeoNode? parentOf(String id) => _parentOf[id];

  /// Top to bottom, ending with [id] itself: South Zone › Kerala › Kerala North › Kozhikkode.
  List<GeoNode> trail(String id) {
    final out = <GeoNode>[];
    var n = _byId[id];
    while (n != null) {
      out.insert(0, n);
      n = _parentOf[n.id];
    }
    return out;
  }

  /// Every place of a level (for the parent pickers), the tree's order.
  List<GeoNode> all(GeoLevel level) => [for (final n in _byId.values) if (n.level == level) n];

  factory GeoTree.fromJson(Map<String, dynamic> j) {
    final period = (j['period'] as Map? ?? const {}).cast<String, dynamic>();
    final unplaced = (j['unplaced'] as Map? ?? const {}).cast<String, dynamic>();
    return GeoTree(
      periodKey: _s(period['key']),
      periodLabel: _s(period['label']),
      totals: GeoTotals.fromJson((j['totals'] as Map? ?? const {}).cast<String, dynamic>()),
      zones: [for (final z in _maps(j['zones'])) GeoNode.parse(GeoLevel.zone, z)],
      unplaced: [
        for (final s in _maps(unplaced['states'])) GeoNode.parse(GeoLevel.state, s),
        for (final r in _maps(unplaced['regions'])) GeoNode.parse(GeoLevel.region, r),
        for (final d in _maps(unplaced['districts'])) GeoNode.parse(GeoLevel.district, d),
      ],
    );
  }
}

/// Where a search hit or a thing to fix sits.
class GeoPath {
  const GeoPath({this.districtId = '', this.regionId = '', this.stateId = '', this.zoneId = ''});
  final String districtId, regionId, stateId, zoneId;

  /// The lowest level known — the place to open.
  String get deepest => [districtId, regionId, stateId, zoneId].firstWhere((x) => x.isNotEmpty, orElse: () => '');

  static GeoPath? fromJson(Object? v) {
    if (v is! Map) return null;
    final j = v.cast<String, dynamic>();
    return GeoPath(districtId: _s(j['districtId']), regionId: _s(j['regionId']), stateId: _s(j['stateId']), zoneId: _s(j['zoneId']));
  }
}

/// The district a pincode should go under (India Post's, matched to ours).
class GeoSuggest {
  const GeoSuggest({required this.districtId, required this.districtName});
  final String districtId, districtName;
  static GeoSuggest? fromJson(Object? v) {
    if (v is! Map || _s(v['districtId']).isEmpty) return null;
    return GeoSuggest(districtId: _s(v['districtId']), districtName: _s(v['districtName']));
  }
}

class GeoSearchHit {
  const GeoSearchHit({required this.kind, required this.id, required this.title, this.code = '', this.subtitle = '', this.path, this.inList = true, this.status = '', this.suggest});
  final String kind, id, code, title, subtitle, status;
  final GeoPath? path;
  final bool inList;
  final GeoSuggest? suggest;

  factory GeoSearchHit.fromJson(Map<String, dynamic> j) => GeoSearchHit(
        kind: _s(j['kind']),
        id: _s(j['id']),
        code: _s(j['code']),
        title: _s(j['title']),
        subtitle: _s(j['subtitle']),
        path: GeoPath.fromJson(j['path']),
        inList: j['inList'] != false,
        status: _s(j['status']),
        suggest: GeoSuggest.fromJson(j['suggest']),
      );
}

class GeoProblemItem {
  const GeoProblemItem({required this.kind, required this.label, this.id = '', this.code = '', this.detail = '', this.path, this.suggest});
  final String kind, id, code, label, detail;
  final GeoPath? path;
  final GeoSuggest? suggest;

  factory GeoProblemItem.fromJson(Map<String, dynamic> j) => GeoProblemItem(
        kind: _s(j['kind']),
        id: _s(j['id']),
        code: _s(j['code']),
        label: _s(j['label']),
        detail: _s(j['detail']),
        path: GeoPath.fromJson(j['path']),
        suggest: GeoSuggest.fromJson(j['suggest']),
      );
}

class GeoProblem {
  const GeoProblem({required this.key, required this.severity, required this.title, this.detail = '', this.count = 0, this.items = const []});
  final String key, severity, title, detail;
  final int count;
  final List<GeoProblemItem> items;

  factory GeoProblem.fromJson(Map<String, dynamic> j) => GeoProblem(
        key: _s(j['key']),
        severity: _s(j['severity']),
        title: _s(j['title']),
        detail: _s(j['detail']),
        count: _i(j['count']),
        items: [for (final i in _maps(j['items'])) GeoProblemItem.fromJson(i)],
      );
}

class GeoProblems {
  const GeoProblems({this.problems = const [], this.total = 0});
  final List<GeoProblem> problems;
  final int total;
  factory GeoProblems.fromJson(Map<String, dynamic> j) => GeoProblems(problems: [for (final p in _maps(j['problems'])) GeoProblem.fromJson(p)], total: _i(j['total']));
}

/// A pincode of a district, with its India Post place: 673631 · Feroke (also Chungam).
class GeoPincodeRow {
  const GeoPincodeRow({required this.id, required this.code, this.status = 'active', this.area = '', this.offices = const []});
  final String id, code, status, area;
  final List<String> offices;
  bool get isActive => status != 'inactive';

  /// The other post offices under it (not the main one).
  List<String> get otherOffices => [for (final o in offices) if (o != area) o];

  factory GeoPincodeRow.fromJson(Map<String, dynamic> j) =>
      GeoPincodeRow(id: _s(j['id']), code: _s(j['code']), status: _s(j['status']).isEmpty ? 'active' : _s(j['status']), area: _s(j['area']), offices: _strings(j['offices']));
}

class GeoPincodePage {
  const GeoPincodePage({this.items = const [], this.page = 1, this.limit = 50, this.total = 0, this.totalPages = 1});
  final List<GeoPincodeRow> items;
  final int page, limit, total, totalPages;
  factory GeoPincodePage.fromJson(Map<String, dynamic> j) => GeoPincodePage(
        items: [for (final i in _maps(j['items'])) GeoPincodeRow.fromJson(i)],
        page: _i(j['page']) == 0 ? 1 : _i(j['page']),
        limit: _i(j['limit']) == 0 ? 50 : _i(j['limit']),
        total: _i(j['total']),
        totalPages: _i(j['totalPages']) == 0 ? 1 : _i(j['totalPages']),
      );
}
