import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nizan_crm/core/auth/access_control.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/routing/app_router.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/crm_report/data/crm_report_models.dart';
import 'package:nizan_crm/features/crm_report/presentation/crm_report_screen.dart';
import 'package:nizan_crm/features/crm_report/services/crm_report_service.dart';

// The CRM Weekly & Monthly Report (the CRM Head's dashboard since 2026-12-14): the report's KPI cards and fourteen sections as the
// server works them out, whether it was checked and how much was added by hand, the period switch and export, the weekly form (counts
// are the register rows — never typed since 2026-12-21; "Add missing row"; Auto totals; save → submit → approve / reopen) and the
// registers (Add row only where rows can be typed; a row added by hand says why; on a row from the records only the CRM's columns).

final _now = DateTime(2026, 12, 14, 11);

Map<String, dynamic> _figures({String kind = 'month'}) => {
  'period': kind == 'month'
      ? {'kind': 'month', 'from': '2026-11-01', 'to': '2026-11-30', 'month': '2026-11', 'label': 'November 2026', 'fileTag': 'Nov_2026'}
      : {'kind': 'week', 'from': '2026-12-14', 'to': '2026-12-20', 'label': 'Week 51 · 14 Dec – 20 Dec 2026', 'fileTag': 'Week51_2026'},
  'clients': {
    'total': 132,
    'new': 40,
    'followUp': 70,
    'support': 22,
    'weekly': [
      {'label': 'Wk 45', 'count': 30},
      {'label': 'Wk 46', 'count': 36},
      {'label': 'Wk 47', 'count': 34},
      {'label': 'Wk 48', 'count': 32},
    ],
  },
  'works': {
    'completed': {'nizan': 18, 'team': 24, 'total': 42},
    'booked': {'nizan': 21, 'team': 30, 'total': 51},
    'startingMessages': {'nizan': 21, 'team': 28, 'total': 49},
  },
  'trials': {
    'booked': 16,
    'completed': 14,
    'upcoming': 1,
    'postponed': 1,
    'cancelled': 0,
    'complaints': 2,
    'complaintsResolved': 2,
    'complaintList': [
      {'bride': 'Anu', 'complaint': 'Lip shade', 'resolved': true},
      {'bride': 'Bina', 'complaint': 'Hairstyle change', 'resolved': true},
    ],
  },
  'verification': {'sent': 50, 'filled': 38, 'pending': 12, 'pct': 76},
  'reviews': {
    'count': 29,
    'average': 4.6,
    'distribution': [
      {'stars': 5, 'count': 21},
      {'stars': 4, 'count': 5},
      {'stars': 3, 'count': 1},
      {'stars': 2, 'count': 1},
      {'stars': 1, 'count': 1},
    ],
    'negative': 3,
    'byMember': [
      {
        'member': 'Ammu',
        'count': 2,
        'comments': ['Late arrival', 'Lip shade'],
      },
      {
        'member': 'Hiba',
        'count': 1,
        'comments': ['Hairstyle'],
      },
    ],
  },
  'photos': {
    'due': 42,
    'received': 31,
    'pending': 11,
    'reasons': [
      {'label': 'Awaiting reply', 'count': 5},
      {'label': 'Travelling', 'count': 3},
      {'label': 'Privacy / not willing', 'count': 2},
      {'label': 'Waiting for album', 'count': 1},
    ],
  },
  'outsource': {
    'total': 6,
    'whole': 2,
    'partial': 4,
    'byArtist': [
      {'label': 'Rina', 'count': 4},
    ],
  },
  'shoots': {
    'count': 11,
    'list': [
      for (var i = 1; i <= 11; i++)
        {'date': '2026-11-${(i + 2).toString().padLeft(2, '0')}', 'type': 'Bridal shoot', 'client': 'Client $i'},
    ],
  },
  'leave': {
    'applied': 5,
    'sanctioned': 3,
    'rejected': 1,
    'pending': 1,
    'list': [
      {'name': 'Asha', 'from': '2026-11-12', 'to': '2026-11-13', 'decision': 'Sanctioned'},
    ],
  },
  'changes': {
    'cancelled': 3,
    'postponed': 5,
    'reasons': [
      {'label': 'Date change', 'count': 3},
      {'label': 'Family function', 'count': 2},
    ],
  },
  'staff': {
    'allocatedUpTo': '2026-12-20',
    'daysAhead': 6,
    'gapDay': '2026-12-21',
    'gapWorks': 2,
    'reportDate': '2026-12-14',
    'moreNeeded': 3,
    'requests': [
      {'role': 'Makeup artist', 'count': 2, 'reason': 'Wedding season'},
      {'role': 'Hair stylist', 'count': 1, 'reason': 'Draping on weekends'},
    ],
  },
  'remarks': [
    {'label': 'Wk 48 (2026-11-23)', 'text': 'A strong month for reviews.'},
  ],
};

Map<String, dynamic> _dash({String kind = 'month', bool canEdit = true, bool hand = false}) => {
  'figures': {
    ..._figures(kind: kind),
    if (hand) ...{
      'sources': {
        'clientsTotal': {'erp': 120, 'hand': 12},
        'reviewsReceived': {'erp': 29, 'hand': 0},
        'cancelled': {'erp': 2, 'hand': 1},
        'postponed': {'erp': 5, 'hand': 0},
      },
      'byHand': {
        'total': 13,
        'people': ['Asha', 'Sana'],
        'registers': [
          {
            'key': 'support',
            'title': 'Customer support',
            'count': 12,
            'people': ['Asha'],
          },
          {
            'key': 'changes',
            'title': 'Cancelled & postponed works',
            'count': 1,
            'people': ['Sana'],
          },
        ],
      },
    },
  },
  'weeks': const [],
  if (hand) ...{
    'check': {'level': 'waiting', 'line': '2 of 5 weeks approved · 1 waiting for approval · 2 still draft'},
    'changes': [
      {
        'week': 'Week 46 · 09 Nov – 15 Nov 2026',
        'monday': '2026-11-09',
        'status': 'approved',
        'items': [
          {'key': 'reviewsReceived', 'label': 'Reviews received', 'was': 6, 'now': 7},
        ],
      },
    ],
  },
  'monthRemark': 'Earlier remark',
  'viewer': 'head',
  'canEdit': canEdit,
  'canApprove': true,
  'isManagement': false,
};

const _countKeys = [
  'newClients',
  'followUpClients',
  'supportClients',
  'trialsBooked',
  'trialsCompleted',
  'trialsPostponed',
  'trialsCancelled',
  'trialComplaints', //
  'formsSent', 'formsFilled', 'reviewsReceived', 'negativeComments', 'completedNizan', 'completedTeam', 'bookedNizan', 'bookedTeam', //
  'sentNizan', 'sentTeam', 'photosDue', 'photosSent', 'outsourceWhole', 'outsourcePartial', 'shoots', 'cancelled', 'postponed',
];

Map<String, dynamic> _week({
  String status = 'draft',
  bool canApprove = false,
  List<String> missing = const ['Verification forms: give a reason for the 2 forms not filled.'],
  bool hand = false,
}) {
  final records = {for (final (i, k) in _countKeys.indexed) k: i % 4 + 1};
  final draft = status == 'draft';
  return {
    'week': {'from': '2026-12-07', 'to': '2026-12-13', 'label': 'Week 50 · 07 Dec – 13 Dec 2026'},
    'status': status,
    'preparedBy': draft ? '' : 'Sana',
    'reviewedBy': status == 'approved' ? 'Head' : '',
    'figures': _figures(),
    'records': records,
    'effective': records,
    'typed': {
      'overrides': <String, dynamic>{},
      'notes': {'remarks': 'Busy week'},
      'mainPendingReason': '',
      'staffAllocatedUpTo': '',
    },
    'auto': {
      'trialsBookedMonth': 6,
      'monthLabel': 'December 2026',
      'latestFormSentOn': '2026-12-10',
      'averageRating': 4.5,
      'leaveApplied': 2,
      'staffAllocatedUpTo': '2026-12-20',
      'mainPendingReason': 'Travelling',
    },
    'lists': {
      'negativeReviews': [
        {
          'id': '',
          'refId': 'r1',
          'auto': true,
          'day': '2026-12-09',
          'cells': {'client': 'Diya', 'stars': 2, 'member': 'Ammu', 'action': 'Called her back'},
        },
      ],
      'outsource': const [],
      'shoots': const [],
      'leave': [
        {
          'id': '',
          'refId': 'l1',
          'auto': true,
          'day': '2026-12-08',
          'cells': {'appliedBy': 'Asha', 'from': '2026-12-15', 'to': '2026-12-16', 'decision': 'Pending'},
        },
      ],
      'changes': [
        {
          'id': '',
          'refId': 'b9',
          'auto': true,
          'day': '2026-12-10',
          'cells': {'client': 'Fathima', 'type': 'Postponed', 'originalDate': '2026-12-12', 'newDate': '', 'dateNotFixed': true},
        },
      ],
      'staff': const [],
    },
    'missing': draft ? missing : const [],
    'check': {
      'level': switch (status) {
        'approved' => 'approved',
        'submitted' => 'waiting',
        _ => 'draft',
      },
      'line': switch (status) {
        'approved' => 'Approved by Head on 15 Dec 2026',
        'submitted' => 'Handed in by Sana on 14 Dec 2026 — waiting for the CRM Head\'s approval',
        _ => 'Draft — not handed in or checked yet',
      },
    },
    if (hand) ...{
      'sources': {
        'newClients': {'erp': 0, 'hand': 1},
        'followUpClients': {'erp': 2, 'hand': 0},
      },
      'legacy': [
        {'key': 'newClients', 'label': 'New clients', 'typed': 9, 'records': 1},
      ],
    },
    if (!draft && hand)
      'changed': [
        {'key': 'reviewsReceived', 'label': 'Reviews received', 'was': 3, 'now': 4},
      ],
    'history': const [],
    'canEdit': draft,
    'canSubmit': draft,
    'canApprove': canApprove,
    'canReopen': !draft,
  };
}

Map<String, dynamic> _col(
  String key,
  String label,
  String type, {
  bool crm = false,
  bool required = false,
  List<String> options = const [],
  bool management = false,
}) => {'key': key, 'label': label, 'type': type, 'crm': crm, 'required': required, 'options': options, 'management': management};

final _specs = <String, Map<String, dynamic>>{
  'support': {
    'key': 'support',
    'title': 'Customer support',
    'typed': true,
    'autoOnly': false,
    'columns': [
      _col('date', 'Date', 'date', crm: true, required: true),
      _col('client', 'Client', 'text', crm: true, required: true),
      _col('type', 'Type', 'select', crm: true, required: true, options: ['New enquiry', 'Follow-up', 'Support']),
    ],
  },
  'verification': {
    'key': 'verification',
    'title': 'Verification forms',
    'typed': true,
    'autoOnly': false,
    'columns': [
      _col('client', 'Client', 'text', crm: true, required: true),
      _col('sentOn', 'Form sent date', 'date', crm: true, required: true),
      _col('filled', 'Filled?', 'bool', crm: true),
      _col('filledOn', 'Filled date', 'date', crm: true),
      _col('sentBy', 'Sent by', 'text', crm: true),
      _col('pendingReason', 'Pending reason', 'text', crm: true),
    ],
  },
  'bookings': {
    'key': 'bookings',
    'title': 'Bookings, completions and starting messages',
    'typed': false,
    'autoOnly': true,
    'columns': [
      _col('workDate', 'Work date', 'date'),
      _col('bride', 'Bride', 'text'),
      _col('owner', 'Owner (Nizan / Team)', 'select', crm: true, options: ['Nizan', 'Team N']),
      _col('bookedOn', 'Booked on', 'date'),
      _col('startMsgOn', 'Starting message sent', 'date', crm: true),
      _col('workStatus', 'Work status', 'text'),
    ],
  },
};

/// The rows added by hand to customer support (`?source=hand`): one also in the ERP.
final _handSupport = <Map<String, dynamic>>[
  {
    'id': 'h1',
    'refId': '',
    'auto': false,
    'day': '2026-11-05',
    'cells': {'date': '2026-11-05', 'client': 'Gopika', 'type': 'New enquiry'},
    'by': 'Asha',
    'addedBy': 'Asha',
    'reason': 'Called on the office phone',
    'locked': false,
  },
  {
    'id': 'h2',
    'refId': '',
    'auto': false,
    'day': '2026-11-06',
    'cells': {'date': '2026-11-06', 'client': 'Diya', 'type': 'Follow-up'},
    'by': 'Asha',
    'addedBy': 'Asha',
    'reason': 'Typed before the chat came in',
    'dupOf': 'conv-diya',
    'locked': false,
  },
];

Map<String, dynamic> _register(String key, {String source = ''}) {
  final spec =
      _specs[key] ??
      {
        'key': key,
        'title': 'Register $key',
        'typed': false,
        'autoOnly': true,
        'columns': [_col('date', 'Date', 'date')],
      };
  final rows = switch (key) {
    'support' => [
      if (source != 'hand')
        {
          'id': '',
          'refId': 'conv-diya',
          'auto': true,
          'day': '2026-11-06',
          'cells': {'date': '2026-11-06', 'client': 'Diya', 'type': 'Follow-up'},
          'locked': false,
        },
      if (source != 'erp') ..._handSupport,
    ],
    'verification' => [
      {
        'id': 'v1',
        'refId': '',
        'auto': false,
        'day': '2026-12-02',
        'cells': {'client': 'Liya', 'sentOn': '2026-12-02', 'filled': false, 'pendingReason': 'Travelling'},
        'by': 'Sana',
        'locked': false,
      },
    ],
    'bookings' => [
      {
        'id': '',
        'refId': 'b1',
        'auto': true,
        'day': '2026-12-05',
        'cells': {
          'workDate': '2026-12-05',
          'bride': 'Meera',
          'owner': 'Team N',
          'bookedOn': '2026-11-20',
          'startMsgOn': '',
          'workStatus': 'Completed',
        },
        'link': {'bookingNumber': 'BK-101'},
        'locked': false,
      },
      {
        'id': '',
        'refId': 'b2',
        'auto': true,
        'day': '2026-11-28',
        'cells': {
          'workDate': '2026-11-28',
          'bride': 'Noor',
          'owner': 'Nizan',
          'bookedOn': '2026-11-01',
          'startMsgOn': '2026-11-02',
          'workStatus': 'Completed',
        },
        'link': {'bookingNumber': 'BK-77'},
        'locked': true,
      },
    ],
    _ => const <Map<String, dynamic>>[],
  };
  return {
    'register': spec,
    'rows': rows,
    'total': rows.length,
    'page': 1,
    'pages': 1,
    'canEdit': true,
    'canAdd': spec['typed'] == true,
    'isManagement': false,
  };
}

class _Fake extends CrmReportService {
  _Fake({this.weekJson, this.hand = false}) : super(Dio());
  Map<String, dynamic>? weekJson;
  final bool hand;
  final dashboards = <CrmPeriod>[];
  final queries = <RegisterQuery>[];
  final reasons = <String>[];
  final calls = <String>[];
  final saves = <Map<String, dynamic>>[];
  final added = <(String, Map<String, dynamic>)>[];
  final notes = <(String, String, Map<String, dynamic>)>[];
  final exports = <String>[];
  String? remark;

  @override
  Future<CrmReportDashboard> dashboard(CrmPeriod p) async {
    dashboards.add(p);
    return CrmReportDashboard.fromJson(_dash(kind: p.kind == 'week' ? 'week' : 'month', hand: hand));
  }

  @override
  Future<RegisterPage> register(RegisterQuery q) async {
    queries.add(q);
    return RegisterPage.fromJson(_register(q.key, source: q.source));
  }

  @override
  Future<void> addRow(String key, Map<String, dynamic> cells, {String reason = ''}) async {
    added.add((key, cells));
    reasons.add(reason);
  }

  @override
  Future<void> saveNote(String key, String refId, Map<String, dynamic> cells) async => notes.add((key, refId, cells));

  @override
  Future<CrmWeekView> week(String day) async {
    calls.add('week $day');
    return CrmWeekView(weekJson ?? _week());
  }

  @override
  Future<CrmWeekView> saveWeek(String day, Map<String, dynamic> typed) async {
    calls.add('save $day');
    saves.add(typed);
    return CrmWeekView(weekJson ?? _week());
  }

  @override
  Future<CrmWeekView> weekAction(String day, String action, {String note = ''}) async {
    calls.add('$action $day');
    return CrmWeekView(_week(status: action == 'submit' ? 'submitted' : 'approved'));
  }

  @override
  Future<void> saveMonthRemark(String month, String remark) async {
    calls.add('remark $month');
    this.remark = remark;
  }

  @override
  Future<(String, List<int>)> export(CrmPeriod p, String format) async {
    exports.add('${p.kind} $format');
    return ('CRM_Report_Nov_2026.$format', <int>[1, 2, 3]);
  }

  @override
  Future<(String, List<int>)> exportWeek(String day, String format) async {
    calls.add('download $day $format');
    return ('CRM_Weekly_Report_Week50_2026.$format', <int>[1, 2, 3]);
  }
}

Future<void> _pump(WidgetTester t, _Fake svc, {int tab = 0, double width = 1440, String week = ''}) async {
  t.view.physicalSize = Size(width, 2400);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => CrmReportScreen(initialTab: tab, initialWeek: week, now: _now),
      ),
      GoRoute(
        path: '/crm/cases',
        builder: (_, _) => const Scaffold(body: Text('CASES')),
      ),
    ],
  );
  await t.pumpWidget(
    ProviderScope(
      overrides: [crmReportServiceProvider.overrideWithValue(svc)],
      child: MaterialApp.router(theme: AppTheme.lightTheme, routerConfig: router),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _scrollTo(WidgetTester t, Finder f) async {
  await t.scrollUntilVisible(
    f,
    300,
    scrollable: find.descendant(of: find.byKey(const Key('crm_report_scroll')), matching: find.byType(Scrollable)).first,
  );
  await t.pumpAndSettle();
}

void main() {
  group('the period', () {
    test('a week is asked by its Monday and steps by seven days', () {
      final w = CrmPeriod.week(DateTime(2026, 12, 17));
      expect(w.toQuery(), {'period': 'week', 'week': '2026-12-14'});
      expect(w.step(-1).toQuery()['week'], '2026-12-07');
      expect(w.weekDay, '2026-12-14');
    });
    test('a month steps across the year; a custom range steps by its own length', () {
      expect(CrmPeriod.month(DateTime(2026, 12, 3)).step(1).toQuery(), {'period': 'month', 'month': '2027-01'});
      final c = CrmPeriod.custom(DateTime(2026, 12, 1), DateTime(2026, 12, 10));
      expect(c.step(1).toQuery(), {'period': 'custom', 'from': '2026-12-11', 'to': '2026-12-20'});
      expect(c == CrmPeriod.custom(DateTime(2026, 12, 1), DateTime(2026, 12, 10)), isTrue);
    });
  });

  group('who opens it', () {
    AuthSession s(String role) =>
        AuthSession(token: 't', userId: 'u', name: role, email: '$role@x', role: role, permissions: const ['clients', 'bookings']);
    test('the report is the CRM Head\'s dashboard; the weekly form and registers are the whole CRM team\'s', () {
      expect(isRouteAllowed('/crm/dashboard', Access.of(s('crm_manager'))), isTrue);
      expect(isRouteAllowed('/crm/dashboard', Access.of(s('admin'))), isTrue);
      expect(isRouteAllowed('/crm/dashboard', Access.of(s('crm'))), isFalse);
      expect(isRouteAllowed('/crm/weekly', Access.of(s('crm'))), isTrue);
      expect(isRouteAllowed('/crm/weekly', Access.of(s('artist'))), isFalse);
      expect(landingRouteFor(Access.of(s('crm_manager'))), '/crm/dashboard');
    });
  });

  group('the report', () {
    testWidgets('the header, the six KPI cards and every numbered section, as the server worked them out', (t) async {
      final svc = _Fake();
      await _pump(t, svc);
      expect(svc.dashboards.single.toQuery(), {'period': 'month', 'month': '2026-12'});
      expect(find.text('CRM Weekly & Monthly Report'), findsOneWidget);
      expect(find.text('Team N Makeovers · November 2026'), findsOneWidget);
      // the KPI cards
      expect(find.descendant(of: find.byKey(const Key('kpi_clients')), matching: find.text('132')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('kpi_clients')), matching: find.text('in November')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('kpi_completed')), matching: find.text('Nizan 18 · Team 24')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('kpi_booked')), matching: find.text('51')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('kpi_messages')), matching: find.text('49')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('kpi_trials')), matching: find.text('14/16')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('kpi_trials')), matching: find.text('Complaints: 2')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('kpi_rating')), matching: find.text('4.6')), findsOneWidget);
      // the sections
      for (final k in [
        'clients',
        'nizan_team',
        'trials',
        'verification',
        'reviews',
        'photos',
        'outsource',
        'shoots',
        'leave',
        'changes',
        'staff',
        'remarks',
      ]) {
        await _scrollTo(t, find.byKey(Key('crm_report_$k')));
        expect(find.byKey(Key('crm_report_$k')), findsOneWidget, reason: k);
      }
      expect(find.text('Wk 45'), findsOneWidget);
      expect(find.text('Trial complaints: 2'), findsOneWidget);
      expect(find.text('Lip shade, Hairstyle change. All resolved.'), findsOneWidget);
      expect(find.text('76%'), findsOneWidget);
      expect(find.text('Showing 4 of 11. Full list in the shoot register.'), findsOneWidget);
      expect(find.text('More staff required: 3'), findsOneWidget);
      expect(find.text('20 Dec 2026'), findsOneWidget);
      expect(find.text('2 works on 21 Dec still need staff.'), findsOneWidget);
      expect(find.text('Main reasons: date change, family function.'), findsOneWidget);
      expect(find.text('A strong month for reviews.'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    for (final w in [360.0, 390.0, 820.0, 1100.0]) {
      testWidgets('${w.toInt()} wide: every tab lays out with no overflow', (t) async {
        final svc = _Fake();
        await _pump(t, svc, width: w);
        await _scrollTo(t, find.byKey(const Key('crm_report_remarks')));
        for (final tab in [1, 2]) {
          await t.drag(find.byKey(const Key('crm_report_scroll')), const Offset(0, 6000));
          await t.pumpAndSettle();
          await t.tap(find.byKey(Key('crm_report_tab_$tab')));
          await t.pumpAndSettle();
        }
        await _scrollTo(t, find.byKey(const Key('crm_register_staff')));
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('Week asks for this week; the arrows step back and on', (t) async {
      final svc = _Fake();
      await _pump(t, svc);
      await t.tap(find.byKey(const Key('crm_report_kind_week')));
      await t.pumpAndSettle();
      expect(svc.dashboards.last.toQuery(), {'period': 'week', 'week': '2026-12-14'});
      await t.tap(find.byKey(const Key('crm_report_prev')));
      await t.pumpAndSettle();
      expect(svc.dashboards.last.toQuery(), {'period': 'week', 'week': '2026-12-07'});
    });

    testWidgets('Export → PDF downloads the period on screen', (t) async {
      final svc = _Fake();
      await _pump(t, svc);
      await t.tap(find.byKey(const Key('crm_report_export')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('crm_report_export_pdf')));
      // (the file is then handed to the platform's save / share, which a widget test cannot finish)
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(svc.exports, ['month pdf']);
    });

    testWidgets('the month\'s remark is typed on the report (a month only)', (t) async {
      final svc = _Fake();
      await _pump(t, svc);
      await _scrollTo(t, find.byKey(const Key('crm_report_edit_month_remark')));
      await t.tap(find.byKey(const Key('crm_report_edit_month_remark')));
      await t.pumpAndSettle();
      expect(find.text('Earlier remark'), findsOneWidget);
      await t.enterText(find.byKey(const Key('crm_month_remark_field')), 'Hire two artists before January.');
      await t.tap(find.byKey(const Key('crm_month_remark_save')));
      await t.pumpAndSettle();
      expect(svc.calls, contains('remark 2026-12'));
      expect(svc.remark, 'Hire two artists before January.');
    });

    testWidgets('whether it was checked; how much was added by hand, by whom; a week that changed after approval', (t) async {
      final svc = _Fake(hand: true);
      await _pump(t, svc);
      expect(find.text('2 of 5 weeks approved · 1 waiting for approval · 2 still draft'), findsOneWidget);
      expect(
        find.text(
          'Added by hand this period: 13 rows — Customer support 12 (Asha); Cancelled & postponed works 1 (Sana). Everything else is '
          'from the ERP.',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Week 46 · 09 Nov – 15 Nov 2026 changed after it was approved: Reviews received 6 → 7.'),
        findsOneWidget,
      );
      expect(find.descendant(of: find.byKey(const Key('kpi_clients')), matching: find.text('in November · 12 by hand')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('kpi_rating')), matching: find.text('29 reviews')), findsOneWidget);
      // the section's split; a tap lists the rows added by hand, who added each and why
      expect(find.text('ERP 120 · by hand 12'), findsOneWidget);
      expect(find.byKey(const Key('crm_report_src_reviews')), findsNothing, reason: 'none added by hand');
      await t.tap(find.byKey(const Key('crm_report_src_support')));
      await t.pumpAndSettle();
      final q = svc.queries.last;
      expect((q.key, q.source), ('support', 'hand'));
      expect(q.period.toQuery(), {'period': 'custom', 'from': '2026-11-01', 'to': '2026-11-30'});
      expect(find.text('Added by hand · Customer support'), findsOneWidget);
      expect(find.text('Added by Asha — Called on the office phone'), findsOneWidget);
      expect(find.text('Added by Asha — Typed before the chat came in — also in the ERP — counted once'), findsOneWidget);
      // 10 & 11 adds cancelled and postponed
      await t.tapAt(const Offset(10, 10));
      await t.pumpAndSettle();
      await _scrollTo(t, find.byKey(const Key('crm_report_src_changes')));
      expect(find.text('ERP 7 · by hand 1'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('a server from before the split: no status card, no split marks', (t) async {
      await _pump(t, _Fake());
      expect(find.byKey(const Key('crm_report_check')), findsNothing);
      expect(find.textContaining('by hand'), findsNothing);
    });

    testWidgets('the other CRM screens are a menu away', (t) async {
      await _pump(t, _Fake());
      await t.tap(find.byKey(const Key('crm_report_more')));
      await t.pumpAndSettle();
      await t.tap(find.text('CRM cases'));
      await t.pumpAndSettle();
      expect(find.text('CASES'), findsOneWidget);
    });
  });

  group('the weekly form', () {
    testWidgets('opens on last week: thirteen sections, what stops it being handed in, the Auto figures', (t) async {
      final svc = _Fake();
      await _pump(t, svc, tab: 1);
      expect(svc.calls.first, 'week 2026-12-07');
      expect(find.text('07 Dec 2026'), findsOneWidget);
      expect(find.byKey(const Key('crm_week_missing')), findsOneWidget);
      expect(find.text('• Verification forms: give a reason for the 2 forms not filled.'), findsOneWidget);
      for (var n = 1; n <= 13; n++) {
        await _scrollTo(t, find.byKey(Key('crm_week_section_$n')));
      }
      // a postponed work with no date yet reads "Not fixed"
      expect(find.text('Not fixed'), findsOneWidget);
    });

    testWidgets('a count is the register rows, not typed: under it the rows added by hand, and a number typed before (not counted)', (
      t,
    ) async {
      final svc = _Fake(weekJson: _week(hand: true));
      await _pump(t, svc, tab: 1);
      expect(find.text('Draft — not handed in or checked yet'), findsOneWidget);
      expect(find.byKey(const Key('crm_week_rows_rule')), findsOneWidget);
      // nothing to type a number into
      expect(find.descendant(of: find.byKey(const Key('crm_week_newClients')), matching: find.byType(TextField)), findsNothing);
      // records: newClients 1, followUpClients 2, supportClients 3 → total 6
      expect(find.descendant(of: find.byKey(const Key('crm_week_newClients')), matching: find.text('1')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('crm_week_auto_clients')), matching: find.text('6')), findsOneWidget);
      expect(find.text('ERP 0 · added by hand 1'), findsOneWidget);
      expect(find.byKey(const Key('crm_week_src_followUpClients')), findsNothing, reason: 'nothing added by hand there');
      expect(find.text('Typed earlier: 9 · not counted'), findsOneWidget);
      expect(find.byKey(const Key('crm_week_legacy')), findsOneWidget);
      await _scrollTo(t, find.byKey(const Key('crm_week_note_remarks')));
      await t.enterText(find.byKey(const Key('crm_week_note_remarks')), 'Two artists short on Sunday');
      await _scrollTo(t, find.byKey(const Key('crm_week_save')));
      await t.tap(find.byKey(const Key('crm_week_save')));
      await t.pumpAndSettle();
      final typed = svc.saves.single;
      expect(typed.containsKey('overrides'), isFalse, reason: 'counts are never sent');
      expect((typed['notes'] as Map)['remarks'], 'Two artists short on Sunday');
    });

    testWidgets('Add missing row: the row and why the ERP missed it go to its register (the counts follow from it)', (t) async {
      final svc = _Fake();
      await _pump(t, svc, tab: 1);
      await t.tap(find.byKey(const Key('crm_week_add_support')));
      await t.pumpAndSettle();
      expect(find.text('Add row · Customer support'), findsOneWidget);
      expect(svc.queries.last.key, 'support');
      expect(svc.queries.last.period.toQuery(), {'period': 'week', 'week': '2026-12-07'});
      await t.enterText(find.byKey(const Key('crm_row_field_client')), 'Gopika');
      await t.tap(find.byKey(const Key('crm_row_field_type')));
      await t.pumpAndSettle();
      await t.tap(find.text('New enquiry').last);
      await t.pumpAndSettle();
      // no reason → not added
      await t.tap(find.byKey(const Key('crm_row_save')));
      await t.pumpAndSettle();
      expect(svc.added, isEmpty);
      expect(find.text('Say why it is not in the ERP.'), findsOneWidget);
      await t.enterText(find.byKey(const Key('crm_row_reason')), 'Called on the office phone');
      await t.tap(find.byKey(const Key('crm_row_save')));
      await t.pumpAndSettle();
      final (key, cells) = svc.added.single;
      expect((key, cells['client'], cells['type']), ('support', 'Gopika', 'New enquiry'));
      expect(svc.reasons.single, 'Called on the office phone');
      // sections only the ERP fills say where a missing one is put right
      await _scrollTo(t, find.byKey(const Key('crm_week_erp_trials')));
      await _scrollTo(t, find.byKey(const Key('crm_week_erp_bookings')));
      expect(find.byKey(const Key('crm_week_add_trials')), findsNothing);
      expect(find.byKey(const Key('crm_week_add_bookings')), findsNothing);
    });

    testWidgets('Add missing row keeps what is typed: the draft is saved before the week reloads', (t) async {
      final svc = _Fake();
      await _pump(t, svc, tab: 1);
      await _scrollTo(t, find.byKey(const Key('crm_week_note_formsPendingReason')));
      await t.enterText(find.byKey(const Key('crm_week_note_formsPendingReason')), 'Brides travelling after the wedding');
      await _scrollTo(t, find.byKey(const Key('crm_week_add_support')));
      await t.tap(find.byKey(const Key('crm_week_add_support')));
      await t.pumpAndSettle();
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(svc.saves, isEmpty, reason: 'nothing added: nothing saved');
      await t.tap(find.byKey(const Key('crm_week_add_support')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('crm_row_field_client')), 'Gopika');
      await t.tap(find.byKey(const Key('crm_row_field_type')));
      await t.pumpAndSettle();
      await t.tap(find.text('New enquiry').last);
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('crm_row_reason')), 'Called on the office phone');
      await t.tap(find.byKey(const Key('crm_row_save')));
      await t.pumpAndSettle();
      expect(svc.added.single.$1, 'support');
      expect((svc.saves.single['notes'] as Map)['formsPendingReason'], 'Brides travelling after the wedding');
    });

    testWidgets('Submit saves, then hands the week in', (t) async {
      final svc = _Fake();
      await _pump(t, svc, tab: 1);
      await _scrollTo(t, find.byKey(const Key('crm_week_submit')));
      await t.tap(find.byKey(const Key('crm_week_submit')));
      await t.pumpAndSettle();
      expect(svc.calls.where((c) => !c.startsWith('week')).toList(), ['save 2026-12-07', 'submit 2026-12-07']);
    });

    testWidgets('a week handed in: nothing to type, the head approves or reopens', (t) async {
      final svc = _Fake(weekJson: _week(status: 'submitted', canApprove: true));
      await _pump(t, svc, tab: 1);
      expect(find.text('Submitted · waiting for approval'), findsOneWidget);
      expect(find.text('Sana'), findsOneWidget);
      expect(find.text('Handed in by Sana on 14 Dec 2026 — waiting for the CRM Head\'s approval'), findsOneWidget);
      expect(find.byKey(const Key('crm_week_add_support')), findsNothing, reason: 'nothing is added to a week handed in');
      await _scrollTo(t, find.byKey(const Key('crm_week_approve')));
      expect(find.byKey(const Key('crm_week_save')), findsNothing);
      expect(find.byKey(const Key('crm_week_submit')), findsNothing);
      expect(find.byKey(const Key('crm_week_reopen')), findsOneWidget);
      await t.tap(find.byKey(const Key('crm_week_approve')));
      await t.pumpAndSettle();
      expect(svc.calls, contains('approve 2026-12-07'));
    });

    testWidgets('Download: a draft is saved first (what is on the screen), then the week\'s file', (t) async {
      final svc = _Fake();
      await _pump(t, svc, tab: 1);
      await t.tap(find.byKey(const Key('crm_week_download')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('crm_week_download_pdf')), findsOneWidget);
      await t.tap(find.byKey(const Key('crm_week_download_xlsx')));
      // (the file is then handed to the platform's save / share, which a widget test cannot finish)
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(svc.calls.where((c) => !c.startsWith('week')).toList(), ['save 2026-12-07', 'download 2026-12-07 xlsx']);
    });

    testWidgets('a week handed in, then changed in the ERP: the form keeps what was handed in and lists what changed', (t) async {
      final svc = _Fake(weekJson: _week(status: 'approved', hand: true));
      await _pump(t, svc, tab: 1);
      expect(find.text('Approved by Head on 15 Dec 2026'), findsOneWidget);
      expect(find.byKey(const Key('crm_week_changed')), findsOneWidget);
      expect(find.text('Changed since it was approved'), findsOneWidget);
      expect(find.text('Reviews received: 3 → 4'), findsOneWidget);
      expect(find.byKey(const Key('crm_week_legacy')), findsNothing, reason: 'the note is for a draft');
    });

    for (final w in [360.0, 800.0, 1100.0, 1440.0]) {
      testWidgets('${w.toInt()} wide: a week handed in (the long status) lays out with no overflow', (t) async {
        await _pump(
          t,
          _Fake(weekJson: _week(status: 'submitted', canApprove: true)),
          tab: 1,
          width: w,
        );
        expect(t.takeException(), isNull);
        expect(find.byKey(const Key('crm_week_download')), findsOneWidget);
      });
    }

    testWidgets('Download of a week handed in: nothing to save, just the file', (t) async {
      final svc = _Fake(weekJson: _week(status: 'submitted', canApprove: true));
      await _pump(t, svc, tab: 1);
      await t.tap(find.byKey(const Key('crm_week_download')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('crm_week_download_pdf')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(svc.calls.where((c) => !c.startsWith('week')).toList(), ['download 2026-12-07 pdf']);
    });

    testWidgets('the week\'s dates open a calendar: any day picked opens its week (Monday to Sunday)', (t) async {
      final svc = _Fake();
      await _pump(t, svc, tab: 1);
      await t.tap(find.byKey(const Key('crm_week_pick_from')));
      await t.pumpAndSettle();
      expect(find.text('Pick a day'), findsOneWidget);
      await t.tap(find.text('24')); // Thursday 24 Dec 2026
      await t.tap(find.text('Open week'));
      await t.pumpAndSettle();
      expect(svc.calls.last, 'week 2026-12-21');
      // the end date opens the calendar too; cancelling keeps the week
      await t.tap(find.byKey(const Key('crm_week_pick_to')));
      await t.pumpAndSettle();
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(svc.calls.where((c) => c.startsWith('week')).length, 2);
    });

    testWidgets('a link to a week (/crm/weekly?week=) opens that week', (t) async {
      final svc = _Fake();
      await _pump(t, svc, tab: 1, week: '2026-11-25');
      expect(svc.calls.first, 'week 2026-11-25');
    });
  });

  group('the registers', () {
    testWidgets('Add row only where rows are typed; the row is saved with what was typed', (t) async {
      final svc = _Fake();
      await _pump(t, svc, tab: 2);
      expect(find.byKey(const Key('crm_register_add_verification')), findsOneWidget);
      await _scrollTo(t, find.byKey(const Key('crm_register_bookings')));
      expect(find.byKey(const Key('crm_register_add_bookings')), findsNothing, reason: 'bookings come from the ERP');
      await _scrollTo(t, find.byKey(const Key('crm_register_add_verification')));
      await t.tap(find.byKey(const Key('crm_register_add_verification')));
      await t.pumpAndSettle();
      expect(find.text('Add row · Verification forms'), findsOneWidget);
      await t.enterText(find.byKey(const Key('crm_row_field_client')), 'Riya');
      await t.tap(find.byKey(const Key('crm_row_field_sentOn')));
      await t.pumpAndSettle();
      await t.tap(find.text('OK'));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('crm_row_field_pendingReason')), 'Awaiting reply');
      await t.tap(find.byKey(const Key('crm_row_save')));
      await t.pumpAndSettle();
      final (key, cells) = svc.added.single;
      expect(key, 'verification');
      expect(cells['client'], 'Riya');
      expect(cells['pendingReason'], 'Awaiting reply');
      expect(cells['sentOn'], matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
    });

    testWidgets('a row from the records: only the CRM\'s columns are typed (Nizan or Team N), saved as a note on the booking', (t) async {
      final svc = _Fake();
      await _pump(t, svc, tab: 2);
      await _scrollTo(t, find.byKey(const Key('crm_register_row_bookings_b1')));
      expect(find.text('Yes, 02 Nov'), findsOneWidget, reason: 'a starting message reads "Yes, <date>"');
      await t.tap(find.byKey(const Key('crm_register_row_bookings_b1')));
      await t.pumpAndSettle();
      expect(find.textContaining('This row comes from the records (BK-101)'), findsOneWidget);
      expect(find.byKey(const Key('crm_row_field_bride')), findsNothing, reason: 'the bride comes from the booking');
      await t.tap(find.byKey(const Key('crm_row_field_owner')));
      await t.pumpAndSettle();
      await t.tap(find.text('Nizan').last);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('crm_row_save')));
      await t.pumpAndSettle();
      final (key, refId, cells) = svc.notes.single;
      expect((key, refId), ('bookings', 'b1'));
      expect(cells['owner'], 'Nizan');
      expect(cells.containsKey('bride'), isFalse);
    });

    testWidgets('a row added by hand shows who added it and why; one the ERP also has is marked (counted once)', (t) async {
      final svc = _Fake();
      await _pump(t, svc, tab: 2);
      await _scrollTo(t, find.byKey(const Key('crm_register_row_support_h2')));
      expect(find.byTooltip('Also in the ERP — counted once'), findsOneWidget);
      expect(find.byTooltip('Added by hand by Asha — Called on the office phone'), findsOneWidget);
      await t.tap(find.byKey(const Key('crm_register_row_support_h2')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('crm_row_dup_note')), findsOneWidget);
      expect(find.text('Added by hand by Asha.'), findsOneWidget);
      expect(t.widget<TextField>(find.byKey(const Key('crm_row_reason'))).controller!.text, 'Typed before the chat came in');
    });

    testWidgets('a row added to a register only the CRM fills asks no reason', (t) async {
      final svc = _Fake();
      await _pump(t, svc, tab: 2);
      await _scrollTo(t, find.byKey(const Key('crm_register_add_verification')));
      await t.tap(find.byKey(const Key('crm_register_add_verification')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('crm_row_reason')), findsNothing);
    });

    testWidgets('a row of an approved week is locked', (t) async {
      final svc = _Fake();
      await _pump(t, svc, tab: 2);
      await _scrollTo(t, find.byKey(const Key('crm_register_row_bookings_b2')));
      await t.tap(find.byKey(const Key('crm_register_row_bookings_b2')));
      await t.pumpAndSettle();
      expect(find.textContaining('approved and locked'), findsOneWidget);
      expect(find.byKey(const Key('crm_row_save')), findsNothing);
      expect(find.text('Close'), findsOneWidget);
    });
  });
}
