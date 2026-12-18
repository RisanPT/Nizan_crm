// Training & LMS (2026-12-04): Courses, Training Assignments, Reports, Learning
// Paths — HR and staff, desktop and phone. Fake data/service — no server.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nizan_crm/core/widgets/employee_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/models/employee.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/hr/lms/data/lms_models.dart';
import 'package:nizan_crm/core/utils/branded_pdf.dart';
import 'package:nizan_crm/features/hr/lms/presentation/screens/hr_lms_screen.dart';
import 'package:nizan_crm/features/hr/lms/presentation/widgets/training_lms.dart';
import 'package:nizan_crm/features/hr/lms/service/lms_service.dart';
import 'package:nizan_crm/services/employee_service.dart';

class _Fake extends LmsService {
  _Fake() : super(Dio());
  final advanced = <String>[];
  @override
  Future<void> advanceTraining(String id, {String from = ''}) async => advanced.add('$id from $from');
}

final _courses = [
  Course.fromJson({
    '_id': 'c1',
    'title': 'Face Makeup Fundamentals to Bridal Techniques',
    'group': 'Operations',
    'subject': 'Face Makeup',
    'targetRole': 'Makeup Artist',
    'durationText': '6h 40m',
    'modules': [
      {'title': 'Brand standards and client etiquette', 'duration': '18m'},
      {'title': 'Bridal look: step by step', 'duration': '1h 40m'},
    ],
    'presentationName': 'Face_Makeup.pptx',
  }),
  Course.fromJson({'_id': 'c2', 'title': 'Saree Draping Essentials to Bridal Styles', 'group': 'Operations', 'subject': 'Saree Draping', 'targetRole': 'Saree Drapist'}),
];

final _trainings = [
  TrainingRow.fromJson({
    '_id': 't1', 'courseId': 'c1', 'courseTitle': 'Face Makeup Fundamentals to Bridal Techniques', 'subject': 'Face Makeup',
    'trainerId': 'eTr', 'trainerName': 'Anjali (Senior MUA)', 'traineeId': 'eS', 'traineeName': 'Sneha',
    'date': '2026-12-07T12:00:00Z', 'time': '10:00', 'status': 'in_training',
  }),
  TrainingRow.fromJson({
    '_id': 't2', 'courseId': 'c2', 'courseTitle': 'Saree Draping Essentials to Bridal Styles', 'subject': 'Saree Draping',
    'trainerId': 'eTr2', 'trainerName': 'Meera', 'traineeId': 'eD', 'traineeName': 'Divya',
    'date': '2026-12-08T12:00:00Z', 'time': '11:30', 'status': 'approved', 'approvedByName': 'Hana',
  }),
];

Future<_Fake> _pump(WidgetTester tester, Size size, {String role = 'hr', String employeeId = 'eHR', bool artistHead = false, String? initialTab}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final fake = _Fake();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      authSessionProvider.overrideWith((ref) => AuthSession(token: 't', userId: 'u', name: 'Hana', email: 'h@x.in', role: role, employeeId: employeeId, artistHead: artistHead)),
      lmsServiceProvider.overrideWithValue(fake),
      coursesProvider.overrideWith((ref) async => _courses),
      trainingsProvider.overrideWith((ref) async => _trainings),
      learningPathsProvider.overrideWith((ref) async => [
            LearningPath.fromJson({'_id': 'p1', 'title': 'Makeup Artist path', 'role': 'Makeup Artist', 'courseIds': ['c1', 'c2']}),
          ]),
      orientationPlansProvider.overrideWith((ref) async => <OrientationPlan>[]),
      activeOrientationsProvider.overrideWith((ref) async => <OrientationAssignment>[]),
      employeesProvider.overrideWith((ref) async => [
            Employee.fromJson({'_id': 'eS', 'name': 'Sneha', 'role': 'Junior MUA', 'status': 'active'}),
            Employee.fromJson({'_id': 'eTr', 'name': 'Anjali', 'role': 'Senior MUA', 'status': 'active'}),
          ]),
    ],
    child: MaterialApp(theme: AppTheme.lightTheme, home: HrLmsScreen(initialTab: initialTab)),
  ));
  await tester.pumpAndSettle();
  return fake;
}

Future<void> _tab(WidgetTester tester, String name) async {
  await tester.ensureVisible(find.text(name).first);
  await tester.tap(find.text(name).first);
  await tester.pumpAndSettle();
}

void main() {
  for (final (label, size) in [('desktop', const Size(1440, 1600)), ('phone', const Size(390, 1600))]) {
    testWidgets('$label: HR sees all four tabs without overflow', (tester) async {
      await _pump(tester, size);
      await _tab(tester, 'Courses');
      expect(find.text('Operations'), findsOneWidget);
      expect(find.text('Face Makeup Fundamentals to Bridal Techniques'), findsOneWidget);
      expect(find.text('6h 40m'), findsOneWidget);
      expect(find.text('New course'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'courses');

      await tester.tap(find.text('Face Makeup Fundamentals to Bridal Techniques'));
      await tester.pumpAndSettle();
      expect(find.text('Course modules'), findsOneWidget);
      expect(find.text('Face_Makeup.pptx'), findsOneWidget);
      // 2026-12-17: the rule since 2026-12-08 — HR or the Artist Head approves, never the trainer
      expect(find.text('Completion: HR or the Artist Head approves the practical (with result photos) — never the trainer.'), findsOneWidget);
      expect(find.text('Assign training'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'course detail');
      await tester.tap(find.byIcon(Icons.close).first);
      await tester.pumpAndSettle();

      await _tab(tester, 'Training Assignments');
      expect(find.text('Sneha'), findsWidgets);
      expect(find.text('Submit practical'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'sheet');

      await _tab(tester, 'Reports');
      expect(find.text('Training reports'), findsOneWidget);
      expect(find.text('50%'), findsWidgets); // 1 of 2 approved
      expect(tester.takeException(), isNull, reason: 'reports');

      await _tab(tester, 'Learning Paths');
      expect(find.text('Makeup Artist path'), findsOneWidget);
      expect(find.text('Assign path'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'paths');
    });
  }

  for (final (label, size) in [('desktop', const Size(1440, 1600)), ('phone', const Size(390, 1600))]) {
    testWidgets('$label: the Artist Head opens straight on the training sheet and can assign', (tester) async {
      await _pump(tester, size, role: 'artist', employeeId: 'eAH', artistHead: true, initialTab: 'training');
      expect(find.text('Training Assignments'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Assign training'), findsOneWidget);
      expect(find.text('Sneha'), findsWidgets);
      expect(tester.takeException(), isNull, reason: 'sheet');
      await _tab(tester, 'Reports');
      expect(find.text('Download PDF'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'reports');
    });
  }

  testWidgets('Reports: Download PDF saves the report tables', (tester) async {
    final calls = <(String, List<PdfSection>)>[];
    final old = trainingReportSaver;
    trainingReportSaver = ({required fileName, required title, subtitle, required sections}) async => calls.add((fileName, sections));
    addTearDown(() => trainingReportSaver = old);
    await _pump(tester, const Size(1440, 1600), initialTab: 'reports');
    await tester.tap(find.byKey(const Key('training_report_pdf')));
    await tester.pumpAndSettle();
    expect(calls, hasLength(1));
    expect(calls.single.$1, startsWith('Training_Report_'));
    final secs = calls.single.$2;
    expect(secs.map((s) => s.title), ['Summary', 'By course', 'By trainer', 'By trainee']);
    expect(secs.first.rows[1], ['Completion (approved)', '50%']);
    expect(secs.last.rows.map((r) => r.first), ['Sneha', 'Divya']);
    expect(secs.last.rows.last[5], 'Hana');
  });

  test('the training report builds a real PDF', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final bytes = await buildBrandedReportBytes(title: 'Training Report', sections: trainingReportSections(_trainings));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });

  testWidgets('HR: assign training dialog opens from the sheet', (tester) async {
    await _pump(tester, const Size(1440, 1600));
    await _tab(tester, 'Training Assignments');
    await tester.tap(find.widgetWithText(FilledButton, 'Assign training'));
    await tester.pumpAndSettle();
    expect(find.text('Choose the course, trainer, slot and trainees.'), findsOneWidget);
    expect(find.text('Trainees (0 selected)'), findsOneWidget);
    expect(tester.takeException(), isNull);
    // 2026-12-17: the trainer is not one of her own trainees (the server refuses it)
    expect(find.widgetWithText(CheckboxListTile, 'Anjali'), findsOneWidget);
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Anjali'));
    await tester.pumpAndSettle();
    expect(find.text('Trainees (1 selected)'), findsOneWidget);
    // the trainer: the searchable picker (2026-12-17)
    await tester.tap(find.descendant(of: find.byType(Dialog), matching: find.byType(EmployeePickerField)));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Anjali').last);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(CheckboxListTile, 'Anjali'), findsNothing);
    expect(find.widgetWithText(CheckboxListTile, 'Sneha'), findsOneWidget);
    expect(find.text('Trainees (0 selected)'), findsOneWidget, reason: 'she was taken off the trainees');
  });

  testWidgets('the trainer can move their training to the next step', (tester) async {
    final fake = await _pump(tester, const Size(1440, 1600), role: 'employee', employeeId: 'eTr');
    await _tab(tester, 'My Trainings');
    await tester.tap(find.text('Submit practical'));
    await tester.pumpAndSettle();
    expect(fake.advanced, ['t1 from in_training']);
  });

  testWidgets('staff: view only — no Reports, no assign, no edit', (tester) async {
    await _pump(tester, const Size(1440, 1600), role: 'employee', employeeId: 'eS');
    expect(find.text('Reports'), findsNothing);
    await _tab(tester, 'Courses');
    expect(find.text('New course'), findsNothing);
    await _tab(tester, 'My Trainings');
    expect(find.text('Assign training'), findsNothing);
    expect(find.text('Submit practical'), findsNothing); // Sneha is the trainee, not the trainer
    await _tab(tester, 'Learning Paths');
    expect(find.text('Assign path'), findsNothing);
  });
}
