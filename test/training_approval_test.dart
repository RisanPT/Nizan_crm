// Training Assignments (2026-12-08): HR / the Artist Head approves a submitted training or sends it back — never the trainer of that
// session (she runs it from My Training); only HR deletes one. HR's "Training to approve" notice opens this tab (/hr/lms?tab=assignments).
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/hr/lms/data/lms_models.dart';
import 'package:nizan_crm/features/hr/lms/presentation/screens/hr_lms_screen.dart';
import 'package:nizan_crm/features/hr/lms/service/lms_service.dart';
import 'package:nizan_crm/services/employee_service.dart';

class _Fake extends LmsService {
  _Fake() : super(Dio());
  final advanced = <String>[];
  @override
  Future<void> advanceTraining(String id) async => advanced.add(id);
}

final _rows = [
  TrainingRow.fromJson({
    '_id': 's1',
    'courseId': 'c1',
    'courseTitle': 'Flawless Base',
    'subject': 'Face Makeup',
    'trainerId': 'eTr',
    'trainerName': 'Fathima (senior artist)',
    'traineeId': 'eN',
    'traineeName': 'Neha (new joiner)',
    'date': '2026-12-08T12:00:00Z',
    'time': '10:00',
    'status': 'submitted',
    'photos': [
      {'url': 'https://res.cloudinary.com/test/image/upload/r/a.jpg'},
    ],
  }),
];

Future<_Fake> _pump(
  WidgetTester t, {
  required String role,
  required String employeeId,
  String? initialTab = 'assignments',
}) async {
  t.view.physicalSize = const Size(1440, 1600);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final fake = _Fake();
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        authSessionProvider.overrideWith(
          (ref) => AuthSession(
            token: 't',
            userId: 'u',
            name: 'Hana',
            email: 'h@x.in',
            role: role,
            employeeId: employeeId,
          ),
        ),
        lmsServiceProvider.overrideWithValue(fake),
        coursesProvider.overrideWith((ref) async => <Course>[]),
        trainingsProvider.overrideWith((ref) async => _rows),
        learningPathsProvider.overrideWith((ref) async => <LearningPath>[]),
        orientationPlansProvider.overrideWith(
          (ref) async => <OrientationPlan>[],
        ),
        activeOrientationsProvider.overrideWith(
          (ref) async => <OrientationAssignment>[],
        ),
        employeesProvider.overrideWith((ref) async => []),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: HrLmsScreen(initialTab: initialTab),
      ),
    ),
  );
  await t.pumpAndSettle();
  return fake;
}

Future<List<String>> _menu(WidgetTester t) async {
  await t.ensureVisible(find.byTooltip('More'));
  await t.pumpAndSettle();
  await t.tap(find.byTooltip('More'));
  await t.pumpAndSettle();
  final items = [
    for (final label in ['Send back to In training', 'Delete training'])
      if (find.text(label).evaluate().isNotEmpty) label,
  ];
  await t.tapAt(const Offset(5, 5));
  await t.pumpAndSettle();
  return items;
}

void main() {
  testWidgets(
    'the notice link opens on Training Assignments; HR approves or sends back',
    (t) async {
      final fake = await _pump(t, role: 'hr', employeeId: 'eHR');
      expect(find.text('Training assignments'), findsOneWidget);
      expect(find.text('Neha (new joiner)'), findsOneWidget);
      expect(find.text('Waiting for HR approval'), findsNothing);
      expect(await _menu(t), ['Send back to In training', 'Delete training']);
      await t.tap(find.widgetWithText(FilledButton, 'Approve'));
      await t.pumpAndSettle();
      expect(fake.advanced, ['s1']);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'HR who is herself the trainer of a session: may not approve it or send it back (may delete it)',
    (t) async {
      await _pump(t, role: 'hr', employeeId: 'eTr');
      expect(find.widgetWithText(FilledButton, 'Approve'), findsNothing);
      expect(find.text('Waiting for HR approval'), findsOneWidget);
      expect(await _menu(t), ['Delete training']);
    },
  );

  testWidgets(
    'the trainer (an artist): waits for approval — no Approve, no send back, no delete',
    (t) async {
      await _pump(t, role: 'employee', employeeId: 'eTr');
      expect(find.text('My trainings'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Approve'), findsNothing);
      expect(find.text('Waiting for HR approval'), findsOneWidget);
      expect(find.byTooltip('More'), findsNothing);
    },
  );

  testWidgets('without the link it opens on the Orientation Plan as before', (
    t,
  ) async {
    await _pump(t, role: 'hr', employeeId: 'eHR', initialTab: null);
    expect(find.text('Training assignments'), findsNothing);
  });
}
