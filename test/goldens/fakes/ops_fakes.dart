// Fixed stand-ins for HR Home, Inventory Stock, the Accounts dashboard, Fleet Assignments, the Marketing dashboard, the Calendar and
// Manage Booking. Shapes follow the existing tests (accounts_dashboard_test, fleet_availability_test, marketing_legacy_restyle_test,
// calendar_marketing_shoot_test, manage_booking_shoot_makeup_test); every date is fixed and in the past.
import 'package:flutter_riverpod/misc.dart' show Override;

import 'package:nizan_crm/core/models/trial.dart';
import 'package:nizan_crm/core/providers/trial_provider.dart';
import 'package:nizan_crm/features/accounts/data/accounts_dashboard_summary.dart';
import 'package:nizan_crm/features/bookings/controllers/booking_provider.dart';
import 'package:nizan_crm/features/bookings/data/bride_calendar.dart';
import 'package:nizan_crm/features/crm/data/crm_models.dart';
import 'package:nizan_crm/features/crm/services/crm_service.dart';
import 'package:nizan_crm/features/finance/controllers/accounting_provider.dart';
import 'package:nizan_crm/features/fleet/controllers/fleet_availability_controller.dart';
import 'package:nizan_crm/features/fleet/controllers/vehicle_controller.dart';
import 'package:nizan_crm/features/fleet/data/fleet_availability.dart';
import 'package:nizan_crm/features/hr/approvals/data/approval_models.dart';
import 'package:nizan_crm/features/hr/leave/data/leave_models.dart';
import 'package:nizan_crm/features/hr/leave/service/leave_service.dart';
import 'package:nizan_crm/features/inventory/controllers/inventory_controller.dart';
import 'package:nizan_crm/features/inventory/data/inventory_category.dart';
import 'package:nizan_crm/features/inventory/data/inventory_product.dart';
import 'package:nizan_crm/features/inventory/data/staff_kit.dart';
import 'package:nizan_crm/features/marketing/data/campaign.dart';
import 'package:nizan_crm/features/marketing/data/content_item.dart';
import 'package:nizan_crm/features/marketing/data/marketing_models.dart';
import 'package:nizan_crm/features/marketing/services/campaign_service.dart';
import 'package:nizan_crm/features/marketing/services/content_service.dart';
import 'package:nizan_crm/features/marketing/services/marketing_insights_service.dart';
import 'package:nizan_crm/features/marketing/services/marketing_service.dart';
import 'package:nizan_crm/features/sales/controllers/lead_controller.dart';
import 'package:nizan_crm/features/sales/data/lead.dart';
import 'package:nizan_crm/services/addon_service_service.dart';
import 'package:nizan_crm/services/district_service.dart';
import 'package:nizan_crm/services/employee_service.dart';
import 'package:nizan_crm/services/package_service.dart';
import 'package:nizan_crm/services/region_service.dart';
import 'package:nizan_crm/services/state_service.dart';
import 'package:nizan_crm/services/zone_service.dart';
import 'package:nizan_crm/core/models/salary.dart';
import 'package:nizan_crm/features/accounts/controllers/salary_controller.dart';
import 'package:nizan_crm/features/accounts/services/salary_service.dart';
import 'package:nizan_crm/features/reviews/services/review_service.dart';

import 'common_fakes.dart';

// ── HR Home ────────────────────────────────────────────────────────────────

List<Override> hrHomeOverrides() => [
  myBalancesProvider.overrideWith(
    (ref) async => [
      LeaveBalance.fromJson({
        'leaveTypeId': 'l1',
        'name': 'Casual leave',
        'paid': true,
        'allocated': 12,
        'used': 3,
        'available': 9,
      }),
      LeaveBalance.fromJson({
        'leaveTypeId': 'l2',
        'name': 'Sick leave',
        'paid': true,
        'allocated': 6,
        'used': 0.5,
        'available': 5.5,
      }),
      LeaveBalance.fromJson({
        'leaveTypeId': 'l3',
        'name': 'Unpaid',
        'paid': false,
      }),
    ],
  ),
];

/// Two requests waiting in the admin's approvals inbox (HR Home's "My Team" counts them).
final hrApprovals = [
  ApprovalRequest.fromJson({
    '_id': 'ap1',
    'module': 'leave',
    'title': 'Casual leave · 2 days',
    'status': 'pending',
    'createdAt': '2025-11-10T10:00:00',
  }),
  ApprovalRequest.fromJson({
    '_id': 'ap2',
    'module': 'reimbursement',
    'title': 'Fuel claim',
    'amount': 1450,
    'status': 'pending',
    'createdAt': '2025-11-11T10:00:00',
  }),
];

// ── Inventory Stock ────────────────────────────────────────────────────────

InventoryProduct _product(
  String id,
  String name,
  String brand,
  String category,
  int qty,
  double price, {
  String? expiry,
  String shade = '',
  int low = 2,
  String added = '2025-10-01T10:00:00',
}) => InventoryProduct.fromJson({
  '_id': id,
  'name': name,
  'brand': brand,
  'shade': shade,
  'barcode': '890${id.padLeft(9, '0')}',
  'quantity': qty,
  'price': price,
  'category': category,
  'productType': 'studio',
  'expiry':
      expiry, // expiries are long past (they always read "Expired") or absent
  'lowStockThreshold': low,
  'createdAt': added,
  'updatedAt': added,
});

final _products = [
  _product(
    '1',
    'Pro Filt\'r Foundation',
    'Fenty Beauty',
    'Foundation',
    14,
    3200,
    shade: '240',
    added: '2025-11-02T10:00:00',
  ),
  _product(
    '2',
    'Studio Fix Fluid',
    'MAC',
    'Foundation',
    2,
    2900,
    shade: 'NC42',
    added: '2025-10-28T10:00:00',
  ),
  _product(
    '3',
    'Ultra HD Setting Powder',
    'Make Up For Ever',
    'Powder',
    0,
    3500,
    added: '2025-10-20T10:00:00',
  ),
  _product(
    '4',
    'Velvet Matte Lipstick',
    'Huda Beauty',
    'Lips',
    22,
    1800,
    shade: 'Bombshell',
    added: '2025-10-11T10:00:00',
  ),
  _product(
    '5',
    'Lash Glue',
    'DUO',
    'Lashes',
    6,
    650,
    expiry: '2025-06-30',
    added: '2025-09-30T10:00:00',
  ),
  _product(
    '6',
    'Airbrush Foundation',
    'Temptu',
    'Airbrush',
    4,
    5400,
    added: '2025-09-15T10:00:00',
  ),
  _product(
    '7',
    'Setting Spray',
    'Urban Decay',
    'Fixers',
    9,
    2600,
    added: '2025-09-01T10:00:00',
  ),
  _product(
    '8',
    'Contour Palette',
    'Anastasia Beverly Hills',
    'Contour',
    3,
    4200,
    added: '2025-08-20T10:00:00',
  ),
];

List<Override> inventoryOverrides() => [
  inventoryProductsProvider.overrideWith((ref) async => _products),
  staffKitsProvider.overrideWith((ref) async => const <StaffKit>[]),
  inventoryCategoriesProvider.overrideWith(
    (ref) async => const [
      InventoryCategory(name: 'Foundation', productCount: 2),
      InventoryCategory(name: 'Powder', productCount: 1),
      InventoryCategory(name: 'Lips', productCount: 1),
      InventoryCategory(name: 'Lashes', productCount: 1),
    ],
  ),
];

// ── Accounts: Combined Dashboard (November 2025, as in accounts_dashboard_test) ─────────────────────────────

Map<String, dynamic> _line(
  String key,
  String label,
  num amount, [
  int count = 0,
  bool estimated = false,
]) => {
  'key': key,
  'label': label,
  'amount': amount,
  'count': count,
  if (estimated) 'estimated': true,
};

Map<String, dynamic> _party(String name, num overdue, int days) => {
  'name': name,
  'phone': '',
  'outstanding': overdue,
  'overdue': overdue,
  'oldestDays': days,
};

final _accountsSummary = AccountsDashboardSummary.fromJson({
  'from': '2025-11-01',
  'to': '2025-11-30',
  'income': {
    'total': 53000,
    'items': [
      _line('collections', 'Booking collections', 35000, 1),
      _line('advances', 'Booking advances', 18000, 6),
      _line('trial_fees', 'Trial fees', 0),
      _line('other_income', 'Other income (Cash In)', 0),
    ],
  },
  'expense': {
    'total': 22500,
    'items': [
      _line('salaries', 'Salaries', 6000, 2),
      _line('admin_expenses', 'Office & admin expenses', 1500, 3),
      _line('artist_expenses', 'Artist expenses', 1203, 4),
      _line('artist_payouts', 'Artist payouts', 0),
      _line('fleet', 'Fleet & fuel', 0),
      _line('hra', 'HRA', 0),
      _line('vendor_bills', 'Vendor bills', 0),
      _line('subscriptions', 'Subscriptions', 13797, 3, true),
      _line('refunds', 'Customer refunds', 0),
      _line('cash_out', 'Other expenses (Cash Out)', 0),
    ],
  },
  'net': 30500,
  'pending': {
    'total': 137150,
    'items': [
      _line('collections', 'Collections to verify', 127250, 5),
      _line('admin_expenses', 'Admin expenses to approve', 0),
      _line('artist_expenses', 'Artist expenses to verify', 100, 1),
      _line('fleet', 'Fleet expenses to approve', 9800, 6),
    ],
  },
  'cashBank': {'total': 1410000, 'bank': 1300000, 'cash': 110000},
  'receivables': {
    'totalOutstanding': 23634500,
    'totalOverdue': 9575500,
    'totalNotYetDue': 14059000,
    'buckets': {
      'current': 896000,
      'days30': 359000,
      'days60': 1285500,
      'days90': 7035000,
    },
    'partyCount': 40,
    'top': [
      _party('Ashna', 129000, 208),
      _party('Sruthy', 111000, 198),
      _party('Archana', 100500, 208),
      _party('Aparna', 95000, 193),
      _party('Priyanka', 90000, 215),
    ],
  },
  'payables': {
    'totalOutstanding': 0,
    'totalOverdue': 0,
    'totalNotYetDue': 0,
    'buckets': {'current': 0, 'days30': 0, 'days60': 0, 'days90': 0},
    'partyCount': 0,
    'top': [],
  },
  'series': [
    for (var d = 1; d <= 30; d++)
      {
        'date': '2025-11-${d.toString().padLeft(2, '0')}',
        'income': d == 2 ? 35000 : (d == 4 ? 18000 : (d == 17 ? 9000 : 0)),
        'incomeCount': d == 2 ? 1 : (d == 4 ? 6 : (d == 17 ? 2 : 0)),
        'expense': d == 3 ? 8700 : (d == 9 ? 13800 : 0),
        'expenseCount': d == 3 ? 5 : (d == 9 ? 3 : 0),
      },
  ],
  'previous': {
    'from': '2025-10-01',
    'to': '2025-10-31',
    'mode': 'month',
    'days': 31,
    'income': 47321.43,
    'expense': 21226.42,
    'net': 26095.0,
    'currentIncome': 53000,
    'currentExpense': 22500,
    'currentNet': 30500,
  },
});

List<Override> accountsDashboardOverrides() => [
  // whatever period is asked for, the same November
  accountsDashboardSummaryProvider.overrideWith(
    (ref, key) async => _accountsSummary,
  ),
];

// ── Fleet Assignments (the screen opens on this month; the test steps it back to November 2025) ────────────────

List<Override> fleetOverrides() => [
  bookingProvider.overrideWith(() => GoldenBookings()),
  employeesProvider.overrideWith(
    (ref) async => [...goldenDrivers, ...goldenArtists],
  ),
  vehiclesProvider.overrideWith((ref) async => goldenVehicles),
  bookingAvailabilityProvider.overrideWith(
    (ref, id) async => BookingAvailability(bookingId: id),
  ),
  fleetBoardProvider.overrideWith((ref, day) async => FleetBoard(day: day)),
];

// ── Marketing dashboard (as marketing_legacy_restyle_test's Overview, with fixed dates) ─────────────────────

List<Competitor> _competitors() => [
  Competitor(
    id: 'c1',
    name: 'Glamour Studio Kochi',
    city: 'Kochi',
    region: 'Ernakulam',
    category: 'Bridal',
    instagram: 'a',
    youtube: 'b',
    latestSnapshot: CompetitorSnapshot(
      weekOf: DateTime(2025, 11, 10),
      followers: 1234567,
      weeklyGrowthPct: 12.5,
      engagementRate: 4.2,
      adCampaigns: 12,
      score: 22,
    ),
  ),
  const Competitor(id: 'c2', name: 'Glow Studio', city: 'Calicut'),
];

RankingBoard _board() => RankingBoard(
  weekOf: DateTime(2025, 11, 10),
  rankings: const [
    CompetitorRanking(
      rank: 1,
      competitorId: 'c1',
      name: 'Glamour Studio Kochi',
      city: 'Kochi',
      category: 'Bridal',
      score: 22,
      previousScore: 15,
      movement: 7,
      signals: [
        ScoreSignal(
          key: 'viralContent',
          label: 'Viral Content',
          points: 5,
          evidence: 'x',
          link: '',
        ),
      ],
    ),
    CompetitorRanking(
      rank: 2,
      competitorId: 'c2',
      name: 'Glow Studio',
      score: 3,
      movement: -2,
    ),
    CompetitorRanking(
      rank: 3,
      competitorId: 'c3',
      name: 'New Entrant',
      score: 12,
    ),
  ],
  reels: const [
    LeaderboardEntry(
      rank: 1,
      competitorId: 'c1',
      name: 'Glamour Studio Kochi',
      city: 'Kochi',
      metric: 12.5,
      score: 22,
    ),
  ],
);

const _insights = MarketingInsights(
  nps: NpsSummary(
    nps: 54,
    promoters: 70,
    passives: 20,
    detractors: 10,
    responses: 1234,
    trend: [
      NpsPoint(month: '2025-08', nps: 40),
      NpsPoint(month: '2025-09', nps: 48),
      NpsPoint(month: '2025-10', nps: 54),
    ],
  ),
  avgBrideScore: 4.6,
  csatSubmitted: 321,
  artistUtilPct: 72,
  artistBusy: 18,
  artistTotal: 25,
  slot: SlotUtil(totalCapacity: 1200, totalBooked: 640, pct: 53),
  byRegion: [
    SegmentRow(name: 'Ernakulam', bookings: 120, revenue: 1234567),
    SegmentRow(name: 'Kozhikode', bookings: 80, revenue: 900000),
  ],
  byDistrict: [SegmentRow(name: 'Thrissur', bookings: 44, revenue: 100000)],
  byMonth: [
    SegmentRow(name: '2025-09', bookings: 40, revenue: 100000),
    SegmentRow(name: '2025-10', bookings: 90, revenue: 500000),
    SegmentRow(name: '2025-11', bookings: 60, revenue: 250000),
  ],
  byCulture: [
    SegmentRow(name: 'Hindu', bookings: 90, revenue: 800000),
    SegmentRow(name: 'Christian', bookings: 60, revenue: 500000),
  ],
  totalBookings: 155,
  coverage: Coverage(
    eventTotal: 200,
    eventWithDate: 180,
    eventMissing: 20,
    cultureExplicit: 100,
    cultureInferred: 50,
    cultureUnknown: 50,
    locWithRegion: 190,
    locWithDistrict: 150,
    locWithPincode: 90,
    worklist: [],
  ),
);

/// 2025 against 2024. The only earlier-year day is 1 January, which every real today is past — so the YoY figure never moves.
const _calendar = CalendarComparison(
  year: 2025,
  prevYear: 2024,
  current: {
    '2025-11-05': DayStat(bookings: 18, revenue: 1234567),
    '2025-11-09': DayStat(bookings: 3, revenue: 50000),
  },
  previous: {'2024-01-01': DayStat(bookings: 7, revenue: 400000)},
  curTotalBookings: 1234,
  prevTotalBookings: 900,
  curTotalRevenue: 12345678,
  prevTotalRevenue: 9000000,
  byMonth: [
    MonthYoY(
      month: 1,
      curBookings: 10,
      prevBookings: 8,
      curRevenue: 100000,
      prevRevenue: 80000,
    ),
    MonthYoY(
      month: 6,
      curBookings: 60,
      prevBookings: 48,
      curRevenue: 600000,
      prevRevenue: 480000,
    ),
    MonthYoY(
      month: 11,
      curBookings: 110,
      prevBookings: 88,
      curRevenue: 1100000,
      prevRevenue: 880000,
    ),
  ],
);

List<Override> marketingDashboardOverrides() => [
  // leads are all from 2025: "Leads this month" (counted against the real month) is always 0
  leadsProvider.overrideWith((ref) async => <Lead>[]),
  bookingCalendarProvider.overrideWith((ref) async => _calendar),
  campaignsProvider.overrideWith(
    (ref) async =>
        const CampaignBoard(blendedRoiPct: 240, totalAdSpend: 1234567),
  ),
  marketingInsightsProvider.overrideWith((ref) async => _insights),
  contentStatsProvider.overrideWith(
    (ref) async => const ContentStats(total: 9, dueThisWeek: 4, overdue: 3),
  ),
  reEngagementProvider.overrideWith(
    (ref) async => const ReEngagementResult(count: 42),
  ),
  competitorsProvider.overrideWith((ref) async => _competitors()),
  rankingsProvider(null).overrideWith((ref) async => _board()),
];

// ── Calendar (week of 17 November 2025) and Manage Booking ──────────────────────────────────────────────────

List<Override> calendarOverrides() => [
  bookingProvider.overrideWith(() => GoldenBookings()),
  employeesProvider.overrideWith(
    (ref) async => [...goldenArtists, ...goldenDrivers],
  ),
  zonesProvider.overrideWith((ref) async => const []),
  statesProvider.overrideWith((ref) async => const []),
  regionsProvider.overrideWith((ref) async => const []),
  districtsProvider.overrideWith((ref) async => const []),
  allTrialsProvider.overrideWith((ref) async => const <Trial>[]),
  artistTrialsProvider.overrideWith((ref) async => const <Trial>[]),
  calendarMarksProvider.overrideWith(
    (ref, range) async => CalendarMarks.fromJson(const <String, dynamic>{}),
  ),
];

/// Accounts → Invoices: the month's works (none fully paid yet, so all show "INVOICE PENDING").
List<Override> accountsInvoicesOverrides() => [
  bookingProvider.overrideWith(() => GoldenBookings()),
  allTrialsProvider.overrideWith((ref) async => const <Trial>[]),
  packagesProvider.overrideWith((ref) async => const []),
];

List<Override> manageBookingOverrides() => [
  bookingProvider.overrideWith(() => GoldenBookings()),
  singleBookingProvider.overrideWith(
    (ref, id) async => goldenBookings.firstWhere((b) => b.id == id),
  ),
  employeesProvider.overrideWith(
    (ref) async => [...goldenArtists, ...goldenDrivers],
  ),
  packagesProvider.overrideWith((ref) async => const []),
  districtsProvider.overrideWith((ref) async => const []),
  vehiclesProvider.overrideWith((ref) async => goldenVehicles),
  addonServicesProvider.overrideWith((ref) async => const []),
];

/// Booking Requests: the month's works plus three more waiting for a yes.
List<Override> bookingRequestsOverrides() => [
  bookingProvider.overrideWith(
    () => GoldenBookings([
      ...goldenBookings,
      goldenBooking(
        'r1',
        'BK-1011',
        'Sana Shereef',
        '2025-12-06',
        from: '07:00',
        to: '11:00',
        place: 'Malappuram',
        service: 'Muslim Bridal',
        total: 52000,
        advance: 7800,
        status: 'pending',
      ),
      goldenBooking(
        'r2',
        'BK-1012',
        'Anjali Raj',
        '2025-12-14',
        place: 'Thrissur',
        service: 'Reception Look',
        total: 28000,
        advance: 4200,
        status: 'pending',
      ),
      goldenBooking(
        'r3',
        'BK-1013',
        'Neha Varghese',
        '2025-12-21',
        from: '14:00',
        to: '18:00',
        place: 'Kochi',
        service: 'Christian Bridal',
        total: 47000,
        advance: 7050,
        status: 'pending',
      ),
    ]),
  ),
  crmBookingOwnersProvider.overrideWith(
    (ref) async => <String, CrmQueueItem>{},
  ),
  employeesProvider.overrideWith(
    (ref) async => [...goldenArtists, ...goldenDrivers],
  ),
];

// ── Artist Head dashboard (Phase 2, row 1): the month's works and artists; no leads, salaries or reviews ───────────

List<Override> artistHeadOverrides() => [
  bookingProvider.overrideWith(() => GoldenBookings()),
  leadsProvider.overrideWith((ref) async => <Lead>[]),
  employeesProvider.overrideWith(
    (ref) async => [...goldenArtists, ...goldenDrivers],
  ),
  salariesProvider.overrideWith(
    (ref) async => const SalaryQueryResult(salaries: [], stats: SalaryStats()),
  ),
  reviewAnalyticsProvider.overrideWith(
    (ref) async => ReviewAnalytics.fromJson(const <String, dynamic>{}),
  ),
];
