import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/allocation/data/allocation_models.dart';
import 'package:nizan_crm/features/allocation/services/allocation_service.dart';
import 'package:nizan_crm/features/hr/leave/data/leave_models.dart';
import 'package:nizan_crm/features/hr/leave/presentation/widgets/leave_common.dart';
import 'package:nizan_crm/features/hr/leave/presentation/widgets/leave_pay_review.dart';
import 'package:nizan_crm/features/hr/leave/service/pay_review_service.dart';
import 'package:nizan_crm/features/hr/presentation/widgets/emergency_leave_hint.dart';
import 'package:nizan_crm/features/leave_cover/data/leave_cover.dart';
import 'package:nizan_crm/features/leave_cover/presentation/cover_screen.dart';
import 'package:nizan_crm/features/leave_cover/presentation/cover_widgets.dart';
import 'package:nizan_crm/features/leave_cover/services/leave_cover_service.dart';

// Emergency leave and leave cover in the app: the artist's "Can't come?" (form → what it takes her off → recorded), the head reporting
// one for an artist, the cover list (soonest first, urgent marked), "Find cover" (teams ranked, everyone else with how free she is, a
// yes before the swap, "assign anyway" on a clash), "Mark handled", the banner, and phone / desktop widths.

Finder _k(String key) => find.byKey(Key(key));

final _now = DateTime.utc(2026, 12, 7, 6); // 11:30 AM IST, Mon 7 Dec

Map<String, dynamic> _case(String id, {String day = '2026-12-07', bool urgent = true, bool emergency = true, String role = 'lead', List<String> otherDays = const [], String status = 'open', String outcome = '', String coverName = '', String clientPhone = '', String? clientToldAt, String clientToldByName = '', Map<String, dynamic>? fleet}) => {
      'id': id,
      'bookingId': 'b$id',
      'bookingNumber': 'BK-$id',
      'customerName': 'Client $id',
      'label': 'Bridal',
      'role': role,
      'employeeId': 'e1',
      'employeeName': 'Asha',
      'emergency': emergency,
      'leaveReason': 'Fever',
      'days': [
        {'day': day, 'start': '09:30', 'end': '11:30', 'half': 'morning', 'timeSet': true, 'place': 'Kozhikode'},
      ],
      'otherDays': otherDays,
      'firstDay': day,
      'status': status,
      'outcome': outcome,
      'coverName': coverName,
      'urgent': urgent,
      'clientPhone': clientPhone,
      'clientToldAt': ?clientToldAt,
      'clientToldByName': clientToldByName,
      'fleet': ?fleet,
    };

class _Fake extends LeaveCoverService {
  _Fake() : super(Dio());

  final previews = <Map<String, dynamic>>[];
  final raised = <Map<String, dynamic>>[];
  final assigned = <(String, String, bool)>[];
  final closed = <(String, String)>[];
  int mineCalls = 0;
  final opened = <(String, String)>[];
  final told = <String>[];
  final fleetCheckedIds = <String>[];
  final reportCalls = <(String, String)>[];
  Map<String, dynamic> fleetData = {'cases': [], 'counts': {'toCheck': 0, 'waiting': 0}};
  Map<String, dynamic> reportData = {
    'from': '2026-12-01',
    'to': '2026-12-31',
    'totals': {'artists': 2, 'leaves': 3, 'days': 5, 'lopDays': 1, 'payPending': 1, 'works': 4, 'covered': 3, 'handled': 0, 'missed': 1, 'open': 0, 'clientTold': 2, 'avgCoverMinutes': 95},
    'artists': [
      {'employeeId': 'e1', 'name': 'Asha', 'leaves': 2, 'days': 4, 'lopDays': 1, 'payPending': 0, 'works': 3, 'covered': 2, 'handled': 0, 'missed': 1, 'open': 0, 'clientTold': 2, 'avgCoverMinutes': 130},
      {'employeeId': 'e2', 'name': 'Bincy', 'leaves': 1, 'days': 1, 'lopDays': 0, 'payPending': 1, 'works': 1, 'covered': 1, 'handled': 0, 'missed': 0, 'open': 0, 'clientTold': 0, 'avgCoverMinutes': 25},
    ],
  };

  Map<String, dynamic> openList = {
    'cases': [
      _case('1', otherDays: ['2026-12-08']),
      _case('2', role: 'assistant'),
      _case('3', day: '2026-12-09', urgent: false, emergency: false),
    ],
    'counts': {'open': 3, 'urgent': 2},
    'canAssign': true,
  };
  Map<String, dynamic> doneList = {
    'cases': [_case('9', status: 'covered', outcome: 'covered', coverName: 'Nihala')],
    'counts': {'open': 3, 'urgent': 2},
    'canAssign': true,
  };
  CoverSummary sum = const CoverSummary(open: 3, urgent: 2, firstDay: '2026-12-07');
  bool summaryFails = false;
  List<MyCoverLeave> myLeaves = const [];
  List<Map<String, dynamic>> previewWorks = [
    {
      'bookingId': 'b1',
      'bookingNumber': 'BK-1',
      'customerName': 'Client 1',
      'label': 'Bridal',
      'role': 'lead',
      'days': [
        {'day': '2026-12-07', 'start': '09:30', 'end': '11:30'},
      ],
      'otherDays': ['2026-12-08'],
    },
  ];
  AllocationRefusal? refuseOnce;

  @override
  Future<EmergencyPreview> previewEmergency(Map<String, dynamic> body) async {
    previews.add(body);
    return EmergencyPreview.fromJson({'employee': {'name': body['employeeId'] == null ? 'Me' : 'Asha'}, 'fromDay': body['fromDate'], 'toDay': body['toDate'], 'works': previewWorks});
  }

  @override
  Future<String> raiseEmergency(Map<String, dynamic> body) async {
    raised.add(body);
    return 'Emergency leave recorded. 1 work passed to the Artist Head and CRM to find another artist.';
  }

  @override
  Future<CoverList> list({String status = 'open'}) async => CoverList.fromJson(status == 'done' ? doneList : openList);

  @override
  Future<CoverSummary> summary() async {
    if (summaryFails) throw Exception('403');
    return sum;
  }

  @override
  Future<List<MyCoverLeave>> mine() async {
    mineCalls++;
    return myLeaves;
  }

  @override
  Future<CoverCandidates> candidates(String caseId) async => CoverCandidates.fromJson({
        'case': _case(caseId),
        'work': {
          'label': 'Bridal',
          'days': [
            {'day': '2026-12-07', 'start': '09:30', 'end': '11:30'},
          ],
          'staff': [
            {'employeeId': 'e1', 'name': 'Asha', 'roleType': 'lead'},
            {'employeeId': 'a1', 'name': 'Ameena', 'roleType': 'assistant'},
          ],
        },
        'teams': caseId == '2'
            ? []
            : [
                {'employeeId': 't1', 'name': 'Nihala', 'teamName': 'Team Nihala', 'tier': 'continue', 'reason': 'Already in Kozhikode at 8 AM', 'recommended': true},
                {'employeeId': 't2', 'name': 'Fayiza', 'teamName': 'Team Fayiza', 'tier': 'blocked', 'reason': 'Already on #BK-77 9 AM–12 PM'},
              ],
        'people': [
          {'employeeId': 'p1', 'name': 'Rasna', 'artistRole': 'artist', 'status': 'free', 'phone': '9000000001'},
          {'employeeId': 'p2', 'name': 'Sana', 'artistRole': 'assistant', 'associate': true, 'status': 'clash', 'reason': 'Already on #BK-5 10:00 AM–12:00 PM'},
        ],
        'canAssign': true,
      });

  @override
  Future<CoverCase> assign(String caseId, String employeeId, {bool confirmConflicts = false}) async {
    assigned.add((caseId, employeeId, confirmConflicts));
    final r = refuseOnce;
    if (r != null) {
      refuseOnce = null;
      throw r;
    }
    const names = {'t1': 'Nihala', 't2': 'Fayiza', 'p1': 'Rasna', 'p2': 'Sana'};
    return CoverCase.fromJson(_case(caseId, status: 'covered', outcome: 'covered', coverName: names[employeeId] ?? 'X', clientPhone: '9810000001'));
  }

  @override
  Future<void> close(String caseId, String note) async => closed.add((caseId, note));

  @override
  Future<CoverCase> clientTold(String caseId) async {
    told.add(caseId);
    return CoverCase.fromJson(_case(caseId, status: 'covered', outcome: 'covered', coverName: 'Nihala', clientToldAt: '2026-12-07T06:00:00Z', clientToldByName: 'Sana'));
  }

  @override
  Future<CoverFleetList> fleet() async => CoverFleetList.fromJson(fleetData);

  @override
  Future<void> fleetChecked(String caseId) async => fleetCheckedIds.add(caseId);

  @override
  Future<CoverReport> report(String from, String to) async {
    reportCalls.add((from, to));
    return CoverReport.fromJson(from == '2026-12-01' ? reportData : {'from': from, 'to': to, 'totals': {}, 'artists': []});
  }
}

class _FakePay extends PayReviewService {
  _FakePay() : super(Dio());
  bool withLwp = true;
  final reviews = <(String, String, String?, String)>[];
  static const leave = {
    'id': 'l1',
    'employeeId': 'e1',
    'employeeName': 'Hiba',
    'fromDay': '2026-12-08',
    'toDay': '2026-12-10',
    'days': 3,
    'reason': 'Mother in hospital',
    'reportedByName': 'Hiba',
    'payReview': {'status': 'pending'},
    'works': 1,
    'covered': 1,
  };

  @override
  Future<PayReviewList> list({String status = 'pending'}) async => PayReviewList.fromJson({
        'leaves': status == 'pending' ? [leave] : [],
        'counts': {'pending': 1},
      });

  @override
  Future<PayOptions> options(String id) async => PayOptions.fromJson({
        'leave': leave,
        'workingDays': ['2026-12-08', '2026-12-09', '2026-12-10'],
        'unpaidType': withLwp ? {'id': 'tLWP', 'name': 'Loss of Pay'} : null,
        'types': [
          {'leaveTypeId': 'tCL', 'name': 'Casual Leave', 'code': 'CL', 'unlimited': false, 'available': 2, 'paidDays': 2, 'lopDays': 1},
          {'leaveTypeId': 'tSP', 'name': 'Special Leave', 'code': 'SP', 'unlimited': true, 'available': null, 'paidDays': 3, 'lopDays': 0},
        ],
      });

  @override
  Future<String> review(String id, {required String mode, String? leaveTypeId, String note = ''}) async {
    reviews.add((id, mode, leaveTypeId, note));
    return "Hiba's emergency leave (8 Dec – 10 Dec): 2 days Casual Leave, 1 day loss of pay (her Casual Leave balance covers 2 days).";
  }
}

class _FakeAlloc extends AllocationService {
  _FakeAlloc() : super(Dio());
  @override
  Future<List<TeamCandidate>> candidates() async => const [
        TeamCandidate(id: 'e1', name: 'Asha'),
        TeamCandidate(id: 'e2', name: 'Bushra', artistRole: 'assistant'),
      ];
}

Future<_Fake> _pump(WidgetTester t, Widget child, {_Fake? f, _FakePay? pay, Size size = const Size(1440, 1000)}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final fake = f ?? _Fake();
  await t.pumpWidget(ProviderScope(
    overrides: [
      leaveCoverServiceProvider.overrideWithValue(fake),
      allocationServiceProvider.overrideWithValue(_FakeAlloc()),
      payReviewServiceProvider.overrideWithValue(pay ?? _FakePay()),
      whatsAppOpenerProvider.overrideWithValue((phone, message) async => fake.opened.add((phone, message))),
    ],
    child: MaterialApp(theme: AppTheme.lightTheme, home: Scaffold(body: child)),
  ));
  await t.pumpAndSettle();
  return fake;
}

void main() {
  group('the artist: "Can\'t come? Emergency leave"', () {
    testWidgets('a reason is asked; Next shows what it takes her off; Report records it for today', (t) async {
      final f = await _pump(t, const EmergencyLeaveStrip());
      await t.tap(_k('emergency_leave_button'));
      await t.pumpAndSettle();
      expect(find.text("Can't come? Emergency leave"), findsWidgets);

      await t.tap(_k('emergency_next'));
      await t.pumpAndSettle();
      expect(find.text('Say briefly what happened.'), findsOneWidget);
      expect(f.previews, isEmpty);

      await t.enterText(_k('emergency_reason'), 'Fever since last night');
      await t.tap(_k('emergency_next'));
      await t.pumpAndSettle();
      expect(find.text('Check before you send'), findsOneWidget);
      expect(find.text('You are on emergency leave today.'), findsOneWidget);
      expect(_k('emergency_work'), findsOneWidget);
      expect(find.textContaining('#BK-1 · Client 1'), findsOneWidget);
      expect(find.textContaining('whoever covers takes that too'), findsOneWidget);

      await t.tap(_k('emergency_confirm'));
      await t.pumpAndSettle();
      final today = istDayIso(DateTime.now());
      expect(f.raised.single, {'fromDate': today, 'toDate': today, 'halfDay': 'none', 'reason': 'Fever since last night'});
      expect(f.raised.single.containsKey('employeeId'), isFalse);
      expect(find.textContaining('Emergency leave recorded'), findsOneWidget);
      expect(find.text('Check before you send'), findsNothing);
      expect(f.mineCalls, greaterThanOrEqualTo(2)); // her strip read again
    });

    testWidgets('tomorrow for 3 days: the dates sent; part of the day only for one day; Back returns to the form', (t) async {
      final f = await _pump(t, const EmergencyLeaveStrip());
      await t.tap(_k('emergency_leave_button'));
      await t.pumpAndSettle();
      expect(find.text('Morning'), findsOneWidget);
      await t.tap(_k('emergency_from_tomorrow'));
      await t.tap(_k('emergency_days'));
      await t.pumpAndSettle();
      await t.tap(find.text('3 days').last);
      await t.pumpAndSettle();
      expect(find.text('Morning'), findsNothing);
      await t.enterText(_k('emergency_reason'), 'Family emergency');
      await t.tap(_k('emergency_next'));
      await t.pumpAndSettle();
      final n = DateTime.now();
      expect(f.previews.single['fromDate'], istDayIso(n.add(const Duration(days: 1))));
      expect(f.previews.single['toDate'], istDayIso(n.add(const Duration(days: 3))));
      expect(find.textContaining('You are on emergency leave tomorrow to '), findsOneWidget);
      await t.tap(find.text('Back'));
      await t.pumpAndSettle();
      expect(_k('emergency_reason'), findsOneWidget);
      expect(f.raised, isEmpty);
    });

    testWidgets('no works on those days: said so', (t) async {
      final f = _Fake()..previewWorks = [];
      await _pump(t, const EmergencyLeaveStrip(), f: f);
      await t.tap(_k('emergency_leave_button'));
      await t.pumpAndSettle();
      await t.enterText(_k('emergency_reason'), 'Fever');
      await t.tap(_k('emergency_next'));
      await t.pumpAndSettle();
      expect(find.textContaining('You have no works on those days'), findsOneWidget);
    });

    testWidgets('her running leave: how her works stand', (t) async {
      final today = istDayIso(DateTime.now());
      final f = _Fake()
        ..myLeaves = [
          MyCoverLeave(id: 'l1', fromDay: today, toDay: today, open: 1, covered: 1),
        ];
      await _pump(t, const EmergencyLeaveStrip(), f: f);
      expect(_k('my_emergency_leave_l1'), findsOneWidget);
      expect(find.text('Emergency leave · Today'), findsOneWidget);
      expect(find.textContaining('1 of 2 works are with the Artist Head'), findsOneWidget);
    });
  });

  group('the cover list', () {
    testWidgets('soonest first, grouped by day; urgent and emergency marked; the package\'s other day warned', (t) async {
      await _pump(t, CoverScreen(now: _now));
      expect(find.text('Emergency cover'), findsOneWidget);
      expect(find.text('Needs cover (3)'), findsOneWidget);
      expect(find.textContaining('Today · Mon 7 Dec  ·  2 works'), findsOneWidget);
      expect(find.textContaining('Wed 9 Dec  ·  1 work'), findsOneWidget);
      expect(find.text('Urgent'), findsNWidgets(2));
      expect(find.text('Emergency leave'), findsNWidgets(2));
      expect(find.text('Leave'), findsOneWidget);
      expect(find.textContaining('also runs on Tue 8 Dec'), findsOneWidget);
      expect(_k('cover_report_emergency'), findsOneWidget);
      expect(_k('cover_find_1'), findsOneWidget);
    });

    testWidgets('Find cover: teams ranked (best fit first), everyone else with how free she is; a yes, then the swap', (t) async {
      final f = await _pump(t, CoverScreen(now: _now));
      await t.tap(_k('cover_find_1'));
      await t.pumpAndSettle();
      expect(find.text('Who covers #BK-1?'), findsOneWidget);
      expect(find.text('Best fit'), findsOneWidget);
      expect(find.text('Busy'), findsOneWidget);
      expect(find.text('Free'), findsOneWidget);
      expect(find.text('Clash'), findsOneWidget);
      expect(find.textContaining('Also on it: Ameena (assistant)'), findsOneWidget);
      expect(find.byTooltip('Call Rasna'), findsOneWidget);

      await t.enterText(_k('cover_search'), 'nih');
      await t.pumpAndSettle();
      expect(_k('cover_team_t2'), findsNothing);
      expect(_k('cover_person_p1'), findsNothing);

      await t.tap(find.descendant(of: _k('cover_team_t1'), matching: find.text('Choose')));
      await t.pumpAndSettle();
      expect(find.text('Put Nihala on #BK-1?'), findsOneWidget);
      await t.tap(_k('cover_pick_yes'));
      await t.pumpAndSettle();
      expect(f.assigned, [('1', 't1', false)]);
      expect(find.text('Who covers #BK-1?'), findsNothing);
      expect(find.text('Nihala covers #BK-1. Both are told.'), findsOneWidget);
    });

    testWidgets('a clash: "assign anyway?" — yes repeats with the confirmation', (t) async {
      final f = _Fake()..refuseOnce = const AllocationRefusal(code: 'ARTIST_CONFLICT', message: 'Sana has a clash', problems: ['Sana: Already on #BK-5 10:00 AM–12:00 PM']);
      await _pump(t, CoverScreen(now: _now), f: f);
      await t.tap(_k('cover_find_2'));
      await t.pumpAndSettle();
      expect(find.text('ARTISTS AND ASSISTANTS'), findsOneWidget);
      await t.tap(find.descendant(of: _k('cover_person_p2'), matching: find.text('Choose')));
      await t.pumpAndSettle();
      await t.tap(_k('cover_pick_yes'));
      await t.pumpAndSettle();
      expect(_k('artist_conflict_problem'), findsOneWidget);
      await t.tap(_k('artist_conflict_confirm'));
      await t.pumpAndSettle();
      expect(f.assigned, [('2', 'p2', false), ('2', 'p2', true)]);
      expect(find.text('Who covers #BK-2?'), findsNothing);
    });

    testWidgets('Mark handled: a note is needed; it is sent', (t) async {
      final f = await _pump(t, CoverScreen(now: _now));
      await t.tap(_k('cover_close_3'));
      await t.pumpAndSettle();
      await t.tap(_k('cover_close_save'));
      await t.pumpAndSettle();
      expect(find.text('Say how it was handled.'), findsOneWidget);
      expect(f.closed, isEmpty);
      await t.enterText(_k('cover_close_note'), 'Client moved the event');
      await t.tap(_k('cover_close_save'));
      await t.pumpAndSettle();
      expect(f.closed, [('3', 'Client moved the event')]);
    });

    testWidgets('Done: how each ended', (t) async {
      await _pump(t, CoverScreen(now: _now));
      await t.tap(_k('cover_tab_done'));
      await t.pumpAndSettle();
      expect(find.text('Covered by Nihala'), findsOneWidget);
      expect(_k('cover_find_9'), findsNothing);
    });

    testWidgets('leadership reads: no Find cover, no Report', (t) async {
      final f = _Fake()..openList = {...(_Fake().openList), 'canAssign': false};
      await _pump(t, CoverScreen(now: _now), f: f);
      expect(_k('cover_case_1'), findsOneWidget);
      expect(_k('cover_find_1'), findsNothing);
      expect(_k('cover_close_1'), findsNothing);
      expect(_k('cover_report_emergency'), findsNothing);
    });

    testWidgets('the head reports one for an artist: the artist is asked for, then sent', (t) async {
      final f = await _pump(t, CoverScreen(now: _now));
      await t.tap(_k('cover_report_emergency'));
      await t.pumpAndSettle();
      expect(find.text('Report an emergency leave'), findsOneWidget);
      await t.enterText(_k('emergency_reason'), 'Accident on the way');
      await t.tap(_k('emergency_next'));
      await t.pumpAndSettle();
      expect(find.text('Choose the artist.'), findsOneWidget);

      await t.tap(find.descendant(of: _k('emergency_artist'), matching: find.byType(TextField)));
      await t.pumpAndSettle();
      await t.tap(find.text('Bushra (assistant)').last);
      await t.pumpAndSettle();
      await t.tap(_k('emergency_next'));
      await t.pumpAndSettle();
      expect(f.previews.single['employeeId'], 'e2');
      expect(find.textContaining('Asha is on emergency leave'), findsOneWidget);
      await t.tap(_k('emergency_confirm'));
      await t.pumpAndSettle();
      expect(f.raised.single['employeeId'], 'e2');
    });

    testWidgets('nothing to cover: said so', (t) async {
      final f = _Fake()..openList = {'cases': [], 'counts': {'open': 0, 'urgent': 0}, 'canAssign': true};
      await _pump(t, CoverScreen(now: _now), f: f);
      expect(find.text('Nothing to cover'), findsOneWidget);
    });
  });

  group('the banner', () {
    Future<void> pumpRouted(WidgetTester t, _Fake f) async {
      t.view.physicalSize = const Size(1200, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final router = GoRouter(routes: [
        GoRoute(path: '/', builder: (_, _) => const Scaffold(body: CoverBanner())),
        GoRoute(path: '/booking/cover', builder: (_, _) => const Scaffold(body: Text('cover page'))),
      ]);
      await t.pumpWidget(ProviderScope(
        overrides: [leaveCoverServiceProvider.overrideWithValue(f)],
        child: MaterialApp.router(theme: AppTheme.lightTheme, routerConfig: router),
      ));
      await t.pumpAndSettle();
    }

    testWidgets('works waiting: the count and how soon; it opens Emergency cover', (t) async {
      await pumpRouted(t, _Fake());
      expect(_k('cover_banner'), findsOneWidget);
      expect(find.text('3 works need another artist'), findsOneWidget);
      expect(find.textContaining('2 of them today or tomorrow'), findsOneWidget);
      await t.tap(find.text('Find cover'));
      await t.pumpAndSettle();
      expect(find.text('cover page'), findsOneWidget);
    });

    testWidgets('none waiting, or a login that may not see them: nothing', (t) async {
      await pumpRouted(t, _Fake()..sum = const CoverSummary());
      expect(_k('cover_banner'), findsNothing);
      await pumpRouted(t, _Fake()..summaryFails = true);
      expect(_k('cover_banner'), findsNothing);
    });
  });

  testWidgets('HR\'s leave list: an emergency leave is tagged "Emergency"', (t) async {
    await _pump(t, Row(children: [
      LeaveSourceTag(LeaveRequest.fromJson({'_id': 'l1', 'employeeId': 'e1', 'emergency': true, 'reportedByName': 'Head'})),
      LeaveSourceTag(LeaveRequest.fromJson({'_id': 'l2', 'employeeId': 'e1'})),
    ]));
    expect(find.text('Emergency'), findsOneWidget);
    expect(find.text('CRM'), findsOneWidget);
    expect(find.byTooltip('Emergency leave — approved at once. Review the pay. Reported by Head.'), findsOneWidget);
  });


  group('Phase 2: telling the client, fleet, the report', () {
    testWidgets('a covered work: Tell the client opens WhatsApp with a ready message (never the reason) and records it', (t) async {
      final f = _Fake()..doneList = {
          'cases': [_case('9', status: 'covered', outcome: 'covered', coverName: 'Nihala', clientPhone: '9810000001')],
          'counts': {'open': 0, 'urgent': 0},
          'canAssign': true,
        };
      await _pump(t, CoverScreen(now: _now), f: f);
      await t.tap(_k('cover_tab_done'));
      await t.pumpAndSettle();
      await t.tap(_k('cover_tell_9'));
      await t.pumpAndSettle();
      expect(find.text('Tell Client 9'), findsOneWidget);
      final text = t.widget<TextField>(_k('tell_client_text')).controller!.text;
      expect(text, contains('Nihala will be your artist'));
      expect(text, contains('#BK-9'));
      expect(text, isNot(contains('Fever')));
      expect(text, isNot(contains('leave')));
      await t.tap(_k('tell_client_send'));
      await t.pumpAndSettle();
      expect(f.opened.single.$1, '9810000001');
      expect(f.opened.single.$2, text);
      expect(f.told, ['9']);
      expect(find.text('WhatsApp opened — marked "client told".'), findsOneWidget);
    });

    testWidgets('told already: who told; no phone on the booking: the button is off; leadership only reads', (t) async {
      final f = _Fake()..doneList = {
          'cases': [
            _case('9', status: 'covered', outcome: 'covered', coverName: 'Nihala', clientPhone: '981', clientToldAt: '2026-12-07T06:00:00Z', clientToldByName: 'Sana'),
            _case('8', status: 'covered', outcome: 'covered', coverName: 'Rasna'),
          ],
          'counts': {'open': 0, 'urgent': 0},
          'canAssign': true,
        };
      await _pump(t, CoverScreen(now: _now), f: f);
      await t.tap(_k('cover_tab_done'));
      await t.pumpAndSettle();
      expect(find.textContaining('Client told by Sana'), findsOneWidget);
      expect(find.text('Message again'), findsOneWidget);
      expect(t.widget<OutlinedButton>(_k('cover_tell_8')).onPressed, isNull);

      final ro = _Fake()..doneList = {...f.doneList, 'canAssign': false};
      await _pump(t, CoverScreen(now: _now), f: ro);
      await t.tap(_k('cover_tab_done'));
      await t.pumpAndSettle();
      expect(_k('cover_tell_9'), findsNothing);
      expect(find.text('Client not told yet'), findsOneWidget);
    });

    testWidgets('after a pick: the snack offers "Tell the client"', (t) async {
      final f = await _pump(t, CoverScreen(now: _now));
      await t.tap(_k('cover_find_1'));
      await t.pumpAndSettle();
      await t.tap(find.descendant(of: _k('cover_team_t1'), matching: find.text('Choose')));
      await t.pumpAndSettle();
      await t.tap(_k('cover_pick_yes'));
      await t.pumpAndSettle();
      expect(find.text('Nihala covers #BK-1. Both are told.'), findsOneWidget);
      await t.tap(find.text('Tell the client'));
      await t.pumpAndSettle();
      expect(_k('tell_client_text'), findsOneWidget);
      await t.tap(_k('tell_client_send'));
      await t.pumpAndSettle();
      expect(f.told, ['1']);
    });

    testWidgets('a work with a driver / vehicle: the trip line says where fleet stands', (t) async {
      final f = _Fake()..openList = {
          'cases': [
            _case('1', fleet: {'involved': true, 'driverName': 'Rafeek', 'vehicle': 'KL 11 AB 1234 · Innova'}),
          ],
          'counts': {'open': 1, 'urgent': 1},
          'canAssign': true,
        };
      await _pump(t, CoverScreen(now: _now), f: f);
      expect(find.text('Trip: Rafeek · KL 11 AB 1234 · Innova — fleet is told'), findsOneWidget);
      expect(find.text('Trip: Rafeek'), findsNothing);
    });

    testWidgets('Report: totals and a row per artist for the month; the arrows move the month', (t) async {
      final f = await _pump(t, CoverScreen(now: _now));
      await t.tap(_k('cover_tab_report'));
      await t.pumpAndSettle();
      expect(f.reportCalls.first, ('2026-12-01', '2026-12-31'));
      expect(find.text('December 2026'), findsOneWidget);
      expect(find.descendant(of: _k('cover_report_total_leaves'), matching: find.text('3')), findsOneWidget);
      expect(find.descendant(of: _k('cover_report_total_leaves'), matching: find.text('2 artists')), findsOneWidget);
      expect(find.descendant(of: _k('cover_report_total_time'), matching: find.text('1 h 35 min')), findsOneWidget);
      expect(_k('cover_report_row_e1'), findsOneWidget);
      expect(find.descendant(of: _k('cover_report_row_e2'), matching: find.text('Pay to review')), findsOneWidget);
      await t.tap(_k('cover_report_prev'));
      await t.pumpAndSettle();
      expect(f.reportCalls.last, ('2026-11-01', '2026-11-30'));
      expect(find.text('No emergency leave in November 2026.'), findsOneWidget);
    });

    testWidgets('fleet: the banner counts the trips; the sheet marks one checked', (t) async {
      final f = _Fake()..fleetData = {
          'cases': [
            _case('f1', status: 'covered', outcome: 'covered', coverName: 'Rasna', fleet: {'involved': true, 'driverName': 'Rafeek', 'vehicle': 'KL 11'}),
            _case('f2', fleet: {'involved': true, 'driverName': 'Basheer'}),
          ],
          'counts': {'toCheck': 1, 'waiting': 1},
        };
      await _pump(t, const FleetRecheckBanner(), f: f);
      expect(find.text('1 trip to re-check — the artist changed · 1 waiting — the artist is on leave, a new one is being found'), findsOneWidget);
      await t.tap(find.text('See trips'));
      await t.pumpAndSettle();
      expect(find.textContaining('Rasna replaces Asha (main artist) — pick up Rasna, not Asha.'), findsOneWidget);
      expect(find.textContaining("Asha (main artist) is on leave — don't pick her up."), findsOneWidget);
      expect(_k('fleet_checked_f2'), findsNothing);
      await t.tap(_k('fleet_checked_f1'));
      await t.pumpAndSettle();
      expect(f.fleetCheckedIds, ['f1']);
      await t.tap(find.byTooltip('Close'));
      await t.pumpAndSettle();

      final none = _Fake();
      await _pump(t, const FleetRecheckBanner(), f: none);
      expect(_k('fleet_recheck_banner'), findsNothing);
    });
  });

  group('Phase 2: HR pay review', () {
    test('a reviewed emergency leave says how it was paid; the split-off part is marked and keeps its own note', () {
      final parent = LeaveRequest.fromJson({
        '_id': 'p1', 'employeeId': 'e1', 'status': 'approved', 'emergency': true,
        'decisionNote': 'Emergency leave — approved at once; HR to review the pay',
        'payReview': {'status': 'done', 'paidDays': 1, 'lopDays': 1, 'paidTypeName': 'Casual Leave'},
      });
      expect(parent.splitPart, isFalse);
      expect(leaveNoteOf(parent), 'Emergency leave — pay reviewed: 1 day Casual Leave, 1 day loss of pay');
      expect(leaveNoteOf(parent), isNot(contains('HR to review')));
      final child = LeaveRequest.fromJson({'_id': 'c1', 'employeeId': 'e1', 'status': 'approved', 'splitOf': 'p1', 'decisionNote': 'Loss of pay part'});
      expect(child.splitPart, isTrue);
      expect(leaveNoteOf(child), 'Loss of pay part');
      final waiting = LeaveRequest.fromJson({'_id': 'w1', 'employeeId': 'e1', 'status': 'approved', 'decisionNote': 'x', 'payReview': {'status': 'pending'}});
      expect(leaveNoteOf(waiting), 'x');
    });

    testWidgets('the strip lists what waits; the dialog shows what each type pays; the choice is sent', (t) async {
      final pay = _FakePay();
      await _pump(t, ListView(children: const [PayReviewStrip()]), pay: pay);
      expect(find.text('1 emergency leave to review for pay'), findsOneWidget);
      expect(find.text('Hiba · 8 Dec – 10 Dec · 3 days'), findsOneWidget);
      expect(find.textContaining('1 of 1 work covered'), findsOneWidget);
      await t.tap(_k('pay_review_open_l1'));
      await t.pumpAndSettle();
      expect(find.text('2 left → 2 days paid, 1 day loss of pay'), findsOneWidget);
      expect(find.text('No limit — all 3 days paid'), findsOneWidget);
      expect(find.text('All 3 days unpaid (Loss of Pay)'), findsOneWidget);
      await t.tap(_k('pay_review_save'));
      await t.pumpAndSettle();
      expect(find.text('Choose how it is paid.'), findsOneWidget);
      await t.tap(_k('pay_option_tCL'));
      await t.enterText(_k('pay_review_note'), 'Balance first');
      await t.tap(_k('pay_review_save'));
      await t.pumpAndSettle();
      expect(pay.reviews, [('l1', 'balance', 'tCL', 'Balance first')]);
      expect(find.textContaining('2 days Casual Leave, 1 day loss of pay'), findsOneWidget);
    });

    testWidgets('no unpaid (LWP) type: loss of pay is off, and so is a type that would leave days unpaid', (t) async {
      final pay = _FakePay()..withLwp = false;
      await _pump(t, ListView(children: const [PayReviewStrip()]), pay: pay);
      await t.tap(_k('pay_review_open_l1'));
      await t.pumpAndSettle();
      expect(find.textContaining('There is no unpaid (LWP) leave type'), findsOneWidget);
      expect(t.widget<RadioListTile<String>>(_k('pay_option_lop')).enabled, isFalse);
      expect(t.widget<RadioListTile<String>>(_k('pay_option_tCL')).enabled, isFalse);
      expect(t.widget<RadioListTile<String>>(_k('pay_option_tSP')).enabled, isTrue);
      await t.tap(_k('pay_option_tSP'));
      await t.tap(_k('pay_review_save'));
      await t.pumpAndSettle();
      expect(pay.reviews.single.$3, 'tSP');
    });

    testWidgets('the leave list tag: reviewed, and the split-off loss-of-pay part', (t) async {
      await _pump(t, Row(children: [
        LeaveSourceTag(LeaveRequest.fromJson({'_id': 'l1', 'employeeId': 'e1', 'emergency': true, 'payReview': {'status': 'done', 'paidDays': 2, 'lopDays': 1, 'paidTypeName': 'Casual Leave'}})),
        LeaveSourceTag(LeaveRequest.fromJson({'_id': 'l2', 'employeeId': 'e1', 'emergency': true, 'splitOf': 'l1'})),
      ]));
      expect(find.byTooltip('Emergency leave — pay reviewed: 2 days Casual Leave, 1 day loss of pay.'), findsOneWidget);
      expect(find.byTooltip("The loss-of-pay part of an emergency leave (split off by HR's pay review)."), findsOneWidget);
    });

    testWidgets('the 5-Pillar hint: her emergency leave that month — nothing when she had none', (t) async {
      t.view.physicalSize = const Size(800, 600);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(ProviderScope(
        overrides: [
          emergencyHintProvider.overrideWith((ref, k) async => k.employeeId == 'e1'
              ? EmergencyHint.fromJson({'leaves': 1, 'days': 3, 'lopDays': 1, 'works': 2, 'covered': 1, 'missed': 1})
              : const EmergencyHint()),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(body: Column(children: [EmergencyLeaveHint(employeeId: 'e1', year: 2026, month: 12), EmergencyLeaveHint(employeeId: 'e2', year: 2026, month: 12)])),
        ),
      ));
      await t.pumpAndSettle();
      expect(find.text('Emergency leave in December 2026'), findsOneWidget);
      expect(find.text('1 emergency leave, 3 days (1 day loss of pay) · 2 works hit: 1 covered, 1 missed'), findsOneWidget);
      expect(_k('eval_emergency_hint'), findsOneWidget);
    });
  });

  group('fits', () {
    for (final size in const [Size(1440, 1000), Size(390, 844)]) {
      testWidgets('the report, the fleet sheet and the pay review at ${size.width.toInt()} wide', (t) async {
        final f = _Fake()..fleetData = {
            'cases': [_case('f1', status: 'covered', outcome: 'covered', coverName: 'Rasna', fleet: {'involved': true, 'driverName': 'Rafeek', 'vehicle': 'KL 11 AB 1234 · Innova'})],
            'counts': {'toCheck': 1, 'waiting': 0},
          };
        await _pump(t, CoverScreen(now: _now), f: f, size: size);
        await t.tap(_k('cover_tab_report'));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        expect(_k('cover_report_row_e1'), findsOneWidget);
        await _pump(t, const FleetRecheckBanner(), f: f, size: size);
        await t.tap(find.text('See trips'));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        expect(_k('fleet_checked_f1'), findsOneWidget);
        await t.tap(find.byTooltip('Close'));
        await t.pumpAndSettle();
        await _pump(t, ListView(children: const [PayReviewStrip()]), size: size);
        expect(t.takeException(), isNull);
        await t.tap(_k('pay_review_open_l1'));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        expect(_k('pay_review_save'), findsOneWidget);
      });

      testWidgets('the list, the picker and the dialog at ${size.width.toInt()} wide', (t) async {
        await _pump(t, CoverScreen(now: _now), size: size);
        expect(t.takeException(), isNull);
        await t.tap(_k('cover_find_1'));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        await t.tap(find.byTooltip('Close'));
        await t.pumpAndSettle();
        await t.tap(_k('cover_report_emergency'));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        expect(_k('emergency_artist'), findsOneWidget);
      });
    }
  });
}
