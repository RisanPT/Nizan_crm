// The Geography screen (2026-12-02): tree + details on a wide screen, drill-down on a phone, one search box, things to fix, a
// district's pincodes with their post offices and bulk changes, a place in use refused on delete.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/geography/data/geography_models.dart';
import 'package:nizan_crm/features/geography/presentation/geography_screen.dart';
import 'package:nizan_crm/features/geography/services/geography_service.dart';

Map<String, dynamic> _district(String id, String name, String regionId, {int pins = 0, int bookings = 0, int leads = 0, List<Map<String, dynamic>> teams = const [], List<String> preferredBy = const []}) => {
      'id': id,
      'name': name,
      'status': 'active',
      'regionId': regionId,
      'counts': {'pincodes': pins, 'activePincodes': pins, 'bookings': bookings, 'leads': leads},
      'teams': teams,
      'preferredBy': preferredBy,
    };

final _irfana = {'id': 't1', 'name': 'Team Irfana', 'lead': 'Irfana'};

Map<String, dynamic> _treeJson() => {
      'period': {'key': 'fy', 'label': 'This financial year (FY 2026-27)'},
      'totals': {'zones': 1, 'states': 1, 'regions': 2, 'districts': 3, 'pincodes': 300, 'activePincodes': 299, 'bookings': 40, 'leads': 90, 'teams': 2, 'teamsWithoutRegion': 1, 'unplacedLeads': 3},
      'zones': [
        {
          'id': 'z1',
          'name': 'South Zone',
          'status': 'active',
          'counts': {'pincodes': 300, 'activePincodes': 299, 'bookings': 40, 'leads': 90, 'states': 1, 'regions': 2, 'districts': 3},
          'states': [
            {
              'id': 's1',
              'name': 'Kerala',
              'status': 'active',
              'zoneId': 'z1',
              'counts': {'pincodes': 300, 'activePincodes': 299, 'bookings': 40, 'leads': 90, 'regions': 2, 'districts': 3},
              'regions': [
                {
                  'id': 'r1',
                  'name': 'Kerala North',
                  'status': 'active',
                  'stateId': 's1',
                  'teams': [_irfana],
                  'counts': {'pincodes': 193, 'activePincodes': 192, 'bookings': 30, 'leads': 60, 'districts': 2},
                  'districts': [
                    _district('d1', 'Kozhikkode', 'r1', pins: 90, bookings: 25, leads: 40, teams: [_irfana], preferredBy: ['Team Irfana']),
                    _district('d2', 'Malappuram', 'r1', pins: 103, bookings: 5, leads: 20, teams: [_irfana]),
                  ],
                },
                {
                  'id': 'r2',
                  'name': 'Kerala South',
                  'status': 'active',
                  'stateId': 's1',
                  'teams': [],
                  'counts': {'pincodes': 107, 'activePincodes': 107, 'bookings': 10, 'leads': 30, 'districts': 1},
                  'districts': [_district('d3', 'Kollam', 'r2', pins: 107, bookings: 10, leads: 30)],
                },
              ],
            },
          ],
        },
      ],
      'unplaced': {'states': [], 'regions': [], 'districts': [_district('d9', 'Wayanad', '', pins: 19)]},
    };

class _FakeGeo extends GeographyService {
  _FakeGeo() : super(Dio());
  final calls = <String>[];
  Object? deleteError;

  @override
  Future<GeoTree> tree({String period = 'fy'}) async {
    calls.add('tree:$period');
    return GeoTree.fromJson(_treeJson());
  }

  @override
  Future<GeoProblems> problems() async => GeoProblems.fromJson({
        'total': 3,
        'problems': [
          {
            'key': 'district_no_region',
            'severity': 'high',
            'title': 'Districts not under a region',
            'detail': 'Their bookings can\'t be matched to a region.',
            'count': 1,
            'items': [
              {'kind': 'district', 'id': 'd9', 'label': 'Wayanad', 'detail': '19 pincodes'},
            ],
          },
          {
            'key': 'used_pincode_missing',
            'severity': 'medium',
            'title': 'Pincodes in bookings and leads that aren\'t in the list',
            'detail': 'From the last 12 months.',
            'count': 1,
            'items': [
              {'kind': 'pincode', 'id': '', 'code': '673571', 'label': '673571 · Thamarassery', 'detail': '2 bookings · India Post: KOZHIKODE, KERALA', 'suggest': {'districtId': 'd1', 'districtName': 'Kozhikkode'}, 'path': {'districtId': 'd1'}},
            ],
          },
          {
            'key': 'pincode_other_district',
            'severity': 'medium',
            'title': 'Pincodes India Post puts in another district',
            'detail': 'Check each one.',
            'count': 1,
            'items': [
              {'kind': 'pincode', 'id': 'p676101', 'code': '676101', 'label': '676101 · Tirur', 'detail': 'Ours: Kozhikkode · India Post: MALAPPURAM', 'suggest': {'districtId': 'd2', 'districtName': 'Malappuram'}, 'path': {'districtId': 'd1'}},
            ],
          },
        ],
      });

  @override
  Future<List<GeoSearchHit>> search(String q) async {
    calls.add('search:$q');
    return [
      if (q == '673631')
        GeoSearchHit.fromJson({'kind': 'pincode', 'id': 'p2', 'code': '673631', 'title': '673631 · Feroke', 'subtitle': 'Kozhikkode › Kerala North › Kerala', 'path': {'districtId': 'd1'}, 'inList': true}),
      if (q == '673571')
        GeoSearchHit.fromJson({'kind': 'pincode', 'id': '', 'code': '673571', 'title': '673571 · Thamarassery', 'subtitle': 'Not in our list — India Post: KOZHIKODE, KERALA', 'inList': false, 'suggest': {'districtId': 'd1', 'districtName': 'Kozhikkode'}}),
    ];
  }

  @override
  Future<GeoPincodePage> pincodes({required String districtId, String q = '', String status = '', int page = 1, int limit = 50}) async {
    calls.add('pincodes:$districtId:$q:$status:$page');
    final all = [
      const GeoPincodeRow(id: 'p1', code: '673001', area: 'Kozhikode', offices: ['Kozhikode', 'Kozhikode Beach']),
      const GeoPincodeRow(id: 'p2', code: '673631', area: 'Feroke', offices: ['Feroke', 'Chungam']),
      const GeoPincodeRow(id: 'p3', code: '673101', area: 'Vadakara', status: 'inactive', offices: ['Vadakara']),
    ];
    final rows = q.isEmpty ? all : all.where((r) => r.code.startsWith(q) || r.offices.any((o) => o.toLowerCase().contains(q.toLowerCase()))).toList();
    return GeoPincodePage(items: rows, total: rows.length);
  }

  @override
  Future<int> movePincodes(List<String> ids, String districtId) async {
    calls.add('move:${ids.join(',')}:$districtId');
    return ids.length;
  }

  @override
  Future<int> setPincodeStatus(List<String> ids, String status) async {
    calls.add('status:${ids.join(',')}:$status');
    return ids.length;
  }

  @override
  Future<(int, int)> addPincodes(List<({String code, String districtId})> items) async {
    calls.add('add:${items.map((i) => '${i.code}>${i.districtId}').join(',')}');
    return (items.length, 0);
  }

  @override
  Future<void> deleteLevel(GeoLevel level, String id) async {
    calls.add('delete:${level.name}:$id');
    if (deleteError != null) throw deleteError!;
  }

  @override
  Future<void> saveLevel(GeoLevel level, {String? id, required String name, required String status, String parentId = ''}) async {
    calls.add('save:${level.name}:${id ?? ''}:$name:$status:$parentId');
  }
}

Future<_FakeGeo> _pump(WidgetTester t, {Size size = const Size(1400, 1800), _FakeGeo? fake}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final f = fake ?? _FakeGeo();
  await t.pumpWidget(ProviderScope(
    overrides: [geographyServiceProvider.overrideWithValue(f)],
    child: MaterialApp(theme: AppTheme.lightTheme, home: const GeographyScreen()),
  ));
  await t.pumpAndSettle();
  return f;
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('wide: the tree on the left, the overview with its numbers and things to fix on the right', (t) async {
    await _pump(t);
    expect(find.byKey(const Key('geo_tree_z1')), findsOneWidget);
    expect(find.byKey(const Key('geo_tree_d1')), findsOneWidget, reason: 'the tree opens all the way down');
    expect(find.byKey(const Key('geo_tree_d9')), findsOneWidget, reason: 'a district with no region is listed under Not placed');
    expect(find.text('NOT PLACED'), findsOneWidget);
    expect(find.byKey(const Key('geo_overview')), findsOneWidget);
    expect(find.text('300'), findsWidgets);
    expect(find.text('1 without a region'), findsOneWidget);
    expect(find.text('Things to fix (3)'), findsOneWidget);
    // a region with pincodes but no team is flagged in the tree
    expect(find.descendant(of: find.byKey(const Key('geo_tree_r2')), matching: find.byIcon(Icons.warning_amber_rounded)), findsOneWidget);
  });

  testWidgets('a district: its region\'s teams, who prefers it, and its pincodes with their post offices', (t) async {
    final f = await _pump(t);
    await _tap(t, find.byKey(const Key('geo_tree_d1')));
    expect(find.byKey(const Key('geo_node_title')), findsOneWidget);
    expect(find.text('Kozhikkode'), findsWidgets);
    expect(find.text('District in Kerala North · Kerala · South Zone'), findsOneWidget);
    expect(find.text('Team Irfana'), findsWidgets);
    expect(find.text('Prefer this district: Team Irfana'), findsOneWidget);
    expect(find.byKey(const Key('geo_pin_row_673631')), findsOneWidget);
    expect(find.text('Also covers: Chungam'), findsOneWidget);
    expect(find.text('Inactive'), findsOneWidget, reason: '673101 is inactive');
    expect(f.calls, contains('pincodes:d1:::1'));
  });

  testWidgets('select pincodes → move them to another district, or make them inactive', (t) async {
    final f = await _pump(t);
    await _tap(t, find.byKey(const Key('geo_tree_d1')));
    await _tap(t, find.byKey(const Key('geo_pin_check_673001')));
    await _tap(t, find.byKey(const Key('geo_pin_check_673631')));
    expect(find.text('2 selected'), findsOneWidget);
    await _tap(t, find.byKey(const Key('geo_bulk_move')));
    await _tap(t, find.byKey(const Key('geo_move_district')));
    await t.tap(find.text('Malappuram (Kerala North)').last);
    await t.pumpAndSettle();
    await _tap(t, find.byKey(const Key('geo_move_ok')));
    expect(f.calls, contains('move:p1,p2:d2'));
    expect(find.text('2 moved to Malappuram'), findsOneWidget);
    // the selection is cleared after a change
    expect(find.byKey(const Key('geo_bulk_bar')), findsNothing);
    await _tap(t, find.byKey(const Key('geo_pin_check_673001')));
    await _tap(t, find.byKey(const Key('geo_bulk_inactive')));
    expect(f.calls, contains('status:p1:inactive'));
  });

  testWidgets('search a pincode → its district opens with the pincode list searching it', (t) async {
    final f = await _pump(t);
    await t.enterText(find.byKey(const Key('geo_search')), '673631');
    await t.pump(const Duration(milliseconds: 400));
    await t.pumpAndSettle();
    expect(find.text('673631 · Feroke'), findsOneWidget);
    await _tap(t, find.byKey(const Key('geo_hit_673631')));
    expect(find.byKey(const Key('geo_node_title')), findsOneWidget);
    expect(f.calls, contains('pincodes:d1:673631::1'));
    expect(find.byKey(const Key('geo_pin_row_673631')), findsOneWidget);
    expect(find.byKey(const Key('geo_pin_row_673001')), findsNothing);
  });

  testWidgets('a pincode India Post knows but we don\'t: one tap adds it under India Post\'s district', (t) async {
    final f = await _pump(t);
    await t.enterText(find.byKey(const Key('geo_search')), '673571');
    await t.pump(const Duration(milliseconds: 400));
    await t.pumpAndSettle();
    expect(find.textContaining('Not in our list'), findsOneWidget);
    await _tap(t, find.byKey(const Key('geo_hit_add_673571')));
    expect(f.calls, contains('add:673571>d1'));
    expect(find.text('673571 added to Kozhikkode'), findsOneWidget);
  });

  testWidgets('things to fix: most serious first; add a missing pincode, move a wrongly-filed one, open a district', (t) async {
    final f = await _pump(t);
    await _tap(t, find.byKey(const Key('geo_nav_problems')));
    expect(find.byKey(const Key('geo_problems')), findsOneWidget);
    expect(find.text('Fix first'), findsOneWidget);
    await _tap(t, find.byKey(const Key('geo_fix_add_673571')));
    expect(f.calls, contains('add:673571>d1'));
    await _tap(t, find.byKey(const Key('geo_fix_move_676101')));
    expect(f.calls, contains('move:p676101:d2'));
    await _tap(t, find.byKey(const Key('geo_fix_open_d9')));
    expect(find.byKey(const Key('geo_node_title')), findsOneWidget);
    expect(find.text('No region, so no artist team'), findsOneWidget);
  });

  testWidgets('a region with no team says its bookings are never given out automatically', (t) async {
    await _pump(t);
    await _tap(t, find.byKey(const Key('geo_tree_r2')));
    expect(find.byKey(const Key('geo_no_team')), findsOneWidget);
    expect(find.text('No artist team works in Kerala South'), findsOneWidget);
    expect(find.text('Open Artist Management'), findsOneWidget);
    expect(find.byKey(const Key('geo_child_d3')), findsOneWidget);
  });

  testWidgets('delete a place still in use → the server\'s reason in full; nothing else changes', (t) async {
    final fake = _FakeGeo()
      ..deleteError = AppException(
        DioException(
          requestOptions: RequestOptions(path: '/districts/d1'),
          type: DioExceptionType.badResponse,
          response: Response(
            requestOptions: RequestOptions(path: '/districts/d1'),
            statusCode: 409,
            data: {'code': 'GEO_IN_USE', 'message': 'This district is still used by 90 pincodes and 25 bookings. Make it inactive instead, or move those first.'},
          ),
        ),
        action: 'delete the district',
      );
    await _pump(t, fake: fake);
    await _tap(t, find.byKey(const Key('geo_tree_d1')));
    await _tap(t, find.byKey(const Key('geo_delete')));
    await _tap(t, find.byKey(const Key('geo_confirm')));
    expect(fake.calls, contains('delete:district:d1'));
    expect(find.text('Kozhikkode can\'t be deleted'), findsOneWidget);
    expect(find.textContaining('still used by 90 pincodes and 25 bookings'), findsOneWidget);
  });

  testWidgets('add a region under a state: the parent is filled in', (t) async {
    final f = await _pump(t);
    await _tap(t, find.byKey(const Key('geo_tree_s1')));
    await _tap(t, find.byKey(const Key('geo_add_child')));
    await t.enterText(find.byKey(const Key('geo_level_name')), 'Kerala Central');
    await _tap(t, find.byKey(const Key('geo_level_save')));
    expect(f.calls, contains('save:region::Kerala Central:active:s1'));
  });

  testWidgets('the period switch reloads the numbers', (t) async {
    final f = await _pump(t);
    await _tap(t, find.text('All time'));
    expect(f.calls, contains('tree:all'));
  });

  testWidgets('phone: no tree — each level opens the next, the breadcrumb goes back', (t) async {
    await _pump(t, size: const Size(390, 1600));
    expect(find.byKey(const Key('geo_tree_z1')), findsNothing);
    await _tap(t, find.byKey(const Key('geo_child_z1')));
    await _tap(t, find.byKey(const Key('geo_child_s1')));
    await _tap(t, find.byKey(const Key('geo_child_r1')));
    await _tap(t, find.byKey(const Key('geo_child_d1')));
    expect(find.byKey(const Key('geo_pin_row_673631')), findsOneWidget);
    await _tap(t, find.byKey(const Key('geo_crumb_r1')));
    expect(find.byKey(const Key('geo_child_d2')), findsOneWidget);
    await _tap(t, find.byKey(const Key('geo_crumb_overview')));
    expect(find.byKey(const Key('geo_overview')), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
