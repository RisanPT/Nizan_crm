import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/models/employee.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/it/data/it_task.dart';
import 'package:nizan_crm/features/it/data/project.dart';
import 'package:nizan_crm/features/it/domain/models/okr_model.dart';
import 'package:nizan_crm/features/it/domain/models/strategic_vision_model.dart';
import 'package:nizan_crm/features/it/domain/repositories/it_task_repository.dart';
import 'package:nizan_crm/features/it/presentation/controllers/it_tasks_notifier.dart';
import 'package:nizan_crm/features/it/presentation/screens/company_projects_screen.dart';
import 'package:nizan_crm/features/it/presentation/screens/widgets/it_okr_view.dart';
import 'package:nizan_crm/features/it/presentation/screens/widgets/it_task_detail_sheet.dart';
import 'package:nizan_crm/features/it/services/it_service.dart';
import 'package:nizan_crm/features/it/services/okr_service.dart';
import 'package:nizan_crm/features/it/services/strategic_vision_service.dart';
import 'package:nizan_crm/features/notifications/controllers/notification_providers.dart';
import 'package:nizan_crm/features/notifications/data/app_notification.dart';
import 'package:nizan_crm/features/org/data/department.dart';
import 'package:nizan_crm/features/org/services/department_service.dart';

// Company Projects as the CEO sees it: everything to read, nothing to change. The server refuses every write from the CEO
// (backend ceoGuard) and now also says so on each objective (access: canManage / canCheckIn false), so no screen may offer
// an edit, an add, a drag, a check-in or a comment — and nothing that only makes sense for someone with tasks of their own.
// Each check is run beside an administrator, who still gets them all.

/// Real letters (Roboto, from the Flutter SDK, standing in for the app's Inter / Plus Jakarta Sans under google_fonts' family
/// names) instead of the test font's full squares — so "nothing runs off the screen" is measured on text as it is drawn.
Future<void> _loadRealFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ?? '';
  final dir = '$root/bin/cache/artifacts/material_fonts';
  final files = ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf', 'Roboto-Black.ttf'].map((f) => File('$dir/$f')).toList();
  expect(files.every((f) => f.existsSync()), isTrue, reason: 'Roboto from the Flutter SDK ($dir)');
  for (final family in [
    'Roboto',
    for (final w in ['regular', '500', '600', '700', '800', '900']) ...['Inter_$w', 'PlusJakartaSans_$w'],
  ]) {
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await loader.load();
  }
}

AuthSession _session(String role, {List<String> permissions = const []}) =>
    AuthSession(token: 't', userId: 'u', name: 'U', email: 'u@x', role: role, employeeId: 'e1', permissions: permissions);
final _ceo = _session('ceo');
// the CEO's role after an admin took Projects planning off it (the parent 'planning' grants every planning.* key, so that is
// the only way "planning.manage" goes): the server still shows the CEO every project by role, and so must the screens
final _ceoTrimmed = _session('ceo', permissions: const ['calendar']);
final _admin = _session('admin');

final _now = DateTime.now();
String _iso(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime _in(int days) => DateTime(_now.year, _now.month, _now.day + days);

Project _project({bool viewer = false, int endIn = 70}) => Project.fromJson({
      '_id': 'p1',
      'name': 'Website revamp',
      'status': 'active',
      'priority': 'medium',
      'targetDepartment': 'Marketing',
      'managerId': {'_id': 'm1', 'name': 'Mira Nair'},
      'startDate': _iso(_in(-5)),
      'endDate': _iso(_in(endIn)),
      'editMode': 'managed',
      'departments': [
        {'name': 'Marketing', 'role': 'owner', 'status': 'accepted'},
      ],
      // as the server sends it to the CEO (utils/projectAccess.js): a viewer of a "managed" project
      'access': viewer
          ? {'role': 'viewer', 'canManage': false, 'editMode': 'managed', 'canCreateTasks': false, 'canEditAllTasks': false, 'leadDepartments': const <String>[], 'canDecide': false}
          : {'role': 'admin', 'canManage': true, 'editMode': 'managed', 'canCreateTasks': true, 'canEditAllTasks': true},
    });

OKRModel _okr({required bool readOnly}) => OKRModel(
      id: 'o1',
      objective: 'Open the Kochi studio',
      level: 'company',
      startDate: _in(-30),
      deadline: _in(60),
      progress: 20,
      keyResults: const [KeyResultItem(id: 'k1', title: 'Chairs fitted', targetValue: 10, currentValue: 2)],
      access: readOnly ? const OKRAccess() : OKRAccess.unrestricted,
    );

class _FakeProjects extends ProjectService {
  _FakeProjects(this.projects) : super(Dio());
  final List<Project> projects;

  @override
  Future<List<Project>> getProjects({String? status, String? priority, String? search, String? department, bool ownerOnly = false}) async => projects;
}

/// Company Projects, opened as [session]. My Tasks is never meant to be asked for by the CEO: it counts how often it is.
Future<({int myTasksAsked})> _openProjects(
  WidgetTester tester, {
  required AuthSession session,
  List<Project> projects = const [],
  List<OKRModel> okrs = const [],
  Size size = const Size(1360, 2400),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  var asked = 0;
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: <Override>[
        authSessionProvider.overrideWithValue(session),
        projectServiceProvider.overrideWithValue(_FakeProjects(projects)),
        departmentsProvider.overrideWith((ref) async => const [Department(id: 'd1', name: 'Marketing')]),
        departmentEmployeesProvider.overrideWith((ref, dept) => const <Employee>[]),
        strategicVisionProvider.overrideWith((ref) async => StrategicVisionModel.fromJson({'_id': 'v1'})),
        planningOkrsProvider.overrideWith((ref) async => okrs),
        allTasksProvider.overrideWith((ref) async => const <ITTask>[]),
        myTasksProvider.overrideWith((ref) async {
          asked++;
          return const <ITTask>[];
        }),
        notificationsProvider.overrideWith((ref) async => const NotificationPage(totalPages: 1, page: 1, unreadCount: 0, items: <AppNotification>[])),
      ],
      child: MaterialApp(theme: AppTheme.lightTheme, home: const CompanyProjectsScreen()),
    ),
  );
  await tester.pumpAndSettle();
  return (myTasksAsked: asked);
}

Future<void> _tapText(WidgetTester tester, String text) async {
  final f = find.text(text).first;
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

// ── the objectives view (a project's OKR tab and Company Projects → Objectives & OKRs) ───────────────────────────────

class _Okrs extends OKRService {
  _Okrs(this.list) : super(Dio());
  final List<OKRModel> list;

  @override
  Future<List<OKRModel>> getOKRs({String? projectId, String? department, String? status, bool? completed, String? search, bool companyScope = false}) async => list;
}

Future<void> _openOkrs(WidgetTester tester, {required AuthSession session, required List<OKRModel> okrs}) async {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(ProviderScope(
    overrides: <Override>[
      authSessionProvider.overrideWithValue(session),
      okrServiceProvider.overrideWithValue(_Okrs(okrs)),
      projectEmployeesProvider(null).overrideWithValue(const <Employee>[]),
    ],
    child: MaterialApp(theme: AppTheme.lightTheme, home: const ITOkrView(projectId: null, projectName: 'the company')),
  ));
  await tester.pumpAndSettle();
}

Future<void> _toTable(WidgetTester tester) async {
  await tester.tap(find.text('Table'));
  await tester.pumpAndSettle();
}

// ── a task's detail sheet ───────────────────────────────────────────────────────────────────────────────────────────

class _Repo implements IITTaskRepository {
  _Repo(this.tasks);
  final List<ITTask> tasks;

  @override
  Future<List<ITTask>> getTasks({String? projectId, String? status, String? assignedTo, String? ticketType, String? severity, String? subTeam, String? search, bool mine = false}) async => tasks;

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

class _Launcher extends ConsumerWidget {
  const _Launcher({required this.task});
  final ITTask task;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        body: Center(
          child: ElevatedButton(
            key: const Key('open'),
            onPressed: () => showITTaskDetailSheet(context, ref, task: task, allTasks: [task]),
            child: const Text('open'),
          ),
        ),
      );
}

Future<void> _openTask(WidgetTester tester, {required AuthSession session, required List<Project> projects}) async {
  tester.view.physicalSize = const Size(1300, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final task = ITTask(id: 'a', projectId: 'p1', title: 'Discovery & Planning', startDate: DateTime(2026, 11, 5), dueDate: DateTime(2026, 11, 8));
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(ProviderScope(
    overrides: <Override>[
      authSessionProvider.overrideWithValue(session),
      projectsProvider.overrideWith((ref) async => projects),
      projectEmployeesProvider('p1').overrideWith((ref) => const <Employee>[]),
      itTaskRepositoryProvider.overrideWithValue(_Repo([task])),
    ],
    child: MaterialApp(theme: AppTheme.lightTheme, home: _Launcher(task: task)),
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('open')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('task_tab_activity')));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(_loadRealFonts);

  group('the Project Dashboard', () {
    testWidgets('the CEO lands on it — even with planning taken off the role — and it is the whole company\'s', (tester) async {
      await _openProjects(tester, session: _ceoTrimmed);
      expect(find.text('Dashboard'), findsOneWidget, reason: 'the Dashboard tab is there');
      expect(tester.widget<Text>(find.byKey(const Key('pd_title'))).data, 'Project Dashboard', reason: 'not " Project Dashboard" for a blank department');
    });

    testWidgets('no My Tasks card for the CEO (they have none) and it is never asked for; an administrator keeps it', (tester) async {
      final ceo = await _openProjects(tester, session: _ceo);
      expect(find.byKey(const Key('pd_mytasks_card')), findsNothing);
      expect(ceo.myTasksAsked, 0);
      final admin = await _openProjects(tester, session: _admin);
      expect(find.byKey(const Key('pd_mytasks_card')), findsOneWidget);
      expect(admin.myTasksAsked, greaterThan(0));
    });

    for (final (name, size) in [('wide', const Size(1360, 2400)), ('tablet', const Size(900, 2600)), ('phone', const Size(390, 3600))]) {
      testWidgets('without My Tasks the layout still holds ($name)', (tester) async {
        await _openProjects(tester, session: _ceo, size: size);
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('pd_mytasks_card')), findsNothing);
      });
    }

    testWidgets('objectives: no "Add objective" for the CEO; a tap shows where it stands, read-only — no editor', (tester) async {
      await _openProjects(tester, session: _ceo, okrs: [_okr(readOnly: true)]);
      expect(find.text('Add objective'), findsNothing);
      await _tapText(tester, 'Open the Kochi studio');
      expect(find.byType(BottomSheet), findsOneWidget, reason: 'the detail sheet');
      expect(find.byType(AlertDialog), findsNothing, reason: 'not the editor');
      expect(find.text('Edit objective'), findsNothing);
      expect(find.text('Delete'), findsNothing);
      expect(find.text('Check in'), findsNothing);
      expect(find.textContaining('Chairs fitted'), findsWidgets, reason: 'its key results are there to read');
    });

    testWidgets('an administrator still adds objectives from the dashboard', (tester) async {
      await _openProjects(tester, session: _admin, okrs: [_okr(readOnly: false)]);
      expect(find.text('Add objective'), findsOneWidget);
    });
  });

  group('the project list (Portfolio)', () {
    testWidgets('no projects at all: the CEO is not told to "Click + New Project"', (tester) async {
      await _openProjects(tester, session: _ceo);
      await _tapText(tester, 'Portfolio');
      expect(find.text('Projects show here once a department starts one.'), findsOneWidget);
      expect(find.textContaining('New Project'), findsNothing);
      expect(find.byKey(const Key('empty_create')), findsNothing);
    });

    testWidgets('an empty Mini tab offers no "New mini project" to the CEO; an administrator gets it', (tester) async {
      await _openProjects(tester, session: _ceo, projects: [_project(viewer: true)]);
      await _tapText(tester, 'Portfolio');
      await tester.tap(find.byKey(const Key('tier_tab_mini')));
      await tester.pumpAndSettle();
      expect(find.text('No mini projects yet.'), findsOneWidget);
      expect(find.byKey(const Key('empty_create')), findsNothing);

      await _openProjects(tester, session: _admin, projects: [_project()]);
      await _tapText(tester, 'Portfolio');
      await tester.tap(find.byKey(const Key('tier_tab_mini')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('empty_create')), findsOneWidget);
    });
  });

  group('the Strategic Roadmap', () {
    testWidgets('the CEO reads it: no "Configure Masterplan", no "Add Gateway Milestone"; an administrator has both', (tester) async {
      await _openProjects(tester, session: _ceo);
      await _tapText(tester, 'Strategic Roadmap');
      expect(find.text('Configure Masterplan'), findsNothing);
      expect(find.text('Add Gateway Milestone'), findsNothing);

      await _openProjects(tester, session: _admin);
      await _tapText(tester, 'Strategic Roadmap');
      expect(find.text('Configure Masterplan'), findsOneWidget);
      expect(find.text('Add Gateway Milestone'), findsOneWidget);
    });
  });

  group('Objectives & OKRs — the table', () {
    testWidgets('read-only objectives: no New row, no row menu, no pickers, no key-result Update; the title opens nothing', (tester) async {
      await _openOkrs(tester, session: _ceo, okrs: [_okr(readOnly: true)]);
      await _toTable(tester);
      expect(find.text('New row'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'New'), findsNothing);
      expect(find.byIcon(Icons.more_vert), findsNothing);
      expect(find.text('Set date'), findsNothing);
      expect(find.text('Assign'), findsNothing);
      for (final menu in [find.byType(PopupMenuButton<OKRStatus>), find.byType(PopupMenuButton<OKRPriority>)]) {
        expect(tester.widget<PopupMenuButton>(menu).enabled, isFalse);
      }
      await tester.tap(find.byIcon(Icons.arrow_right)); // open its key results
      await tester.pumpAndSettle();
      expect(find.text('Chairs fitted'), findsWidgets);
      expect(find.text('Update'), findsNothing);
      await tester.tap(find.text('Open the Kochi studio'));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing, reason: 'no editor');
    });

    testWidgets('an administrator keeps every control', (tester) async {
      await _openOkrs(tester, session: _admin, okrs: [_okr(readOnly: false)]);
      await _toTable(tester);
      expect(find.text('New row'), findsOneWidget);
      expect(find.byIcon(Icons.more_vert), findsOneWidget);
      await tester.tap(find.byIcon(Icons.arrow_right));
      await tester.pumpAndSettle();
      expect(find.text('Update'), findsOneWidget);
    });

    testWidgets('no objectives yet: the board offers the CEO no "New objective"; an administrator gets it', (tester) async {
      await _openOkrs(tester, session: _ceo, okrs: const []);
      expect(find.text('New objective'), findsNothing);
      await _openOkrs(tester, session: _admin, okrs: const []);
      expect(find.text('New objective'), findsOneWidget);
    });
  });

  group('a task\'s Activity & Comments', () {
    testWidgets('the CEO reads the activity but gets no comment box — a comment saves the task, which the server refuses', (tester) async {
      await _openTask(tester, session: _ceo, projects: [_project(viewer: true)]);
      expect(find.text('Activity & Comments'), findsWidgets);
      expect(find.byKey(const Key('comment_input')), findsNothing);
      expect(find.byKey(const Key('comment_post')), findsNothing);
    });

    testWidgets('…not even while the project is unknown (still loading, or failed)', (tester) async {
      await _openTask(tester, session: _ceo, projects: const []);
      expect(find.byKey(const Key('comment_input')), findsNothing);
    });

    testWidgets('someone who may change the task still comments', (tester) async {
      await _openTask(tester, session: _admin, projects: [_project()]);
      expect(find.byKey(const Key('comment_input')), findsOneWidget);
    });
  });
}
