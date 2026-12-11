// The CEO's sales dashboard (/ceo/sales — backend GET /api/ceo/sales and /api/ceo/sales/reports), laid out after the "Agent Console"
// slides of 2026-12-04: the four figures, leads by place, who needs a person now, the funnel, this week's sales; the reports (event
// days by month, the team, sources, days from lead to event, regions) over dates the CEO picks; a phone and a laptop; who may open it.
// 2026-12-04 "need advanced filter and more options": the filters (sheet, chips, a tap on a bar or a salesperson), the Overview's
// period, the whole waiting list, ⋮ → Download Excel.
// 2026-12-08, the user's mockup: three tabs — Overview (the mockup: four figures, leads vs conversions, the conversion-rate trend,
// revenue, the four lead sources, insights; backend GET /api/ceo/sales/summary), Lead Analytics (the old Overview + sources and lead
// times), Revenue Analytics (the old Reports) — one period for all three, this month to start with.
import 'package:dio/dio.dart';
import 'package:excel/excel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/auth/access_control.dart';
import 'package:nizan_crm/core/auth/app_role.dart';
import 'package:nizan_crm/core/routing/app_router.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/core/utils/report_range.dart';
import 'package:nizan_crm/features/ceo/data/ceo_sales_models.dart';
import 'package:nizan_crm/features/ceo/presentation/screens/ceo_sales_screen.dart';
import 'package:nizan_crm/features/ceo/presentation/widgets/ceo_sales_overview.dart';
import 'package:nizan_crm/features/ceo/services/ceo_sales_service.dart';
import 'package:nizan_crm/features/sales/utils/lead_excel_export.dart' show leadXlsxSaverProvider;

String _ymd(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

Map<String, dynamic> _period(SalesPeriod p) => switch (p.key) {
  'today' => {
    'key': 'today',
    'from': '2026-12-04',
    'to': '2026-12-04',
    'prevFrom': '2026-12-03',
    'prevTo': '2026-12-03',
    'label': 'Today',
    'prevLabel': 'yesterday',
  },
  'month' => {
    'key': 'month',
    'from': '2026-12-01',
    'to': '2026-12-04',
    'prevFrom': '2026-11-01',
    'prevTo': '2026-11-04',
    'label': 'This month',
    'prevLabel': 'the same days last month',
  },
  'custom' => {
    'key': 'custom',
    'from': _ymd(p.from!),
    'to': _ymd(p.to!),
    'prevFrom': '',
    'prevTo': '',
    'label': 'Your dates',
    'prevLabel': 'the same number of days before',
  },
  _ => {
    'key': 'week',
    'from': '2026-11-30',
    'to': '2026-12-04',
    'prevFrom': '2026-11-23',
    'prevTo': '2026-11-27',
    'label': 'This week',
    'prevLabel': 'the same days last week',
  },
};

Map<String, dynamic> _overview({
  int waiting = 2,
  int newToday = 24,
  int newYesterday = 18,
  SalesPeriod period = SalesPeriod.week,
  bool filtered = false,
}) => {
  'today': '2026-12-04',
  'weekFrom': '2026-11-30',
  'period': _period(period),
  'filtered': filtered,
  'asOf': '2026-12-04T05:12:00.000Z',
  'kpis': {
    'newToday': newToday,
    'newYesterday': newYesterday,
    'reply': {'medianMinutes': 12, 'withinPct': 64, 'contacted': 11, 'targetMinutes': 15},
    'waiting': {'count': waiting, 'oldestMinutes': waiting == 0 ? 0 : 47, 'late': waiting == 0 ? 0 : 1},
    'alerts': {'total': 3, 'overdueFollowUps': 2, 'lostApprovals': 1},
  },
  'byPlace': [
    {'name': 'Kozhikode', 'count': 58},
    {'name': 'Kochi', 'count': 49},
    {'name': 'Bangalore', 'count': 35},
    {'name': 'Not set', 'count': 4},
  ],
  'waiting': [
    if (waiting > 0)
      {
        'id': 'w1',
        'place': 'Malappuram',
        'eventType': 'Wedding',
        'eventInDays': 79,
        'priority': 'Hot',
        'source': 'Meta Ads',
        'assignee': 'Sana',
        'waitingMinutes': 47,
        'late': true,
      },
    if (waiting > 1)
      {
        'id': 'w2',
        'place': '',
        'eventType': '',
        'eventInDays': 12,
        'priority': 'Warm',
        'source': 'Website',
        'assignee': '',
        'waitingMinutes': 6,
        'late': false,
      },
    for (var i = 3; i <= waiting; i++)
      {
        'id': 'w$i',
        'place': 'Kochi',
        'eventType': 'Wedding',
        'eventInDays': 100 + i,
        'priority': 'Warm',
        'source': 'WhatsApp',
        'assignee': 'Arjun',
        'waitingMinutes': 5,
        'late': false,
      },
  ],
  'funnel': {
    'stages': [
      {'key': 'leads', 'label': 'Leads', 'count': 142},
      {'key': 'contacted', 'label': 'Contacted', 'count': 120},
      {'key': 'qualified', 'label': 'Qualified', 'count': 61},
      {'key': 'booked', 'label': 'Booked', 'count': 7},
    ],
    'lost': 9,
  },
  'sales': {
    'week': {'bookings': 7, 'value': 245000, 'advance': 52000},
    'lastWeek': {'bookings': 5, 'value': 260000, 'advance': 52000},
  },
};

Map<String, dynamic> _reports({String from = '2026-07-01', String to = '2026-12-04'}) => {
  'from': from,
  'to': to,
  'today': '2026-12-04',
  'totals': {'leads': 1254, 'booked': 88, 'lost': 140, 'bookings': 96, 'value': 3456000, 'advance': 610000},
  'eventDays': [
    {'month': '2026-12', 'label': 'Dec', 'year': 2026, 'count': 101},
    {'month': '2027-01', 'label': 'Jan', 'year': 2027, 'count': 160},
    {'month': '2027-02', 'label': 'Feb', 'year': 2027, 'count': 26},
    {'month': '2027-03', 'label': 'Mar', 'year': 2027, 'count': 15},
    {'month': '2027-04', 'label': 'Apr', 'year': 2027, 'count': 92},
    {'month': '2027-05', 'label': 'May', 'year': 2027, 'count': 33},
    {'month': '2027-06', 'label': 'Jun', 'year': 2027, 'count': 2},
  ],
  'team': [
    {
      'id': 'u1',
      'name': 'Sana Sales',
      'leads': 600,
      'contacted': 580,
      'qualified': 300,
      'booked': 50,
      'conversionPct': 8.3,
      'medianReplyMinutes': 9,
    },
    {
      'id': 'u2',
      'name': 'Arjun',
      'leads': 500,
      'contacted': 400,
      'qualified': 200,
      'booked': 38,
      'conversionPct': 7.6,
      'medianReplyMinutes': 31,
    },
    {
      'id': '',
      'name': 'Unassigned',
      'leads': 154,
      'contacted': 0,
      'qualified': 0,
      'booked': 0,
      'conversionPct': 0,
      'medianReplyMinutes': null,
    },
  ],
  'targetMinutes': 15,
  'bySource': [
    {'name': 'Instagram', 'count': 1116},
    {'name': 'WhatsApp', 'count': 107},
    {'name': 'Meta Ad', 'count': 24},
    {'name': 'Profile Awareness', 'count': 7},
  ],
  'leadTime': {
    'buckets': [
      {'label': 'Under 30 days', 'count': 301},
      {'label': '30 to 59', 'count': 114},
      {'label': '60 to 89', 'count': 148},
      {'label': '90 to 119', 'count': 121},
      {'label': '120 or more', 'count': 559},
    ],
    'dated': 1243,
    'undated': 11,
  },
  'byRegion': [
    {'name': 'Kozhikode', 'count': 82, 'value': 2900000},
    {'name': 'Kochi', 'count': 13, 'value': 520000},
    {'name': 'Karnataka', 'count': 1, 'value': 36000},
  ],
};

/// The Overview (the mockup) — this month: Week 1 and Week 2 so far, weeks 3–5 still to come.
Map<String, dynamic> _summary({
  SalesPeriod period = SalesPeriod.month,
  bool filtered = false,
  int leads = 486,
  int leadsPrev = 450,
  bool target = true,
}) => {
  'today': '2026-12-08',
  'asOf': '2026-12-08T09:18:00.000Z',
  'filtered': filtered,
  'period': {
    'key': period.key,
    'from': period.isCustom ? _ymd(period.from!) : '2026-12-01',
    'to': period.isCustom ? _ymd(period.to!) : '2026-12-31',
    'prevFrom': '2026-11-01',
    'prevTo': '2026-11-30',
    'label': SalesPeriod.choices[period.key] ?? 'Your dates',
    'prevLabel': previousPhrase(period.key),
  },
  'chart': {'from': '2026-12-01', 'to': '2026-12-31'},
  'kpis': {
    'leadsToday': 24,
    'leadsYesterday': 21,
    'leads': leads,
    'leadsPrev': leadsPrev,
    'conversions': 82,
    'conversionsPrev': 70,
    'conversionPct': 16.9,
    'conversionPctPrev': 15.6,
    'revenue': 1850000,
    'revenuePrev': 1681818,
  },
  'buckets': [
    {'key': 'w1', 'label': 'Week 1', 'from': '2026-12-01', 'to': '2026-12-07', 'leads': 120, 'conversions': 20, 'conversionPct': 16.7, 'revenue': 350000},
    {'key': 'w2', 'label': 'Week 2', 'from': '2026-12-08', 'to': '2026-12-14', 'leads': 24, 'conversions': 3, 'conversionPct': 12.5, 'revenue': 85000},
    for (final (i, d) in [(3, 15), (4, 22), (5, 29)])
      {'key': 'w$i', 'label': 'Week $i', 'from': '2026-12-$d', 'to': '2026-12-${d + 6 > 31 ? 31 : d + 6}', 'future': true},
  ],
  'revenue': {'today': 85000, 'yesterday': 73913, 'week': 420000, 'weekBefore': 375000, 'month': 1850000, 'monthBefore': 1681818},
  'sources': [
    {'key': 'instagram', 'label': 'Instagram', 'count': 170, 'pct': 35},
    {'key': 'whatsapp', 'label': 'WhatsApp', 'count': 146, 'pct': 30},
    {'key': 'profile_awareness', 'label': 'Profile Awareness', 'count': 97, 'pct': 20},
    {'key': 'meta_ads', 'label': 'Meta Ad', 'count': 73, 'pct': 15},
  ],
  'target': target
      ? {'amount': 2500000, 'sold': 1850000, 'achievedPct': 74, 'expectedPct': 26, 'month': '2026-12', 'monthLabel': 'Dec 2026'}
      : null,
  'insights': [
    {'tone': 'good', 'text': 'Leads are up by 8% compared to last month.'},
    {'tone': 'good', 'text': 'Conversion rate is 16.9% this month (15.6% last month).'},
    {'tone': 'info', 'text': 'Revenue achieved 74% of the Dec 2026 target.'},
    {'tone': 'info', 'text': 'Instagram brought the most leads (35%).'},
  ],
};

// sixteen places, so the sheet shows twelve and "+ n more"
const _options = {
  'places': [
    'Kozhikode', 'Kochi', 'Bangalore', 'Malappuram', 'Thrissur', 'Kannur', 'Palakkad', 'Kasaragod', //
    'Wayanad', 'Kollam', 'Alappuzha', 'Idukki', 'Kottayam', 'Pathanamthitta', 'Chennai', 'Dubai',
  ],
  'sources': ['Instagram', 'WhatsApp', 'Profile Awareness', 'Meta Ad'],
  'salespeople': [
    {'id': 'u2', 'name': 'Arjun'},
    {'id': 'u1', 'name': 'Sana Sales'},
    {'id': '__none__', 'name': 'Unassigned'},
  ],
  'eventTypes': ['Wedding', 'Reception'],
  'priorities': ['Hot', 'Warm', 'Nurture', 'Cold'],
};

class _Fake extends CeoSalesService {
  _Fake({this.waiting = 2, this.failOverview = false, this.failSummary = false, this.leads = 486, this.leadsPrev = 450}) : super(Dio());
  final int waiting, leads, leadsPrev;
  final bool failOverview, failSummary;
  final filters = <SalesFilter>[];
  final periods = <SalesPeriod>[];
  final reportFilters = <SalesFilter>[];
  final reportPeriods = <SalesPeriod?>[];
  final summaryFilters = <SalesFilter>[];
  final summaryPeriods = <SalesPeriod>[];
  int overviews = 0, summaries = 0;

  @override
  Future<CeoSalesSummary> summary({SalesFilter filter = const SalesFilter(), SalesPeriod period = SalesPeriod.month}) async {
    summaries += 1;
    summaryFilters.add(filter);
    summaryPeriods.add(period);
    if (failSummary) throw Exception('offline');
    return CeoSalesSummary.fromJson(_summary(period: period, filtered: !filter.isEmpty, leads: leads, leadsPrev: leadsPrev));
  }

  @override
  Future<CeoSalesOverview> overview({SalesFilter filter = const SalesFilter(), SalesPeriod period = SalesPeriod.week}) async {
    overviews += 1;
    filters.add(filter);
    periods.add(period);
    if (failOverview) throw Exception('offline');
    return CeoSalesOverview.fromJson(_overview(waiting: waiting, period: period, filtered: !filter.isEmpty));
  }

  @override
  Future<CeoSalesReports> reports({SalesPeriod? period, ReportRange? range, SalesFilter filter = const SalesFilter()}) async {
    reportPeriods.add(period);
    reportFilters.add(filter);
    return CeoSalesReports.fromJson(_reports(from: '2026-12-01', to: '2026-12-31'));
  }

  @override
  Future<SalesFilterOptions> options() async => SalesFilterOptions.fromJson(_options);
}

Future<_Fake> _pump(WidgetTester t, {double width = 1280, double height = 1800, _Fake? fake, List<Override> extra = const []}) async {
  t.view.physicalSize = Size(width, height);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final f = fake ?? _Fake();
  await t.pumpWidget(
    ProviderScope(
      overrides: <Override>[ceoSalesServiceProvider.overrideWithValue(f), ...extra],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: const Scaffold(body: CeoSalesScreen()),
      ),
    ),
  );
  await t.pumpAndSettle();
  return f;
}

Future<void> _tab(WidgetTester t, int i) async {
  await t.tap(find.byKey(Key('ceoSalesTab_$i')));
  await t.pumpAndSettle();
}

Future<void> _leadsTab(WidgetTester t) => _tab(t, 1);
Future<void> _revenueTab(WidgetTester t) => _tab(t, 2);

Finder _in(String key, Finder f) => find.descendant(of: find.byKey(Key(key)), matching: f);

void main() {
  // a tap that lands on something else (a tab hidden under other text) fails the test instead of passing quietly
  setUp(() => WidgetController.hitTestWarningShouldBeFatal = true);
  tearDown(() => WidgetController.hitTestWarningShouldBeFatal = false);

  test('working minutes as a person says them', () {
    expect(replyTime(null), '—');
    expect(replyTime(12), '12 min');
    expect(replyTime(60), '1 h');
    expect(replyTime(65), '1 h 5 min');
    expect(replyTime(24 * 60 + 180), '1 d 3 h');
  });

  test('money where room is short, a change in per cent, round axis steps, what a column is', () {
    expect(rupeesCompact(1850000), '₹18.5L');
    expect(rupeesCompact(12500000), '₹1.25Cr');
    expect(rupeesCompact(85000), '₹85,000');
    expect(rupeesCompact(950), '₹950');
    expect(rupeesCompact(-640000), '-₹6.4L');
    expect(changePct(24, 21), 14.3);
    expect(changePct(5, 0), isNull, reason: 'nothing before');
    expect(changePct(9, 10), -10);
    expect(niceStep(6), 6);
    expect(niceStep(0.3, whole: true), 1, reason: 'a count never steps by a fraction');
    expect(niceStep(1.4, whole: true), 2);
    expect(niceStep(4.95), 5);
    expect(pctText(16.0), '16');
    expect(pctText(16.94), '16.9');
    expect(periodShort('month'), 'MTD');
    expect(periodShort('7d'), 'last 7 days');
    SummaryBucket b(String key, String from, String to) => SummaryBucket(key: key, label: key, from: from, to: to);
    expect(bucketWord([b('w1', '2026-12-01', '2026-12-07')]), 'Weekly');
    expect(bucketWord([b('2026-12-07', '2026-12-07', '2026-12-07')]), 'Daily');
    expect(bucketWord([b('2026-07', '2026-07-01', '2026-07-31')]), 'Monthly');
    expect(SalesPeriod.month.toQuery(), {'period': 'month'});
    expect(const SalesPeriod('last_month').toQuery(), {'period': 'last_month'});
  });

  test('the summary as the server sends it; no target when none is set', () {
    final s = CeoSalesSummary.fromJson(_summary());
    expect((s.periodKey, s.leads, s.conversions, s.conversionPct, s.revenue), ('month', 486, 82, 16.9, 1850000.0));
    expect(s.buckets.where((b) => b.future).length, 3);
    expect([for (final x in s.sources) x.label], ['Instagram', 'WhatsApp', 'Profile Awareness', 'Meta Ad']);
    expect(s.target?.monthLabel, 'Dec 2026');
    expect(s.insights.first.tone, 'good');
    expect(s.asOf, isNotNull);
    expect(CeoSalesSummary.fromJson(_summary(target: false)).target, isNull);
  });

  group('Overview (the mockup)', () {
    testWidgets('this month to start with: the four figures, each against the period before', (t) async {
      final f = await _pump(t);
      expect(f.summaryPeriods.single.key, 'month');
      expect(f.overviews, 0, reason: 'Lead Analytics is asked for only when it is opened');
      expect(_in('ceoSalesPeriod', find.text('This month')), findsOneWidget);
      expect(_in('ceoSalesPeriod', find.text('1 Dec – 31 Dec')), findsOneWidget);
      expect(_in('kpiLeadsToday', find.text('Leads Today')), findsOneWidget);
      expect(_in('kpiLeadsToday', find.text('24')), findsOneWidget);
      expect(_in('kpiLeadsToday', find.text('14.3% vs yesterday')), findsOneWidget);
      expect(_in('kpiLeadsPeriod', find.text('Leads MTD')), findsOneWidget);
      expect(_in('kpiLeadsPeriod', find.text('486')), findsOneWidget);
      expect(_in('kpiLeadsPeriod', find.text('8% vs last month')), findsOneWidget);
      expect(_in('kpiLeadsPeriod', find.byIcon(Icons.arrow_upward_rounded)), findsOneWidget);
      expect(_in('kpiConversions', find.text('82')), findsOneWidget);
      expect(_in('kpiConversions', find.text('16.9% conversion rate')), findsOneWidget);
      expect(_in('kpiRevenue', find.text('Revenue MTD')), findsOneWidget);
      expect(_in('kpiRevenue', find.text('₹18.5L')), findsOneWidget);
      expect(_in('kpiRevenue', find.text('10% vs last month')), findsOneWidget);
      expect(find.byKey(const Key('ceoSalesUpdated')), findsOneWidget);
      final tops = {for (final k in ['kpiLeadsToday', 'kpiLeadsPeriod', 'kpiConversions', 'kpiRevenue']) t.getRect(find.byKey(Key(k))).top};
      expect(tops, hasLength(1), reason: 'one row on a laptop, as the mockup');
    });

    testWidgets('fewer leads than before: the arrow points down, in red', (t) async {
      await _pump(t, fake: _Fake(leads: 400, leadsPrev: 500));
      expect(_in('kpiLeadsPeriod', find.text('20% vs last month')), findsOneWidget);
      expect(_in('kpiLeadsPeriod', find.byIcon(Icons.arrow_downward_rounded)), findsOneWidget);
    });

    testWidgets('leads vs conversions and the conversion-rate trend: the weeks so far drawn, the weeks to come named only', (t) async {
      await _pump(t);
      expect(_in('ceoSalesLeadsVsConversions', find.text('Weekly Leads vs Conversions')), findsOneWidget);
      final combo = t.widget<CustomPaint>(find.byKey(const Key('ceoSalesComboChart'))).painter! as LeadsConversionsPainter;
      expect(combo.buckets, hasLength(5));
      expect(combo.countMax, greaterThanOrEqualTo(120));
      expect(combo.countMax % 4, 0, reason: 'four whole steps');
      expect(combo.pctMax, greaterThanOrEqualTo(16.7));
      final trend = t.widget<CustomPaint>(find.byKey(const Key('ceoSalesTrendChart'))).painter! as ConversionTrendPainter;
      expect(trend.pctMax, lessThanOrEqualTo(100));
      // what a screen reader hears: the weeks so far, not the weeks to come
      final heard = t.getSemantics(find.byKey(const Key('ceoSalesComboChart'))).label;
      expect(heard, contains('Week 1: 120 leads, 20 conversions (16.7%)'));
      expect(heard, isNot(contains('Week 3')));
      expect(_in('ceoSalesConversionTrend', find.text('Booked leads ÷ leads, 16.9% this month')), findsOneWidget);
    });

    testWidgets('revenue today, this week and this month against the same days before; the month\'s target', (t) async {
      await _pump(t);
      expect(_in('revToday', find.text('₹85,000')), findsOneWidget);
      expect(_in('revToday', find.text('15%')), findsOneWidget);
      expect(_in('revWeek', find.text('₹4,20,000')), findsOneWidget);
      expect(_in('revWeek', find.text('12%')), findsOneWidget);
      expect(_in('revMonth', find.text('₹18,50,000')), findsOneWidget);
      expect(_in('revMonth', find.text('10%')), findsOneWidget);
      expect(_in('ceoSalesTarget', find.text('Dec 2026 target ₹25L · 74% sold (26% of the month gone)')), findsOneWidget);
      final bars = t.widget<CustomPaint>(find.byKey(const Key('ceoSalesRevenueChart'))).painter! as RevenueBarsPainter;
      expect(bars.revenueMax, greaterThanOrEqualTo(350000));
      expect(_in('ceoSalesRevenuePerf', find.text('Weekly revenue')), findsOneWidget);
    });

    testWidgets('the four lead sources: the donut with the total in the middle, each with its share', (t) async {
      await _pump(t);
      expect(_in('ceoSalesLeadSources', find.text('486')), findsOneWidget);
      for (final (k, label, pct) in [
        ('instagram', 'Instagram', '35%'),
        ('whatsapp', 'WhatsApp', '30%'),
        ('profile_awareness', 'Profile Awareness', '20%'),
        ('meta_ads', 'Meta Ad', '15%'),
      ]) {
        expect(_in('source_$k', find.text(label)), findsOneWidget);
        expect(_in('source_$k', find.text(pct)), findsOneWidget);
      }
      final donut = t.widget<CustomPaint>(find.byKey(const Key('ceoSalesDonut'))).painter! as SourceDonutPainter;
      expect(donut.values, [170, 146, 97, 73]);
    });

    testWidgets('the insights, and View Detailed Report opens Revenue Analytics', (t) async {
      await _pump(t);
      expect(_in('ceoSalesInsights', find.text('Leads are up by 8% compared to last month.')), findsOneWidget);
      expect(_in('ceoSalesInsights', find.byIcon(Icons.check_circle_rounded)), findsNWidgets(2));
      await t.ensureVisible(find.byKey(const Key('ceoSalesDetails')));
      await t.tap(find.byKey(const Key('ceoSalesDetails')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('ceoSalesTeamTable')), findsOneWidget);
    });

    testWidgets('refresh asks again; a failure offers Try again', (t) async {
      final f = await _pump(t);
      await t.tap(find.byKey(const Key('ceoSalesRefresh')));
      await t.pumpAndSettle();
      expect(f.summaries, 2);
      await t.pumpWidget(const SizedBox());
      await _pump(t, fake: _Fake(failSummary: true));
      expect(find.text('Try again'), findsOneWidget);
    });
  });

  group('Lead Analytics (what the Overview was)', () {
    testWidgets('the four figures, each with its chip', (t) async {
      await _pump(t);
      await _leadsTab(t);
      expect(_in('kpiNewLeads', find.text('24')), findsOneWidget);
      expect(_in('kpiNewLeads', find.text('+6 vs yesterday')), findsOneWidget);
      expect(_in('kpiFirstReply', find.text('12 min')), findsOneWidget);
      expect(_in('kpiFirstReply', find.text('target 15 min')), findsOneWidget);
      expect(_in('kpiWaiting', find.text('2')), findsOneWidget);
      expect(_in('kpiWaiting', find.text('oldest 47 min')), findsOneWidget);
      expect(_in('kpiAlerts', find.text('3')), findsOneWidget);
      expect(_in('kpiAlerts', find.text('2 follow-ups late')), findsOneWidget);
      expect(_in('kpiAlerts', find.text('1 lost to approve')), findsOneWidget);
      final tops = {for (final k in ['kpiNewLeads', 'kpiFirstReply', 'kpiWaiting', 'kpiAlerts']) t.getRect(find.byKey(Key(k))).top};
      expect(tops, hasLength(1));
    });

    testWidgets('leads by place, the most first, the longest bar the biggest', (t) async {
      await _pump(t);
      await _leadsTab(t);
      expect(_in('ceoSalesByPlace', find.text('Kozhikode')), findsOneWidget);
      expect(_in('ceoSalesByPlace', find.text('58')), findsOneWidget);
      expect(_in('ceoSalesByPlace', find.text('Not set')), findsOneWidget);
      final a = t.getRect(find.byKey(const Key('bar_Kozhikode'))).top, b = t.getRect(find.byKey(const Key('bar_Kochi'))).top;
      expect(a, lessThan(b));
    });

    testWidgets('needs a person now: where and when (never a name), why it is urgent, how long — late in red', (t) async {
      await _pump(t);
      await _leadsTab(t);
      expect(_in('waiting_w1', find.text('Malappuram: wedding in 79 days')), findsOneWidget);
      expect(_in('waiting_w1', find.text('Hot')), findsOneWidget);
      expect(_in('waiting_w1', find.text('47 min')), findsOneWidget);
      expect(_in('waiting_w1', find.text('Sana · Meta Ads')), findsOneWidget);
      expect(_in('waiting_w2', find.text('Place not given: event in 12 days')), findsOneWidget);
      expect(_in('waiting_w2', find.text('Short notice')), findsOneWidget, reason: 'an event within a month');
      expect(_in('waiting_w2', find.text('Nobody assigned · Website')), findsOneWidget);
      final late = t.widget<Text>(_in('waiting_w1', find.text('47 min')));
      final onTime = t.widget<Text>(_in('waiting_w2', find.text('6 min')));
      expect(late.style!.color, isNot(onTime.style!.color));
    });

    testWidgets('nobody waiting says so', (t) async {
      await _pump(t, fake: _Fake(waiting: 0));
      await _leadsTab(t);
      expect(_in('kpiWaiting', find.text('Nobody waiting')), findsOneWidget);
      expect(find.textContaining('Nobody is waiting'), findsOneWidget);
    });

    testWidgets('the funnel, the lost beside it; the four sources; days from lead to event (the undated said)', (t) async {
      final f = await _pump(t);
      await _leadsTab(t);
      for (final s in ['Leads', 'Contacted', 'Qualified', 'Booked']) {
        expect(_in('ceoSalesFunnel', find.text(s)), findsOneWidget);
      }
      expect(_in('ceoSalesFunnel', find.text('142')), findsOneWidget);
      expect(_in('ceoSalesFunnel', find.text('9 lost')), findsOneWidget);
      for (final s in ['Instagram', 'WhatsApp', 'Meta Ad', 'Profile Awareness']) {
        expect(_in('ceoSalesSources', find.text(s)), findsOneWidget);
      }
      expect(_in('ceoSalesSources', find.text('1,116')), findsOneWidget);
      expect(_in('ceoSalesLeadTime', find.text('120 or more')), findsOneWidget);
      expect(_in('ceoSalesLeadTime', find.text('11 leads gave no event date')), findsOneWidget);
      expect(f.reportPeriods.last?.key, 'month', reason: 'the reports follow the dashboard\'s period');
    });

    testWidgets('a failure offers Try again', (t) async {
      await _pump(t, fake: _Fake(failOverview: true));
      await _leadsTab(t);
      expect(find.text('Try again'), findsOneWidget);
    });
  });

  group('Revenue Analytics (what the Reports were)', () {
    testWidgets('the period\'s sales against the period before, the totals', (t) async {
      await _pump(t);
      await _revenueTab(t);
      expect(find.text('Sales this month'), findsOneWidget);
      expect(_in('weekBookings', find.text('7')), findsOneWidget);
      expect(_in('weekBookings', find.text('vs 5')), findsOneWidget);
      expect(_in('weekValue', find.text('₹2,45,000')), findsOneWidget);
      expect(_in('weekValue', find.text('vs ₹2,60,000')), findsOneWidget);
      expect(_in('weekAdvance', find.text('same as last month')), findsOneWidget);
      expect(find.text('1 Dec – 31 Dec: 1254 leads · 88 booked · 96 sales worth ₹34,56,000'), findsOneWidget);
    });

    testWidgets('event days booked by month: seven months, the count over each, the year on the first', (t) async {
      await _pump(t);
      await _revenueTab(t);
      for (final m in ['2026-12', '2027-01', '2027-06']) {
        expect(find.byKey(Key('eventMonth_$m')), findsOneWidget);
      }
      expect(_in('eventMonth_2027-01', find.text('160')), findsOneWidget);
      expect(_in('ceoSalesEventDays', find.text('Dec 26')), findsOneWidget);
      expect(_in('ceoSalesEventDays', find.text('Jan 27')), findsOneWidget);
      expect(_in('ceoSalesEventDays', find.text('Feb')), findsOneWidget);
      // January's bar is the tallest
      final jan = t.getSize(find.descendant(of: find.byKey(const Key('eventMonth_2027-01')), matching: find.byType(Container)).last).height;
      final dec = t.getSize(find.descendant(of: find.byKey(const Key('eventMonth_2026-12')), matching: find.byType(Container)).last).height;
      expect(jan, greaterThan(dec));
    });

    testWidgets('the team table: leads, contacted, booked, conversion, first reply; regions with their value', (t) async {
      await _pump(t);
      await _revenueTab(t);
      expect(_in('ceoSalesTeamTable', find.text('Sana Sales')), findsOneWidget);
      expect(_in('ceoSalesTeamTable', find.text('8.3%')), findsOneWidget);
      expect(_in('ceoSalesTeamTable', find.text('9 min')), findsOneWidget);
      expect(_in('ceoSalesTeamTable', find.text('31 min')), findsOneWidget);
      expect(_in('ceoSalesTeamTable', find.text('Unassigned')), findsOneWidget);
      expect(_in('ceoSalesTeamTable', find.text('Contacted')), findsOneWidget);
      expect(_in('ceoSalesRegions', find.text('Kozhikode')), findsOneWidget);
      expect(_in('ceoSalesRegions', find.text('₹29,00,000')), findsOneWidget);
    });
  });

  group('the filters', () {
    test('a filter as the server reads it: repeated parameters, sorted; names for salespeople; "not set"', () {
      var f = const SalesFilter().toggle(SalesFilterKind.place, 'Kochi').toggle(SalesFilterKind.place, 'Edappal, Malappuram');
      f = f.toggle(SalesFilterKind.salesperson, 'u1', name: 'Sana Sales').toggle(SalesFilterKind.eventType, kSalesNotSet);
      expect(f.toQuery(), {
        'place[]': ['Edappal, Malappuram', 'Kochi'],
        'salesperson[]': ['u1'],
        'eventType[]': [kSalesNotSet],
      });
      expect(f.count, 4);
      expect(f.usesLeadOnly, isTrue, reason: 'event type is a lead\'s');
      expect(f.labelOf(SalesFilterKind.salesperson, 'u1'), 'Sana Sales');
      expect(f.labelOf(SalesFilterKind.salesperson, kSalesNotSet), 'Unassigned');
      expect(f.labelOf(SalesFilterKind.eventType, kSalesNotSet), 'Not set');
      expect(f.toggle(SalesFilterKind.place, 'Kochi').of(SalesFilterKind.place), {'Edappal, Malappuram'}, reason: 'again = off');
      expect(const SalesFilter().toggle(SalesFilterKind.place, 'Kochi').usesLeadOnly, isFalse);
      expect(SalesPeriod('custom', from: DateTime(2026, 11, 1), to: DateTime(2026, 11, 15)).toQuery(), {
        'period': 'custom',
        'from': '2026-11-01',
        'to': '2026-11-15',
      });
      expect(SalesPeriod.week.toQuery(), {'period': 'week'});
    });

    testWidgets('the sheet offers the choices; ticked ones go to all three tabs as chips; × takes one off; Clear all', (t) async {
      final f = await _pump(t);
      expect(find.byKey(const Key('ceoSalesActiveFilters')), findsNothing);
      await t.tap(find.byKey(const Key('ceoSalesFilters')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('ceoSalesFilterSheet')), findsOneWidget);
      for (final s in ['Instagram', 'WhatsApp', 'Profile Awareness', 'Meta Ad']) {
        expect(find.byKey(Key('opt_source_$s')), findsOneWidget, reason: 'the four sources only');
      }
      await t.tap(find.byKey(const Key('opt_place_Kochi')));
      await t.tap(find.byKey(const Key('opt_salesperson_u1')));
      await t.pump();
      await t.tap(find.byKey(const Key('ceoFiltersApply')));
      await t.pumpAndSettle();
      expect(f.summaryFilters.last.of(SalesFilterKind.place), {'Kochi'});
      expect(f.summaryFilters.last.of(SalesFilterKind.salesperson), {'u1'});
      expect(find.text('Place: Kochi'), findsOneWidget);
      expect(find.text('Salesperson: Sana Sales'), findsOneWidget);
      expect(find.text('Filters · 2'), findsOneWidget);
      expect(find.textContaining('Narrowed by your filters'), findsWidgets);
      // the other tabs use them too
      await _revenueTab(t);
      expect(f.reportFilters.last.of(SalesFilterKind.salesperson), {'u1'});
      expect(f.filters.last.of(SalesFilterKind.place), {'Kochi'});
      // × on one chip
      await t.tap(find.descendant(of: find.byKey(const Key('filterChip_place_Kochi')), matching: find.byIcon(Icons.close_rounded)));
      await t.pumpAndSettle();
      expect(f.reportFilters.last.of(SalesFilterKind.place), isEmpty);
      expect(find.text('Place: Kochi'), findsNothing);
      await t.tap(find.byKey(const Key('ceoSalesClearFilters')));
      await t.pumpAndSettle();
      expect(f.reportFilters.last.isEmpty, isTrue);
      expect(f.summaryFilters.last.isEmpty, isTrue);
      expect(find.byKey(const Key('ceoSalesActiveFilters')), findsNothing);
    });

    testWidgets('a long list shows twelve and "+ n more"; a source says bookings without a lead are left out', (t) async {
      await _pump(t);
      await t.tap(find.byKey(const Key('ceoSalesFilters')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('opt_place_Dubai')), findsNothing);
      expect(find.text('+ 5 more'), findsOneWidget, reason: '16 places and "Not set", twelve shown');
      await t.tap(find.byKey(const Key('more_place')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('opt_place_Dubai')), findsOneWidget);
      expect(find.byKey(const Key('opt_place_$kSalesNotSet')), findsOneWidget);
      await t.tap(find.byKey(const Key('opt_source_WhatsApp')));
      await t.pump();
      expect(find.text('1 chosen'), findsOneWidget);
      await t.ensureVisible(find.byKey(const Key('ceoFiltersApply')));
      await t.tap(find.byKey(const Key('ceoFiltersApply')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('ceoSalesLeadOnlyNote')), findsOneWidget);
    });

    testWidgets('a tap on a place filters by it, again takes it off; "Not set" = no place', (t) async {
      final f = await _pump(t);
      await _leadsTab(t);
      await t.tap(_in('ceoSalesByPlace', find.text('Kochi')));
      await t.pumpAndSettle();
      expect(f.filters.last.of(SalesFilterKind.place), {'Kochi'});
      expect(find.text('Place: Kochi'), findsOneWidget);
      await t.tap(_in('ceoSalesByPlace', find.text('Not set')));
      await t.pumpAndSettle();
      expect(f.filters.last.of(SalesFilterKind.place), {'Kochi', kSalesNotSet});
      expect(find.text('Place: Not set'), findsOneWidget);
      await t.tap(_in('ceoSalesByPlace', find.text('Kochi')));
      await t.pumpAndSettle();
      expect(f.filters.last.of(SalesFilterKind.place), {kSalesNotSet});
    });

    testWidgets('a tap on a source (Lead Analytics), a salesperson (Unassigned = nobody) or a region filters by it', (t) async {
      final f = await _pump(t);
      await _leadsTab(t);
      await t.tap(_in('ceoSalesSources', find.text('WhatsApp')));
      await t.pumpAndSettle();
      expect(f.reportFilters.last.of(SalesFilterKind.source), {'WhatsApp'});
      await _revenueTab(t);
      await t.tap(_in('ceoSalesTeamTable', find.text('Arjun')));
      await t.pumpAndSettle();
      expect(f.reportFilters.last.of(SalesFilterKind.salesperson), {'u2'});
      expect(find.text('Salesperson: Arjun'), findsOneWidget);
      await t.tap(_in('ceoSalesTeamTable', find.text('Unassigned')));
      await t.pumpAndSettle();
      expect(f.reportFilters.last.of(SalesFilterKind.salesperson), {'u2', kSalesNotSet});
      expect(find.text('Salesperson: Unassigned'), findsOneWidget);
      await t.tap(_in('ceoSalesRegions', find.text('Karnataka')));
      await t.pumpAndSettle();
      expect(f.reportFilters.last.of(SalesFilterKind.place), {'Karnataka'});
      expect(f.summaryFilters.last.of(SalesFilterKind.place), {'Karnataka'}, reason: 'the Overview too');
    });
  });

  group('the period and more options', () {
    testWidgets('one period for all three tabs: Today asks each for today and the panels say so; ⋮ → back to this month', (t) async {
      final f = await _pump(t);
      await _leadsTab(t);
      expect(f.periods.last.key, 'month');
      await t.tap(find.byKey(const Key('ceoSalesPeriod')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('period_today')));
      await t.pumpAndSettle();
      expect(f.periods.last.key, 'today');
      expect(f.summaryPeriods.last.key, 'today');
      expect(f.reportPeriods.last?.key, 'today');
      expect(find.text('Funnel today'), findsOneWidget);
      expect(find.text('The leads that came in today, by how far they have got'), findsOneWidget);
      expect(find.text('Leads today by place'), findsOneWidget);
      await _revenueTab(t);
      expect(find.text('Sales today'), findsOneWidget);
      expect(_in('weekAdvance', find.text('same as yesterday')), findsOneWidget);
      await _tab(t, 0);
      expect(_in('kpiLeadsPeriod', find.text('Leads today')), findsOneWidget);
      await t.tap(find.byKey(const Key('ceoSalesMore')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('ceoSalesMenuMonth')));
      await t.pumpAndSettle();
      expect(f.summaryPeriods.last.key, 'month');
    });

    testWidgets('last month is a quick choice', (t) async {
      final f = await _pump(t);
      await t.tap(find.byKey(const Key('ceoSalesPeriod')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('period_last_month')));
      await t.pumpAndSettle();
      expect(f.summaryPeriods.last.key, 'last_month');
      expect(_in('kpiLeadsPeriod', find.text('Leads last month')), findsOneWidget);
      expect(_in('kpiLeadsPeriod', find.text('8% vs the month before')), findsOneWidget);
    });

    testWidgets('your own dates for the dashboard', (t) async {
      final f = await _pump(t);
      await t.tap(find.byKey(const Key('ceoSalesPeriod')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('period_custom')));
      await t.pumpAndSettle();
      await t.tap(find.text('Last month'));
      await t.pumpAndSettle();
      await t.tap(find.text('Show'));
      await t.pumpAndSettle();
      final now = DateTime.now();
      expect(f.summaryPeriods.last.key, 'custom');
      expect(f.summaryPeriods.last.from, DateTime(now.year, now.month - 1, 1));
      await _leadsTab(t);
      expect(find.text('The leads that came in these dates, by how far they have got'), findsOneWidget, reason: 'never "came in in"');
      await _revenueTab(t);
      expect(find.text('Sales in these dates'), findsOneWidget);
    });

    testWidgets('needs a person now: the first six, then Show all', (t) async {
      await _pump(t, fake: _Fake(waiting: 9));
      await _leadsTab(t);
      expect(find.byKey(const Key('waiting_w6')), findsOneWidget);
      expect(find.byKey(const Key('waiting_w7')), findsNothing);
      expect(_in('ceoSalesWaiting', find.text('6 of 9')), findsOneWidget);
      await t.tap(find.byKey(const Key('ceoSalesWaitingAll')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('waiting_w9')), findsOneWidget);
      expect(find.text('Show fewer'), findsOneWidget);
      expect(_in('ceoSalesWaiting', find.text('6 of 9')), findsNothing);
    });

    testWidgets('⋮ → Download Excel: the three tabs and the filters in one workbook (tabs not opened fetched)', (t) async {
      final saved = <(String, List<int>)>[];
      final f = await _pump(
        t,
        extra: [leadXlsxSaverProvider.overrideWithValue((String name, List<int> bytes) async => saved.add((name, bytes)))],
      );
      await t.tap(find.byKey(const Key('ceoSalesFilters')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('opt_place_Kochi')));
      await t.pump();
      await t.tap(find.byKey(const Key('ceoFiltersApply')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('ceoSalesMore')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('ceoSalesExport')));
      await t.pumpAndSettle();
      expect(saved, hasLength(1));
      expect(saved.single.$1, matches(RegExp(r'^ceo-sales-\d{4}-\d{2}-\d{2}\.xlsx$')));
      expect(f.reportFilters.last.of(SalesFilterKind.place), {'Kochi'});
      final book = Excel.decodeBytes(saved.single.$2);
      expect(book.tables.keys, containsAll(['Overview', 'Lead Analytics', 'Revenue Analytics', 'Filters']));
      String text(String sheet) => [
        for (final row in book.tables[sheet]!.rows)
          for (final c in row) '${c?.value ?? ''}',
      ].join('|');
      expect(text('Overview'), contains('Leads|486|450|8'));
      expect(text('Overview'), contains('Week 1|2026-12-01|2026-12-07|120|20|16.7|350000'));
      expect(text('Overview'), isNot(contains('Week 3')), reason: 'the weeks to come are left out');
      expect(text('Overview'), contains('Meta Ad|73|15'));
      expect(text('Lead Analytics'), contains('New leads today|24'));
      expect(text('Lead Analytics'), contains('Malappuram'));
      expect(text('Lead Analytics'), contains('Profile Awareness|7'));
      expect(text('Revenue Analytics'), contains('Sana Sales'));
      expect(text('Revenue Analytics'), contains('Bookings made|7|5'));
      expect(text('Filters'), contains('Place: Kochi'));
      expect(find.textContaining('Saved ceo-sales-'), findsOneWidget);
    });

    testWidgets('⋮ → Clear the filters is off until a filter is on', (t) async {
      await _pump(t);
      await _leadsTab(t);
      await t.tap(find.byKey(const Key('ceoSalesMore')));
      await t.pumpAndSettle();
      expect(t.widget<PopupMenuItem<String>>(find.byKey(const Key('ceoSalesMenuClear'))).enabled, isFalse);
      expect(t.widget<PopupMenuItem<String>>(find.byKey(const Key('ceoSalesMenuMonth'))).enabled, isFalse, reason: 'already this month');
      await t.tapAt(const Offset(5, 5));
      await t.pumpAndSettle();
      await t.tap(_in('ceoSalesByPlace', find.text('Kochi')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('ceoSalesMore')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('ceoSalesMenuClear')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('ceoSalesActiveFilters')), findsNothing);
    });
  });

  group('sizes', () {
    for (final w in [360.0, 390.0, 820.0, 1100.0, 1440.0]) {
      testWidgets('${w.toInt()} wide: all three tabs lay out with no overflow', (t) async {
        await _pump(t, width: w, height: 2600);
        expect(t.takeException(), isNull);
        await _leadsTab(t);
        expect(t.takeException(), isNull);
        await _revenueTab(t);
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('on a laptop: the tabs a small switch, the period beside them; the cards in rows as the mockup', (t) async {
      await _pump(t, width: 1440);
      expect(t.getSize(find.byKey(const Key('ceoSalesTabs'))).width, lessThan(1440 / 2), reason: 'not a bar across the screen');
      final tabs = t.getRect(find.byKey(const Key('ceoSalesTabs'))), period = t.getRect(find.byKey(const Key('ceoSalesPeriod')));
      expect(period.center.dy, closeTo(tabs.center.dy, 4), reason: 'one row');
      final combo = t.getRect(find.byKey(const Key('ceoSalesLeadsVsConversions')));
      final trend = t.getRect(find.byKey(const Key('ceoSalesConversionTrend')));
      expect(trend.top, combo.top);
      expect(combo.width, greaterThan(trend.width));
      final rev = t.getRect(find.byKey(const Key('ceoSalesRevenuePerf')));
      final src = t.getRect(find.byKey(const Key('ceoSalesLeadSources')));
      final ins = t.getRect(find.byKey(const Key('ceoSalesInsights')));
      expect({rev.top, src.top, ins.top}, hasLength(1));
      expect(src.height, ins.height, reason: 'a row\'s cards as tall as the tallest');
    });

    testWidgets('on a phone: short tab names, the period on a row of its own, the time on the refresh button', (t) async {
      await _pump(t, width: 390, height: 2600);
      expect(find.byKey(const Key('ceoSalesUpdated')), findsNothing);
      final tip = t.widget<IconButton>(find.byKey(const Key('ceoSalesRefresh'))).tooltip!;
      expect(tip, startsWith('Updated '));
      expect(_in('ceoSalesTabs', find.text('Leads')), findsOneWidget);
      expect(_in('ceoSalesTabs', find.text('Revenue')), findsOneWidget);
      expect(t.getRect(find.byKey(const Key('ceoSalesTabs'))).right, lessThanOrEqualTo(t.getRect(find.byKey(const Key('ceoSalesFilters'))).left));
      expect(t.getRect(find.byKey(const Key('ceoSalesPeriod'))).top, greaterThan(t.getRect(find.byKey(const Key('ceoSalesTabs'))).bottom));
      // the four figures two by two, the cards one under another
      final a = t.getRect(find.byKey(const Key('kpiLeadsToday'))), b = t.getRect(find.byKey(const Key('kpiLeadsPeriod')));
      final c = t.getRect(find.byKey(const Key('kpiConversions')));
      expect(a.top, b.top);
      expect(c.top, greaterThan(a.bottom));
      final src = t.getRect(find.byKey(const Key('ceoSalesLeadSources'))), ins = t.getRect(find.byKey(const Key('ceoSalesInsights')));
      expect(ins.top, greaterThan(src.bottom));
      await _revenueTab(t);
      expect(find.byKey(const Key('ceoSalesTeamTable')), findsOneWidget);
    });

    testWidgets('on a phone the alerts chips go one under the other, neither cut short; the figures two by two', (t) async {
      await _pump(t, width: 390, height: 2400);
      await _leadsTab(t);
      final a = t.getRect(find.text('2 follow-ups late')), b = t.getRect(find.text('1 lost to approve'));
      expect(b.top, greaterThan(a.top));
      final card = t.getRect(find.byKey(const Key('kpiAlerts')));
      expect(a.right, lessThanOrEqualTo(card.right));
      expect(b.right, lessThanOrEqualTo(card.right));
      final x = t.getRect(find.byKey(const Key('kpiNewLeads'))), y = t.getRect(find.byKey(const Key('kpiFirstReply')));
      expect(x.top, y.top);
      expect(t.getRect(find.byKey(const Key('kpiWaiting'))).top, greaterThan(x.bottom));
    });

    for (final w in [360.0, 390.0]) {
      testWidgets('${w.toInt()} wide: the filters are a sheet from the bottom; with chips on, nothing overflows', (t) async {
        final f = await _pump(t, width: w, height: 2400);
        expect(find.text('Filters'), findsNothing, reason: 'an icon on a phone');
        await t.tap(find.byKey(const Key('ceoSalesFilters')));
        await t.pumpAndSettle();
        expect(find.byType(BottomSheet), findsOneWidget);
        await t.tap(find.byKey(const Key('opt_place_Kozhikode')));
        await t.tap(find.byKey(const Key('opt_salesperson_u1')));
        await t.tap(find.byKey(const Key('opt_source_Instagram')));
        await t.pump();
        await t.tap(find.byKey(const Key('ceoFiltersApply')));
        await t.pumpAndSettle();
        expect(f.summaryFilters.last.count, 3);
        expect(find.text('3'), findsWidgets, reason: 'the count on the icon');
        expect(t.takeException(), isNull);
        await _leadsTab(t);
        expect(t.takeException(), isNull);
        await _revenueTab(t);
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('a narrow team table drops Contacted and shortens the heads', (t) async {
      await _pump(t, width: 390, height: 2400);
      await _revenueTab(t);
      expect(_in('ceoSalesTeamTable', find.text('Contacted')), findsNothing);
      expect(_in('ceoSalesTeamTable', find.text('Conv.')), findsOneWidget);
    });
  });

  group('who opens it', () {
    const ceo = Access(AppRole.ceo, {'ceo'}, roleKey: 'ceo');
    const ed = Access(AppRole.ceo, {'ceo'}, roleKey: 'executive_director');
    final admin = Access(AppRole.admin, const {}, roleKey: 'admin');
    final sales = Access(AppRole.sales, const {}, roleKey: 'sales');
    final artist = Access(AppRole.artist, const {}, roleKey: 'artist');

    test('it is the Sales tab of Home (/ceo): the CEO, the Executive Director and admin; not sales or an artist', () {
      for (final a in [ceo, ed, admin]) {
        expect(isRouteAllowed('/ceo', a), isTrue, reason: a.roleKey);
      }
      for (final a in [sales, artist]) {
        expect(isRouteAllowed('/ceo', a), isFalse, reason: a.roleKey);
      }
    });

    test('the CRM is out of the leadership login (2026-12-04) — management and the CRM Head keep it', () {
      for (final a in [ceo, ed]) {
        expect((a.canSeeCrmDashboard, a.canSeeCrmWork), (false, false), reason: a.roleKey);
        for (final p in [
          '/crm/dashboard',
          '/crm/team/u1',
          '/crm/cases',
          '/crm/cases/c1',
          '/crm/weekly',
          '/crm/month-end',
          '/crm/my-work',
        ]) {
          expect(isRouteAllowed(p, a), isFalse, reason: '${a.roleKey} $p');
        }
      }
      expect(isRouteAllowed('/crm/dashboard', admin), isTrue);
      expect(isRouteAllowed('/crm/weekly', Access(AppRole.crm, const {}, roleKey: 'crm_manager')), isTrue);
    });
  });
}
