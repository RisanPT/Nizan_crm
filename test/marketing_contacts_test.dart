import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/marketing/data/asset_search.dart';
import 'package:nizan_crm/features/marketing/data/contacts_models.dart';
import 'package:nizan_crm/features/marketing/data/portfolio_models.dart';
import 'package:nizan_crm/features/marketing/data/socials_models.dart';
import 'package:nizan_crm/features/marketing/data/team_models.dart';
import 'package:nizan_crm/features/marketing/presentation/portfolio/celebrities_tab.dart';
import 'package:nizan_crm/features/marketing/presentation/portfolio/gallery_filters.dart';
import 'package:nizan_crm/features/marketing/presentation/portfolio/shoot_editor.dart';
import 'package:nizan_crm/features/marketing/presentation/portfolio/shoot_planner_tab.dart';
import 'package:nizan_crm/features/marketing/presentation/portfolio/vendors_tab.dart';
import 'package:nizan_crm/features/marketing/services/contacts_service.dart';
import 'package:nizan_crm/features/marketing/services/portfolio_service.dart';
import 'package:nizan_crm/features/marketing/services/team_service.dart';

// Portfolio Management → Celebrities and Vendors; the shoot form's celebrity and vendor pickers; the planner's celebrity filter; the
// gallery's "Celebrity work only".

Map<String, dynamic> _celebRow(String id, {String name = 'Nimisha Sajayan', String status = 'active', int shoots = 2, int portfolio = 14, bool archived = false}) => {
      'id': id, 'name': name, 'profession': 'actress', 'professionLabel': 'Actress', 'city': 'Kochi', 'instagram': '@nimisha_sajayan', 'followers': 1250000, 'photoUrl': '',
      'managerName': 'Rahul', 'managerPhone': '+91 98470 00000', 'managerEmail': 'rahul@example.com', 'feeMin': 50000, 'feeMax': 150000, 'feeText': '₹50,000 – ₹1,50,000',
      'status': status, 'statusLabel': contactLabel(kCelebrityStatuses, status), 'notes': 'Prefers morning shoots', 'archived': archived, 'shoots': shoots, 'lastShoot': '2026-12-01', 'portfolio': portfolio,
      'lastContact': '2026-12-04', 'interactionCount': 2,
    };

Map<String, dynamic> _celebDetail(String id, {bool canDelete = false, bool canManage = false}) => {
      ..._celebRow(id),
      'shootList': [
        {'id': 's1', 'title': 'Bridal Transformation – Nov', 'shootDate': '2026-12-01', 'status': 'completed', 'brand': 'main', 'category': 'Bridal Makeup', 'coverUrl': ''},
        {'id': 's9', 'title': 'Old plan', 'shootDate': '2026-10-01', 'status': 'cancelled', 'brand': 'main', 'category': '', 'coverUrl': ''},
      ],
      'assets': [
        {'id': 'a1', 'title': 'Hero still', 'kind': 'still', 'media': 'image', 'stage': 'approved', 'url': 'https://d.test/a1.jpg', 'thumbUrl': '', 'isFinal': true},
        {'id': 'a2', 'title': 'Reel', 'kind': 'reel', 'media': 'video', 'stage': 'raw', 'url': 'https://d.test/a2.mp4', 'thumbUrl': '', 'isFinal': false},
      ],
      'interactions': [
        {'key': 'k1', 'date': '2026-12-04', 'kind': 'call', 'kindLabel': 'Call', 'note': 'Called about the bridal shoot', 'byName': 'Preethi', 'mine': true},
        {'key': 'k2', 'date': '2026-11-20', 'kind': 'gift', 'kindLabel': 'Gift / PR box', 'note': 'Sent the PR box', 'byName': 'Ashique', 'mine': false},
      ],
      'canDelete': canDelete,
      'canManage': canManage,
    };

Map<String, dynamic> _vendorRow(String id, {String name = 'Lens Studio', String type = 'photographer', int rating = 4, int agreed = 25000}) => {
      'id': id, 'name': name, 'type': type, 'typeLabel': contactLabel(kVendorTypes, type), 'contactName': 'Arun', 'phone': '9847000000', 'email': '', 'instagram': '@lens', 'portfolioUrl': 'https://lens.example',
      'city': 'Kozhikode', 'rate': 15000, 'rateUnit': 'per_day', 'rateText': '₹15,000 a day', 'rateNote': 'Travel extra', 'rating': rating, 'notes': '', 'archived': false, 'shoots': 2, 'agreedTotal': agreed, 'lastShoot': '2026-12-01',
    };

Map<String, dynamic> _vendorDetail(String id) => {
      ..._vendorRow(id),
      'jobs': [
        {'shoot': {'id': 's1', 'title': 'Bridal Transformation – Nov', 'shootDate': '2026-12-01', 'status': 'completed', 'brand': 'main', 'category': '', 'coverUrl': ''}, 'service': 'Bridal stills', 'amount': 20000},
        {'shoot': {'id': 's2', 'title': 'Party series', 'shootDate': '2026-11-10', 'status': 'planned', 'brand': 'main', 'category': '', 'coverUrl': ''}, 'service': 'Reels', 'amount': 5000},
        {'shoot': {'id': 's9', 'title': 'Old plan', 'shootDate': '2026-10-01', 'status': 'cancelled', 'brand': 'main', 'category': '', 'coverUrl': ''}, 'service': '', 'amount': 99999},
      ],
      'canDelete': false,
    };

class _FakeContacts extends MarketingContactsService {
  _FakeContacts() : super(Dio());
  final celebQueries = <ContactsQuery>[];
  final vendorQueries = <ContactsQuery>[];
  final savedCelebs = <({Map<String, dynamic> body, String? id})>[];
  final savedVendors = <({Map<String, dynamic> body, String? id})>[];
  final contacts = <Map<String, dynamic>>[];
  final removed = <String>[];
  TeamRefusal? refuse;
  bool canDelete = false, canManage = false;
  List<Map<String, dynamic>> celebs = [_celebRow('c1'), _celebRow('c2', name: 'Arjun Ashokan', status: 'in_talks', shoots: 0, portfolio: 0)];

  @override
  Future<ContactList<CelebrityRow>> celebrities(ContactsQuery q) async {
    celebQueries.add(q);
    return ContactList(counts: const {'all': 2, 'active': 1, 'in_talks': 1, 'prospect': 0}, items: celebs.map(CelebrityRow.fromJson).toList());
  }

  @override
  Future<CelebrityDetail> celebrity(String id) async => CelebrityDetail.fromJson(_celebDetail(id, canDelete: canDelete, canManage: canManage));

  @override
  Future<CelebrityRow> saveCelebrity(Map<String, dynamic> body, {String? id}) async {
    if (refuse != null) throw refuse!;
    savedCelebs.add((body: body, id: id));
    return CelebrityRow.fromJson({..._celebRow(id ?? 'new'), if (body['name'] != null) 'name': body['name']});
  }

  @override
  Future<void> addInteraction(String celebrityId, Map<String, dynamic> body) async {
    if (refuse != null) throw refuse!;
    contacts.add({'id': celebrityId, ...body});
  }

  @override
  Future<void> removeInteraction(String celebrityId, String key) async => removed.add(key);

  @override
  Future<ContactList<VendorRow>> vendors(ContactsQuery q) async {
    vendorQueries.add(q);
    return ContactList(counts: const {'all': 2, 'photographer': 1, 'jewellery': 1}, items: [VendorRow.fromJson(_vendorRow('v1')), VendorRow.fromJson(_vendorRow('v2', name: 'Kalyan Temple Sets', type: 'jewellery', rating: 0, agreed: 8000))]);
  }

  @override
  Future<VendorDetail> vendor(String id) async => VendorDetail.fromJson(_vendorDetail(id));

  @override
  Future<VendorRow> saveVendor(Map<String, dynamic> body, {String? id}) async {
    if (refuse != null) throw refuse!;
    savedVendors.add((body: body, id: id));
    return VendorRow.fromJson({..._vendorRow(id ?? 'new'), if (body['name'] != null) 'name': body['name']});
  }
}

/// The shoot screens: a planner with a celebrity shoot, the form's pickers, saves recorded.
class _FakeShoots extends MarketingPortfolioService {
  _FakeShoots() : super(Dio());
  final planners = <PlannerQuery>[];
  final saved = <({Map<String, dynamic> body, String? id})>[];

  static Map<String, dynamic> row(String id, {bool celebrity = false}) => {
        'id': id, 'title': celebrity ? 'Nimisha bridal' : 'Party series', 'brand': 'main', 'category': 'Bridal Makeup', 'shootType': 'Full Shoot', 'status': 'planned', 'shootDate': '2026-12-10',
        'celebrity': celebrity, 'vendorCount': celebrity ? 2 : 0,
        if (celebrity) 'celebrities': [{'id': 'c1', 'name': 'Nimisha Sajayan', 'profession': 'Actress', 'status': 'active', 'statusLabel': 'Working with us'}],
      };

  @override
  Future<PlannerData> planner(TeamFilter f, PlannerQuery q) async {
    planners.add(q);
    return PlannerData.fromJson({'counts': {}, 'total': 2, 'page': 1, 'pageSize': 8, 'items': [row('s1', celebrity: true), if (!q.celebrity) row('s2')]});
  }

  @override
  Future<ShootDetail> shoot(String id) async => ShootDetail.fromJson({
        ...row(id, celebrity: id == 's1'),
        'vendors': [
          {'vendorId': 'v1', 'name': 'Lens Studio', 'type': 'photographer', 'typeLabel': 'Photographer', 'phone': '9847000000', 'contactName': 'Arun', 'service': 'Bridal stills', 'amount': 20000, 'archived': false},
          {'vendorId': 'v2', 'name': 'Kalyan Temple Sets', 'type': 'jewellery', 'typeLabel': 'Jewellery', 'phone': '', 'contactName': '', 'service': 'Temple set', 'amount': null, 'archived': true},
        ],
        'vendorTotal': 20000,
      });

  @override
  Future<ShootSetup> setup() async => ShootSetup.fromJson({
        'members': [], 'artists': [], 'categories': [], 'pillars': [], 'shootTypes': ['Full Shoot'],
        'celebrities': [{'id': 'c1', 'name': 'Nimisha Sajayan', 'profession': 'Actress'}, {'id': 'c2', 'name': 'Arjun Ashokan', 'profession': 'Actor'}],
        'vendors': [{'id': 'v1', 'name': 'Lens Studio', 'type': 'photographer', 'typeLabel': 'Photographer', 'rate': 15000, 'rateUnit': 'per_day'}, {'id': 'v3', 'name': 'Silk Route', 'type': 'costume', 'typeLabel': 'Costume', 'rate': null, 'rateUnit': 'per_item'}],
      });

  @override
  Future<ShootSummary> saveShoot(Map<String, dynamic> body, {String? id}) async {
    saved.add((body: body, id: id));
    return ShootSummary.fromJson(row(id ?? 'new'));
  }
}

class _Capture implements HttpClientAdapter {
  _Capture(this.seen, {this.status = 200, this.body = '{"counts":{},"items":[]}'});
  final List<RequestOptions> seen;
  final int status;
  final String body;
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<List<int>>? requestStream, Future<void>? cancelFuture) async {
    seen.add(options);
    return ResponseBody.fromString(body, status, headers: {Headers.contentTypeHeader: ['application/json']});
  }

  @override
  void close({bool force = false}) {}
}

Future<({_FakeContacts c, _FakeShoots s})> _pump(WidgetTester tester, Widget child, {Size size = const Size(1440, 1800), _FakeContacts? contacts}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final c = contacts ?? _FakeContacts();
  final s = _FakeShoots();
  await tester.pumpWidget(ProviderScope(
    key: UniqueKey(),
    overrides: [marketingContactsServiceProvider.overrideWithValue(c), marketingPortfolioServiceProvider.overrideWithValue(s)],
    child: MaterialApp(theme: AppTheme.lightTheme, home: Scaffold(body: child)),
  ));
  await tester.pumpAndSettle();
  return (c: c, s: s);
}

Finder _k(String key) => find.byKey(Key(key));

/// A button that opens the shoot form (new, or for shoot s1 as the planner has it).
class _OpenForm extends ConsumerWidget {
  const _OpenForm({this.edit = false});
  final bool edit;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Center(
        child: FilledButton(
          key: const Key('open_form'),
          onPressed: () async {
            final shoot = edit ? await ref.read(marketingPortfolioServiceProvider).shoot('s1') : null;
            if (context.mounted) await showShootEditor(context, ref, shoot: shoot);
          },
          child: const Text('open'),
        ),
      );
}

void main() {
  group('how the payloads read', () {
    test('a celebrity, their page, a vendor and a vendor’s shoots', () {
      final d = CelebrityDetail.fromJson(_celebDetail('c1', canManage: true));
      expect(d.row.feeText, '₹50,000 – ₹1,50,000');
      expect(d.row.followers, 1250000);
      expect(d.row.statusLabel, 'Working with us');
      expect(d.shootList.last.status, 'cancelled');
      expect(d.assets.first.isFinal, isTrue);
      expect(d.interactions.first.mine, isTrue);
      expect(d.canManage, isTrue);
      final v = VendorDetail.fromJson(_vendorDetail('v1'));
      expect(v.row.rateText, '₹15,000 a day');
      expect(v.jobs.length, 3);
      expect(v.jobs.first.amount, 20000);
      // a field the server leaves out reads as empty, never a crash; labels fall back to the lists here
      final bare = CelebrityRow.fromJson(const {'id': 'x', 'name': 'X', 'status': 'past'});
      expect(bare.statusLabel, 'Worked with us');
      expect(bare.feeMin, isNull);
      expect(VendorRow.fromJson(const {'id': 'y', 'name': 'Y', 'type': 'decor'}).typeLabel, 'Decor');
      expect(contactLabel(kRateUnits, 'per_shoot'), 'a shoot');
    });

    test('a shoot reads its celebrities and vendors; the form reads the pickers; the planner keeps the celebrity cut', () {
      final s = ShootSummary.fromJson(_FakeShoots.row('s1', celebrity: true));
      expect(s.celebrity, isTrue);
      expect(s.celebrities.single.name, 'Nimisha Sajayan');
      expect(s.vendorCount, 2);
      expect(ShootSummary.fromJson(_FakeShoots.row('s2')).celebrity, isFalse);
      final setup = ShootSetup.fromJson({'celebrities': [{'id': 'c1', 'name': 'N', 'profession': 'Actress'}], 'vendors': [{'id': 'v1', 'name': 'L', 'type': 'photographer', 'typeLabel': 'Photographer', 'rate': 100, 'rateUnit': 'per_hour'}]});
      expect(setup.celebrities.single.name, 'N');
      expect(setup.vendors.single.rate, 100);
      expect(const ShootSetup().vendors, isEmpty);
      const q = PlannerQuery(status: 'planned', page: 3, celebrity: true);
      expect(q.copyWith(q: 'x').celebrity, isTrue, reason: 'a new search keeps the celebrity cut');
      expect(q.copyWith(q: 'x').page, 1, reason: 'and starts on page 1');
      expect(q.copyWith(page: 4).page, 4);
      expect(q == const PlannerQuery(status: 'planned', page: 3), isFalse);
    });

    test('the gallery: celebrity work only is a filter, sent as celebrity=1, with its count', () {
      const s = AssetSearch(celebrity: true);
      expect(s.query()['celebrity'], 1);
      expect(const AssetSearch().query().containsKey('celebrity'), isFalse);
      expect(s.filterCount, 1);
      expect(s.cleared().celebrity, isFalse);
      expect(s == const AssetSearch(), isFalse);
      expect(AssetPage.fromJson({'facets': {'celebrity': 7}}).celebrity, 7);
      expect(Asset.fromJson({'id': 'a', 'title': 'A', 'celebrities': ['Nimisha Sajayan']}).celebrities, ['Nimisha Sajayan']);
      expect(Asset.fromJson(const {'id': 'a', 'title': 'A'}).celebrities, isEmpty);
    });
  });

  group('the service', () {
    test('lists send the search, the chip and archived; a refusal comes back in the server’s words', () async {
      final seen = <RequestOptions>[];
      final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))..httpClientAdapter = _Capture(seen);
      final svc = MarketingContactsService(dio);
      await svc.celebrities(const ContactsQuery(q: ' kochi ', filter: 'active', archived: true));
      expect(seen.last.path, '/marketing/portfolio/celebrities');
      expect(seen.last.queryParameters, {'q': 'kochi', 'status': 'active', 'archived': 1});
      await svc.vendors(const ContactsQuery(filter: 'jewellery'));
      expect(seen.last.queryParameters, {'type': 'jewellery'});
      await svc.vendors(const ContactsQuery());
      expect(seen.last.queryParameters, isEmpty);

      dio.httpClientAdapter = _Capture(seen, status: 409, body: '{"message":"Nimisha Sajayan is already in the celebrities list."}');
      await expectLater(svc.saveCelebrity({'name': 'Nimisha Sajayan'}), throwsA(isA<TeamRefusal>().having((r) => r.message, 'message', contains('already in the celebrities list'))));
      expect(seen.last.method, 'POST');
      dio.httpClientAdapter = _Capture(seen, body: '{}');
      await svc.removeInteraction('c1', 'k 1');
      expect(seen.last.method, 'DELETE');
      expect(seen.last.path, '/marketing/portfolio/celebrities/c1/interactions/k%201');
    });

    test('the planner asks for celebrity shoots only when the chip is on', () async {
      final seen = <RequestOptions>[];
      final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))..httpClientAdapter = _Capture(seen, body: '{"items":[]}');
      final svc = MarketingPortfolioService(dio);
      final f = TeamFilter(from: DateTime(2026, 12, 1), to: DateTime(2026, 12, 31));
      await svc.planner(f, const PlannerQuery(celebrity: true));
      expect(seen.last.queryParameters['celebrity'], 1);
      await svc.planner(f, const PlannerQuery());
      expect(seen.last.queryParameters.containsKey('celebrity'), isFalse);
    });
  });

  group('Celebrities', () {
    testWidgets('KPIs, the list, and the first one open: profile, shoots, portfolio, contact log', (tester) async {
      await _pump(tester, const CelebritiesTab());
      expect(find.descendant(of: _k('cel_kpi_all'), matching: find.text('2')), findsOneWidget);
      expect(find.descendant(of: _k('cel_kpi_active'), matching: find.text('1')), findsOneWidget);
      expect(_k('cel_row_c1'), findsOneWidget);
      expect(_k('cel_row_c2'), findsOneWidget);
      expect(_k('cel_detail'), findsOneWidget);
      expect(find.text('Fee ₹50,000 – ₹1,50,000'), findsOneWidget);
      expect(find.text('1.3M followers'), findsOneWidget);
      expect(_k('cel_instagram'), findsOneWidget);
      expect(find.text('Rahul'), findsOneWidget);
      expect(_k('cel_shoot_s1'), findsOneWidget);
      expect(find.descendant(of: _k('cel_shoot_s9'), matching: find.text('Cancelled')), findsOneWidget);
      expect(_k('cel_asset_a1'), findsOneWidget);
      expect(find.text('Called about the bridal shoot'), findsOneWidget);
      // the writer may remove their own entry; someone else's only a manager
      expect(_k('cel_contact_del_k1'), findsOneWidget);
      expect(_k('cel_contact_del_k2'), findsNothing);
    });

    testWidgets('a manager may remove anyone’s entry; delete is offered only when no shoot names them', (tester) async {
      final c = _FakeContacts()
        ..canManage = true
        ..canDelete = false;
      await _pump(tester, const CelebritiesTab(), contacts: c);
      expect(_k('cel_contact_del_k2'), findsOneWidget);
      await tester.tap(_k('cel_contact_del_k2'));
      await tester.pumpAndSettle();
      expect(c.removed, ['k2']);
      await tester.tap(_k('cel_menu'));
      await tester.pumpAndSettle();
      expect(find.text('Delete'), findsNothing);
      await tester.tap(find.text('Archive'));
      await tester.pumpAndSettle();
      expect(c.savedCelebs.single.body, {'archived': true});
      expect(c.savedCelebs.single.id, 'c1');
    });

    testWidgets('the chips and the search cut the list; Archived shows the archived ones', (tester) async {
      final r = await _pump(tester, const CelebritiesTab());
      await tester.tap(_k('cel_status_in_talks'));
      await tester.pumpAndSettle();
      expect(r.c.celebQueries.last.filter, 'in_talks');
      await tester.enterText(_k('cel_search'), 'kochi');
      await tester.pumpAndSettle();
      expect(r.c.celebQueries.last.q, 'kochi');
      expect(r.c.celebQueries.last.filter, 'in_talks', reason: 'the search keeps the chip');
      await tester.tap(_k('cel_archived'));
      await tester.pumpAndSettle();
      expect(r.c.celebQueries.last.archived, isTrue);
      expect(r.c.celebQueries.last.filter, 'all');
    });

    testWidgets('add a celebrity: the form sends what was typed; a refusal stays in the form', (tester) async {
      final r = await _pump(tester, const CelebritiesTab());
      await tester.tap(_k('cel_add'));
      await tester.pumpAndSettle();
      await tester.tap(_k('celeb_save'));
      await tester.pumpAndSettle();
      expect(find.text('Type the celebrity’s name.'), findsOneWidget);
      await tester.enterText(_k('celeb_name'), 'Anaswara Rajan');
      await tester.enterText(_k('celeb_instagram'), 'anaswara.rajan');
      await tester.enterText(_k('celeb_fee_min'), '75,000');
      await tester.enterText(_k('celeb_manager_phone'), '9847011111');
      r.c.refuse = const TeamRefusal('Anaswara Rajan is already in the celebrities list.', status: 409);
      await tester.tap(_k('celeb_save'));
      await tester.pumpAndSettle();
      expect(find.text('Anaswara Rajan is already in the celebrities list.'), findsOneWidget);
      r.c.refuse = null;
      await tester.tap(_k('celeb_save'));
      await tester.pumpAndSettle();
      final body = r.c.savedCelebs.single.body;
      expect(r.c.savedCelebs.single.id, isNull);
      expect([body['name'], body['instagram'], body['feeMin'], body['managerPhone'], body['status'], body['profession']], ['Anaswara Rajan', 'anaswara.rajan', '75,000', '9847011111', 'prospect', 'actress']);
      expect(_k('celeb_name'), findsNothing, reason: 'the form closed');
    });

    testWidgets('write a contact: kind, today, what happened', (tester) async {
      final r = await _pump(tester, const CelebritiesTab());
      await tester.tap(_k('cel_contact_add'));
      await tester.pumpAndSettle();
      expect(find.text('Write what happened.'), findsOneWidget);
      await tester.enterText(_k('cel_contact_note'), 'Met the manager at the studio');
      await tester.tap(_k('cel_contact_kind'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Meeting').last);
      await tester.pumpAndSettle();
      await tester.tap(_k('cel_contact_add'));
      await tester.pumpAndSettle();
      final sent = r.c.contacts.single;
      expect(sent['id'], 'c1');
      expect(sent['kind'], 'meeting');
      expect(sent['note'], 'Met the manager at the studio');
      expect(sent['date'], TeamFilter.day(DateTime.now()));
    });

    testWidgets('fits a phone and a wide screen', (tester) async {
      for (final size in const [Size(390, 844), Size(1440, 900)]) {
        await _pump(tester, const CelebritiesTab(), size: size);
        expect(tester.takeException(), isNull, reason: '$size');
        await tester.scrollUntilVisible(_k('cel_contact_add'), 300, scrollable: find.byType(Scrollable).first);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$size after scrolling');
      }
    });
  });

  group('Vendors', () {
    testWidgets('the list shows only the types in use; a vendor’s page has the rate, rating and every shoot with the amount', (tester) async {
      final r = await _pump(tester, const VendorsTab());
      expect(_k('ven_type_photographer'), findsOneWidget);
      expect(_k('ven_type_jewellery'), findsOneWidget);
      expect(_k('ven_type_costume'), findsNothing);
      expect(find.descendant(of: _k('ven_kpi_agreed'), matching: find.text('₹33,000')), findsOneWidget);
      expect(_k('ven_detail'), findsOneWidget);
      expect(find.text('₹15,000 a day — Travel extra'), findsOneWidget);
      expect(_k('ven_rating'), findsOneWidget);
      expect(_k('ven_job_0'), findsOneWidget);
      expect(find.text('Bridal stills'), findsOneWidget);
      // a cancelled shoot is listed, but its amount is not in the total
      expect(tester.widget<Text>(_k('ven_jobs_total')).data, 'Agreed ₹25,000');
      await tester.tap(_k('ven_type_jewellery'));
      await tester.pumpAndSettle();
      expect(r.c.vendorQueries.last.filter, 'jewellery');
    });

    testWidgets('add a vendor with a type, a rate and a rating', (tester) async {
      final r = await _pump(tester, const VendorsTab());
      await tester.tap(_k('ven_add'));
      await tester.pumpAndSettle();
      await tester.enterText(_k('vendor_name'), 'Silk Route Costumes');
      await tester.tap(_k('vendor_type'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Costume').last);
      await tester.pumpAndSettle();
      await tester.enterText(_k('vendor_rate'), '3500');
      await tester.tap(_k('vendor_rate_unit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('an item').last);
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: _k('vendor_rating'), matching: _k('rating_4')));
      await tester.pumpAndSettle();
      await tester.tap(_k('vendor_save'));
      await tester.pumpAndSettle();
      final body = r.c.savedVendors.single.body;
      expect([body['name'], body['type'], body['rate'], body['rateUnit'], body['rating']], ['Silk Route Costumes', 'costume', '3500', 'per_item', 4]);
    });

    testWidgets('fits a phone and a wide screen', (tester) async {
      for (final size in const [Size(390, 844), Size(1440, 900)]) {
        await _pump(tester, const VendorsTab(), size: size);
        expect(tester.takeException(), isNull, reason: '$size');
      }
    });
  });

  group('the shoot', () {
    testWidgets('the form: pick celebrities and vendors, what each does and the amount — sent with the plan', (tester) async {
      final r = await _pump(tester, const _OpenForm());
      await tester.tap(_k('open_form'));
      await tester.pumpAndSettle();
      await tester.enterText(_k('shoot_title'), 'Arjun groom shoot');
      await tester.ensureVisible(_k('shoot_celeb_add'));
      await tester.tap(_k('shoot_celeb_add'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Arjun Ashokan · Actor'));
      await tester.pumpAndSettle();
      expect(_k('shoot_celeb_c2'), findsOneWidget);
      await tester.ensureVisible(_k('shoot_vendor_add'));
      await tester.tap(_k('shoot_vendor_add'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lens Studio · Photographer'));
      await tester.pumpAndSettle();
      await tester.tap(_k('shoot_vendor_add'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Silk Route · Costume'));
      await tester.pumpAndSettle();
      await tester.enterText(_k('shoot_vendor_service_0'), 'Groom stills');
      await tester.enterText(_k('shoot_vendor_amount_0'), '15000');
      await tester.enterText(_k('shoot_vendor_amount_1'), '4,500');
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(_k('shoot_vendor_total')).data, 'Agreed ₹19,500');
      await tester.tap(_k('shoot_save'));
      await tester.pumpAndSettle();
      final body = r.s.saved.single.body;
      expect(body['celebrityIds'], ['c2']);
      expect(body['vendors'], [
        {'vendorId': 'v1', 'service': 'Groom stills', 'amount': '15000'},
        {'vendorId': 'v3', 'service': '', 'amount': '4,500'},
      ]);
    });

    testWidgets('editing a shoot keeps its celebrities and vendors (an archived vendor too); a line can be taken off', (tester) async {
      final r = await _pump(tester, const _OpenForm(edit: true));
      await tester.tap(_k('open_form'));
      await tester.pumpAndSettle();
      expect(_k('shoot_celeb_c1'), findsOneWidget);
      expect(find.text('Kalyan Temple Sets'), findsOneWidget);
      await tester.ensureVisible(_k('shoot_vendor_remove_0'));
      await tester.tap(_k('shoot_vendor_remove_0'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(_k('shoot_save'));
      await tester.pumpAndSettle();
      final body = r.s.saved.single.body;
      expect(r.s.saved.single.id, 's1');
      expect(body['celebrityIds'], ['c1']);
      expect(body['vendors'], [{'vendorId': 'v2', 'service': 'Temple set', 'amount': ''}]);
    });

    testWidgets('the planner: ★ Celebrity shows celebrity shoots only; the card and the shoot name them; Crew lists the vendors', (tester) async {
      final r = await _pump(tester, const ShootPlannerTab());
      expect(_k('pf_plan_star_s1'), findsOneWidget);
      expect(_k('pf_plan_star_s2'), findsNothing);
      expect(_k('pf_celebrities'), findsOneWidget);
      await tester.tap(_k('pf_celebrity_only'));
      await tester.pumpAndSettle();
      expect(r.s.planners.last.celebrity, isTrue);
      expect(_k('pf_plan_s2'), findsNothing);
      await tester.tap(_k('pf_part_crew'));
      await tester.pumpAndSettle();
      expect(_k('pf_vendors'), findsOneWidget);
      expect(find.text('Lens Studio'), findsOneWidget);
      expect(find.text('Kalyan Temple Sets (archived)'), findsOneWidget);
      expect(tester.widget<Text>(_k('pf_vendor_total')).data, 'Agreed ₹20,000');
    });
  });

  group('the gallery', () {
    testWidgets('"Celebrity work only" with its count; on, it shows as an active filter', (tester) async {
      AssetSearch? changed;
      await _pump(tester, SingleChildScrollView(child: GalleryFilterPanel(search: const AssetSearch(), page: AssetPage.fromJson({'facets': {'celebrity': 7}}), onChanged: (s) => changed = s)));
      expect(find.descendant(of: _k('gl_celebrity'), matching: find.text('7')), findsOneWidget);
      await tester.tap(_k('gl_celebrity'));
      expect(changed?.celebrity, isTrue);
      await _pump(tester, ActiveFilterChips(search: const AssetSearch(celebrity: true), onChanged: (s) => changed = s));
      expect(_k('gl_active_celebrity'), findsOneWidget);
    });
  });
}
