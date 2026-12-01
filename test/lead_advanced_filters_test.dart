// Leads → Advanced filters + Most demanded (backend utils/leadFilters.js, GET /api/leads/demand).
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/models/district.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/marketing/data/campaign.dart';
import 'package:nizan_crm/features/marketing/services/campaign_service.dart';
import 'package:nizan_crm/features/sales/controllers/lead_controller.dart';
import 'package:nizan_crm/features/sales/presentation/widgets/lead_advanced_filters.dart';
import 'package:nizan_crm/features/sales/presentation/widgets/lead_demand_view.dart';
import 'package:nizan_crm/features/sales/services/lead_service.dart';
import 'package:nizan_crm/features/sales/utils/lead_excel_export.dart';
import 'package:nizan_crm/features/sales/utils/lead_demand_pdf.dart';
import 'package:excel/excel.dart' show Excel, TextCellValue, IntCellValue;
import 'package:nizan_crm/features/sales/data/lead.dart';
import 'package:nizan_crm/services/district_service.dart';

class _Recorder implements HttpClientAdapter {
  final List<RequestOptions> calls = [];
  Map<String, dynamic> answer = {'items': [], 'totalItems': 0, 'page': 1, 'totalPages': 1};

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    calls.add(options);
    return ResponseBody.fromString(jsonEncode(answer), 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

const _demandJson = {
  'by': 'date',
  'from': '2026-11-27',
  'to': '2027-02-24',
  'dated': 9,
  'undated': 3,
  'rows': [
    {'key': '2026-12-14', 'label': 'Mon 14 Dec 2026', 'leads': 6, 'open': 4, 'hot': 2, 'converted': 1, 'lost': 1, 'works': 3, 'topPlaces': [{'place': 'Kozhikode', 'leads': 4}, {'place': 'Kochi', 'leads': 2}]},
    {'key': '2026-12-20', 'label': 'Sun 20 Dec 2026', 'leads': 3, 'open': 3, 'hot': 0, 'converted': 0, 'lost': 0, 'works': 0, 'topPlaces': []},
  ],
  'totals': {'leads': 9, 'open': 7, 'hot': 2, 'converted': 1, 'lost': 1, 'works': 3},
  'trend': [
    {'key': '2026-12-14', 'leads': 6},
    {'key': '2026-12-20', 'leads': 3},
  ],
};

class _FakeLeads extends LeadService {
  _FakeLeads() : super(Dio());
  final asked = <LeadDemandWindow>[];
  final bases = <LeadFilter>[];
  @override
  Future<LeadDemand> getLeadDemand(LeadFilter base, LeadDemandWindow window) async {
    asked.add(window);
    bases.add(base);
    if (window.by == 'place') {
      return LeadDemand.fromJson(const {'by': 'place', 'rows': [{'key': 'kozhikode', 'label': 'Kozhikode', 'leads': 7, 'open': 5}], 'noPlace': 2});
    }
    return LeadDemand.fromJson(_demandJson);
  }
}

class _ManyRows extends LeadService {
  _ManyRows() : super(Dio());
  @override
  Future<LeadDemand> getLeadDemand(LeadFilter base, LeadDemandWindow window) async => LeadDemand.fromJson({
        'by': 'date',
        'from': '2027-01-01',
        'to': '2027-01-31',
        'rows': [
          for (var d = 1; d <= 12; d++)
            {'key': '2027-01-${d.toString().padLeft(2, '0')}', 'label': 'Day $d', 'leads': 30 - d, 'open': 20 - d, 'works': 1},
        ],
      });
}

Future<T?> _open<T>(WidgetTester t, Future<T?> Function(BuildContext) show, {List<Override> overrides = const [], double width = 1200}) async {
  t.view.physicalSize = Size(width, 1600);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  T? result;
  var done = false;
  await t.pumpWidget(ProviderScope(
    overrides: [
      districtsProvider.overrideWith((ref) async => const [
            District(id: 'd1', name: 'Kozhikode', regionId: 'r', regionName: 'Calicut', status: 'active'),
            District(id: 'd2', name: 'Thrissur', regionId: 'r', regionName: 'Calicut', status: 'active'),
          ]),
      campaignOptionsProvider.overrideWith((ref) async => const [CampaignOption(id: 'c1', title: 'Kerala Nov')]),
      ...overrides,
    ],
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(body: Builder(builder: (ctx) => Center(child: TextButton(onPressed: () async {
        result = await show(ctx);
        done = true;
      }, child: const Text('open'))))),
    ),
  ));
  await t.tap(find.text('open'));
  await t.pumpAndSettle();
  // the caller drives the dialog; the result is read after it closes
  _lastDone = () => done;
  _lastResult = () => result;
  return null;
}

late bool Function() _lastDone;
late Object? Function() _lastResult;

void main() {
  group('the filters as the server reads them', () {
    test('event days as YYYY-MM-DD, several values joined, nothing for what is off', () {
      final f = AdvancedLeadFilter(
        eventFrom: DateTime(2026, 12, 1),
        eventTo: DateTime(2026, 12, 31),
        priorities: const ['Hot', 'Warm'],
        eventTypes: const ['Wedding', 'Reception'],
        district: 'Kozhikode',
        campaignId: 'none',
        budgetMin: 50000,
        booked: 'no',
        followUp: 'overdue',
      );
      expect(f.toQuery(), {
        'eventFrom': '2026-12-01',
        'eventTo': '2026-12-31',
        'priority': 'Hot,Warm',
        'eventType': 'Wedding,Reception',
        'district': 'Kozhikode',
        'campaign': 'none',
        'budgetMin': 50000,
        'booked': 'no',
        'followUp': 'overdue',
      });
      expect(f.toQuery(withEventDates: false).containsKey('eventFrom'), isFalse, reason: 'the demand view sets its own window');
      expect(const AdvancedLeadFilter().toQuery(), isEmpty);
      expect(const AdvancedLeadFilter().isEmpty, isTrue);
    });

    test('one chip per filter, in words; removing one keeps the rest; equal filters are equal', () {
      final f = AdvancedLeadFilter(eventFrom: DateTime(2026, 12, 14), eventTo: DateTime(2026, 12, 14), priorities: const ['Hot'], budgetMin: 50000, budgetMax: 150000, followUp: 'today');
      expect(f.parts.map((p) => p.$2).toList(), ['Event: 14 Dec 2026', 'Hot', 'Budget ₹50,000 – ₹1,50,000', 'Follow-up due today']);
      expect(f.count, 4);
      final g = f.without('budget');
      expect(g.parts.map((p) => p.$1).toList(), ['event', 'priority', 'followUp']);
      expect(f.without('event').eventFrom, isNull);
      expect(AdvancedLeadFilter(priorities: const ['Hot'], eventFrom: DateTime(2026, 12, 14, 9)), AdvancedLeadFilter(priorities: const ['Hot'], eventFrom: DateTime(2026, 12, 14)), reason: 'a day is a day');
      expect(LeadFilter(advanced: const AdvancedLeadFilter(booked: 'yes')) == LeadFilter(), isFalse, reason: 'the list reloads when they change');
      expect(f.withEventDates(null, null).priorities, ['Hot']);
    });

    test('the list sends them; several priorities win over the single one', () async {
      final rec = _Recorder();
      final svc = LeadService(Dio(BaseOptions(baseUrl: 'http://x'))..httpClientAdapter = rec);
      await svc.getLeads(LeadFilter(status: 'New', priority: 'Cold', advanced: const AdvancedLeadFilter(priorities: ['Hot', 'Warm'], booked: 'yes')));
      final q = rec.calls.last.queryParameters;
      expect([q['status'], q['priority'], q['booked'], q['page']], ['New', 'Hot,Warm', 'yes', 1]);
      rec.answer = Map<String, dynamic>.from(_demandJson);
      final d = await svc.getLeadDemand(LeadFilter(source: 'Website', advanced: AdvancedLeadFilter(eventFrom: DateTime(2026, 12, 1), priorities: const ['Hot'])), (by: 'month', from: '2026-11-27', to: '2027-11-26'));
      final dq = rec.calls.last.queryParameters;
      expect(rec.calls.last.path, '/leads/demand');
      expect([dq['by'], dq['from'], dq['to'], dq['source'], dq['priority'], dq.containsKey('eventFrom')], ['month', '2026-11-27', '2027-11-26', 'Website', 'Hot', false]);
      expect(d.rows.first.label, 'Mon 14 Dec 2026');
    });

    test('a demand row opens its days: a date is that day, a month its whole month, a place none', () {
      final d = LeadDemand.fromJson(_demandJson);
      expect([d.dated, d.undated, d.rows.length], [9, 3, 2]);
      expect(d.rows.first.topPlaces, [('Kozhikode', 4), ('Kochi', 2)]);
      expect(d.rows.first.eventDays, (DateTime(2026, 12, 14), DateTime(2026, 12, 14)));
      expect(const LeadDemandRow(key: '2027-02', label: 'Feb 2027').eventDays, (DateTime(2027, 2, 1), DateTime(2027, 2, 28)));
      expect(const LeadDemandRow(key: 'kozhikode', label: 'Kozhikode').eventDays, isNull);
      expect(demandWindowOf('date', kLeadDemandWindows[1], DateTime(2026, 11, 27, 15)), (by: 'date', from: '2026-11-27', to: '2027-02-24'));
      expect(demandWindowOf('date', kLeadDemandWindows[4], DateTime(2026, 11, 27)), (by: 'date', from: '2026-08-29', to: '2026-11-27'));
    });
  });

  group('Advanced filters dialog', () {
    for (final width in [390.0, 1200.0]) {
      testWidgets('choose priority, the next 30 days, a district, the budget, not booked → those filters (${width.toInt()} px)', (t) async {
        await _open<LeadFiltersChoice>(t, (ctx) => showLeadAdvancedFilters(ctx, current: const AdvancedLeadFilter(), eventTypes: const ['Wedding', 'Reception']), width: width);
        expect(t.takeException(), isNull, reason: 'no overflow');
        await t.tap(find.byKey(const Key('adv_priority_Hot')));
        await t.tap(find.byKey(const Key('adv_event_30')));
        await t.tap(find.byKey(const Key('adv_type_Reception')));
        await t.pump();
        await t.ensureVisible(find.byKey(const Key('adv_district')));
        await t.tap(find.byKey(const Key('adv_district')));
        await t.pumpAndSettle();
        await t.tap(find.text('Thrissur').last);
        await t.pumpAndSettle();
        await t.ensureVisible(find.byKey(const Key('adv_budget_min')));
        await t.enterText(find.byKey(const Key('adv_budget_min')), '50000');
        await t.ensureVisible(find.byKey(const Key('adv_booked_no')));
        await t.tap(find.byKey(const Key('adv_booked_no')));
        await t.pump();
        await t.tap(find.byKey(const Key('adv_apply')));
        await t.pumpAndSettle();
        expect(_lastDone(), isTrue);
        final choice = _lastResult() as LeadFiltersChoice;
        expect(choice.download, '', reason: '"Show leads" only shows them');
        final f = choice.filters;
        final now = DateTime.now();
        expect(f.priorities, ['Hot']);
        expect(f.eventTypes, ['Reception']);
        expect(f.district, 'Thrissur');
        expect(f.budgetMin, 50000);
        expect(f.booked, 'no');
        expect(f.eventFrom, DateTime(now.year, now.month, now.day));
        expect(f.eventTo, DateTime(now.year, now.month, now.day + 29));
      });
    }

    testWidgets('a budget upside down is refused; "Clear all" gives back no filter', (t) async {
      await _open<LeadFiltersChoice>(t, (ctx) => showLeadAdvancedFilters(ctx, current: const AdvancedLeadFilter(booked: 'yes', priorities: ['Cold']), eventTypes: const ['Wedding']));
      expect(t.widget<FilterChip>(find.byKey(const Key('adv_priority_Cold'))).selected, isTrue, reason: 'opens on the filters on now');
      await t.ensureVisible(find.byKey(const Key('adv_budget_min')));
      await t.enterText(find.byKey(const Key('adv_budget_min')), '90000');
      await t.enterText(find.byKey(const Key('adv_budget_max')), '10000');
      await t.tap(find.byKey(const Key('adv_apply')));
      await t.pumpAndSettle();
      expect(find.text('The highest budget is below the lowest.'), findsOneWidget);
      expect(_lastDone(), isFalse);
      await t.tap(find.byKey(const Key('adv_clear')));
      await t.pumpAndSettle();
      expect((_lastResult() as LeadFiltersChoice).filters.isEmpty, isTrue);
    });
  });

  group('Most demanded', () {
    test('when a day is, from today', () {
      final now = DateTime(2026, 11, 27, 15);
      expect(whenFromToday(DateTime(2026, 11, 27), now), 'Today');
      expect(whenFromToday(DateTime(2026, 11, 28), now), 'Tomorrow');
      expect(whenFromToday(DateTime(2027, 1, 31), now), 'In 65 days');
      expect(whenFromToday(DateTime(2026, 11, 20), now), '7 days ago');
    });

    test('the summary line: day counts as they are, a long window summed into slices', () {
      final d = LeadDemand.fromJson(_demandJson);
      expect([d.totals.leads, d.totals.works], [9, 3]);
      expect(d.trendLine(), [6.0, 3.0]);
      final long = LeadDemand.fromJson({
        'from': '2026-01-01',
        'to': '2026-12-31',
        'trend': [for (var m = 1; m <= 12; m++) for (final day in [3, 17]) {'key': '2026-${m.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}', 'leads': m}],
      });
      final line = long.trendLine(points: 12);
      expect(line.length, 12);
      expect(line.reduce((a, b) => a + b), 156, reason: 'nothing lost: every lead in some slice');
      expect(line.last > line.first, isTrue);
    });

    for (final width in [390.0, 1200.0]) {
      testWidgets('the three most asked for as cards — date block, rank name, counts, places — the window\'s totals and line (${width.toInt()} px)', (t) async {
        final fake = _FakeLeads();
        final base = LeadFilter(status: 'New', advanced: const AdvancedLeadFilter(priorities: ['Hot']));
        await _open<LeadDemandPick>(t, (ctx) => showLeadDemand(ctx, base: base), overrides: [leadServiceProvider.overrideWithValue(fake)], width: width);
        expect(t.takeException(), isNull, reason: 'no overflow');
        expect(find.text('Most Demanded'), findsOneWidget);
        expect(find.text('Most in Demand'), findsOneWidget);
        expect(find.text('Popular Date'), findsOneWidget);
        expect(find.text('14'), findsOneWidget, reason: 'the big day number');
        expect(find.text('Dec 2026'), findsNWidgets(2));
        expect(find.text('6 leads'), findsOneWidget);
        expect(find.text('2 hot'), findsOneWidget);
        expect(find.text('3 works booked'), findsOneWidget);
        expect(find.text('Mostly Kozhikode (4), Kochi (2)'), findsOneWidget);
        expect(find.byKey(const Key('demand_crown')), findsOneWidget);
        expect(
          find.descendant(of: find.byKey(const Key('demand_totals')), matching: find.byType(Text)).evaluate().map((e) => (e.widget as Text).data).toList(),
          ['9 leads', '•  7 open', '•  2 hot', '•  3 works booked'],
          reason: 'each part stays whole when the line wraps',
        );
        expect(find.text('90 Days'), findsOneWidget);
        expect(find.byKey(const Key('demand_trend')), findsOneWidget);
        expect(find.textContaining('3 leads still on the day they came in'), findsOneWidget, reason: 'says what it left out');
        expect(fake.bases.single, base, reason: 'with the list\'s filters');
        expect(fake.asked.single.by, 'date');
        await t.tap(find.byKey(const Key('demand_row_2026-12-14')));
        await t.pumpAndSettle();
        final pick = _lastResult() as LeadDemandPick;
        expect([pick.from, pick.to, pick.filters], [DateTime(2026, 12, 14), DateTime(2026, 12, 14), null]);
      });
    }

    testWidgets('by place: the place is the card\'s name; a place opens its leads by name; another window asks again', (t) async {
      final fake = _FakeLeads();
      await _open<LeadDemandPick>(t, (ctx) => showLeadDemand(ctx, base: LeadFilter()), overrides: [leadServiceProvider.overrideWithValue(fake)]);
      await t.tap(find.text('Places'));
      await t.pumpAndSettle();
      expect(find.text('Kozhikode'), findsOneWidget);
      expect(find.text('#1'), findsOneWidget);
      expect(find.textContaining('2 leads with no district or location'), findsOneWidget);
      await t.ensureVisible(find.byKey(const Key('demand_window_3'))); // the window pills scroll sideways
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('demand_window_3')));
      await t.pumpAndSettle();
      expect(fake.asked.map((w) => w.by).toList(), ['date', 'place', 'place']);
      expect(fake.asked.last.to.compareTo(fake.asked[1].to) > 0, isTrue, reason: 'the next 12 months reach further');
      await t.tap(find.byKey(const Key('demand_row_kozhikode')));
      await t.pumpAndSettle();
      expect((_lastResult() as LeadDemandPick).place, 'Kozhikode');
    });

    testWidgets('past the top three: "Upcoming Demand", five at first, View All shows the rest', (t) async {
      final fake = _ManyRows();
      await _open<LeadDemandPick>(t, (ctx) => showLeadDemand(ctx, base: LeadFilter()), overrides: [leadServiceProvider.overrideWithValue(fake)]);
      final list = find.byType(Scrollable).first;
      await t.scrollUntilVisible(find.text('Upcoming Demand'), 200, scrollable: list);
      await t.scrollUntilVisible(find.byKey(const Key('demand_row_2027-01-08')), 200, scrollable: list);
      expect(find.byKey(const Key('demand_row_2027-01-08')), findsOneWidget, reason: 'the 8th: the top 3 and 5 more');
      await t.drag(list, const Offset(0, -2000));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('demand_row_2027-01-09')), findsNothing, reason: 'not before View All');
      await t.ensureVisible(find.byKey(const Key('demand_view_all')));
      await t.tap(find.byKey(const Key('demand_view_all')));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.byKey(const Key('demand_row_2027-01-12')), 200, scrollable: list);
      expect(find.byKey(const Key('demand_row_2027-01-12')), findsOneWidget);
      expect(find.text('Show less'), findsOneWidget);
    });

    testWidgets('the sliders: Advanced filters (no event dates, no download) re-ask with them, and come back to the list on close', (t) async {
      final fake = _FakeLeads();
      await _open<LeadDemandPick>(t, (ctx) => showLeadDemand(ctx, base: LeadFilter(advanced: AdvancedLeadFilter(eventFrom: DateTime(2026, 12, 1))), eventTypes: const ['Wedding']), overrides: [
        leadServiceProvider.overrideWithValue(fake),
      ]);
      await t.tap(find.byKey(const Key('demand_filters')));
      await t.pumpAndSettle();
      expect(find.text('Event date'), findsNothing, reason: 'the window sets the dates here');
      expect(find.byKey(const Key('adv_download')), findsNothing, reason: 'the popup downloads its own list');
      await t.tap(find.byKey(const Key('adv_priority_Hot')));
      await t.pump();
      await t.tap(find.byKey(const Key('adv_apply')));
      await t.pumpAndSettle();
      expect(fake.bases.last.advanced.priorities, ['Hot']);
      expect(fake.bases.last.advanced.eventFrom, DateTime(2026, 12, 1), reason: 'the list\'s own dates kept for the way back');
      expect(find.descendant(of: find.byKey(const Key('demand_filters')), matching: find.text('1')), findsOneWidget, reason: 'one filter on');
      await t.tap(find.byKey(const Key('demand_close')));
      await t.pumpAndSettle();
      final pick = _lastResult() as LeadDemandPick;
      expect([pick.from, pick.place, pick.filters?.priorities], [null, '', ['Hot']]);
    });
  });

  testWidgets('the bar: the count on the button, a chip per filter, ✕ removes that one', (t) async {
    final removed = <String>[];
    await t.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: LeadAdvancedBar(
          advanced: AdvancedLeadFilter(priorities: const ['Hot'], booked: 'no', eventFrom: DateTime(2026, 12, 14), eventTo: DateTime(2026, 12, 20)),
          onOpen: () {},
          onDemand: () {},
          onRemove: removed.add,
          onClear: () {},
        ),
      ),
    ));
    expect(find.text('Advanced filters · 3'), findsOneWidget);
    expect(find.text('Event: 14 Dec 2026 – 20 Dec 2026'), findsOneWidget);
    expect(find.byKey(const Key('leads_filters_clear')), findsOneWidget);
    t.widget<InputChip>(find.byKey(const Key('leads_filter_chip_booked'))).onDeleted!();
    expect(removed, ['booked']);
  });

  group('Download', () {
    testWidgets('"Download ▾ → Excel" in Advanced filters answers the filters AND the format', (t) async {
      await _open<LeadFiltersChoice>(t, (ctx) => showLeadAdvancedFilters(ctx, current: const AdvancedLeadFilter(), eventTypes: const ['Wedding']));
      await t.tap(find.byKey(const Key('adv_priority_Hot')));
      await t.pump();
      await t.tap(find.byKey(const Key('adv_download')));
      await t.pumpAndSettle();
      expect(find.text('PDF report'), findsOneWidget);
      await t.tap(find.text('Excel (.xlsx)'));
      await t.pumpAndSettle();
      final c = _lastResult() as LeadFiltersChoice;
      expect([c.filters.priorities, c.download], [['Hot'], 'xlsx']);
    });

    testWidgets('on a phone the Download button is an icon and the footer fits', (t) async {
      await _open<LeadFiltersChoice>(t, (ctx) => showLeadAdvancedFilters(ctx, current: const AdvancedLeadFilter(), eventTypes: const ['Wedding']), width: 360);
      expect(t.takeException(), isNull, reason: 'no overflow');
      expect(find.descendant(of: find.byKey(const Key('adv_download')), matching: find.text('Download')), findsNothing);
      await t.tap(find.byKey(const Key('adv_download')));
      await t.pumpAndSettle();
      await t.tap(find.text('PDF report'));
      await t.pumpAndSettle();
      expect((_lastResult() as LeadFiltersChoice).download, 'pdf');
    });

    test('the Excel file: every lead, names for ids, real dates, and the filters it was taken with', () {
      final lead = Lead.fromJson({
        '_id': 'L1', 'name': 'Aisha', 'phone': '9876543210', 'source': 'Instagram', 'status': 'New', 'priority': 'Hot', 'eventType': 'Wedding',
        'enquiryDate': '2026-12-13T18:30:00.000Z', 'district': 'Kozhikode', 'budget': 80000, 'assignedTo': 'u1', 'campaignId': 'c1',
        'createdAt': '2026-11-20T05:00:00.000Z', 'updatedAt': '2026-11-20T05:00:00.000Z',
      });
      final bytes = leadsXlsx([lead], userNames: const {'u1': 'Sana'}, campaignNames: const {'c1': 'Kerala Nov'}, filters: const ['Hot', 'Not booked']);
      final book = Excel.decodeBytes(bytes);
      final rows = book['Leads'].rows;
      expect([for (final c in rows.first) c?.value.toString()].take(3).toList(), ['Name', 'Phone', 'Alternate number']);
      final row = rows[1];
      String cell(String col) => row[kLeadExcelColumns.indexOf(col)]?.value.toString() ?? '';
      expect([cell('Name'), cell('Priority'), cell('Assigned to'), cell('Campaign'), cell('District')], ['Aisha', 'Hot', 'Sana', 'Kerala Nov', 'Kozhikode']);
      expect(row[kLeadExcelColumns.indexOf('Budget')]?.value, isA<IntCellValue>());
      expect(cell('Event date (Date Enquired For)'), startsWith('2026-12-14'), reason: 'the IST day, as a date');
      final filters = book['Filters'].rows.map((r) => r.map((c) => c?.value.toString() ?? '').join('|')).toList();
      expect(filters.any((r) => r.contains('Leads|1')), isTrue);
      expect(filters.any((r) => r.contains('Filters|Hot')), isTrue);
      expect(filters.any((r) => r.contains('Not booked')), isTrue);
      expect(book.tables.keys.toList(), ['Leads', 'Filters']);
    });

    test('the Most demanded file: one row per date with its counts and places; the window on the second sheet', () {
      final d = LeadDemand.fromJson(_demandJson);
      final book = Excel.decodeBytes(demandXlsx(d, filters: const ['Hot'], windowLabel: 'Next 90 days'));
      final rows = book['Most demanded'].rows;
      expect([for (final c in rows.first) c?.value.toString()], ['Rank', 'Event date', 'Leads', 'Open', 'Hot', 'Booked', 'Lost', 'Works booked', 'Places most asked for']);
      expect([for (final c in rows[1]) c?.value.toString()], ['1', 'Mon 14 Dec 2026', '6', '4', '2', '1', '1', '3', 'Kozhikode (4), Kochi (2)']);
      expect(rows[1][1]?.value, isA<TextCellValue>());
      final second = book['Filters'].rows.map((r) => r.map((c) => c?.value.toString() ?? '').join('|')).join('\n');
      expect(second, contains('Next 90 days (2026-11-27 – 2027-02-24)'));
      expect(second, contains('3 leads still on the day they came in'));
    });

    test('the PDF header keeps to what its font can draw', () {
      expect(pdfSafe('Budget ₹50,000 – ₹1,00,000 · Hot'), 'Budget Rs 50,000 - Rs 1,00,000 | Hot');
    });

    for (final (fmt, title) in const [('xlsx', 'Excel (.xlsx)'), ('pdf', 'PDF report')]) {
      testWidgets('Most demanded → Download → $title saves the ranking on screen', (t) async {
        final fake = _FakeLeads();
        final xlsx = <(String, List<int>)>[];
        final pdf = <(String, List<int>)>[];
        await _open<LeadDemandPick>(t, (ctx) => showLeadDemand(ctx, base: LeadFilter(), listFiltersInWords: const ['Status: New']), overrides: [
          leadServiceProvider.overrideWithValue(fake),
          leadXlsxSaverProvider.overrideWithValue((name, bytes) async => xlsx.add((name, bytes))),
          leadPdfSaverProvider.overrideWithValue((name, bytes) async => pdf.add((name, bytes))),
        ]);
        await t.tap(find.byKey(const Key('demand_download')));
        await t.pumpAndSettle();
        await t.tap(find.text(title));
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
        await t.pumpAndSettle();
        final saved = fmt == 'pdf' ? pdf : xlsx;
        expect(saved.single.$1, matches(RegExp('^most-demanded-dates-\\d{4}-\\d{2}-\\d{2}\\.$fmt\$')));
        if (fmt == 'pdf') {
          expect(String.fromCharCodes(saved.single.$2.take(4)), '%PDF');
        } else {
          expect(Excel.decodeBytes(saved.single.$2)['Most demanded'].rows.length, 3, reason: 'the header and the two dates');
        }
        expect(find.textContaining('Downloaded most-demanded-dates'), findsOneWidget);
      });
    }
  });
}
