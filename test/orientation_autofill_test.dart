// Orientation PDF auto-fill in the plan editor (2026-12-03). Fake service and
// picker — no server, no files.
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/hr/lms/data/lms_models.dart';
import 'package:nizan_crm/features/hr/lms/presentation/widgets/orientation_plan_editor.dart';
import 'package:nizan_crm/features/hr/lms/service/lms_service.dart';

class _FakeLms extends LmsService {
  _FakeLms(this.parsed) : super(Dio());
  final Map<String, dynamic> parsed;
  Map<String, dynamic>? saved;
  String? uploadedTo;

  @override
  Future<Map<String, dynamic>> parseOrientationPdf(List<int> bytes, String filename) async => parsed;

  @override
  Future<String?> saveOrientationPlan(Map<String, dynamic> body, {String? id}) async {
    saved = body;
    return id ?? 'new1';
  }

  @override
  Future<OrientationPlan> uploadOrientationPdf(String planId, List<int> bytes, String filename) async {
    uploadedTo = planId;
    return OrientationPlan(id: planId, roleTitle: '', department: '');
  }
}

final _parsed = {
  'roleTitle': 'Finance Manager',
  'overview': 'Onboard the Finance Manager.',
  'days': [
    {
      'dayNumber': 1,
      'title': 'Monday: Company Welcome',
      'objective': 'Build context.',
      'sessions': [
        {'time': '09:30 – 10:30', 'activity': 'Welcome, ID and access setup', 'facilitator': 'HR Department'},
        {'time': '10:30 – 11:45', 'activity': 'Company overview', 'facilitator': 'HR / Founder'},
      ],
    },
    {
      'dayNumber': 2,
      'title': 'Tuesday: Processes',
      'objective': 'Records.',
      'sessions': [
        {'time': '09:30 – 10:30', 'activity': 'Review financial records', 'facilitator': 'Finance Team'},
      ],
    },
  ],
  'successChecklist': ['Has met all key stakeholders'],
  'followUps': [
    {'day': 8, 'note': 'Begins independent operations'},
  ],
  'warnings': <String>[],
};

PlatformFile _pdf() => PlatformFile(name: 'Finance_Manager.pdf', size: 100, bytes: Uint8List.fromList([37, 80, 68, 70]));

Future<_FakeLms> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1300, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final fake = _FakeLms(_parsed);
  await tester.pumpWidget(ProviderScope(
    overrides: [lmsServiceProvider.overrideWithValue(fake)],
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: OrientationPlanEditor(plan: null, departments: const ['Finance', 'Sales'], pickPdf: () async => _pdf()),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return fake;
}

void main() {
  testWidgets('choosing a PDF fills role, days, sessions, checklist and follow-ups', (tester) async {
    final fake = await _pump(tester);
    expect(find.text('Choose PDF & auto-fill'), findsOneWidget);
    await tester.tap(find.text('Choose PDF & auto-fill'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Filled from the PDF: 2 days, 3 sessions, 1 checklist items, 1 follow-ups'), findsOneWidget);
    expect(find.text('2 days'), findsOneWidget);
    expect(find.text('Finance Manager'), findsOneWidget); // role filled
    expect(find.text('Welcome, ID and access setup'), findsOneWidget);
    expect(find.textContaining('Finance_Manager.pdf — uploaded when you save'), findsOneWidget);

    // Department still has to be chosen by HR.
    await tester.tap(find.text('Choose department'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finance').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create plan'));
    await tester.pumpAndSettle();

    final days = fake.saved!['days'] as List;
    expect(days.length, 2);
    expect(((days[0] as Map)['sessions'] as List).length, 2);
    expect(fake.saved!['successChecklist'], ['Has met all key stakeholders']);
    expect(fake.saved!['followUps'], [
      {'day': 8, 'note': 'Begins independent operations'},
    ]);
    expect(fake.uploadedTo, 'new1'); // the PDF went to the new plan
    expect(tester.takeException(), isNull);
  });

  testWidgets('existing content is only replaced after HR agrees', (tester) async {
    await _pump(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Day title, e.g. Monday: Company Welcome'), 'My own day');
    await tester.tap(find.text('Choose PDF & auto-fill'));
    await tester.pumpAndSettle();
    expect(find.text('Fill the plan from this PDF?'), findsOneWidget);
    await tester.tap(find.text('Keep mine'));
    await tester.pumpAndSettle();
    expect(find.text('My own day'), findsOneWidget);
    expect(find.text('Tuesday: Processes'), findsNothing);
  });
}
