// Marketing Revenue — what marketing brought in against what it cost (backend utils/marketingRevenue.js, GET /campaign-hub/revenue).
//  • Revenue = live bookings, made (booked) in the dates, whose lead came from marketing: a campaign, or a marketing channel (Instagram, paid /
//    Meta / trial ads, YouTube, the website). Value is after discount with GST backed out. WhatsApp organic, reference, walk-in and other count
//    only when the lead carries a campaign.
//  • Cost = ad spend (the daily records) + offline / events costs (typed the same way) + shoot costs the Finance Head approved.
//  • Return = revenue ÷ cost (₹ back for each ₹1); ROI % = (revenue − cost) ÷ cost.

int _i(dynamic v) => (v as num?)?.toInt() ?? 0;
double _d(dynamic v) => (v as num?)?.toDouble() ?? 0;
double? _dn(dynamic v) => (v as num?)?.toDouble();
String _s(dynamic v) => v?.toString() ?? '';
Map<String, dynamic> _m(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Map<String, dynamic>> _l(dynamic v) => ((v as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

/// One figure now, in the period before, and the change (% — null when there is nothing to compare with).
class RevenueKpi {
  const RevenueKpi({this.now, this.before, this.change});
  final double? now, before, change;
  factory RevenueKpi.fromJson(Map<String, dynamic> j) => RevenueKpi(now: _dn(j['now']), before: _dn(j['before']), change: _dn(j['change']));
}

class RevenueCosts {
  const RevenueCosts({
    this.adSpend = 0,
    this.offlineEvents = 0,
    this.shoots = 0,
    this.total = 0,
    this.shootsAwaiting = 0,
    this.freeWorks = 0,
    this.freeWorksCount = 0,
    this.valueGiven = 0,
  });
  final double adSpend, offlineEvents, shoots, total;

  /// Shoot costs asked for but not approved yet — not in the total.
  final double shootsAwaiting;

  /// What the free works (influencer collaborations, marketing shoots, complimentary) cost — artists, fleet, freelancers; in the
  /// total. Their value given (what a client would have paid) is shown, never counted.
  final double freeWorks;
  final int freeWorksCount;
  final double valueGiven;
  factory RevenueCosts.fromJson(Map<String, dynamic> j) => RevenueCosts(
        adSpend: _d(j['adSpend']),
        offlineEvents: _d(j['offlineEvents']),
        shoots: _d(j['shoots']),
        total: _d(j['total']),
        shootsAwaiting: _d(j['shootsAwaiting']),
        freeWorks: _d(j['freeWorks']),
        freeWorksCount: (j['freeWorksCount'] as num?)?.toInt() ?? 0,
        valueGiven: _d(j['valueGiven']),
      );
}

/// Every sale of the period by where its lead came from; [marketingSource] = a marketing channel on its own.
class RevenueSource {
  const RevenueSource({required this.key, this.label = '', this.bookings = 0, this.revenue = 0, this.marketingBookings = 0, this.marketingRevenue = 0, this.marketingSource = false});
  final String key, label;
  final int bookings, marketingBookings;
  final double revenue, marketingRevenue;
  final bool marketingSource;
  factory RevenueSource.fromJson(Map<String, dynamic> j) => RevenueSource(
        key: _s(j['key']),
        label: _s(j['label']),
        bookings: _i(j['bookings']),
        revenue: _d(j['revenue']),
        marketingBookings: _i(j['marketingBookings']),
        marketingRevenue: _d(j['marketingRevenue']),
        marketingSource: j['marketingSource'] == true,
      );
}

class RevenueCampaign {
  const RevenueCampaign({required this.id, this.title = '', this.platform = '', this.platformLabel = '', this.brand = 'main', this.status = '', this.spend = 0, this.bookings = 0, this.revenue = 0, this.ret});
  final String id, title, platform, platformLabel, brand, status;
  final double spend, revenue;
  final int bookings;

  /// Revenue ÷ spend (null = no spend).
  final double? ret;
  factory RevenueCampaign.fromJson(Map<String, dynamic> j) => RevenueCampaign(
        id: _s(j['id']),
        title: _s(j['title']),
        platform: _s(j['platform']),
        platformLabel: _s(j['platformLabel']),
        brand: _s(j['brand']).isEmpty ? 'main' : _s(j['brand']),
        status: _s(j['status']),
        spend: _d(j['spend']),
        bookings: _i(j['bookings']),
        revenue: _d(j['revenue']),
        ret: _dn(j['return']),
      );
}

/// A piece of the trend: a day (up to a month), 7 days (up to ~4 months), else a month.
class RevenueBucket {
  const RevenueBucket({required this.key, this.label = '', this.from = '', this.to = '', this.revenue = 0, this.bookings = 0, this.cost = 0});
  final String key, label, from, to;
  final double revenue, cost;
  final int bookings;
  factory RevenueBucket.fromJson(Map<String, dynamic> j) =>
      RevenueBucket(key: _s(j['key']), label: _s(j['label']), from: _s(j['from']), to: _s(j['to']), revenue: _d(j['revenue']), bookings: _i(j['bookings']), cost: _d(j['cost']));
}

class RevenueReport {
  const RevenueReport({
    this.from = '',
    this.to = '',
    this.brand = 'all',
    this.previousFrom = '',
    this.previousTo = '',
    this.kpis = const {},
    this.allRevenue = 0,
    this.allBookings = 0,
    this.costs = const RevenueCosts(),
    this.sources = const [],
    this.campaigns = const [],
    this.untaggedBookings = 0,
    this.untaggedRevenue = 0,
    this.trend = const [],
    this.truncated = false,
  });
  final String from, to, brand, previousFrom, previousTo;

  /// revenue, bookings, cost, return, roiPct, share, avgBooking.
  final Map<String, RevenueKpi> kpis;

  /// Every sale of the period (marketing or not) — what [kpis]['share'] is a share of.
  final double allRevenue;
  final int allBookings;
  final RevenueCosts costs;
  final List<RevenueSource> sources;
  final List<RevenueCampaign> campaigns;

  /// Marketing sales whose lead has no campaign (organic Instagram, YouTube, the website…).
  final int untaggedBookings;
  final double untaggedRevenue;
  final List<RevenueBucket> trend;

  /// The server read its most bookings in one answer: the figures may be short.
  final bool truncated;

  RevenueKpi kpi(String k) => kpis[k] ?? const RevenueKpi();

  factory RevenueReport.fromJson(Map<String, dynamic> j) {
    final k = _m(j['kpis']);
    final all = _m(j['allSales']);
    final untagged = _m(j['untagged']);
    final prev = _m(j['previous']);
    return RevenueReport(
      from: _s(j['from']),
      to: _s(j['to']),
      brand: _s(j['brand']).isEmpty ? 'all' : _s(j['brand']),
      previousFrom: _s(prev['from']),
      previousTo: _s(prev['to']),
      kpis: {for (final e in k.entries) e.key: RevenueKpi.fromJson(_m(e.value))},
      allRevenue: _d(all['revenue']),
      allBookings: _i(all['bookings']),
      costs: RevenueCosts.fromJson(_m(j['costs'])),
      sources: _l(j['sources']).map(RevenueSource.fromJson).toList(),
      campaigns: _l(j['campaigns']).map(RevenueCampaign.fromJson).toList(),
      untaggedBookings: _i(untagged['bookings']),
      untaggedRevenue: _d(untagged['revenue']),
      trend: _l(j['trend']).map(RevenueBucket.fromJson).toList(),
      truncated: j['truncated'] == true,
    );
  }
}
