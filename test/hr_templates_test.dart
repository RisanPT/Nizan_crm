// HR templates (2026-12-02): onboarding Templates dialog + editor, orientation
// plan editor (any number of days, sessions, checklist, follow-ups), session
// table and the onboarding card's orientation summary. Fakes only — no server.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/hr/lms/data/lms_models.dart';
import 'package:nizan_crm/features/hr/lms/presentation/widgets/orientation_plan_editor.dart';
import 'package:nizan_crm/features/hr/lms/presentation/widgets/orientation_session_table.dart';
import 'package:nizan_crm/features/hr/lms/service/lms_service.dart';
import 'package:nizan_crm/features/hr/onboarding/data/onboarding_models.dart';
import 'package:nizan_crm/features/hr/onboarding/presentation/widgets/onboarding_templates_dialog.dart';
import 'package:nizan_crm/features/hr/onboarding/service/onboarding_service.dart';
import 'package:nizan_crm/features/org/data/department.dart';
import 'package:nizan_crm/features/org/services/department_service.dart';

class _FakeOnboarding extends OnboardingService {
  _FakeOnboarding() : super(Dio());
  Map<String, dynamic>? saved;

  @override
  Future<void> saveTemplate({
    required String department,
    required List<OnboardingTemplateStep> tasks,
    required List<OnboardingTemplateDoc> documents,
  }) async {
    saved = {'department': department, 'tasks': tasks, 'documents': documents};
  }
}

class _FakeLms extends LmsService {
  _FakeLms() : super(Dio());
  Map<String, dynamic>? body;
  String? id;

  @override
  Future<String?> saveOrientationPlan(Map<String, dynamic> body, {String? id}) async {
    this.body = body;
    this.id = id;
    return id ?? 'new1';
  }
}

final _builtIn = OnboardingTemplates.fromJson({
  'builtIn': {
    'tasks': [
      {'title': 'Offer letter signed'},
      {'title': 'Day-1 orientation booked', 'assignsOrientation': true},
    ],
    'documents': [
      {'name': 'Aadhaar & PAN', 'required': true},
    ],
  },
  'templates': [],
});

Widget _app(Widget child, List overrides, {String role = 'hr'}) => ProviderScope(
      overrides: [
        authSessionProvider.overrideWith((ref) => AuthSession(token: 't', userId: 'u', name: 'Hana', email: 'h@x.in', role: role)),
        departmentsProvider.overrideWith((ref) async => [
              Department.fromJson({'_id': 'd1', 'name': 'Finance', 'active': true}),
              Department.fromJson({'_id': 'd2', 'name': 'Sales', 'active': true}),
            ]),
        ...overrides,
      ],
      child: MaterialApp(theme: AppTheme.lightTheme, home: Scaffold(body: child)),
    );

void _big(WidgetTester tester) {
  tester.view.physicalSize = const Size(1300, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('A: Templates shows the built-in default; HR edits it and saves the orientation flag', (tester) async {
    _big(tester);
    final fake = _FakeOnboarding();
    await tester.pumpWidget(_app(const OnboardingTemplatesDialog(), [
      onboardingTemplatesProvider.overrideWith((ref) async => _builtIn),
      onboardingServiceProvider.overrideWithValue(fake),
    ]));
    await tester.pumpAndSettle();
    expect(find.text('Default template'), findsOneWidget);
    expect(find.textContaining('Built-in'), findsOneWidget);
    expect(find.textContaining('2. Day-1 orientation booked   · assigns orientation'), findsOneWidget);

    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('Edit default template'), findsOneWidget);
    await tester.tap(find.text('Add step'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Step').last, 'Finance system access');
    await tester.tap(find.text('Save template'));
    await tester.pumpAndSettle();

    expect(fake.saved!['department'], '');
    final steps = fake.saved!['tasks'] as List<OnboardingTemplateStep>;
    expect(steps.map((s) => s.title), ['Offer letter signed', 'Day-1 orientation booked', 'Finance system access']);
    expect(steps[1].assignsOrientation, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A: a non-HR login sees the templates but cannot edit', (tester) async {
    _big(tester);
    await tester.pumpWidget(_app(const OnboardingTemplatesDialog(), [
      onboardingTemplatesProvider.overrideWith((ref) async => _builtIn),
    ], role: 'employee'));
    await tester.pumpAndSettle();
    expect(find.text('Default template'), findsOneWidget);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Add department template'), findsNothing);
  });

  testWidgets('B: plan editor keeps sessions, adds a day, sends checklist and follow-ups', (tester) async {
    _big(tester);
    final fake = _FakeLms();
    final plan = OrientationPlan.fromJson({
      '_id': 'p1',
      'roleTitle': 'Finance Manager',
      'department': 'Finance',
      'days': [
        {
          'dayNumber': 1,
          'title': 'Monday: Welcome',
          'objective': 'Context',
          'sessions': [
            {'time': '09:30 – 10:30', 'activity': 'Welcome, ID and access setup', 'facilitator': 'HR Department'},
          ],
        },
      ],
      'successChecklist': ['Has met all key stakeholders'],
      'followUps': [
        {'day': 15, 'note': 'HR check-in'},
      ],
    });
    await tester.pumpWidget(_app(
      Consumer(builder: (context, ref, _) => TextButton(onPressed: () => showOrientationPlanEditor(context, ref, plan), child: const Text('open'))),
      [lmsServiceProvider.overrideWithValue(fake)],
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Edit Orientation Plan'), findsOneWidget);
    expect(find.text('Choose PDF & auto-fill'), findsOneWidget); // existing plan without a PDF
    expect(find.text('1 day'), findsOneWidget);
    expect(find.text('Welcome, ID and access setup'), findsOneWidget);

    await tester.tap(find.text('Add day'));
    await tester.pumpAndSettle();
    expect(find.text('2 days'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Day title, e.g. Monday: Company Welcome').last, 'Tuesday: Processes');
    await tester.enterText(find.widgetWithText(TextField, 'Activity / session').last, 'Review financial records');
    await tester.tap(find.text('Save plan'));
    await tester.pumpAndSettle();

    expect(fake.id, 'p1');
    final days = fake.body!['days'] as List;
    expect(days.length, 2);
    expect((days[0] as Map)['sessions'], [
      {'time': '09:30 – 10:30', 'activity': 'Welcome, ID and access setup', 'facilitator': 'HR Department'},
    ]);
    expect((days[1] as Map)['title'], 'Tuesday: Processes');
    expect(((days[1] as Map)['sessions'] as List).single['activity'], 'Review financial records');
    expect(fake.body!['successChecklist'], ['Has met all key stakeholders']);
    expect(fake.body!['followUps'], [
      {'day': 15, 'note': 'HR check-in'},
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('B: a new plan needs a role and a department', (tester) async {
    _big(tester);
    final fake = _FakeLms();
    await tester.pumpWidget(_app(
      Consumer(builder: (context, ref, _) => TextButton(onPressed: () => showOrientationPlanEditor(context, ref, null), child: const Text('open'))),
      [lmsServiceProvider.overrideWithValue(fake)],
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Choose PDF & auto-fill'), findsOneWidget); // new plan: attach + auto-fill before creating
    await tester.tap(find.text('Create plan'));
    await tester.pumpAndSettle();
    expect(find.text('Add the job role title'), findsOneWidget);
    expect(fake.body, isNull);
  });

  testWidgets('B: session table lays out at desktop and phone width', (tester) async {
    const sessions = [
      OrientationSession(time: '09:30 – 10:30', activity: 'Welcome, ID and access setup, workstation and tools handover', facilitator: 'HR Department'),
      OrientationSession(time: '13:00 – 14:00', activity: 'Lunch', facilitator: '—'),
    ];
    for (final w in [1200.0, 360.0]) {
      tester.view.physicalSize = Size(w, 800);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(_app(const SingleChildScrollView(child: OrientationSessionTable(sessions: sessions)), []));
      await tester.pumpAndSettle();
      expect(find.text('Lunch'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'width $w');
    }
    tester.view.reset();
  });

  test('C: onboarding rows read their orientation progress; tasks keep the flag', () {
    final o = Onboarding.fromJson({
      '_id': 'o1',
      'tasks': [
        {'title': 'Day-1 orientation booked', 'done': false, 'assignsOrientation': true},
      ],
      'orientation': {'roleTitle': 'Finance Manager', 'status': 'On track', 'signedDays': 2, 'totalDays': 6},
    });
    expect(o.orientation!.signedDays, 2);
    expect(o.orientation!.totalDays, 6);
    expect(o.tasks.single.copyWith(done: true).toJson()['assignsOrientation'], isTrue);
  });
}
