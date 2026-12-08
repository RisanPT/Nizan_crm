// Campaign targeting — what a campaign aims at (districts, pincodes, cultures, a festival / season), whether it reached them, and where
// demand was (backend utils/campaignTargeting.js; the Campaigns hub's /campaigns, /campaigns/:id and /targeting/suggest).

int _i(dynamic v) => (v as num?)?.toInt() ?? 0;
double _d(dynamic v) => (v as num?)?.toDouble() ?? 0;
double? _dn(dynamic v) => (v as num?)?.toDouble();
String _s(dynamic v) => v?.toString() ?? '';
Map<String, dynamic> _m(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Map<String, dynamic>> _l(dynamic v) => ((v as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
List<String> _ls(dynamic v) => ((v as List?) ?? const []).map(_s).toList();

/// The cultures a booking records (the Manage Booking list) — the server's CULTURES.
const kTargetCultures = ['Hindu', 'Muslim', 'Christian', 'Other'];

/// The festivals / seasons a campaign can be aimed at — the server's SEASONS (the setup sends them too; this is the fallback).
const kTargetSeasons = [
  ('wedding_season', 'Wedding season'),
  ('muhurtham', 'Muhurtham days'),
  ('onam', 'Onam'),
  ('vishu', 'Vishu'),
  ('ramadan_eid', 'Ramadan / Eid'),
  ('christmas', 'Christmas'),
  ('diwali', 'Diwali'),
  ('new_year', 'New Year'),
  ('other', 'Other festival'),
];

String targetSeasonLabel(String key) => kTargetSeasons.firstWhere((s) => s.$1 == key, orElse: () => (key, key)).$2;

/// A 6-digit Indian pincode (spaces inside are fine: "673 001").
bool isTargetPincode(String v) => RegExp(r'^[1-9]\d{5}$').hasMatch(v.replaceAll(RegExp(r'\s'), ''));

class TargetDistrict {
  const TargetDistrict({required this.id, this.name = ''});
  final String id, name;
  factory TargetDistrict.fromJson(Map<String, dynamic> j) => TargetDistrict(id: _s(j['id']), name: _s(j['name']));
}

/// What a campaign aims at. [any] = it aims at something.
class CampaignTargets {
  const CampaignTargets({this.districts = const [], this.pincodes = const [], this.cultures = const [], this.season = '', this.seasonLabel = ''});
  final List<TargetDistrict> districts;
  final List<String> pincodes, cultures;
  final String season, seasonLabel;
  bool get any => districts.isNotEmpty || pincodes.isNotEmpty || cultures.isNotEmpty || season.isNotEmpty;
  factory CampaignTargets.fromJson(Map<String, dynamic> j) => CampaignTargets(
        districts: _l(j['districts']).map(TargetDistrict.fromJson).toList(),
        pincodes: _ls(j['pincodes']),
        cultures: _ls(j['cultures']),
        season: _s(j['season']),
        seasonLabel: _s(j['seasonLabel']).isNotEmpty ? _s(j['seasonLabel']) : (_s(j['season']).isEmpty ? '' : targetSeasonLabel(_s(j['season']))),
      );
}

/// Leads, how many booked and their revenue (ex-GST) — for one target, or "on target" / "outside" / "place not known".
class TargetTally {
  const TargetTally({this.kind = '', this.key = '', this.label = '', this.leads = 0, this.booked = 0, this.revenue = 0});
  final String kind, key, label;
  final int leads, booked;
  final double revenue;
  factory TargetTally.fromJson(Map<String, dynamic> j) =>
      TargetTally(kind: _s(j['kind']), key: _s(j['key']), label: _s(j['label']), leads: _i(j['leads']), booked: _i(j['booked']), revenue: _d(j['revenue']));
}

class TargetPlaces {
  const TargetPlaces({this.rows = const [], this.onTarget = const TargetTally(), this.outside = const TargetTally(), this.noPlace = const TargetTally(), this.onTargetPct});
  final List<TargetTally> rows;
  final TargetTally onTarget, outside, noPlace;

  /// Of the leads whose place is known, the share in a target place (null = no lead's place is known).
  final double? onTargetPct;
  factory TargetPlaces.fromJson(Map<String, dynamic> j) => TargetPlaces(
        rows: _l(j['rows']).map(TargetTally.fromJson).toList(),
        onTarget: TargetTally.fromJson(_m(j['onTarget'])),
        outside: TargetTally.fromJson(_m(j['outside'])),
        noPlace: TargetTally.fromJson(_m(j['noPlace'])),
        onTargetPct: _dn(j['onTargetPct']),
      );
}

/// Booked leads per target culture (read on their bookings), then other cultures and not known.
class TargetCultures {
  const TargetCultures({this.rows = const [], this.other = const TargetTally(), this.unknown = const TargetTally()});
  final List<TargetTally> rows;
  final TargetTally other, unknown;
  factory TargetCultures.fromJson(Map<String, dynamic> j) =>
      TargetCultures(rows: _l(j['rows']).map(TargetTally.fromJson).toList(), other: TargetTally.fromJson(_m(j['other'])), unknown: TargetTally.fromJson(_m(j['unknown'])));
}

/// "Did it reach them" for one campaign over the range.
class TargetingReport {
  const TargetingReport({this.places, this.cultures});
  final TargetPlaces? places;
  final TargetCultures? cultures;
  static TargetingReport? fromJson(dynamic v) {
    if (v is! Map) return null;
    final j = Map<String, dynamic>.from(v);
    return TargetingReport(places: j['places'] is Map ? TargetPlaces.fromJson(_m(j['places'])) : null, cultures: j['cultures'] is Map ? TargetCultures.fromJson(_m(j['cultures'])) : null);
  }
}

class DemandDistrict {
  const DemandDistrict({required this.districtId, this.name = '', this.leads = 0, this.bookings = 0});
  final String districtId, name;
  final int leads, bookings;
  factory DemandDistrict.fromJson(Map<String, dynamic> j) => DemandDistrict(districtId: _s(j['districtId']), name: _s(j['name']), leads: _i(j['leads']), bookings: _i(j['bookings']));
}

class DemandPincode {
  const DemandPincode({required this.code, this.district = '', this.leads = 0, this.bookings = 0});
  final String code, district;
  final int leads, bookings;
  factory DemandPincode.fromJson(Map<String, dynamic> j) => DemandPincode(code: _s(j['code']), district: _s(j['district']), leads: _i(j['leads']), bookings: _i(j['bookings']));
}

class DemandCulture {
  const DemandCulture({required this.culture, this.bookings = 0, this.share = 0});
  final String culture;
  final int bookings;
  final double share;
  factory DemandCulture.fromJson(Map<String, dynamic> j) => DemandCulture(culture: _s(j['culture']), bookings: _i(j['bookings']), share: _d(j['share']));
}

/// Where demand was: the same dates last year (`same_dates_last_year`) or the last 12 months (`last_12_months`).
class TargetingSuggestions {
  const TargetingSuggestions({this.from = '', this.to = '', this.basis = 'last_12_months', this.districts = const [], this.pincodes = const [], this.cultures = const [], this.leads = 0, this.bookings = 0, this.truncated = false});
  final String from, to, basis;
  final List<DemandDistrict> districts;
  final List<DemandPincode> pincodes;
  final List<DemandCulture> cultures;
  final int leads, bookings;
  final bool truncated;
  bool get isEmpty => districts.isEmpty && pincodes.isEmpty && cultures.isEmpty;
  String get basisText => basis == 'same_dates_last_year' ? 'Same dates last year' : 'Last 12 months';
  factory TargetingSuggestions.fromJson(Map<String, dynamic> j) => TargetingSuggestions(
        from: _s(j['from']),
        to: _s(j['to']),
        basis: _s(j['basis']).isEmpty ? 'last_12_months' : _s(j['basis']),
        districts: _l(j['districts']).map(DemandDistrict.fromJson).toList(),
        pincodes: _l(j['pincodes']).map(DemandPincode.fromJson).toList(),
        cultures: _l(j['cultures']).map(DemandCulture.fromJson).toList(),
        leads: _i(_m(j['totals'])['leads']),
        bookings: _i(_m(j['totals'])['bookings']),
        truncated: j['truncated'] == true,
      );
}
