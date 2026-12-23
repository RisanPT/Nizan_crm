// Marketing Overview's data for the phone layout audit, as provider overrides
// (the same shapes as test/marketing_legacy_restyle_test.dart).
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:nizan_crm/features/marketing/data/campaign.dart';
import 'package:nizan_crm/features/marketing/data/content_item.dart';
import 'package:nizan_crm/features/marketing/data/marketing_models.dart';
import 'package:nizan_crm/features/marketing/services/campaign_service.dart';
import 'package:nizan_crm/features/marketing/services/content_service.dart';
import 'package:nizan_crm/features/marketing/services/marketing_insights_service.dart';
import 'package:nizan_crm/features/marketing/services/marketing_service.dart';

const _longName =
    'Glamour Studio Kochi — Bridal & Party Makeup Academy Pvt Ltd';

CompetitorSnapshot _snap(int score) => CompetitorSnapshot(
  weekOf: DateTime.now().subtract(
    Duration(days: (DateTime.now().weekday + 6) % 7),
  ),
  followers: 1234567,
  weeklyGrowthPct: 12.5,
  engagementRate: 4.2,
  adCampaigns: 12,
  score: score,
);

List<Competitor> _competitors() => [
  Competitor(
    id: 'c1',
    name: _longName,
    city: 'Kochi',
    region: 'Ernakulam',
    category: 'Bridal',
    instagram: 'a',
    youtube: 'b',
    latestSnapshot: _snap(22),
  ),
  const Competitor(
    id: 'c2',
    name: 'Glow Studio Perinthalmanna',
    city: 'Malappuram',
  ),
];

RankingBoard _board() => RankingBoard(
  weekOf: DateTime.now().subtract(const Duration(days: 7)),
  rankings: [
    CompetitorRanking(
      rank: 1,
      competitorId: 'c1',
      name: _longName,
      city: 'Kochi',
      category: 'Bridal',
      score: 22,
      previousScore: 15,
      movement: 7,
      signals: const [
        ScoreSignal(
          key: 'viralContent',
          label: 'Viral Content',
          points: 5,
          evidence: 'x',
          link: '',
        ),
      ],
    ),
    const CompetitorRanking(
      rank: 2,
      competitorId: 'c2',
      name: 'Glow Studio Perinthalmanna',
      score: 3,
      movement: -2,
    ),
  ],
  reels: const [
    LeaderboardEntry(
      rank: 1,
      competitorId: 'c1',
      name: _longName,
      city: 'Kochi',
      metric: 12.5,
      score: 22,
    ),
  ],
);

MarketingInsights _insights() => const MarketingInsights(
  nps: NpsSummary(
    nps: 54,
    promoters: 70,
    passives: 20,
    detractors: 10,
    responses: 1234,
    trend: [
      NpsPoint(month: '2026-08', nps: 40),
      NpsPoint(month: '2026-09', nps: 48),
      NpsPoint(month: '2026-10', nps: 54),
    ],
  ),
  avgBrideScore: 4.6,
  csatSubmitted: 321,
  artistUtilPct: 72,
  artistBusy: 18,
  artistTotal: 25,
  slot: SlotUtil(totalCapacity: 1200, totalBooked: 640, pct: 53),
  byRegion: [
    SegmentRow(
      name: 'Ernakulam & Kochi Metropolitan Region',
      bookings: 120,
      revenue: 12345678,
    ),
    SegmentRow(name: 'Kozhikode', bookings: 80, revenue: 9000000),
  ],
  totalBookings: 1550,
);

CalendarComparison _calendar() {
  final y = DateTime.now().year;
  final m = DateTime.now().month;
  String key(int yy, int mm, int d) =>
      '$yy-${mm.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
  return CalendarComparison(
    year: y,
    prevYear: y - 1,
    current: {key(y, m, 5): const DayStat(bookings: 18, revenue: 1234567)},
    previous: {key(y - 1, m, 5): const DayStat(bookings: 7, revenue: 400000)},
    curTotalBookings: 1234,
    prevTotalBookings: 900,
    curTotalRevenue: 123456789,
    prevTotalRevenue: 90000000,
    byMonth: [
      for (var i = 1; i <= 12; i++)
        MonthYoY(
          month: i,
          curBookings: i * 10,
          prevBookings: i * 8,
          curRevenue: i * 1000000.0,
          prevRevenue: i * 800000.0,
        ),
    ],
  );
}

/// Overrides for MarketingDashboardScreen (leads come from the fake API).
List<Override> marketingOverrides() => [
  bookingCalendarProvider.overrideWith((ref) async => _calendar()),
  campaignsProvider.overrideWith(
    (ref) async =>
        const CampaignBoard(blendedRoiPct: 240, totalAdSpend: 12345678),
  ),
  marketingInsightsProvider.overrideWith((ref) async => _insights()),
  contentStatsProvider.overrideWith(
    (ref) async => const ContentStats(total: 129, dueThisWeek: 44, overdue: 13),
  ),
  reEngagementProvider.overrideWith(
    (ref) async => const ReEngagementResult(count: 1284),
  ),
  competitorsProvider.overrideWith((ref) async => _competitors()),
  rankingsProvider(null).overrideWith((ref) async => _board()),
];
