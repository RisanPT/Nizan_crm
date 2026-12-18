// ONE SHOOT, RUN FROM MARKETING (2026-12-17 — backend services/shootMakeup.js, services/shootWork.js). A Marketing shoot is made in the
// Shoot Planner: its Makeup part books the artists (the server makes a ₹0 "Marketing shoot" work named after the shoot and keeps it on
// the shoot's day and place); Add Booking never makes one, and Manage Booking keeps it locked. An influencer collaboration is a booking
// sales make, linked to a shoot plan only when one is picked or made — that plan follows the work.
//   flutter test test/shoot_work_link_test.dart
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:nizan_crm/core/models/addon_service.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/models/district.dart';
import 'package:nizan_crm/core/models/service_package.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/routing/app_router.dart' show isRouteAllowed;
import 'package:nizan_crm/core/auth/access_control.dart';
import 'package:nizan_crm/core/config/work_type.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/bookings/data/booking.dart';
import 'package:nizan_crm/features/bookings/data/shoot_link.dart';
import 'package:nizan_crm/features/bookings/presentation/screens/add_booking_screen.dart';
import 'package:nizan_crm/features/bookings/presentation/widgets/shoot_plan_picker.dart';
import 'package:nizan_crm/features/marketing/data/portfolio_models.dart';
import 'package:nizan_crm/features/marketing/data/team_models.dart';
import 'package:nizan_crm/features/marketing/presentation/portfolio/shoot_editor.dart';
import 'package:nizan_crm/features/marketing/presentation/portfolio/shoot_planner_tab.dart';
import 'package:nizan_crm/features/marketing/services/portfolio_service.dart';
import 'package:nizan_crm/services/addon_service_service.dart';
import 'package:nizan_crm/services/district_service.dart';
import 'package:nizan_crm/services/package_service.dart';

Finder _k(String key) => find.byKey(Key(key));

AuthSession _session(String role, {bool cd = false}) => AuthSession(token: 't', userId: 'u', name: 'U', email: 'u@x', role: role, creativeDirector: cd);

const _choices = {
  'linked': null,
  'options': [
    {'id': 's7', 'code': 'SH-0007', 'title': 'Saree editorial', 'shootDate': '2026-12-20', 'startTime': '10:00', 'status': 'planned'},
  ],
};

/// A Marketing shoot with its makeup booking BK-1001 (made by its Makeup part; Risan was assigned there), or — [workType] influencer,
/// [follows] — a plan following an influencer collaboration.
Map<String, dynamic> _shoot({bool linked = true, bool follows = false, String status = 'planned', String workType = 'marketing_shoot', String category = 'Marketing shoot', bool makeup = true}) => {
      'id': 's1',
      'code': 'SH-0042',
      'title': 'Studio shoot · Airbrush',
      'brand': 'main',
      'category': category,
      'shootType': 'Full Shoot',
      'status': status,
      'shootDate': '2026-12-20',
      'startTime': '10:00',
      'endTime': '12:00',
      'location': 'Studio 4, MG Road',
      'bookingId': linked ? 'b1' : null,
      if (linked)
        'booking': {'id': 'b1', 'bookingNumber': 'BK-1001', 'customerName': 'Studio shoot', 'service': 'Airbrush', 'status': 'confirmed', 'eventDate': '2026-12-20', 'workType': workType, 'followsWork': follows},
      'crew': [
        {'name': 'Camera person', 'role': 'DOP'},
        if (linked) {'employeeId': 'e1', 'name': 'Risan', 'role': 'Makeup Artist', 'fromWork': true},
      ],
      if (linked) 'work': {'bookingId': 'b1', 'bookingNumber': 'BK-1001', 'cost': 3000, 'valueGiven': 18000},
      'makeupNeeded': makeup && workType == 'marketing_shoot',
      'makeup': {
        'needed': makeup && linked && workType == 'marketing_shoot',
        'packages': [if (makeup && linked && workType == 'marketing_shoot') {'id': 'p1', 'name': 'Airbrush'}],
        'districtId': makeup && linked ? 'd1' : null,
        'districtName': makeup && linked ? 'Ernakulam' : '',
        'pincode': makeup && linked ? '682016' : '',
        'startTime': makeup && linked ? '08:00' : '',
        'endTime': '',
        'bookedStart': '08:00',
        'bookedEnd': '10:00',
      },
    };

const _pkgs = [
  ServicePackage(id: 'p1', name: 'Airbrush', price: 20000, advanceAmount: 3000, description: '', regionPrices: [], districtPrices: []),
  ServicePackage(id: 'p2', name: 'HD Makeup', price: 12000, advanceAmount: 3000, description: '', regionPrices: [], districtPrices: []),
];
const _districts = [District(id: 'd1', name: 'Ernakulam', regionId: 'r1', regionName: 'Kerala', status: 'active')];

class _FakeShoots extends MarketingPortfolioService {
  _FakeShoots(this.detail) : super(Dio());
  Map<String, dynamic> detail;
  final saved = <Map<String, dynamic>>[];

  @override
  Future<ShootDetail> shoot(String id) async => ShootDetail.fromJson(detail);

  @override
  Future<ShootSetup> setup() async => const ShootSetup();

  @override
  Future<ShootSummary> saveShoot(Map<String, dynamic> body, {String? id}) async {
    saved.add(body);
    return ShootSummary.fromJson(detail);
  }
}

void main() {
  group('how it reads', () {
    test('a booking carries its plan, and sends it back only as a marketing shoot', () {
      final b = Booking.fromJson({'_id': 'b1', 'customerName': 'Studio shoot', 'bookingDate': '2026-12-20', 'workType': 'marketing_shoot', 'shootId': 's1'});
      expect(b.shootId, 's1');
      expect(b.toJson()['shootId'], 's1');
      expect(b.copyWith(shootId: kNewShootPlan).toJson()['shootId'], 'new', reason: '"Make a new shoot plan"');
      final client = Booking.fromJson({'_id': 'b2', 'customerName': 'Anu', 'bookingDate': '2026-12-20', 'shootId': 's1'});
      expect(client.toJson().containsKey('shootId'), isFalse, reason: 'a client work never picks a plan');
      expect(Booking.fromJson({'_id': 'b3', 'customerName': 'Old', 'bookingDate': '2026-12-20'}).shootId, isNull);
      final collab = Booking.fromJson({'_id': 'b4', 'customerName': 'Riya', 'bookingDate': '2026-12-20', 'workType': 'influencer'});
      expect(collab.copyWith(shootId: kNoShootPlan).toJson()['shootId'], 'none', reason: 'an influencer collaboration says "No shoot plan"');
    });

    test('the plan a work starts with: a marketing shoot always has one; an influencer collaboration none until asked', () {
      expect([isShootWorkType('marketing_shoot'), isShootWorkType('influencer'), isShootWorkType('complimentary'), isShootWorkType('client')], [true, true, false, false]);
      expect(shootPlanFor('influencer', kNewShootPlan), kNoShootPlan);
      expect(shootPlanFor('marketing_shoot', kNoShootPlan), kNewShootPlan);
      expect(shootPlanFor('influencer', 's7'), 's7', reason: 'a plan picked stays when the type changes');
      expect(shootPlanFor('marketing_shoot', 's7'), 's7');
    });

    test('the plans to pick from: the linked one first, each once', () {
      final c = ShootPlanChoices.fromJson({
        'linked': {'id': 's1', 'code': 'SH-0042', 'title': 'Airbrush reel', 'shootDate': '2026-12-20'},
        'options': [
          {'id': 's1', 'code': 'SH-0042', 'title': 'Airbrush reel'},
          {'id': 's7', 'code': 'SH-0007', 'title': 'Saree editorial'},
        ],
      });
      expect(c.all.map((o) => o.id), ['s1', 's7']);
      expect(c.linked!.label, 'SH-0042 · Airbrush reel');
      expect(const ShootPlanOption(id: 'x', title: 'Old plan').label, 'Old plan', reason: 'a plan made before numbers');
      expect(shootPlanLink('s1'), '/marketing/portfolio?tab=planner&shoot=s1');
    });

    test('a shoot with its makeup booking: the booking, its artists, its cost and its Makeup part', () {
      final d = ShootDetail.fromJson(_shoot());
      expect([d.summary.code, d.booking!.workType, d.booking!.followsWork, d.summary.makeupNeeded], ['SH-0042', 'marketing_shoot', false, true]);
      expect([d.makeup.needed, d.makeup.packageIds, d.makeup.districtName, d.makeup.pincode, d.makeup.startTime, d.makeup.bookedEnd], [true, ['p1'], 'Ernakulam', '682016', '08:00', '10:00']);
      expect(ShootDetail.fromJson(const {'id': 'x', 'title': 'X', 'shootDate': '2026-12-01'}).makeup.needed, isFalse, reason: 'an older shoot has none');
      expect(d.crew.map((c) => c.fromWork), [false, true]);
      expect(d.crew.last.toJson().containsKey('fromWork'), isFalse, reason: 'the server decides the work’s artists');
      expect([d.work!.bookingNumber, d.work!.cost, d.work!.valueGiven], ['BK-1001', 3000, 18000]);
      final old = ShootDetail.fromJson(const {'id': 'x', 'title': 'X', 'shootDate': '2026-12-01', 'booking': {'id': 'b'}});
      expect([old.booking!.workType, old.booking!.followsWork, old.work], ['client', false, null]);
    });

    test('Add / Manage Booking never offer a Marketing shoot (made in the Shoot Planner)', () {
      expect(kBookableWorkTypes, ['client', 'influencer', 'complimentary']);
      expect(workTypeLabel('marketing_shoot'), 'Marketing shoot', reason: 'a saved one still reads as itself');
    });

    test('Marketing’s shoot planners may open Add Booking (to book an influencer collaboration); others as before', () {
      expect(isRouteAllowed('/booking/add', Access.of(_session('marketing_admin'))), isTrue);
      expect(isRouteAllowed('/booking/add', Access.of(_session('marketing_staff', cd: true))), isTrue);
      expect(isRouteAllowed('/booking/add', Access.of(_session('sales'))), isTrue);
      expect(isRouteAllowed('/booking/add', Access.of(_session('driver'))), isFalse);
    });
  });

  group('Add Booking', () {
    Future<void> open(WidgetTester t, {String location = '/', AuthSession? session, Size size = const Size(1200, 2600)}) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final router = GoRouter(initialLocation: location, routes: [GoRoute(path: '/', builder: (_, _) => const Scaffold(body: AddBookingScreen()))]);
      await t.pumpWidget(ProviderScope(
        overrides: <Override>[
          packagesProvider.overrideWith((ref) async => <ServicePackage>[]),
          districtsProvider.overrideWith((ref) async => const []),
          addonServicesProvider.overrideWith((ref) async => <AddonService>[]),
          shootPlanChoicesProvider.overrideWith((ref, q) async => q.dates.isEmpty ? const ShootPlanChoices() : ShootPlanChoices.fromJson(_choices)),
          if (session != null) authSessionProvider.overrideWithValue(session),
        ],
        child: MaterialApp.router(theme: AppTheme.lightTheme, routerConfig: router),
      ));
      await t.pumpAndSettle();
    }

    List<String?> typeChoices(WidgetTester t) => [
          for (final i in t.widget<DropdownButton<String>>(find.descendant(of: _k('ab_work_type'), matching: find.byType(DropdownButton<String>))).items ?? const <DropdownMenuItem<String>>[]) i.value,
        ];

    for (final size in const [Size(390, 2600), Size(1200, 2600)]) {
      testWidgets('${size.width.toInt()}px: no Marketing shoot here — it is made in the Shoot Planner', (t) async {
        await open(t, size: size);
        expect(t.takeException(), isNull);
        expect(typeChoices(t), ['client', 'influencer', 'complimentary']);
        expect(find.textContaining('A Marketing shoot is made in Marketing → Shoot Planner'), findsOneWidget);
        expect(_k('ab_shoot_plan'), findsNothing, reason: 'a client work has no plan');
      });

      testWidgets('${size.width.toInt()}px: an influencer collaboration has no shoot plan unless one is picked or made', (t) async {
        await open(t, size: size);
        final field = _k('ab_work_type');
        await t.ensureVisible(field);
        await t.tap(field);
        await t.pumpAndSettle();
        await t.tap(find.text('Influencer collaboration').last);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        expect(_k('ab_shoot_plan'), findsOneWidget);
        expect(find.text('No shoot plan'), findsOneWidget);
        expect(find.textContaining('make one if your team films it'), findsOneWidget);
        expect(_k('ab_influencer_handle'), findsOneWidget, reason: 'the influencer is still named');
      });
    }

    testWidgets('an old "Book the makeup" link (no type) opens an influencer collaboration for the plan — never a Marketing shoot', (t) async {
      await open(t, location: '/?shoot=s9&plan=SH-0009%20%C2%B7%20Bridal%20story&name=Bridal%20story&date=2026-12-20&start=10:00&end=12:30&address=Studio%204', session: _session('marketing_admin'));
      expect(t.takeException(), isNull);
      expect(typeChoices(t), ['influencer']);
      expect(find.text('SH-0009 · Bridal story'), findsOneWidget, reason: 'the plan it is for, not changed here');
      expect(find.textContaining('20 Dec'), findsWidgets, reason: 'the plan’s day is the programme');
      expect(find.text('Studio 4'), findsOneWidget);
    });

    testWidgets('from an "Influencer collab" plan: an influencer collaboration for it (the plan locked)', (t) async {
      await open(t, location: '/?shoot=s9&plan=SH-0009%20%C2%B7%20Riya%20collab&name=Riya&date=2026-12-20&type=influencer', session: _session('marketing_admin'));
      expect(find.text('Influencer collaboration'), findsOneWidget);
      expect(find.text('SH-0009 · Riya collab'), findsOneWidget);
      expect(find.text('No shoot plan'), findsNothing, reason: 'booked for this plan');
    });

    testWidgets('Marketing opening Add Booking itself can book only an influencer collaboration', (t) async {
      await open(t, session: _session('marketing_staff', cd: true));
      expect(typeChoices(t), ['influencer']);
      expect(find.text('Influencer collaboration'), findsOneWidget);
      expect(_k('ab_shoot_plan'), findsOneWidget);
    });
  });

  group('the Shoot plan picker', () {
    Future<List<String>> pump(WidgetTester t, {String value = kNewShootPlan, bool locked = false, bool allowNone = false, List<String> dates = const ['2026-12-20']}) async {
      final picked = <String>[];
      await t.pumpWidget(ProviderScope(
        overrides: [shootPlanChoicesProvider.overrideWith((ref, q) async => ShootPlanChoices.fromJson(_choices))],
        child: MaterialApp(theme: AppTheme.lightTheme, home: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: StatefulBuilder(builder: (context, set) {
          return ShootPlanPicker(keyPrefix: 'mb', dates: dates, value: value, locked: locked, allowNone: allowNone, lockedLabel: 'SH-0042 · Airbrush reel', onChanged: (v) => set(() {
                picked.add(v);
                value = v;
              }));
        })))),
      ));
      await t.pumpAndSettle();
      return picked;
    }

    testWidgets('lists the day’s plans; picking one links the work to it', (t) async {
      final picked = await pump(t);
      expect(find.textContaining('Marketing already has a plan that day'), findsOneWidget);
      await t.tap(_k('mb_shoot_plan_field_new_1'));
      await t.pumpAndSettle();
      await t.tap(find.text('SH-0007 · Saree editorial · 2026-12-20').last);
      await t.pumpAndSettle();
      expect(picked, ['s7']);
      expect(find.textContaining('cancelling one cancels both'), findsOneWidget);
    });

    testWidgets('an influencer collaboration: "No shoot plan" first; a plan can still be picked or made', (t) async {
      final picked = await pump(t, value: kNoShootPlan, allowNone: true);
      expect(find.textContaining('Marketing has a plan that day — pick it if your team films this'), findsOneWidget);
      await t.tap(_k('mb_shoot_plan_field_none_1'));
      await t.pumpAndSettle();
      expect(find.text('No shoot plan'), findsWidgets);
      expect(find.text('Make a new shoot plan'), findsWidgets);
      await t.tap(find.text('Make a new shoot plan').last);
      await t.pumpAndSettle();
      expect(picked, [kNewShootPlan]);
    });

    testWidgets('a marketing shoot never offers "No shoot plan"', (t) async {
      await pump(t, value: kNoShootPlan);
      expect(find.text('No shoot plan'), findsNothing);
      expect(find.text('Make a new shoot plan'), findsOneWidget, reason: 'an unknown choice reads as a new draft');
    });

    testWidgets('a plan it is already linked to (not in the day’s list) stays itself when locked', (t) async {
      await pump(t, value: 's1', locked: true);
      expect(find.text('SH-0042 · Airbrush reel'), findsOneWidget);
      expect(find.text('Make a new shoot plan'), findsNothing);
    });
  });

  group('the Shoot Planner', () {
    Future<_FakeShoots> pump(WidgetTester t, Widget child, {Map<String, dynamic>? detail, Size size = const Size(1440, 1800), AuthSession? session}) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = _FakeShoots(detail ?? _shoot());
      await t.pumpWidget(ProviderScope(
        key: UniqueKey(),
        retry: (_, _) => null,
        overrides: [
          marketingPortfolioServiceProvider.overrideWithValue(s),
          authSessionProvider.overrideWithValue(session ?? _session('marketing_admin')),
          packagesProvider.overrideWith((ref) async => _pkgs),
          districtsProvider.overrideWith((ref) async => _districts),
        ],
        child: MaterialApp(theme: AppTheme.lightTheme, home: Scaffold(body: SingleChildScrollView(child: child))),
      ));
      await t.pumpAndSettle();
      return s;
    }

    for (final size in const [Size(390, 1800), Size(1440, 1800)]) {
      testWidgets('${size.width.toInt()}px: a shoot names its makeup booking and shows what it cost', (t) async {
        await pump(t, const ShootDetailCard(id: 's1'), size: size);
        expect(t.takeException(), isNull);
        expect(find.text('Makeup booking BK-1001'), findsOneWidget);
        expect(find.text('Work cost ₹3,000 · value ₹18,000'), findsOneWidget);
        expect(_k('pf_add_makeup'), findsNothing, reason: 'its makeup is booked');
        expect(_k('pf_book_work'), findsNothing);
      });
    }

    testWidgets('a shoot with no makeup offers "Book the makeup" — its own form, Makeup switched on', (t) async {
      await pump(t, const ShootDetailCard(id: 's1'), detail: _shoot(linked: false, makeup: false));
      expect(_k('pf_book_work'), findsNothing, reason: 'never Add Booking for a Marketing shoot');
      expect(_k('pf_work_cost'), findsNothing);
      await t.tap(_k('pf_add_makeup'));
      await t.pumpAndSettle();
      expect(t.widget<Switch>(_k('shoot_makeup_switch')).value, isTrue);
    });

    testWidgets('a plan following an influencer collaboration names it so (violet), with its cost', (t) async {
      await pump(t, const ShootDetailCard(id: 's1'), detail: _shoot(workType: 'influencer', follows: true, category: 'Influencer collab'));
      expect(find.text('Influencer collaboration BK-1001'), findsOneWidget);
      expect(find.text('Work cost ₹3,000 · value ₹18,000'), findsOneWidget);
    });

    testWidgets('"Book the collaboration" on an "Influencer collab" plan opens Add Booking as an influencer collaboration for it', (t) async {
      t.view.physicalSize = const Size(1440, 1800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final router = GoRouter(routes: [
        GoRoute(path: '/', builder: (_, _) => const Scaffold(body: SingleChildScrollView(child: ShootDetailCard(id: 's1')))),
        GoRoute(path: '/booking/add', builder: (_, state) => Scaffold(body: Text('ADD ${state.uri.queryParameters}'))),
      ]);
      await t.pumpWidget(ProviderScope(
        retry: (_, _) => null,
        overrides: [
          marketingPortfolioServiceProvider.overrideWithValue(_FakeShoots(_shoot(linked: false, makeup: false, category: 'Influencer collab'))),
          authSessionProvider.overrideWithValue(_session('marketing_admin')),
        ],
        child: MaterialApp.router(theme: AppTheme.lightTheme, routerConfig: router),
      ));
      await t.pumpAndSettle();
      expect(_k('pf_add_makeup'), findsNothing, reason: 'its makeup is the influencer’s booking');
      await t.tap(_k('pf_book_work'));
      await t.pumpAndSettle();
      final shown = (t.widget<Text>(find.textContaining('ADD ')).data)!;
      for (final part in ['shoot: s1', 'plan: SH-0042 · Studio shoot · Airbrush', 'date: 2026-12-20', 'start: 10:00', 'end: 12:00', 'address: Studio 4, MG Road', 'type: influencer']) {
        expect(shown, contains(part));
      }
    });

    testWidgets('cancelling a shoot with its makeup booking asks first — both are cancelled', (t) async {
      final s = await pump(t, const ShootDetailCard(id: 's1'));
      await t.tap(_k('shoot_status_pill'));
      await t.pumpAndSettle();
      await t.tap(find.text('Cancelled').last);
      await t.pumpAndSettle();
      expect(find.text('Cancel the shoot and its makeup?'), findsOneWidget);
      await t.tap(find.text('Keep'));
      await t.pumpAndSettle();
      expect(s.saved, isEmpty, reason: 'kept');
      await t.tap(_k('shoot_status_pill'));
      await t.pumpAndSettle();
      await t.tap(find.text('Cancelled').last);
      await t.pumpAndSettle();
      await t.tap(_k('pf_cancel_with_work'));
      await t.pumpAndSettle();
      expect(s.saved.single, {'status': 'cancelled'});
    });

    Future<_FakeShoots> openEditor(WidgetTester t, Map<String, dynamic> detail) async {
      final s = await pump(t, Consumer(builder: (context, ref, _) => TextButton(onPressed: () => showShootEditor(context, ref, shoot: ShootDetail.fromJson(detail)), child: const Text('open'))), detail: detail);
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      return s;
    }

    testWidgets('the editor: a shoot leads its makeup booking — day, time and place its own; the booking’s artists stay; Makeup saved', (t) async {
      final s = await openEditor(t, _shoot());
      expect(t.takeException(), isNull);
      expect(_k('shoot_follows_work'), findsNothing);
      expect(t.widget<TextField>(_k('shoot_location')).readOnly, isFalse);
      expect(_k('shoot_makeup_booking'), findsOneWidget);
      expect(find.textContaining('Booked as work BK-1001 · Risan'), findsOneWidget);
      expect(find.text('Risan · Makeup Artist · from the makeup booking'), findsOneWidget);
      expect(find.descendant(of: _k('shoot_artist_e1'), matching: find.byIcon(Icons.cancel)), findsNothing, reason: 'assigned on the booking');
      expect(find.text('Its makeup booking'), findsOneWidget, reason: 'the covers-work field is its makeup booking, locked');
      await t.enterText(_k('shoot_location'), 'Beach, Fort Kochi');
      await t.tap(_k('shoot_save'));
      await t.pumpAndSettle();
      final body = s.saved.single;
      expect([body['shootDate'], body['location']], ['2026-12-20', 'Beach, Fort Kochi']);
      expect(body['makeup'], {'needed': true, 'packageIds': ['p1'], 'districtId': 'd1', 'pincode': '682016', 'startTime': '08:00', 'endTime': ''});
      expect((body['crew'] as List).map((c) => (c as Map)['name']), contains('Risan'));
    });

    testWidgets('the editor: Makeup off says its booking is cancelled, and saves it off', (t) async {
      final s = await openEditor(t, _shoot());
      final sw = _k('shoot_makeup_switch');
      await t.ensureVisible(sw);
      await t.tap(sw);
      await t.pumpAndSettle();
      expect(_k('shoot_makeup_off_note'), findsOneWidget);
      expect(find.textContaining('Saving cancels its makeup booking BK-1001'), findsOneWidget);
      await t.tap(_k('shoot_save'));
      await t.pumpAndSettle();
      expect((s.saved.single['makeup'] as Map)['needed'], isFalse);
    });

    for (final size in const [Size(390, 1800), Size(1440, 1800)]) {
      testWidgets('${size.width.toInt()}px: the editor: Makeup on asks for a package, then books it', (t) async {
        t.view.physicalSize = size;
        final s = await openEditor(t, _shoot(linked: false, makeup: false));
        t.view.physicalSize = size;
        await t.pumpAndSettle();
        final sw = _k('shoot_makeup_switch');
        await t.ensureVisible(sw);
        await t.tap(sw);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        await t.tap(_k('shoot_save'));
        await t.pumpAndSettle();
        expect(find.text('Pick the makeup package(s), or turn Makeup off.'), findsOneWidget);
        expect(s.saved, isEmpty);
        final add = _k('shoot_makeup_pkg_add');
        await t.ensureVisible(add);
        await t.tap(add);
        await t.pumpAndSettle();
        await t.tap(find.text('HD Makeup').last);
        await t.pumpAndSettle();
        expect(_k('shoot_makeup_pkg_p2'), findsOneWidget);
        await t.enterText(_k('shoot_makeup_pincode'), '682016');
        await t.tap(_k('shoot_save'));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        final m = s.saved.single['makeup'] as Map;
        expect([m['needed'], m['packageIds'], m['pincode'], m['startTime']], [true, ['p2'], '682016', '']);
      });
    }

    testWidgets("the editor: a shoot covering a bride's work has no Makeup of its own (that booking is its makeup)", (t) async {
      final s = await openEditor(t, _shoot(workType: 'client', makeup: false));
      expect(_k('shoot_makeup_covered'), findsOneWidget);
      expect(_k('shoot_makeup_switch'), findsNothing);
      await t.tap(_k('shoot_save'));
      await t.pumpAndSettle();
      expect(s.saved.single.containsKey('makeup'), isFalse);
      expect(s.saved.single['shootDate'], '2026-12-20', reason: 'its own day');
    });

    testWidgets("the editor: a plan following an influencer collaboration — the day, time and place are the work's (locked)", (t) async {
      final s = await openEditor(t, _shoot(workType: 'influencer', follows: true, category: 'Influencer collab', makeup: false));
      expect(_k('shoot_follows_work'), findsOneWidget);
      expect(t.widget<TextField>(_k('shoot_location')).readOnly, isTrue);
      await t.tap(_k('shoot_date'));
      await t.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsNothing, reason: 'the day is changed on the booking');
      expect(find.text('Risan · Makeup Artist · from the work'), findsOneWidget);
      expect(_k('shoot_makeup_covered'), findsOneWidget);
      await t.tap(_k('shoot_save'));
      await t.pumpAndSettle();
      for (final k in ['shootDate', 'startTime', 'endTime', 'location', 'makeup']) {
        expect(s.saved.single.containsKey(k), isFalse, reason: '$k is not sent');
      }
    });

    testWidgets('the editor: choosing Cancelled says its makeup booking goes too', (t) async {
      await openEditor(t, _shoot());
      final status = _k('shoot_status');
      await t.ensureVisible(status);
      await t.tap(status);
      await t.pumpAndSettle();
      await t.tap(find.text('Cancelled').last);
      await t.pumpAndSettle();
      expect(_k('shoot_cancel_work_note'), findsOneWidget);
      expect(find.textContaining('Saving cancels its makeup booking BK-1001'), findsOneWidget);
    });
  });

  test('a refusal reads as the server says it (the lock)', () {
    const r = TeamRefusal("This shoot's day comes from its work BK-1001 — change it on the booking.", status: 409);
    expect(r.message, contains('change it on the booking'));
  });

  test('the picker never offers "No shoot plan" for a marketing shoot (an older one being saved)', () {
    expect(shootPlanFor('marketing_shoot', kNoShootPlan), kNewShootPlan);
  });
}
