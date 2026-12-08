import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/it/presentation/screens/widgets/shoot_cost_queue.dart';
import 'package:nizan_crm/features/marketing/data/portfolio_models.dart';
import 'package:nizan_crm/features/marketing/data/shoot_cost_models.dart';
import 'package:nizan_crm/features/marketing/data/team_models.dart';
import 'package:nizan_crm/features/marketing/presentation/portfolio/shoot_planner_tab.dart';
import 'package:nizan_crm/features/marketing/services/portfolio_service.dart';
import 'package:nizan_crm/features/marketing/services/shoot_cost_service.dart';
import 'package:nizan_crm/features/marketing/services/team_service.dart';

// A shoot's Cost & Approval (Portfolio Management → a shoot) and Finance → Project budgets → Marketing shoots.

Map<String, dynamic> _cost({
  String state = 'draft',
  int vendors = 20000,
  List<Map<String, dynamic>> lines = const [
    {'category': 'studio', 'label': 'Studio 1 · half day', 'amount': 6000},
    {'category': 'food', 'label': '', 'amount': 1500},
  ],
  int approved = 0,
  int? asked,
  Map<String, dynamic>? decision,
  bool unapproved = false,
}) {
  final other = lines.fold<int>(0, (t, l) => t + (l['amount'] as int));
  final total = vendors + other;
  return {
    'state': state,
    'label': const {'none': 'No cost', 'draft': 'Not sent', 'pending': 'Waiting for the Finance Head', 'returned': 'Sent back', 'approved': 'Approved', 'over': 'Over the approved amount'}[state],
    'total': total,
    'vendors': vendors,
    'other': other,
    'approved': approved,
    'asked': asked ?? (state == 'pending' ? total : 0),
    'lines': lines,
    'requestedAt': state == 'pending' ? '2026-12-06T10:00:00Z' : null,
    'requestedByName': state == 'pending' ? 'Preethi' : '',
    'decision': decision,
    'history': [
      if (decision != null) {'at': '2026-12-06T12:00:00Z', 'byName': 'Fathima', 'action': (decision['approved'] == true) ? 'approved' : 'returned', 'label': (decision['approved'] == true) ? 'Approved' : 'Sent back', 'amount': decision['amount'] ?? 0, 'note': decision['note'] ?? ''},
      if (state != 'draft' && state != 'none') {'at': '2026-12-06T10:00:00Z', 'byName': 'Preethi', 'action': 'sent', 'label': 'Sent to the Finance Head', 'amount': total, 'note': ''},
    ],
    'mayProduce': state == 'none' || approved > 0,
    'unapprovedProduction': unapproved,
    'canSend': ['draft', 'returned', 'over'].contains(state),
    'needsReason': state == 'over',
  };
}

class _FakeShoots extends MarketingPortfolioService {
  _FakeShoots(this.cost) : super(Dio());
  Map<String, dynamic> cost;
  String status = 'pre_production';
  TeamRefusal? refuse;
  final saved = <Map<String, dynamic>>[];

  Map<String, dynamic> row(String id) => {
        'id': id, 'title': 'Bridal editorial', 'brand': 'main', 'category': 'Bridal Makeup', 'shootType': 'Full Shoot', 'status': status, 'shootDate': '2026-12-11',
        'costState': cost['state'], 'costTotal': cost['total'],
      };

  @override
  Future<PlannerData> planner(TeamFilter f, PlannerQuery q) async => PlannerData.fromJson({'counts': {}, 'total': 1, 'page': 1, 'pageSize': 8, 'items': [row('s1')]});

  @override
  Future<ShootDetail> shoot(String id) async => ShootDetail.fromJson({
        ...row(id),
        'vendors': [
          {'vendorId': 'v1', 'name': 'Lens Studio', 'type': 'photographer', 'typeLabel': 'Photographer', 'service': 'Bridal stills', 'amount': cost['vendors'], 'archived': false},
        ],
        'vendorTotal': cost['vendors'],
        'cost': cost,
      });

  @override
  Future<ShootSummary> saveShoot(Map<String, dynamic> body, {String? id}) async {
    saved.add(body);
    if (refuse != null) throw refuse!;
    return ShootSummary.fromJson(row(id ?? 'new'));
  }
}

class _FakeCost extends ShootCostService {
  _FakeCost({this.rows = const []}) : super(Dio());
  List<Map<String, dynamic>> rows;
  _FakeShoots? shoots;
  TeamRefusal? refuse;
  final lineSaves = <List<Map<String, dynamic>>>[];
  final sends = <String>[];
  final decisions = <({String id, bool approve, int? amount, String note, int seen})>[];

  @override
  Future<ShootCost> saveLines(String shootId, List<Map<String, dynamic>> lines) async {
    lineSaves.add(lines);
    if (refuse != null) throw refuse!;
    return const ShootCost();
  }

  @override
  Future<ShootCost> send(String shootId, {String reason = ''}) async {
    sends.add(reason);
    if (refuse != null) throw refuse!;
    // the shoot now waits for the Finance Head
    shoots?.cost = _cost(state: 'pending', approved: (shoots!.cost['approved'] as int?) ?? 0);
    return const ShootCost();
  }

  @override
  Future<List<PendingShootCost>> pending() async => rows.map(PendingShootCost.fromJson).toList();

  @override
  Future<ShootCost> decide(String shootId, {required bool approve, int? amount, String note = '', required int seen}) async {
    decisions.add((id: shootId, approve: approve, amount: amount, note: note, seen: seen));
    if (refuse != null) throw refuse!;
    rows = rows.where((r) => r['id'] != shootId).toList();
    return const ShootCost();
  }
}

Map<String, dynamic> _pending(String id, {bool change = false, bool canDecide = true, bool inProduction = false}) => {
      'id': id, 'title': 'Shoot $id', 'brand': 'main', 'category': 'Bridal Makeup', 'shootDate': '2026-12-11', 'status': inProduction ? 'in_production' : 'pre_production', 'location': 'Studio 1',
      'celebrities': ['Nimisha Sajayan'], 'asked': 32000, 'approved': change ? 28000 : 0, 'isChange': change, 'changeReason': change ? 'The client wants aerial shots' : '',
      'requestedByName': 'Preethi', 'requestedAt': '2026-12-06T10:00:00Z', 'vendorsTotal': 22000, 'otherTotal': 10000,
      'vendors': [{'name': 'Lens Studio', 'type': 'Photographer', 'service': 'Stills', 'amount': 22000}],
      'lines': [{'category': 'travel', 'label': 'Cab', 'amount': 2500}, {'category': 'studio', 'label': '', 'amount': 7500}],
      'inProduction': inProduction, 'canDecide': canDecide,
    };

class _Capture implements HttpClientAdapter {
  _Capture(this.seen, {this.status = 200, this.body = '{"cost":{}}'});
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

Future<({_FakeShoots s, _FakeCost c})> _pump(WidgetTester tester, Widget child, {Size size = const Size(1440, 1800), Map<String, dynamic>? cost, _FakeCost? costs, bool scroll = true}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final s = _FakeShoots(cost ?? _cost());
  final c = (costs ?? _FakeCost())..shoots = s;
  await tester.pumpWidget(ProviderScope(
    key: UniqueKey(),
    retry: (_, _) => null,
    overrides: [marketingPortfolioServiceProvider.overrideWithValue(s), shootCostServiceProvider.overrideWithValue(c)],
    child: MaterialApp(theme: AppTheme.lightTheme, home: Scaffold(body: scroll ? SingleChildScrollView(child: child) : child)),
  ));
  await tester.pumpAndSettle();
  return (s: s, c: c);
}

Finder _k(String key) => find.byKey(Key(key));

Future<void> _openCost(WidgetTester tester) async {
  await tester.tap(_k('pf_part_cost'));
  await tester.pumpAndSettle();
}

String _text(WidgetTester tester, String key) {
  final w = tester.widget(find.descendant(of: _k(key), matching: find.byType(Text), matchRoot: true).first) as Text;
  return w.data ?? w.textSpan?.toPlainText() ?? '';
}

void main() {
  group('how the payloads read', () {
    test('a shoot’s cost, a waiting cost, and a planner row', () {
      final c = ShootCost.fromJson(_cost(state: 'over', approved: 25000, decision: {'at': '2026-12-06T12:00:00Z', 'byName': 'Fathima', 'note': 'Keep food low', 'amount': 25000, 'approved': true}));
      expect([c.state, c.total, c.vendors, c.other, c.approved], ['over', 27500, 20000, 7500, 25000]);
      expect(c.lines.first.categoryLabel, 'Studio / location');
      expect(c.decision!.approved, isTrue);
      expect(c.needsReason, isTrue);
      expect(c.history.first.action, 'approved');
      // a shoot from a server without costs reads as no cost, free to produce
      const none = ShootCost();
      expect([none.state, none.mayProduce, none.canSend], ['none', true, false]);
      expect(ShootDetail.fromJson(const {'id': 'x', 'title': 'X', 'shootDate': '2026-12-01'}).cost.state, 'none');
      final p = PendingShootCost.fromJson(_pending('a', change: true, inProduction: true));
      expect([p.asked, p.approved, p.vendorsTotal, p.otherTotal], [32000, 28000, 22000, 10000]);
      expect([p.isChange, p.inProduction, p.canDecide], [true, true, true]);
      expect(p.vendors.single.service, 'Stills');
      expect(p.lines.first.categoryLabel, 'Travel');
      final row = ShootSummary.fromJson(const {'id': 's', 'title': 'S', 'shootDate': '2026-12-01', 'costState': 'pending', 'costTotal': 9000});
      expect([row.costState, row.costTotal], ['pending', 9000]);
      expect(shootCostCategoryLabel('yacht'), 'Other');
    });
  });

  group('the service', () {
    test('what it sends, and a refusal the server explains', () async {
      final seen = <RequestOptions>[];
      final dio = Dio(BaseOptions(baseUrl: 'http://x/api'))..httpClientAdapter = _Capture(seen);
      final svc = ShootCostService(dio);
      await svc.saveLines('s1', [{'category': 'travel', 'label': 'Cab', 'amount': '2,500'}]);
      expect(seen.last.method, 'PUT');
      expect(seen.last.path, '/marketing/portfolio/shoots/s1/cost');
      expect(seen.last.data, {'costLines': [{'category': 'travel', 'label': 'Cab', 'amount': '2,500'}]});
      await svc.send('s1');
      expect(seen.last.path, '/marketing/portfolio/shoots/s1/cost/request');
      expect(seen.last.data, <String, dynamic>{});
      await svc.send('s1', reason: '  Aerial shots ');
      expect(seen.last.data, {'reason': 'Aerial shots'});
      await svc.decide('s1', approve: true, amount: 25000, seen: 32000);
      expect(seen.last.path, '/shoot-costs/s1/decision');
      expect(seen.last.data, {'decision': 'approve', 'amount': 25000, 'seen': 32000});
      await svc.decide('s1', approve: false, note: 'Too high', seen: 32000);
      expect(seen.last.data, {'decision': 'return', 'note': 'Too high', 'seen': 32000});
      final refused = Dio(BaseOptions(baseUrl: 'http://x/api'))..httpClientAdapter = _Capture(seen, status: 409, body: '{"message":"The cost changed while you were looking — it is now ₹34,500. Check it again."}');
      await expectLater(ShootCostService(refused).decide('s1', approve: true, seen: 1), throwsA(isA<TeamRefusal>().having((r) => r.message, 'message', contains('₹34,500')).having((r) => r.status, 'status', 409)));
    });
  });

  group('the shoot’s Cost & Approval', () {
    testWidgets('not sent: the parts, the lines, and one tap sends it; the shoot then waits', (tester) async {
      final r = await _pump(tester, const ShootDetailCard(id: 's1'));
      expect(_text(tester, 'pf_cost_chip'), '₹27,500 · Cost not sent');
      await _openCost(tester);
      expect(_text(tester, 'pf_cost_state'), 'Not sent');
      expect(find.descendant(of: _k('pf_cost_vendors'), matching: find.text('₹20,000')), findsOneWidget);
      expect(find.descendant(of: _k('pf_cost_other'), matching: find.text('₹7,500')), findsOneWidget);
      expect(find.descendant(of: _k('pf_cost_total'), matching: find.text('₹27,500')), findsOneWidget);
      expect(_k('pf_cost_approved'), findsNothing);
      expect(find.textContaining('Studio / location'), findsOneWidget);
      expect(find.text('Send ₹27,500 to the Finance Head'), findsOneWidget);
      await tester.tap(_k('pf_cost_send'));
      await tester.pumpAndSettle();
      expect(r.c.sends, ['']);
      expect(find.text('Sent to the Finance Head.'), findsOneWidget);
      // refreshed: now waiting, nothing to send
      expect(_text(tester, 'pf_cost_state'), 'Waiting for the Finance Head');
      expect(_k('pf_cost_send'), findsNothing);
      expect(find.textContaining('With the Finance Head: ₹27,500 asked by Preethi'), findsOneWidget);
    });

    testWidgets('editing the other costs: lines filled in, add one, the total follows, saved as typed', (tester) async {
      final r = await _pump(tester, const ShootDetailCard(id: 's1'));
      await _openCost(tester);
      await tester.tap(_k('pf_cost_edit'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(_k('pf_cost_line_amount_0')).controller!.text, '6000');
      expect(_text(tester, 'pf_cost_editor_total'), 'Other costs ₹7,500 · with the vendors ₹27,500');
      await tester.tap(_k('pf_cost_add_line'));
      await tester.pumpAndSettle();
      await tester.enterText(_k('pf_cost_line_label_2'), 'Cab to the venue');
      await tester.enterText(_k('pf_cost_line_amount_2'), '2,500');
      await tester.pumpAndSettle();
      expect(_text(tester, 'pf_cost_editor_total'), 'Other costs ₹10,000 · with the vendors ₹30,000');
      // the food line goes
      await tester.tap(_k('pf_cost_line_remove_1'));
      await tester.pumpAndSettle();
      await tester.tap(_k('pf_cost_save'));
      await tester.pumpAndSettle();
      expect(r.c.lineSaves.single, [
        {'category': 'studio', 'label': 'Studio 1 · half day', 'amount': '6000'},
        {'category': 'other', 'label': 'Cab to the venue', 'amount': '2,500'},
      ]);
      expect(_k('pf_cost_save'), findsNothing, reason: 'the editor closed');
    });

    testWidgets('a refused line is said in the editor, which stays open', (tester) async {
      final costs = _FakeCost()..refuse = TeamRefusal('Cost line 1: type the amount.', status: 400);
      await _pump(tester, const ShootDetailCard(id: 's1'), costs: costs);
      await _openCost(tester);
      await tester.tap(_k('pf_cost_edit'));
      await tester.pumpAndSettle();
      await tester.enterText(_k('pf_cost_line_amount_0'), '');
      await tester.tap(_k('pf_cost_save'));
      await tester.pumpAndSettle();
      expect(_text(tester, 'pf_cost_error'), 'Cost line 1: type the amount.');
      expect(_k('pf_cost_save'), findsOneWidget);
    });

    testWidgets('over the approved amount: sending asks why; an empty reason is refused', (tester) async {
      final r = await _pump(tester, const ShootDetailCard(id: 's1'), cost: _cost(state: 'over', approved: 25000, decision: {'at': '2026-12-06T12:00:00Z', 'byName': 'Fathima', 'note': '', 'amount': 25000, 'approved': true}));
      await _openCost(tester);
      expect(find.textContaining('₹2,500 over the ₹25,000 approved'), findsOneWidget);
      expect(find.descendant(of: _k('pf_cost_approved'), matching: find.text('₹25,000')), findsOneWidget);
      await tester.tap(_k('pf_cost_send'));
      await tester.pumpAndSettle();
      await tester.tap(_k('pf_cost_reason_send'));
      await tester.pumpAndSettle();
      expect(find.text('Say why the cost went up.'), findsOneWidget);
      expect(r.c.sends, isEmpty);
      await tester.enterText(_k('pf_cost_reason'), 'The client wants aerial shots');
      await tester.tap(_k('pf_cost_reason_send'));
      await tester.pumpAndSettle();
      expect(r.c.sends, ['The client wants aerial shots']);
    });

    testWidgets('sent back: what to change is shown and it can be sent again; a change waiting keeps the approved limit', (tester) async {
      await _pump(tester, const ShootDetailCard(id: 's1'), cost: _cost(state: 'returned', decision: {'at': '2026-12-06T12:00:00Z', 'byName': 'Fathima', 'note': 'Share a cab', 'amount': 0, 'approved': false}));
      await _openCost(tester);
      expect(find.textContaining('Sent back (Fathima, 6 Dec 2026) — “Share a cab”'), findsOneWidget);
      expect(_k('pf_cost_send'), findsOneWidget);
      expect(find.descendant(of: _k('pf_cost_history'), matching: find.text('Sent back')), findsOneWidget);
      await _pump(tester, const ShootDetailCard(id: 's1'), cost: _cost(state: 'pending', approved: 20000));
      await _openCost(tester);
      expect(find.textContaining('The ₹20,000 approved earlier stays the limit meanwhile'), findsOneWidget);
      expect(_k('pf_cost_send'), findsNothing);
    });

    testWidgets('work logged before approval is flagged', (tester) async {
      await _pump(tester, const ShootDetailCard(id: 's1'), cost: _cost(unapproved: true));
      await _openCost(tester);
      expect(_k('pf_cost_unapproved'), findsOneWidget);
      expect(find.textContaining('Work was logged on this shoot before its cost was approved'), findsOneWidget);
    });

    testWidgets('moving it into production while the cost waits is refused, and Cost & Approval opens', (tester) async {
      final r = await _pump(tester, const ShootDetailCard(id: 's1'));
      r.s.refuse = TeamRefusal("The shoot's cost (₹27,500) has not been sent to the Finance Head. It can go into production once the cost is approved.", status: 409);
      await tester.tap(_k('shoot_status_pill'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('In Production').last);
      await tester.pumpAndSettle();
      expect(r.s.saved.last, {'status': 'in_production'});
      expect(find.textContaining('It can go into production once the cost is approved'), findsOneWidget);
      expect(_k('pf_cost'), findsOneWidget);
    });

    testWidgets('a shoot with no cost says the rule and offers to add costs', (tester) async {
      await _pump(tester, const ShootDetailCard(id: 's1'), cost: _cost(state: 'none', vendors: 0, lines: const []));
      expect(_k('pf_cost_chip'), findsNothing);
      await _openCost(tester);
      expect(_k('pf_cost_rule'), findsOneWidget);
      expect(find.text('Add costs'), findsOneWidget);
      expect(_k('pf_cost_send'), findsNothing);
    });

    testWidgets('the planner row says where the cost stands', (tester) async {
      await _pump(tester, const ShootPlannerTab(), cost: _cost(state: 'pending'), scroll: false);
      expect(_text(tester, 'pf_plan_cost_s1'), '₹27,500 · Cost waiting');
    });

    for (final size in const [Size(390, 2400), Size(1440, 1800)]) {
      testWidgets('Cost & Approval and its editor fit at ${size.width.toInt()} px', (tester) async {
        await _pump(tester, const ShootDetailCard(id: 's1'), size: size, cost: _cost(state: 'over', approved: 25000, unapproved: true, decision: {'at': '2026-12-06T12:00:00Z', 'byName': 'Fathima', 'note': 'Keep food within ₹1,000 and share a cab to the venue', 'amount': 25000, 'approved': true}));
        await _openCost(tester);
        expect(tester.takeException(), isNull);
        await tester.tap(_k('pf_cost_edit'));
        await tester.pumpAndSettle();
        await tester.tap(_k('pf_cost_add_line'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Finance → Project budgets → Marketing shoots', () {
    testWidgets('a waiting shoot: what it asks, its vendors and other costs, a change’s reason, already in production', (tester) async {
      await _pump(tester, const ShootCostQueue(), costs: _FakeCost(rows: [_pending('a', change: true, inProduction: true), _pending('b', canDecide: false)]));
      expect(_text(tester, 'sc_count'), '2 waiting');
      expect(tester.widget<Text>(_k('sc_asked_a')).data, '₹32,000');
      expect(tester.widget<Text>(_k('sc_approved_a')).data, '₹28,000');
      expect(tester.widget<Text>(_k('sc_vendors_a')).data, '₹22,000');
      expect(tester.widget<Text>(_k('sc_other_a')).data, '₹10,000');
      expect(find.text('Why: The client wants aerial shots'), findsOneWidget);
      expect(_k('sc_in_production_a'), findsOneWidget);
      expect(find.text('★ Nimisha Sajayan'), findsNWidgets(2));
      expect(_k('sc_decide_a'), findsOneWidget);
      expect(_k('sc_decide_b'), findsNothing);
      expect(_k('sc_view_only_b'), findsOneWidget);
    });

    testWidgets('approving a lower amount; more than asked is refused before sending', (tester) async {
      final r = await _pump(tester, const ShootCostQueue(), costs: _FakeCost(rows: [_pending('a')]));
      await tester.tap(_k('sc_decide_a'));
      await tester.pumpAndSettle();
      expect(_text(tester, 'sc_dialog_summary'), 'Marketing asks for ₹32,000 — vendors ₹22,000, other costs ₹10,000.');
      await tester.enterText(_k('sc_amount'), '40,000');
      await tester.tap(_k('sc_confirm'));
      await tester.pumpAndSettle();
      expect(_text(tester, 'sc_error'), 'You can approve at most the ₹32,000 asked.');
      expect(r.c.decisions, isEmpty);
      await tester.enterText(_k('sc_amount'), '28,000');
      await tester.enterText(_k('sc_note'), 'Keep food within ₹1,000');
      await tester.tap(_k('sc_confirm'));
      await tester.pumpAndSettle();
      expect(r.c.decisions.single, (id: 'a', approve: true, amount: 28000, note: 'Keep food within ₹1,000', seen: 32000));
      expect(_k('sc_card_a'), findsNothing, reason: 'decided: out of the queue');
      expect(_k('sc_empty'), findsOneWidget);
    });

    testWidgets('approving as asked sends no amount; sending back needs what to change', (tester) async {
      final r = await _pump(tester, const ShootCostQueue(), costs: _FakeCost(rows: [_pending('a'), _pending('b')]));
      await tester.tap(_k('sc_decide_a'));
      await tester.pumpAndSettle();
      await tester.tap(_k('sc_confirm'));
      await tester.pumpAndSettle();
      expect(r.c.decisions.last, (id: 'a', approve: true, amount: null, note: '', seen: 32000));
      await tester.tap(_k('sc_decide_b'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send back'));
      await tester.pumpAndSettle();
      expect(_k('sc_amount'), findsNothing);
      await tester.tap(_k('sc_confirm'));
      await tester.pumpAndSettle();
      expect(_text(tester, 'sc_error'), 'Say what to change before sending it back.');
      await tester.enterText(_k('sc_note'), 'Share a cab');
      await tester.tap(_k('sc_confirm'));
      await tester.pumpAndSettle();
      expect(r.c.decisions.last, (id: 'b', approve: false, amount: null, note: 'Share a cab', seen: 32000));
    });

    testWidgets('a cost changed meanwhile: the refusal is said in the dialog', (tester) async {
      final costs = _FakeCost(rows: [_pending('a')])..refuse = TeamRefusal('The cost changed while you were looking — it is now ₹34,500. Check it again.', status: 409);
      await _pump(tester, const ShootCostQueue(), costs: costs);
      await tester.tap(_k('sc_decide_a'));
      await tester.pumpAndSettle();
      await tester.tap(_k('sc_confirm'));
      await tester.pumpAndSettle();
      expect(_text(tester, 'sc_error'), contains('it is now ₹34,500'));
    });

    for (final size in const [Size(390, 2400), Size(1440, 1800)]) {
      testWidgets('the queue and the dialog fit at ${size.width.toInt()} px', (tester) async {
        await _pump(tester, const ShootCostQueue(), size: size, costs: _FakeCost(rows: [_pending('a', change: true, inProduction: true)]));
        expect(tester.takeException(), isNull);
        await tester.tap(_k('sc_decide_a'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  });
}
