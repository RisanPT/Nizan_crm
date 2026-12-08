// The CEO's sales dashboard (/ceo/sales — backend GET /api/ceo/sales and /api/ceo/sales/reports), laid out after the "Agent Console"
// slides of 2026-12-04: the four figures, leads by place, who needs a person now, the funnel, this week's sales; the reports (event
// days by month, the team, sources, days from lead to event, regions) over dates the CEO picks; a phone and a laptop; who may open it.
// 2026-12-04 "need advanced filter and more options": the filters (sheet, chips, a tap on a bar or a salesperson), the Overview's
// period, the whole waiting list, ⋮ → Download Excel.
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
    {'name': 'Instagram (Main)', 'count': 1116},
    {'name': 'WhatsApp', 'count': 107},
    {'name': 'Meta Ads', 'count': 24},
    {'name': 'Other', 'count': 7},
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

// sixteen places, so the sheet shows twelve and "+ n more"
const _options = {
  'places': [
    'Kozhikode', 'Kochi', 'Bangalore', 'Malappuram', 'Thrissur', 'Kannur', 'Palakkad', 'Kasaragod', //
    'Wayanad', 'Kollam', 'Alappuzha', 'Idukki', 'Kottayam', 'Pathanamthitta', 'Chennai', 'Dubai',
  ],
  'sources': ['Instagram (Main)', 'WhatsApp', 'Meta Ads', 'Website', 'Other'],
  'salespeople': [
    {'id': 'u2', 'name': 'Arjun'},
    {'id': 'u1', 'name': 'Sana Sales'},
    {'id': '__none__', 'name': 'Unassigned'},
  ],
  'eventTypes': ['Wedding', 'Reception'],
  'priorities': ['Hot', 'Warm', 'Nurture', 'Cold'],
};

class _Fake extends CeoSalesService {
  _Fake({this.waiting = 2, this.failOverview = false}) : super(Dio());
  final int waiting;
  final bool failOverview;
  final ranges = <ReportRange?>[];
  final filters = <SalesFilter>[];
  final periods = <SalesPeriod>[];
  final reportFilters = <SalesFilter>[];
  int overviews = 0;

  @override
  Future<CeoSalesOverview> overview({SalesFilter filter = const SalesFilter(), SalesPeriod period = SalesPeriod.week}) async {
    overviews += 1;
    filters.add(filter);
    periods.add(period);
    if (failOverview) throw Exception('offline');
    return CeoSalesOverview.fromJson(_overview(waiting: waiting, period: period, filtered: !filter.isEmpty));
  }

  @override
  Future<CeoSalesReports> reports({ReportRange? range, SalesFilter filter = const SalesFilter()}) async {
    ranges.add(range);
    reportFilters.add(filter);
    return CeoSalesReports.fromJson(range?.from == null ? _reports() : _reports(from: _ymd(range!.from!), to: _ymd(range.to!)));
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

Future<void> _reportsTab(WidgetTester t) async {
  await t.tap(find.text('Reports'));
  await t.pumpAndSettle();
}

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

  group('Overview', () {
    testWidgets('the four figures, each with its chip', (t) async {
      await _pump(t);
      expect(_in('kpiNewLeads', find.text('24')), findsOneWidget);
      expect(_in('kpiNewLeads', find.text('+6 vs yesterday')), findsOneWidget);
      expect(_in('kpiFirstReply', find.text('12 min')), findsOneWidget);
      expect(_in('kpiFirstReply', find.text('target 15 min')), findsOneWidget);
      expect(_in('kpiWaiting', find.text('2')), findsOneWidget);
      expect(_in('kpiWaiting', find.text('oldest 47 min')), findsOneWidget);
      expect(_in('kpiAlerts', find.text('3')), findsOneWidget);
      expect(_in('kpiAlerts', find.text('2 follow-ups late')), findsOneWidget);
      expect(_in('kpiAlerts', find.text('1 lost to approve')), findsOneWidget);
      expect(find.byKey(const Key('ceoSalesUpdated')), findsOneWidget);
    });

    testWidgets('on a laptop the four figures are one row, as on the slide', (t) async {
      await _pump(t);
      final tops = [
        for (final k in ['kpiNewLeads', 'kpiFirstReply', 'kpiWaiting', 'kpiAlerts']) t.getRect(find.byKey(Key(k))).top,
      ];
      expect(tops.toSet().length, 1);
    });

    testWidgets('leads this week by place, the most first, the longest bar the biggest', (t) async {
      await _pump(t);
      expect(_in('ceoSalesByPlace', find.text('Kozhikode')), findsOneWidget);
      expect(_in('ceoSalesByPlace', find.text('58')), findsOneWidget);
      expect(_in('ceoSalesByPlace', find.text('Not set')), findsOneWidget);
      final a = t.getRect(find.byKey(const Key('bar_Kozhikode'))).top, b = t.getRect(find.byKey(const Key('bar_Kochi'))).top;
      expect(a, lessThan(b));
    });

    testWidgets('needs a person now: where and when (never a name), why it is urgent, how long — late in red', (t) async {
      await _pump(t);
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
      expect(_in('kpiWaiting', find.text('Nobody waiting')), findsOneWidget);
      expect(find.textContaining('Nobody is waiting'), findsOneWidget);
    });

    testWidgets('the funnel this week, Booked in green, and the lost beside it', (t) async {
      await _pump(t);
      for (final s in ['Leads', 'Contacted', 'Qualified', 'Booked']) {
        expect(_in('ceoSalesFunnel', find.text(s)), findsOneWidget);
      }
      expect(_in('ceoSalesFunnel', find.text('142')), findsOneWidget);
      expect(_in('ceoSalesFunnel', find.text('9 lost')), findsOneWidget);
    });

    testWidgets('sales this week against the same days last week', (t) async {
      await _pump(t);
      expect(_in('weekBookings', find.text('7')), findsOneWidget);
      expect(_in('weekBookings', find.text('vs 5')), findsOneWidget);
      expect(_in('weekValue', find.text('₹2,45,000')), findsOneWidget);
      expect(_in('weekValue', find.text('vs ₹2,60,000')), findsOneWidget);
      expect(_in('weekAdvance', find.text('same as last week')), findsOneWidget);
    });

    testWidgets('refresh asks again; a failure offers Try again', (t) async {
      final f = await _pump(t);
      await t.tap(find.byKey(const Key('ceoSalesRefresh')));
      await t.pumpAndSettle();
      expect(f.overviews, 2);
      await t.pumpWidget(const SizedBox());
      await _pump(t, fake: _Fake(failOverview: true));
      expect(find.text('Try again'), findsOneWidget);
    });
  });

  group('Reports', () {
    testWidgets('event days booked by month: seven months, the count over each, the year on the first', (t) async {
      final f = await _pump(t);
      await _reportsTab(t);
      expect(f.ranges, [null], reason: 'the server\'s default: the last six months');
      expect(find.byKey(const Key('ceoSalesRange')), findsOneWidget);
      expect(find.text('1 Jul – 4 Dec 2026'), findsOneWidget);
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

    testWidgets('the team table: leads, contacted, booked, conversion, first reply', (t) async {
      await _pump(t);
      await _reportsTab(t);
      expect(_in('ceoSalesTeamTable', find.text('Sana Sales')), findsOneWidget);
      expect(_in('ceoSalesTeamTable', find.text('8.3%')), findsOneWidget);
      expect(_in('ceoSalesTeamTable', find.text('9 min')), findsOneWidget);
      expect(_in('ceoSalesTeamTable', find.text('31 min')), findsOneWidget);
      expect(_in('ceoSalesTeamTable', find.text('Unassigned')), findsOneWidget);
      expect(_in('ceoSalesTeamTable', find.text('Contacted')), findsOneWidget);
    });

    testWidgets('sources, days from lead to event (the undated said), regions with their value', (t) async {
      await _pump(t);
      await _reportsTab(t);
      expect(_in('ceoSalesSources', find.text('1,116')), findsOneWidget);
      expect(_in('ceoSalesLeadTime', find.text('120 or more')), findsOneWidget);
      expect(_in('ceoSalesLeadTime', find.text('11 leads gave no event date')), findsOneWidget);
      expect(_in('ceoSalesRegions', find.text('Kozhikode')), findsOneWidget);
      expect(_in('ceoSalesRegions', find.text('₹29,00,000')), findsOneWidget);
      expect(find.text('1254 leads · 88 booked · 96 sales worth ₹34,56,000'), findsOneWidget);
    });

    testWidgets('picking dates asks the server for them', (t) async {
      final f = await _pump(t);
      await _reportsTab(t);
      await t.tap(find.byKey(const Key('ceoSalesRange')));
      await t.pumpAndSettle();
      await t.tap(find.text('Last month'));
      await t.pumpAndSettle();
      await t.tap(find.text('Show'));
      await t.pumpAndSettle();
      expect(f.ranges.length, 2);
      final r = f.ranges.last!;
      final now = DateTime.now();
      expect(r.from, DateTime(now.year, now.month - 1, 1));
      expect(find.byKey(const Key('ceoSalesRange')), findsOneWidget);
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

    testWidgets('the sheet offers the choices; ticked ones go to both tabs as chips; × takes one off; Clear all', (t) async {
      final f = await _pump(t);
      expect(find.byKey(const Key('ceoSalesActiveFilters')), findsNothing);
      await t.tap(find.byKey(const Key('ceoSalesFilters')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('ceoSalesFilterSheet')), findsOneWidget);
      await t.tap(find.byKey(const Key('opt_place_Kochi')));
      await t.tap(find.byKey(const Key('opt_salesperson_u1')));
      await t.pump();
      await t.tap(find.byKey(const Key('ceoFiltersApply')));
      await t.pumpAndSettle();
      expect(f.filters.last.of(SalesFilterKind.place), {'Kochi'});
      expect(f.filters.last.of(SalesFilterKind.salesperson), {'u1'});
      expect(find.text('Place: Kochi'), findsOneWidget);
      expect(find.text('Salesperson: Sana Sales'), findsOneWidget);
      expect(find.text('Filters · 2'), findsOneWidget);
      expect(find.textContaining('Narrowed by your filters'), findsWidgets);
      // the reports use them too
      await _reportsTab(t);
      expect(f.reportFilters.last.of(SalesFilterKind.salesperson), {'u1'});
      // × on one chip
      await t.tap(find.descendant(of: find.byKey(const Key('filterChip_place_Kochi')), matching: find.byIcon(Icons.close_rounded)));
      await t.pumpAndSettle();
      expect(f.reportFilters.last.of(SalesFilterKind.place), isEmpty);
      expect(find.text('Place: Kochi'), findsNothing);
      await t.tap(find.byKey(const Key('ceoSalesClearFilters')));
      await t.pumpAndSettle();
      expect(f.reportFilters.last.isEmpty, isTrue);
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

    testWidgets('Reports: a tap on a salesperson (Unassigned = nobody), a source or a region filters by it', (t) async {
      final f = await _pump(t);
      await _reportsTab(t);
      await t.tap(_in('ceoSalesTeamTable', find.text('Arjun')));
      await t.pumpAndSettle();
      expect(f.reportFilters.last.of(SalesFilterKind.salesperson), {'u2'});
      expect(find.text('Salesperson: Arjun'), findsOneWidget);
      await t.tap(_in('ceoSalesTeamTable', find.text('Unassigned')));
      await t.pumpAndSettle();
      expect(f.reportFilters.last.of(SalesFilterKind.salesperson), {'u2', kSalesNotSet});
      expect(find.text('Salesperson: Unassigned'), findsOneWidget);
      await t.tap(_in('ceoSalesSources', find.text('WhatsApp')));
      await t.pumpAndSettle();
      expect(f.reportFilters.last.of(SalesFilterKind.source), {'WhatsApp'});
      await t.tap(_in('ceoSalesRegions', find.text('Karnataka')));
      await t.pumpAndSettle();
      expect(f.reportFilters.last.of(SalesFilterKind.place), {'Karnataka'});
      expect(f.filters.last.of(SalesFilterKind.place), {'Karnataka'}, reason: 'the Overview too');
    });
  });

  group('the period and more options', () {
    testWidgets('this week by default; Today asks for today and the panels say so', (t) async {
      final f = await _pump(t);
      expect(f.periods.last.key, 'week');
      expect(_in('ceoSalesPeriod', find.text('This week')), findsOneWidget);
      expect(find.text('30 Nov – 4 Dec · against the same days last week'), findsOneWidget);
      await t.tap(find.byKey(const Key('ceoSalesPeriod')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('period_today')));
      await t.pumpAndSettle();
      expect(f.periods.last.key, 'today');
      expect(find.text('Sales today'), findsOneWidget);
      expect(find.text('Funnel today'), findsOneWidget);
      expect(find.text('The leads that came in today, by how far they have got'), findsOneWidget);
      expect(find.text('Leads today by place'), findsOneWidget);
      expect(_in('weekAdvance', find.text('same as yesterday')), findsOneWidget);
      expect(find.text('4 Dec · against yesterday'), findsOneWidget);
      // ⋮ → back to this week
      await t.tap(find.byKey(const Key('ceoSalesMore')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('ceoSalesMenuWeek')));
      await t.pumpAndSettle();
      expect(f.periods.last.key, 'week');
    });

    testWidgets('your own dates for the Overview', (t) async {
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
      expect(f.periods.last.key, 'custom');
      expect(f.periods.last.from, DateTime(now.year, now.month - 1, 1));
      expect(find.text('Sales in these dates'), findsOneWidget);
      expect(find.text('The leads that came in these dates, by how far they have got'), findsOneWidget, reason: 'never "came in in"');
    });

    testWidgets('needs a person now: the first six, then Show all', (t) async {
      await _pump(t, fake: _Fake(waiting: 9));
      expect(find.byKey(const Key('waiting_w6')), findsOneWidget);
      expect(find.byKey(const Key('waiting_w7')), findsNothing);
      expect(_in('ceoSalesWaiting', find.text('6 of 9')), findsOneWidget);
      await t.tap(find.byKey(const Key('ceoSalesWaitingAll')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('waiting_w9')), findsOneWidget);
      expect(find.text('Show fewer'), findsOneWidget);
      expect(_in('ceoSalesWaiting', find.text('6 of 9')), findsNothing);
    });

    testWidgets('⋮ → Download Excel: both tabs and the filters in one workbook (the Reports fetched if not opened)', (t) async {
      final saved = <(String, List<int>)>[];
      final f = await _pump(
        t,
        extra: [leadXlsxSaverProvider.overrideWithValue((String name, List<int> bytes) async => saved.add((name, bytes)))],
      );
      await t.tap(_in('ceoSalesByPlace', find.text('Kochi')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('ceoSalesMore')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('ceoSalesExport')));
      await t.pumpAndSettle();
      expect(saved, hasLength(1));
      expect(saved.single.$1, matches(RegExp(r'^ceo-sales-\d{4}-\d{2}-\d{2}\.xlsx$')));
      expect(f.reportFilters.last.of(SalesFilterKind.place), {'Kochi'});
      final book = Excel.decodeBytes(saved.single.$2);
      expect(book.tables.keys, containsAll(['Overview', 'Reports', 'Filters']));
      String text(String sheet) => [
        for (final row in book.tables[sheet]!.rows)
          for (final c in row) '${c?.value ?? ''}',
      ].join('|');
      expect(text('Overview'), contains('New leads today|24'));
      expect(text('Overview'), contains('Malappuram'));
      expect(text('Reports'), contains('Sana Sales'));
      expect(text('Filters'), contains('Place: Kochi'));
      expect(find.textContaining('Saved ceo-sales-'), findsOneWidget);
    });

    testWidgets('⋮ → Clear the filters is off until a filter is on', (t) async {
      await _pump(t);
      await t.tap(find.byKey(const Key('ceoSalesMore')));
      await t.pumpAndSettle();
      expect(t.widget<PopupMenuItem<String>>(find.byKey(const Key('ceoSalesMenuClear'))).enabled, isFalse);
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
    for (final w in [360.0, 390.0, 820.0]) {
      testWidgets('${w.toInt()} wide: both tabs lay out with no overflow', (t) async {
        await _pump(t, width: w, height: 2400);
        expect(t.takeException(), isNull);
        await _reportsTab(t);
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('Overview | Reports is a small switch as wide as its words, not a bar across the screen', (t) async {
      await _pump(t);
      expect(t.getSize(find.byKey(const Key('ceoSalesTabs'))).width, lessThan(400), reason: 'the row is 1248 wide');
      await _reportsTab(t);
      expect(find.byKey(const Key('ceoSalesTeamTable')), findsOneWidget);
      await t.tap(find.text('Overview'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('kpiNewLeads')), findsOneWidget);
    });

    testWidgets('on a phone the tabs have the row: the time moves onto the refresh button', (t) async {
      await _pump(t, width: 390, height: 2400);
      expect(find.byKey(const Key('ceoSalesUpdated')), findsNothing);
      final tip = t.widget<IconButton>(find.byKey(const Key('ceoSalesRefresh'))).tooltip!;
      expect(tip, startsWith('Updated '));
      expect(t.getRect(find.text('Reports')).right, lessThan(t.getRect(find.byKey(const Key('ceoSalesRefresh'))).left));
      await _reportsTab(t);
      expect(find.byKey(const Key('ceoSalesTeamTable')), findsOneWidget);
    });

    testWidgets('on a phone the alerts chips go one under the other, neither cut short', (t) async {
      await _pump(t, width: 390, height: 2400);
      final a = t.getRect(find.text('2 follow-ups late')), b = t.getRect(find.text('1 lost to approve'));
      expect(b.top, greaterThan(a.top));
      final card = t.getRect(find.byKey(const Key('kpiAlerts')));
      expect(a.right, lessThanOrEqualTo(card.right));
      expect(b.right, lessThanOrEqualTo(card.right));
    });

    testWidgets('on a phone the four figures go two by two', (t) async {
      await _pump(t, width: 390, height: 2400);
      final a = t.getRect(find.byKey(const Key('kpiNewLeads'))), b = t.getRect(find.byKey(const Key('kpiFirstReply')));
      final c = t.getRect(find.byKey(const Key('kpiWaiting')));
      expect(a.top, b.top);
      expect(c.top, greaterThan(a.bottom));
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
        await t.tap(find.byKey(const Key('opt_source_Instagram (Main)')));
        await t.pump();
        await t.tap(find.byKey(const Key('ceoFiltersApply')));
        await t.pumpAndSettle();
        expect(f.filters.last.count, 3);
        expect(find.text('3'), findsWidgets, reason: 'the count on the icon');
        expect(t.takeException(), isNull);
        await _reportsTab(t);
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('a narrow team table drops Contacted and shortens the heads', (t) async {
      await _pump(t, width: 390, height: 2400);
      await _reportsTab(t);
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
