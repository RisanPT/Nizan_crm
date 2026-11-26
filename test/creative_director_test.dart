import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/auth/access_control.dart';
import 'package:nizan_crm/core/auth/app_role.dart';
import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/models/crm_user.dart';
import 'package:nizan_crm/core/models/employee.dart';
import 'package:nizan_crm/core/routing/app_router.dart' show isRouteAllowed;
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/marketing/data/creative_models.dart';
import 'package:nizan_crm/features/marketing/data/marketing_eod_models.dart';
import 'package:nizan_crm/features/marketing/data/team_models.dart';
import 'package:nizan_crm/features/marketing/presentation/creative/creative_director_screen.dart';
import 'package:nizan_crm/features/marketing/services/creative_service.dart';
import 'package:nizan_crm/features/marketing/services/team_service.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/presentation/screens/settings_screen.dart';
import 'package:nizan_crm/services/district_service.dart';
import 'package:nizan_crm/services/employee_service.dart';
import 'package:nizan_crm/services/pincode_service.dart';
import 'package:nizan_crm/services/region_service.dart';
import 'package:nizan_crm/services/role_service.dart';
import 'package:nizan_crm/services/state_service.dart';
import 'package:nizan_crm/services/user_service.dart';
import 'package:nizan_crm/services/zone_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

// The Creative Director ("Also Creative Director" on a login): who sees the dashboard and the creative screens, and the dashboard itself.

Access _a(String role, {bool cd = false}) => Access(AppRole.fromString(role), const {}, creativeDirector: cd, roleKey: role);

Map<String, dynamic> _kpi(num? v, {int? change, List<num> spark = const [1, 2, 3]}) => {'value': v, 'change': change, 'spark': spark};

Map<String, dynamic> _overview({bool canManage = true, int approvals = 2}) => {
  'from': '2026-11-23',
  'to': '2026-11-29',
  'today': '2026-11-25',
  'canManage': canManage,
  'kpis': {
    'activeProjects': _kpi(18, change: 20),
    'concepts': _kpi(14, change: 16),
    'approved': _kpi(36, change: 18),
    'published': _kpi(48, change: 25),
    'reach': _kpi(1280000, change: 19),
    'engagementRate': _kpi(3.42, change: 21),
  },
  'workflow': [
    for (final (i, k) in [
      'brief',
      'research',
      'concept',
      'planning',
      'pre_production',
      'production',
      'post_production',
      'review',
      'publish',
      'performance',
      'strategy',
    ].indexed)
      {
        'key': k,
        'label': 'Stage $k',
        'points': ['one', 'two', 'three', 'four'],
        'count': i.isEven ? 2 : 0,
        'period': k == 'research',
        'parts': [
          {'label': 'shoots', 'count': i.isEven ? 2 : 0},
        ],
      },
  ],
  'projects': [
    {
      'id': 'p1',
      'title': 'Bridal Campaign 2026',
      'brand': 'main',
      'category': 'Campaign',
      'status': 'pre_production',
      'statusLabel': 'Pre-production',
      'stage': 'Pre-production',
      'progress': 60,
      'shootDate': '2026-11-27',
      'dueDate': '2026-11-30',
      'coverUrl': '',
      'delayed': false,
    },
    {
      'id': 'p2',
      'title': 'Brand Film – Nizan Story',
      'brand': 'main',
      'category': 'Video',
      'status': 'post_production',
      'statusLabel': 'Post-production',
      'stage': 'Post-production',
      'progress': 80,
      'shootDate': '2026-11-20',
      'dueDate': '2026-11-24',
      'coverUrl': '',
      'delayed': true,
    },
  ],
  'calendar': {
    'from': '2026-11-23',
    'to': '2026-11-29',
    'days': [
      for (var i = 0; i < 7; i++)
        {
          'day': '2026-11-${23 + i}',
          'items': [
            if (i == 2) ...[
              {'id': 'c1', 'title': 'Makeover reel', 'platform': 'instagram', 'contentType': 'reel', 'status': 'scheduled', 'time': '10:00'},
              {'id': 'c2', 'title': 'Client story', 'platform': 'youtube', 'contentType': 'story', 'status': 'planned', 'time': ''},
            ],
          ],
        },
    ],
  },
  'performance': {
    'totals': {'reach': 1280000, 'engagements': 86400, 'views': 3450000, 'saves': 24600},
    'change': {'reach': 18, 'engagements': 22, 'views': 17, 'saves': 19},
    'trend': [
      for (var i = 0; i < 7; i++) {'day': '2026-11-${23 + i}', 'reach': 1000 * (i + 1), 'engagements': 90 * i, 'views': 2000, 'saves': 10},
    ],
  },
  'top': [
    {
      'id': 't1',
      'title': 'Bridal Look – Reels',
      'platform': 'instagram',
      'contentType': 'reel',
      'thumbUrl': '',
      'permalink': '',
      'reach': 128000,
      'engagements': 12400,
      'er': 9.6,
    },
  ],
  'tasks': {
    'total': 2,
    'overdue': 1,
    'items': [
      {
        'id': 'k1',
        'title': 'Concept ideation for Summer Campaign',
        'assignee': 'Fidha',
        'assigneeId': 'm1',
        'status': 'in_progress',
        'priority': 'high',
        'dueDate': '2026-11-20',
        'overdue': true,
      },
      {
        'id': 'k2',
        'title': 'Approve edit – Bridal Teaser Reel',
        'assignee': 'Risan',
        'assigneeId': 'm2',
        'status': 'pending',
        'priority': 'medium',
        'dueDate': '2026-11-28',
        'overdue': false,
      },
    ],
  },
  'approvals': {
    'total': approvals,
    'items': [
      if (approvals > 0) {'type': 'asset', 'id': 'a1', 'title': 'Summer Collection Reel', 'sub': 'Bridal Campaign 2026', 'thumbUrl': '', 'waitingDays': 3},
      if (approvals > 1) {'type': 'post', 'id': 'po1', 'title': 'Makeover Transformation', 'sub': 'Instagram · reel', 'thumbUrl': '', 'waitingDays': 0},
    ],
  },
  'month': {
    'month': '2026-11',
    'projectsCompleted': {'value': 12, 'change': 33},
    'contentPublished': {'value': 48, 'change': 25},
    'avgApprovalHours': {'value': 18, 'change': -12},
  },
};

class _FakeCreative extends CreativeService {
  _FakeCreative(this.json) : super(Dio());
  Map<String, dynamic> json;
  int loads = 0;
  final decisions = <String>[];
  final created = <Map<String, Object?>>[];
  final updates = <String, Map<String, dynamic>>{};

  @override
  Future<CreativeOverview> overview(TeamFilter f) async {
    loads += 1;
    return CreativeOverview.fromJson(json);
  }

  @override
  Future<void> decideAsset(String id, {required bool approve}) async => decisions.add('asset:$id:${approve ? 'approve' : 'back'}');

  @override
  Future<void> decidePost(String id, {required bool approve}) async => decisions.add('post:$id:${approve ? 'approve' : 'back'}');

  @override
  Future<TaskAssignSetup> assignSetup() async => TaskAssignSetup.fromJson({
    'canAssign': true,
    'assignees': [
      {'id': 'm1', 'name': 'Fidha'},
      {'id': 'm2', 'name': 'Jibya'},
    ],
    'categories': [
      {'id': 'g1', 'name': 'Production'},
    ],
  });

  @override
  Future<void> createTask({
    required String title,
    required String assigneeId,
    String? dueDate,
    String priority = 'medium',
    String? groupId,
    String brand = 'main',
  }) async => created.add({'title': title, 'assigneeId': assigneeId, 'priority': priority, 'groupId': groupId});

  @override
  Future<void> updateTask(String id, Map<String, dynamic> body) async => updates[id] = body;
}

class _NoTeam extends MarketingTeamService {
  _NoTeam() : super(Dio());
  @override
  Future<LogSetup> logSetup({required String date, String? memberId}) async => throw Exception('no team in this test');
}

Future<_FakeCreative> _pump(WidgetTester tester, {Size size = const Size(1440, 2400), Map<String, dynamic>? json, Access? access}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final fake = _FakeCreative(json ?? _overview());
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        creativeServiceProvider.overrideWithValue(fake),
        marketingTeamServiceProvider.overrideWithValue(_NoTeam()),
        effectiveAccessProvider.overrideWithValue(access ?? _a('artist', cd: true)),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: const Scaffold(body: CreativeDirectorScreen()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return fake;
}

class _Users extends UserService {
  _Users() : super(Dio());
  final saved = <Map<String, Object?>>[];

  @override
  Future<CrmUser> updateUser({
    required String id,
    required String name,
    required String email,
    required String role,
    required bool active,
    bool inventoryAccess = false,
    bool inventoryManage = false,
    bool isDepartmentHead = false,
    bool artistHead = false,
    bool? creativeDirector,
    bool countInSalesTotals = true,
    String? password,
    String? employeeId,
    String? zoneId,
    String? stateId,
    String? regionId,
    String? districtId,
    String? pincodeId,
  }) async {
    saved.add({'id': id, 'creativeDirector': creativeDirector});
    return CrmUser.fromJson({'_id': id, 'name': name, 'email': email, 'role': role, 'active': active, 'creativeDirector': creativeDirector ?? false});
  }
}

Future<_Users> _pumpSettings(WidgetTester tester, {required String role}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(1440, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final users = _Users();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authSessionProvider.overrideWith((ref) => AuthSession(token: 't', userId: 'u0', name: 'Me', email: 'me@example.com', role: role)),
        userServiceProvider.overrideWithValue(users),
        crmUsersProvider.overrideWith(
          (ref) async => [
            CrmUser.fromJson(const {
              '_id': 'u1',
              'name': 'Nihala P T',
              'email': 'nihala@example.com',
              'role': 'artist',
              'active': true,
              'creativeDirector': true,
              'employeeId': 'e1',
            }),
          ],
        ),
        rolesProvider.overrideWith(
          (ref) async => [
            for (final key in ['admin', 'artist', 'hr'])
              AppRoleRecord(id: key, key: key, label: key, permissions: const [], homeRoute: '/', isSystem: true, active: true, userCount: 1),
          ],
        ),
        // the login is linked to her employee record (an artist's login must be)
        employeesProvider.overrideWith(
          (ref) async => [
            Employee.fromJson(const {'_id': 'e1', 'name': 'Nihala P T', 'artistRole': 'artist', 'status': 'active'}),
          ],
        ),
        zonesProvider.overrideWith((ref) async => []),
        statesProvider.overrideWith((ref) async => []),
        regionsProvider.overrideWith((ref) async => []),
        districtsProvider.overrideWith((ref) async => []),
        pincodesProvider.overrideWith((ref) async => []),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: const Scaffold(body: SettingsScreen()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return users;
}

Future<void> _editFirstUser(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Actions').first);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Edit user'));
  await tester.pumpAndSettle();
}

void main() {
  group('who sees it', () {
    test('the dashboard: the Creative Director, admins / managers, Marketing managers and leadership — not a plain artist or sales', () {
      expect(_a('artist', cd: true).canSeeCreativeDirector, isTrue);
      expect(_a('admin').canSeeCreativeDirector, isTrue);
      expect(_a('manager').canSeeCreativeDirector, isTrue);
      expect(_a('marketing_admin').canSeeCreativeDirector, isTrue);
      expect(_a('ceo').canSeeCreativeDirector, isTrue);
      expect(_a('artist').canSeeCreativeDirector, isFalse);
      expect(_a('sales').canSeeCreativeDirector, isFalse);
      expect(_a('marketing_executive').canSeeCreativeDirector, isFalse, reason: 'a Marketing member is not a manager on the server either');
    });

    test('the flag opens the creative screens only — never campaigns, Meta, the team dashboard or the lead report', () {
      final cd = _a('artist', cd: true);
      for (final p in ['/marketing/creative', '/marketing/portfolio', '/marketing/socials', '/marketing/content/calendar']) {
        expect(isRouteAllowed(p, cd), isTrue, reason: p);
        expect(isRouteAllowed(p, _a('artist')), isFalse, reason: 'a plain artist: $p');
      }
      for (final p in ['/marketing/campaigns', '/marketing/meta', '/marketing/team', '/marketing/leads-report', '/marketing/strategies', '/marketing/eod']) {
        expect(isRouteAllowed(p, cd), isFalse, reason: p);
      }
      expect(isRouteAllowed('/works', cd), isTrue, reason: 'she keeps her artist screens');
      expect(isRouteAllowed('/marketing/creative', _a('ceo')), isTrue, reason: 'leadership reads it');
      expect(isRouteAllowed('/marketing/creative', _a('marketing_admin')), isTrue);
      expect(isRouteAllowed('/marketing/portfolio', _a('marketing_admin')), isTrue, reason: 'Marketing keeps its screens');
    });

    test('the login carries the flag (and keeps it across a restart), the users list reads it', () {
      final s = AuthSession.fromJson({
        'token': 't',
        'user': {'id': 'u1', 'name': 'Nihala', 'email': 'n@x.test', 'role': 'artist', 'creativeDirector': true},
      });
      expect(s.creativeDirector, isTrue);
      expect(AuthSession.fromStorageValue(s.toStorageValue()).creativeDirector, isTrue);
      expect(Access.of(s).creativeDirector, isTrue);
      expect(
        AuthSession.fromJson({
          'token': 't',
          'user': {'id': 'u2', 'role': 'artist'},
        }).creativeDirector,
        isFalse,
        reason: 'an older server',
      );
      expect(CrmUser.fromJson({'id': 'u1', 'name': 'N', 'email': 'e', 'role': 'artist', 'active': true, 'creativeDirector': true}).creativeDirector, isTrue);
      expect(MarketingEodAccess.fromJson({'isManager': false, 'canManageCreative': true}).canManageCreative, isTrue);
      expect(MarketingEodAccess.fromJson({'isManager': true}).canManageCreative, isTrue, reason: 'an older server: a manager still approves');
    });
  });

  group('the dashboard', () {
    for (final size in const [Size(1440, 2400), Size(1024, 3200), Size(390, 6400)]) {
      testWidgets('every section at ${size.width.toInt()} px, nothing overflows', (tester) async {
        await _pump(tester, size: size);
        expect(tester.takeException(), isNull);
        expect(find.textContaining('Creative Director Dashboard', findRichText: true), findsOneWidget);
        for (final k in ['projects', 'concepts', 'approved', 'published', 'reach', 'er']) {
          expect(find.byKey(Key('cd_kpi_$k')), findsOneWidget, reason: k);
        }
        expect(find.text('1.28M'), findsWidgets);
        expect(find.text('3.42%'), findsOneWidget);
        for (final k in ['cd_workflow', 'cd_projects', 'cd_calendar', 'cd_performance', 'cd_top', 'cd_tasks', 'cd_approvals', 'cd_quick', 'cd_month']) {
          expect(find.byKey(Key(k)), findsOneWidget, reason: k);
        }
        expect(find.text('Bridal Campaign 2026'), findsWidgets);
        expect(find.text('Post-production · running late'), findsOneWidget, reason: 'a late project says so');
        expect(find.byKey(const Key('cd_cal_c1')), findsOneWidget);
        expect(find.text('10:00 AM'), findsOneWidget);
        expect(find.text('Bridal Look – Reels'), findsOneWidget);
        expect(find.text('9.6%'), findsOneWidget);
        expect(find.text('was due 20 Nov'), findsNothing, reason: 'assignee and due date share a line');
        expect(find.textContaining('was due 20 Nov'), findsOneWidget);
        expect(find.text('November 2026 Overview'), findsOneWidget);
        expect(find.text('18 h'), findsOneWidget);
      });
    }

    testWidgets('the workflow has the eleven stages, each with its count', (tester) async {
      await _pump(tester);
      for (final k in [
        'brief',
        'research',
        'concept',
        'planning',
        'pre_production',
        'production',
        'post_production',
        'review',
        'publish',
        'performance',
        'strategy',
      ]) {
        await tester.scrollUntilVisible(
          find.byKey(Key('cd_stage_$k')),
          120,
          scrollable: find.descendant(of: find.byKey(const Key('cd_workflow')), matching: find.byType(Scrollable)),
        );
        expect(find.byKey(Key('cd_stage_$k')), findsOneWidget, reason: k);
      }
      expect(find.text('2 in progress'), findsWidgets);
      expect(find.text('Clear'), findsWidgets);
    });

    testWidgets('approve and send back, right from the dashboard', (tester) async {
      final fake = await _pump(tester);
      final before = fake.loads;
      await tester.tap(find.byKey(const Key('cd_approve_a1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cd_send_back_po1')));
      await tester.pumpAndSettle();
      expect(fake.decisions, ['asset:a1:approve', 'post:po1:back']);
      expect(fake.loads, greaterThan(before), reason: 'the dashboard reloads after a decision');
      expect(find.text('3 days'), findsOneWidget, reason: 'how long it has waited');
    });

    testWidgets('give a task to someone, and move a task on', (tester) async {
      final fake = await _pump(tester);
      await tester.tap(find.byKey(const Key('cd_new_task')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('cd_task_dialog')), findsOneWidget);
      await tester.enterText(find.byKey(const Key('cd_task_title')), 'Colour grade the teaser');
      await tester.tap(find.byKey(const Key('cd_task_assignee')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Jibya').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cd_task_save')));
      await tester.pumpAndSettle();
      expect(fake.created, [
        {'title': 'Colour grade the teaser', 'assigneeId': 'm2', 'priority': 'medium', 'groupId': null},
      ]);

      await tester.tap(find.byKey(const Key('cd_task_menu_k2')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark done').last);
      await tester.pumpAndSettle();
      expect(fake.updates['k2'], {'status': 'completed'});
    });

    testWidgets('leadership reads only: no approve, send back, new task or new shoot', (tester) async {
      await _pump(tester, json: _overview(canManage: false), access: _a('ceo'));
      expect(find.byKey(const Key('cd_approve_a1')), findsNothing);
      expect(find.byKey(const Key('cd_send_back_po1')), findsNothing);
      expect(find.byKey(const Key('cd_new_task')), findsNothing);
      expect(find.byKey(const Key('cd_task_menu_k1')), findsNothing);
      expect(find.byKey(const Key('cd_quick_shoot')), findsNothing);
      expect(find.byKey(const Key('cd_quick_gallery')), findsNothing, reason: 'the CEO does not open the creative screens');
    });

    testWidgets('nothing waiting, nothing to show: plain words, not empty boxes', (tester) async {
      final json = _overview(approvals: 0);
      json['projects'] = <Map<String, dynamic>>[];
      json['top'] = <Map<String, dynamic>>[];
      (json['tasks'] as Map)['items'] = <Map<String, dynamic>>[];
      for (final d in (json['calendar'] as Map)['days'] as List) {
        (d as Map)['items'] = <Map<String, dynamic>>[];
      }
      await _pump(tester, json: json);
      expect(tester.takeException(), isNull);
      expect(find.text('Nothing is waiting for approval.'), findsOneWidget);
      expect(find.text('No open shoots. Plan one from Quick Actions.'), findsOneWidget);
      expect(find.text('Nothing planned this week yet.'), findsOneWidget);
      expect(find.text('No open tasks.'), findsOneWidget);
    });
  });

  group('Settings → Users', () {
    testWidgets('an admin sees "Also Creative Director" on any login, and saving sends it', (tester) async {
      final users = await _pumpSettings(tester, role: 'admin');
      expect(find.text('Creative Director'), findsWidgets, reason: 'the users list names it');
      await _editFirstUser(tester);
      final toggle = find.byKey(const Key('settings_creative_director'));
      expect(toggle, findsOneWidget);
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save changes').last);
      await tester.pumpAndSettle();
      expect(users.saved.single['creativeDirector'], isFalse, reason: 'it was on, the admin turned it off');
    });

    testWidgets('HR does not see it, and a save from HR leaves it as it is', (tester) async {
      final users = await _pumpSettings(tester, role: 'hr');
      await _editFirstUser(tester);
      expect(find.byKey(const Key('settings_creative_director')), findsNothing);
      await tester.tap(find.text('Save changes').last);
      await tester.pumpAndSettle();
      expect(users.saved.single['creativeDirector'], isNull, reason: 'not sent at all, so the server keeps it');
    });
  });

  test('numbers read like the design: 1.28M, 86.4K, Indian grouping below ten thousand', () {
    expect(compactNum(1280000), '1.28M');
    expect(compactNum(86400), '86.4K');
    expect(compactNum(3450000), '3.45M');
    expect(compactNum(9876), '9,876');
    expect(compactNum(0), '0');
  });
}
