import 'package:dio/dio.dart';
import 'package:excel/excel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/models/district.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/marketing/data/campaign_hub_models.dart';
import 'package:nizan_crm/features/marketing/data/campaign_targeting_models.dart';
import 'package:nizan_crm/features/marketing/data/marketing_clients_models.dart';
import 'package:nizan_crm/features/marketing/data/marketing_revenue_models.dart';
import 'package:nizan_crm/features/marketing/data/team_models.dart';
import 'package:nizan_crm/features/marketing/presentation/campaignhub/campaign_editor.dart';
import 'package:nizan_crm/features/marketing/presentation/campaignhub/campaign_targeting.dart';
import 'package:nizan_crm/features/marketing/presentation/campaignhub/hub_export.dart';
import 'package:nizan_crm/features/marketing/presentation/campaignhub/hub_revenue_tab.dart';
import 'package:nizan_crm/features/marketing/presentation/clients/marketing_clients_screen.dart';
import 'package:nizan_crm/features/marketing/services/campaign_hub_service.dart';
import 'package:nizan_crm/features/marketing/services/marketing_clients_service.dart';
import 'package:nizan_crm/features/marketing/services/team_service.dart';
import 'package:nizan_crm/features/marketing/utils/clients_excel.dart';
import 'package:nizan_crm/services/district_service.dart';

// The user's list of 2026-12-07, items #4 (Marketing Revenue → Campaigns → Revenue & ROI), #5 (Marketing → Clients & Reviews) and #6
// (campaign targeting: districts, pincodes, cultures, a festival; did it reach them; where demand was).

const _k1 = '6b178ae4d6d7543a6125bb01';
const _k2 = '6b178ae4d6d7543a6125bb02';

// ── fixtures (the server's payloads) ──────────────────────────────────────────────────────────────────────────────────────────

Map<String, dynamic> _kpi(num? now, num? before, num? change) => {'now': now, 'before': before, 'change': change};

Map<String, dynamic> _revenue({bool awaiting = true, bool truncated = false}) => {
      'from': '2026-12-01',
      'to': '2026-12-07',
      'brand': 'all',
      'previous': {'from': '2026-11-24', 'to': '2026-11-30'},
      'kpis': {
        'revenue': _kpi(30000, 10000, 200),
        'bookings': _kpi(2, 1, 100),
        'cost': _kpi(6000, 3000, 100),
        'return': _kpi(5, 3.33, 50.2),
        'roiPct': _kpi(400, 233.3, 71.4),
        'share': _kpi(66.7, 50, 33.4),
        'avgBooking': _kpi(15000, 10000, 50),
      },
      'allSales': {'revenue': 45000, 'bookings': 4},
      'costs': {'adSpend': 3000, 'offlineEvents': 1000, 'shoots': 2000, 'total': 6000, 'shootsAwaiting': awaiting ? 4500 : 0},
      'previousCosts': {'adSpend': 3000, 'offlineEvents': 0, 'shoots': 0, 'total': 3000, 'shootsAwaiting': 0},
      'sources': [
        {'key': 'meta_ads', 'label': 'Paid Ads / Trial Campaign Leads', 'bookings': 2, 'revenue': 30000, 'marketingBookings': 2, 'marketingRevenue': 30000, 'marketingSource': true},
        {'key': 'walk_in', 'label': 'Walk-in', 'bookings': 1, 'revenue': 10000, 'marketingBookings': 0, 'marketingRevenue': 0, 'marketingSource': false},
        {'key': 'no_lead', 'label': 'No lead (booked directly)', 'bookings': 1, 'revenue': 5000, 'marketingBookings': 0, 'marketingRevenue': 0, 'marketingSource': false},
      ],
      'campaigns': [
        {'id': 'c1', 'title': 'Eid looks', 'platform': 'meta', 'platformLabel': 'Meta', 'brand': 'kerala', 'status': 'active', 'spend': 3000, 'bookings': 2, 'revenue': 30000, 'return': 10},
        {'id': 'c2', 'title': 'Flyers at the expo', 'platform': 'offline', 'platformLabel': 'Offline', 'brand': 'kerala', 'status': 'active', 'spend': 1000, 'bookings': 0, 'revenue': 0, 'return': 0},
      ],
      'untagged': {'bookings': 1, 'revenue': 8000},
      'trend': [
        for (var i = 1; i <= 7; i++) {'key': '2026-12-0$i', 'label': '$i Dec', 'from': '2026-12-0$i', 'to': '2026-12-0$i', 'revenue': i == 6 ? 30000 : 0, 'bookings': i == 6 ? 2 : 0, 'cost': i == 6 ? 3000 : (i == 5 ? 3000 : 0)},
      ],
      'truncated': truncated,
    };

Map<String, dynamic> _review({String state = 'submitted', bool contact = false, bool use = false, bool tag = false, int overall = 5, int? nps = 10, String instagram = ''}) => state != 'submitted'
    ? {'state': state, 'sentAt': '2026-12-06T14:30:00.000Z'}
    : {
        'state': 'submitted',
        'sentAt': '2026-12-06T14:30:00.000Z',
        'submittedAt': '2026-12-07T05:00:00.000Z',
        'overall': overall,
        'makeup': 5,
        'hair': 4,
        'saree': 0,
        'score': 4.7,
        'nps': nps,
        'lookMatch': 'much_better',
        'comfortable': 'definitely_yes',
        'recommend': 'yes',
        'bookAgain': 'maybe',
        'likedMost': 'The eyes',
        'couldBeBetter': 'Late by 20 min',
        'testimonial': 'Loved my look',
        'mayUse': use,
        'mayTag': tag,
        'mayContact': contact,
        'instagram': instagram,
      };

Map<String, dynamic> _client(String id, {String name = 'Asha', String phone = '98••••••10', String email = 'a•••@gmail.com', bool shown = false, Map<String, dynamic>? review, String culture = 'Muslim', bool cultureSet = true}) => {
      'id': id,
      'bookingNumber': 'BK-$id',
      'name': name,
      'phone': phone,
      'email': email,
      'contactShown': shown,
      'eventDate': '2026-12-05',
      'days': 2,
      'bookedOn': '2026-11-02',
      'status': 'confirmed',
      'area': 'Feroke',
      'district': 'Kozhikode',
      'districtId': _k1,
      'pincode': '673631',
      'region': 'Kerala',
      'brand': 'kerala',
      'culture': culture,
      'cultureSet': cultureSet,
      'packageName': 'Nikah bridal + Reception look',
      'value': 25000,
      'artists': ['Nihala', 'Hasna'],
      'source': 'Paid Ads / Trial Campaign Leads',
      'campaign': 'Eid looks',
      'review': review ?? _review(),
    };

Map<String, dynamic> _clients({List<Map<String, dynamic>>? items, int total = 3}) => {
      'from': '2026-12-01',
      'to': '2026-12-07',
      'brand': 'all',
      'kpis': {'clients': total, 'reviewsSent': 2, 'reviewed': 2, 'responseRate': 100, 'avgRating': 4, 'nps': 0, 'npsAnswers': 2, 'promoters': 1, 'detractors': 1, 'mayContact': 1, 'mayUse': 1, 'mayTag': 1},
      'breakdowns': {
        'cultures': [{'key': 'Muslim', 'label': 'Muslim', 'clients': 2, 'reviewed': 2, 'avgRating': 4}, {'key': 'unknown', 'label': 'Not known', 'clients': 1, 'reviewed': 0, 'avgRating': null}],
        'districts': [{'key': _k1, 'label': 'Kozhikode', 'clients': 3, 'reviewed': 2, 'avgRating': 4}],
      },
      'total': total,
      'page': 1,
      'pageSize': 25,
      'items': items ??
          [
            _client('1', name: 'Asha', phone: '9876500001', email: 'asha@gmail.com', shown: true, review: _review(contact: true, use: true, instagram: '@asha')),
            _client('2', name: 'Fathima', review: _review(overall: 3, nps: 5, tag: true, instagram: '@fathima')),
            _client('3', name: 'Mary', culture: '', cultureSet: false, review: _review(state: 'not_sent')),
          ],
      'exportCapped': false,
    };

Map<String, dynamic> _suggestions() => {
      'from': '2025-12-09',
      'to': '2026-12-08',
      'basis': 'last_12_months',
      'brand': 'all',
      'truncated': false,
      'districts': [{'districtId': _k2, 'name': 'Malappuram', 'leads': 40, 'bookings': 12}, {'districtId': _k1, 'name': 'Kozhikode', 'leads': 55, 'bookings': 9}],
      'pincodes': [{'code': '676505', 'district': 'Malappuram', 'leads': 9, 'bookings': 4}, {'code': '673001', 'district': 'Kozhikode', 'leads': 1, 'bookings': 1}],
      'cultures': [{'culture': 'Muslim', 'bookings': 14, 'share': 66.7}, {'culture': 'Hindu', 'bookings': 7, 'share': 33.3}],
      'totals': {'leads': 120, 'bookings': 21, 'cultureUnknown': 3},
    };

// ── fakes ─────────────────────────────────────────────────────────────────────────────────────────────────────────────────────

class _FakeHub extends MarketingCampaignHubService {
  _FakeHub() : super(Dio());
  Map<String, dynamic> revenueJson = _revenue();
  final revenueFilters = <TeamFilter>[];
  final saved = <({Map<String, dynamic> body, String? id})>[];
  final suggestQueries = <({String? start, String? end, String brand})>[];

  @override
  Future<RevenueReport> revenue(TeamFilter f) async {
    revenueFilters.add(f);
    return RevenueReport.fromJson(revenueJson);
  }

  @override
  Future<HubSetup> setup() async => HubSetup.fromJson({'campaigns': [], 'seasons': [{'key': 'onam', 'label': 'Onam'}, {'key': 'ramadan_eid', 'label': 'Ramadan / Eid'}], 'cultures': ['Hindu', 'Muslim', 'Christian', 'Other']});

  @override
  Future<TargetingSuggestions> suggestTargets({String? start, String? end, String brand = 'all'}) async {
    suggestQueries.add((start: start, end: end, brand: brand));
    return TargetingSuggestions.fromJson(_suggestions());
  }

  @override
  Future<HubCampaign> saveCampaign(Map<String, dynamic> body, {String? id}) async {
    saved.add((body: body, id: id));
    return HubCampaign.fromJson({'id': id ?? 'new', ...body});
  }
}

class _FakeClients extends MarketingClientsService {
  _FakeClients() : super(Dio());
  Map<String, dynamic> json = _clients();
  final queries = <ClientsQuery>[];
  final allQueries = <ClientsQuery>[];

  @override
  Future<ClientsPage> clients(TeamFilter f, ClientsQuery q) async {
    queries.add(q);
    return ClientsPage.fromJson(json);
  }

  @override
  Future<ClientsPage> all(TeamFilter f, ClientsQuery q) async {
    allQueries.add(q);
    return ClientsPage.fromJson(json);
  }
}

class _NoTeam extends MarketingTeamService {
  _NoTeam() : super(Dio());
  @override
  Future<LogSetup> logSetup({required String date, String? memberId}) async => throw Exception('no team in this test');
}

const _districts = [
  District(id: _k1, name: 'Kozhikode', regionId: 'r1', regionName: 'Kerala', status: 'active'),
  District(id: _k2, name: 'Malappuram', regionId: 'r1', regionName: 'Kerala', status: 'active'),
];

Finder _k(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(_k(key));
  await tester.tap(_k(key));
  await tester.pumpAndSettle();
}

Future<void> _pumpApp(WidgetTester tester, Widget home, {required List<Override> overrides, Size size = const Size(1280, 2200)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      marketingTeamServiceProvider.overrideWithValue(_NoTeam()),
      districtsProvider.overrideWith((ref) async => _districts),
      ...overrides,
    ],
    child: MaterialApp(theme: AppTheme.lightTheme, home: Scaffold(body: home)),
  ));
  await tester.pumpAndSettle();
}

/// A button that opens the campaign form (new, or [campaign]).
class _OpenEditor extends ConsumerWidget {
  const _OpenEditor({this.campaign});
  final HubCampaign? campaign;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Center(child: ElevatedButton(key: const Key('open'), onPressed: () => showCampaignEditor(context, ref, campaign: campaign), child: const Text('open')));
}

void main() {
  group('#6 targeting — the rules the form keeps', () {
    test('pincodes typed in one go: commas, semicolons, new lines; "673 001" is one, two 6-digit groups are two; the first bad piece is named', () {
      final ok = TargetingDraft.parsePincodes('673 001, 673002;673003 673004\n673001');
      expect(ok.$1, ['673001', '673002', '673003', '673004']);
      expect(ok.$2, isNull);
      final bad = TargetingDraft.parsePincodes('673001, 67300');
      expect(bad.$1, ['673001']);
      expect(bad.$2, '67300');
      expect(TargetingDraft.parsePincodes('Calicut').$2, 'Calicut');
      expect(TargetingDraft.parsePincodes('  ').$1, isEmpty);
      expect(isTargetPincode('073001'), isFalse, reason: 'never starts with 0');
    });

    test('what Save sends: every target field, cultures in the list order, the pincode still typed added — or refused', () {
      final d = const TargetingDraft().addDistrict(_k1, 'Kozhikode').addPincode('673001').addCulture('Muslim').addCulture('Hindu').copyWith(season: 'ramadan_eid', pending: '676505');
      final r = d.toBody();
      expect(r.error, isNull);
      expect(r.body, {'targetDistricts': [_k1], 'targetPincodes': ['673001', '676505'], 'targetCultures': ['Hindu', 'Muslim'], 'targetSeason': 'ramadan_eid'});
      expect(d.copyWith(pending: '6765').toBody().error, '"6765" is not a pincode (6 digits).');
      expect(const TargetingDraft().toBody().body, {'targetDistricts': [], 'targetPincodes': [], 'targetCultures': [], 'targetSeason': ''}, reason: 'cleared');
      expect(d.addDistrict(_k1, 'Kozhikode').districts.length, 1, reason: 'once');
    });

    test('a campaign reads its targets and its reach report; a missing part is empty, never a crash', () {
      final c = HubCampaign.fromJson({'id': 'c1', 'title': 'Eid looks', 'targets': {'districts': [{'id': _k1, 'name': 'Kozhikode'}], 'pincodes': ['673001'], 'cultures': ['Muslim'], 'season': 'ramadan_eid', 'seasonLabel': 'Ramadan / Eid', 'any': true}});
      expect(c.targets.any, isTrue);
      expect(c.targets.districts.single.name, 'Kozhikode');
      expect(HubCampaign.fromJson({'id': 'c2', 'title': 'x'}).targets.any, isFalse);
      expect(TargetingReport.fromJson(null), isNull);
      final r = TargetingReport.fromJson({
        'places': {'rows': [{'kind': 'district', 'key': _k1, 'label': 'Kozhikode', 'leads': 1, 'booked': 1, 'revenue': 10000}], 'onTarget': {'leads': 2, 'booked': 1, 'revenue': 10000}, 'outside': {'leads': 1}, 'noPlace': {}, 'onTargetPct': 66.7},
        'cultures': null,
      })!;
      expect(r.places!.onTargetPct, 66.7);
      expect(r.places!.outside.leads, 1);
      expect(r.cultures, isNull);
      expect(HubSetup.fromJson({}).seasons, kTargetSeasons, reason: 'the fallback lists');
    });
  });

  group('#6 targeting — the campaign form', () {
    testWidgets('aims a new campaign at districts, pincodes, cultures and a festival; Save sends them', (tester) async {
      final hub = _FakeHub();
      await _pumpApp(tester, const _OpenEditor(), overrides: [marketingCampaignHubServiceProvider.overrideWithValue(hub)]);
      await _tap(tester, 'open');
      expect(_k('tg_section'), findsOneWidget);
      await tester.enterText(_k('cmp_title'), 'Eid looks');
      // a district from the list
      await tester.ensureVisible(_k('tg_district_field'));
      await tester.enterText(_k('tg_district_field'), 'kozh');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kozhikode').last);
      await tester.pumpAndSettle();
      expect(_k('tg_district_$_k1'), findsOneWidget);
      // pincodes, one refused then fixed
      await tester.enterText(_k('tg_pincode'), '673 001, 6730');
      await _tap(tester, 'tg_pincode_add');
      expect(find.text('"6730" is not a pincode (6 digits).'), findsOneWidget);
      await tester.enterText(_k('tg_pincode'), '673 001, 673002');
      await _tap(tester, 'tg_pincode_add');
      expect(_k('tg_pin_673001'), findsOneWidget);
      expect(_k('tg_pin_673002'), findsOneWidget);
      await _tap(tester, 'tg_pin_673002'); // a chip is not removed by a tap on it
      expect(_k('tg_pin_673002'), findsOneWidget);
      await _tap(tester, 'tg_culture_Muslim');
      await tester.ensureVisible(_k('tg_season'));
      await tester.tap(_k('tg_season'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ramadan / Eid').last);
      await tester.pumpAndSettle();
      await _tap(tester, 'cmp_save');
      expect(hub.saved, hasLength(1));
      final b = hub.saved.single.body;
      expect(b['title'], 'Eid looks');
      expect(b['targetDistricts'], [_k1]);
      expect(b['targetPincodes'], ['673001', '673002']);
      expect(b['targetCultures'], ['Muslim']);
      expect(b['targetSeason'], 'ramadan_eid');
    });

    testWidgets('a pincode typed but not added goes with Save — a wrong one stops it with the reason', (tester) async {
      final hub = _FakeHub();
      await _pumpApp(tester, const _OpenEditor(), overrides: [marketingCampaignHubServiceProvider.overrideWithValue(hub)]);
      await _tap(tester, 'open');
      await tester.enterText(_k('cmp_title'), 'Onam push');
      await tester.enterText(_k('tg_pincode'), '68000');
      await _tap(tester, 'cmp_save');
      expect(hub.saved, isEmpty);
      expect(tester.widget<Text>(_k('cmp_error')).data, '"68000" is not a pincode (6 digits).');
      await tester.enterText(_k('tg_pincode'), '680001');
      await _tap(tester, 'cmp_save');
      expect(hub.saved.single.body['targetPincodes'], ['680001']);
    });

    testWidgets('Suggest from past demand: last season for the campaign\'s brand; a tap aims at it', (tester) async {
      final hub = _FakeHub();
      await _pumpApp(tester, _OpenEditor(campaign: HubCampaign.fromJson({'id': 'c1', 'title': 'Eid looks', 'brand': 'kerala', 'targets': {'cultures': ['Hindu']}})), overrides: [marketingCampaignHubServiceProvider.overrideWithValue(hub)]);
      await _tap(tester, 'open');
      expect(tester.widget<FilterChip>(_k('tg_culture_Hindu')).selected, isTrue, reason: 'its saved targets are in the form');
      await _tap(tester, 'tg_suggest');
      expect(hub.suggestQueries.single, (start: null, end: null, brand: 'kerala'), reason: 'no dates → the last 12 months');
      expect(find.textContaining('Last 12 months'), findsOneWidget);
      expect(find.textContaining('120 leads, 21 bookings'), findsOneWidget);
      expect(find.text('673001 (Kozhikode) · 1 booked · 1 lead'), findsOneWidget, reason: 'one lead, not "1 leads"');
      expect(find.textContaining('1 leads'), findsNothing);
      await _tap(tester, 'tg_sug_d_$_k2');
      await _tap(tester, 'tg_sug_p_676505');
      await _tap(tester, 'tg_sug_c_Muslim');
      expect(_k('tg_district_$_k2'), findsOneWidget);
      expect(_k('tg_pin_676505'), findsOneWidget);
      await _tap(tester, 'cmp_save');
      final b = hub.saved.single.body;
      expect(hub.saved.single.id, 'c1');
      expect(b['targetDistricts'], [_k2]);
      expect(b['targetPincodes'], ['676505']);
      expect(b['targetCultures'], ['Hindu', 'Muslim']);
    });

    testWidgets('a campaign\'s page shows what it aims at and whether it reached them', (tester) async {
      const t = CampaignTargets(districts: [TargetDistrict(id: _k1, name: 'Kozhikode')], pincodes: ['673001'], cultures: ['Muslim'], season: 'ramadan_eid', seasonLabel: 'Ramadan / Eid');
      final report = TargetingReport.fromJson({
        'places': {
          'rows': [{'kind': 'district', 'key': _k1, 'label': 'Kozhikode', 'leads': 1, 'booked': 1, 'revenue': 10000}, {'kind': 'pincode', 'key': '673001', 'label': '673001', 'leads': 1, 'booked': 0, 'revenue': 0}],
          'onTarget': {'leads': 2, 'booked': 1, 'revenue': 10000},
          'outside': {'leads': 1, 'booked': 1, 'revenue': 20000},
          'noPlace': {'leads': 1, 'booked': 0, 'revenue': 0},
          'onTargetPct': 66.7,
        },
        'cultures': {'rows': [{'kind': 'culture', 'key': 'Muslim', 'label': 'Muslim', 'booked': 1, 'revenue': 10000}], 'other': {'booked': 1, 'revenue': 20000}, 'unknown': {'booked': 0, 'revenue': 0}},
      });
      await _pumpApp(tester, SingleChildScrollView(child: CampaignTargetsView(targets: t, report: report)), overrides: const []);
      expect(find.text('Ramadan / Eid'), findsOneWidget);
      expect(tester.widget<Text>(_k('det_targets_pct')).data, '66.7% of the leads with a known place came from a target place.');
      expect(find.descendant(of: _k('det_target_district_$_k1'), matching: find.text('₹10,000')), findsOneWidget);
      expect(find.descendant(of: _k('det_target_pincode_673001'), matching: find.text('Pincode 673001')), findsOneWidget);
      expect(find.descendant(of: _k('det_target_outside'), matching: find.text('₹20,000')), findsOneWidget);
      expect(_k('det_target_culture_Muslim'), findsOneWidget);
      await _pumpApp(tester, const CampaignTargetsView(targets: CampaignTargets()), overrides: const []);
      expect(_k('det_targets_none'), findsOneWidget);
    });
  });

  group('#4 Revenue & ROI', () {
    testWidgets('the cards: revenue, bookings, cost, return with ROI, share of all sales, average booking', (tester) async {
      final hub = _FakeHub();
      await _pumpApp(tester, const HubRevenueTab(), overrides: [marketingCampaignHubServiceProvider.overrideWithValue(hub)]);
      expect(hub.revenueFilters, isNotEmpty, reason: 'it reads with the shared filter');
      String card(String key) => tester.widgetList<Text>(find.descendant(of: _k(key), matching: find.byType(Text))).map((t) => t.data ?? '').join(' | ');
      expect(card('rv_kpi_revenue'), contains('₹30,000'));
      expect(card('rv_kpi_revenue'), contains('+200%'));
      expect(card('rv_kpi_bookings'), contains('2'));
      expect(card('rv_kpi_cost'), contains('₹6,000'));
      expect(card('rv_kpi_return'), contains('5x'));
      expect(card('rv_kpi_return'), contains('ROI 400%'));
      expect(card('rv_kpi_share'), contains('66.7%'));
      expect(card('rv_kpi_share'), contains('₹45,000'));
      expect(card('rv_kpi_avg'), contains('₹15,000'));
    });

    testWidgets('costs: ads, offline & events, approved shoots, total — awaiting shoot costs said apart; campaigns with the organic row; sources', (tester) async {
      await _pumpApp(tester, const HubRevenueTab(), overrides: [marketingCampaignHubServiceProvider.overrideWithValue(_FakeHub())]);
      expect(find.descendant(of: _k('rv_cost_ads'), matching: find.text('₹3,000')), findsOneWidget);
      expect(find.descendant(of: _k('rv_cost_offline'), matching: find.text('₹1,000')), findsOneWidget);
      expect(find.descendant(of: _k('rv_cost_shoots'), matching: find.text('₹2,000')), findsOneWidget);
      expect(find.descendant(of: _k('rv_cost_total'), matching: find.text('₹6,000')), findsOneWidget);
      expect(tester.widget<Text>(_k('rv_cost_awaiting')).data, contains('₹4,500'));
      expect(find.descendant(of: _k('rv_campaign_c1'), matching: find.text('10x')), findsOneWidget);
      expect(find.descendant(of: _k('rv_untagged'), matching: find.text('₹8,000')), findsOneWidget);
      expect(find.descendant(of: _k('rv_source_meta_ads'), matching: find.text('Marketing')), findsOneWidget);
      expect(find.descendant(of: _k('rv_source_walk_in'), matching: find.text('Marketing')), findsNothing);
      expect(_k('rv_rules'), findsOneWidget);
      expect(_k('rv_truncated'), findsNothing);
    });

    testWidgets('Export CSV: the cards, the costs, the campaigns and the sources in one file', (tester) async {
      final files = <({String name, List<List<Object?>> rows})>[];
      await _pumpApp(tester, const HubRevenueTab(), overrides: [
        marketingCampaignHubServiceProvider.overrideWithValue(_FakeHub()),
        hubCsvSaverProvider.overrideWithValue((name, rows) async => files.add((name: name, rows: rows))),
      ]);
      await _tap(tester, 'rv_export');
      expect(files.single.name, 'marketing-revenue-2026-12-01_2026-12-07.csv');
      final rows = files.single.rows;
      expect(rows, contains(equals(['Marketing revenue (ex-GST)', 30000.0, 10000.0, 200.0])));
      expect(rows, contains(equals(['Total', 6000.0])));
      expect(rows, contains(equals(['Eid looks', 'Meta', 'kerala', 3000.0, 2, 30000.0, 10.0])));
      expect(rows, contains(equals(['No campaign (organic marketing)', '', '', '', 1, 8000.0, ''])));
      expect(rows, contains(equals(['Walk-in', 1, 10000.0, 0, 0.0])));
    });

    testWidgets('nothing spent: the return says so; a capped read is said', (tester) async {
      final hub = _FakeHub()
        ..revenueJson = {
          ..._revenue(awaiting: false, truncated: true),
          'kpis': {..._revenue()['kpis'] as Map, 'return': _kpi(null, null, null), 'roiPct': _kpi(null, null, null)},
        };
      await _pumpApp(tester, const HubRevenueTab(), overrides: [marketingCampaignHubServiceProvider.overrideWithValue(hub)]);
      expect(find.descendant(of: _k('rv_kpi_return'), matching: find.text('No cost in these dates')), findsOneWidget);
      expect(_k('rv_truncated'), findsOneWidget);
      expect(_k('rv_cost_awaiting'), findsNothing);
    });
  });

  group('#5 Clients & Reviews', () {
    testWidgets('the cards, the masking note, and the rows: contact in full only for who agreed', (tester) async {
      final svc = _FakeClients();
      await _pumpApp(tester, const MarketingClientsScreen(), overrides: [marketingClientsServiceProvider.overrideWithValue(svc)]);
      expect(_k('cl_contact_note'), findsOneWidget);
      String card(String key) => tester.widgetList<Text>(find.descendant(of: _k(key), matching: find.byType(Text))).map((t) => t.data ?? '').join(' | ');
      expect(card('cl_kpi_clients'), contains('3'));
      expect(card('cl_kpi_reviewed'), contains('100% of 2 sent'));
      expect(card('cl_kpi_rating'), contains('4.0 ★'));
      expect(card('cl_kpi_nps'), contains('1 promoters · 1 detractors'));
      expect(card('cl_kpi_contact'), contains('May use review 1 · may tag 1'));
      expect(tester.widget<Text>(_k('cl_phone_1')).data, 'BK-1 · 9876500001');
      expect(tester.widget<Text>(_k('cl_phone_2')).data, 'BK-2 · 98••••••10');
      expect(tester.widget<Text>(_k('cl_review_2')).data, '3 ★ · NPS 5');
      expect(tester.widget<Text>(_k('cl_review_3')).data, 'Not sent');
      expect(_k('cl_culture_Muslim'), findsOneWidget);
      expect(_k('cl_district_$_k1'), findsOneWidget);
    });

    testWidgets('a client\'s page: her answers and what she agreed to; masked contact says why', (tester) async {
      await _pumpApp(tester, const MarketingClientsScreen(), overrides: [marketingClientsServiceProvider.overrideWithValue(_FakeClients())]);
      await tester.ensureVisible(_k('cl_row_2'));
      await tester.tapAt(tester.getTopLeft(_k('cl_row_2')) + const Offset(24, 12));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(_k('cl_det_name')).data, 'Fathima');
      expect(find.descendant(of: _k('cl_det_phone'), matching: find.text('98••••••10')), findsOneWidget);
      expect(tester.widget<Text>(_k('cl_det_masked')).data, 'Masked: she did not agree to be contacted on her review form.');
      expect(find.descendant(of: _k('cl_det_instagram'), matching: find.text('@fathima')), findsOneWidget);
      expect(find.descendant(of: _k('cl_det_better'), matching: find.text('Late by 20 min')), findsOneWidget);
      expect(find.text('Much better than expected'), findsOneWidget);
      expect(find.text('Do not contact'), findsOneWidget);
      expect(find.text('May tag her'), findsOneWidget);
      await _tap(tester, 'cl_det_close');
      await tester.ensureVisible(_k('cl_row_3'));
      await tester.tapAt(tester.getTopLeft(_k('cl_row_3')) + const Offset(24, 12));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(_k('cl_det_no_review')).data, 'No review form was sent for this booking.');
      expect(find.textContaining('read from the package'), findsNothing, reason: 'no culture: nothing to say where it came from');
    });

    testWidgets('filters reach the server and go back to page 1; Clear filters empties them', (tester) async {
      final svc = _FakeClients();
      await _pumpApp(tester, const MarketingClientsScreen(), overrides: [marketingClientsServiceProvider.overrideWithValue(svc)]);
      await tester.tap(find.descendant(of: _k('cl_f_consent'), matching: find.byType(InkWell)).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('May contact').last);
      await tester.pumpAndSettle();
      expect(svc.queries.last.consent, 'contact');
      expect(svc.queries.last.page, 1);
      expect(svc.queries.last.toQuery(), {'consent': 'contact', 'page': 1, 'size': 25});
      await _tap(tester, 'cl_clear');
      expect(svc.queries.last.filtered, isFalse);
    });

    testWidgets('Download Excel: every matching client, the review answers, and an About sheet', (tester) async {
      final svc = _FakeClients();
      final files = <({String name, List<int> bytes})>[];
      await _pumpApp(tester, const MarketingClientsScreen(), overrides: [
        marketingClientsServiceProvider.overrideWithValue(svc),
        clientsXlsxSaverProvider.overrideWithValue((name, bytes) async => files.add((name: name, bytes: bytes))),
      ]);
      await _tap(tester, 'cl_excel');
      expect(svc.allQueries, hasLength(1));
      expect(files.single.name, startsWith('marketing-clients-'));
      final book = Excel.decodeBytes(files.single.bytes);
      final sheet = book['Clients'];
      final header = [for (final c in sheet.rows.first) c?.value.toString()];
      expect(header, kClientExcelColumns);
      expect(sheet.maxRows, 4, reason: 'a header and three clients');
      String cell(int row, String col) => sheet.rows[row][kClientExcelColumns.indexOf(col)]?.value.toString() ?? '';
      expect(cell(1, 'Phone'), '9876500001');
      expect(cell(2, 'Phone'), '98••••••10');
      expect(cell(2, 'Could be better'), 'Late by 20 min');
      expect(cell(2, 'May contact'), 'No');
      expect(cell(3, 'Review'), 'Not sent');
      expect(cell(3, 'Culture'), 'Not known');
      expect(book.tables.keys, containsAll(['Clients', 'About']));
    });
  });

  group('a phone', () {
    testWidgets('Revenue & ROI fits 390 wide', (tester) async {
      await _pumpApp(tester, const HubRevenueTab(), overrides: [marketingCampaignHubServiceProvider.overrideWithValue(_FakeHub())], size: const Size(390, 2400));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Clients & Reviews and a client fit 390 wide', (tester) async {
      await _pumpApp(tester, const MarketingClientsScreen(), overrides: [marketingClientsServiceProvider.overrideWithValue(_FakeClients())], size: const Size(390, 2600));
      expect(tester.takeException(), isNull, reason: 'the list');
      await tester.ensureVisible(_k('cl_row_1'));
      await tester.tapAt(tester.getTopLeft(_k('cl_row_1')) + const Offset(24, 12));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'a client');
    });

    testWidgets('the campaign form with its Targeting and suggestions fits 390 wide', (tester) async {
      await _pumpApp(tester, const _OpenEditor(), overrides: [marketingCampaignHubServiceProvider.overrideWithValue(_FakeHub())], size: const Size(390, 900));
      await _tap(tester, 'open');
      await _tap(tester, 'tg_suggest');
      expect(tester.takeException(), isNull);
    });
  });
}
