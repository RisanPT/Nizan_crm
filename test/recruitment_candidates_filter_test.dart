// Recruitment redesign (2026-12-02): "Applied for" filter on Candidates,
// select + bulk delete, CSV "Job Title" column, approved-plan delete button.
// Fake data and a fake service only — no server, no database.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/hr/recruitment/data/recruitment_models.dart';
import 'package:nizan_crm/features/hr/recruitment/presentation/screens/hr_recruitment_screen.dart';
import 'package:nizan_crm/features/hr/recruitment/service/recruitment_service.dart';
import 'package:nizan_crm/features/hr/recruitment/utils/recruitment_file_import.dart';
import 'dart:convert';
import 'dart:typed_data';

class _FakeService extends RecruitmentService {
  _FakeService() : super(Dio());
  List<String>? deletedIds;
  bool? includeHired;
  String? deletedPlan;

  @override
  Future<Map<String, dynamic>> bulkDeleteCandidates(List<String> ids, {bool includeHired = false}) async {
    deletedIds = ids;
    this.includeHired = includeHired;
    return {'message': 'Deleted ${ids.length} candidates', 'deleted': ids.length};
  }

  @override
  Future<void> deleteHiringPlan(String id) async => deletedPlan = id;
}

Candidate _c(String id, String name, String title, String stage, {String post = ''}) => Candidate.fromJson({
      '_id': id,
      'name': name,
      'jobTitle': title,
      'stage': stage,
      'phone': '98765$id',
      if (post.isNotEmpty) 'jobPostId': post,
    });

List<Candidate> _candidates() => [
      // 25 CSV imports for "Personal Assistant" without a post, 3 linked to the AI post.
      for (var i = 0; i < 25; i++) _c('pa$i', 'PA Person $i', 'Personal Assistant', 'interview'),
      for (var i = 0; i < 3; i++) _c('ai$i', 'AI Person $i', 'AI Developer', 'applied', post: 'j1'),
      _c('h1', 'Hired Person', 'Personal Assistant', 'hired'),
    ];

Future<_FakeService> _pump(WidgetTester tester, {String role = 'hr'}) async {
  tester.view.physicalSize = const Size(1440, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final fake = _FakeService();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      authSessionProvider.overrideWith((ref) => AuthSession(token: 't', userId: 'u', name: 'HR', email: 'hr@example.com', role: role)),
      recruitmentServiceProvider.overrideWithValue(fake),
      candidatesProvider.overrideWith((ref) async => _candidates()),
      hiringPlansProvider.overrideWith((ref) async => [
            HiringPlan.fromJson({'_id': 'p1', 'designation': 'ACCOUNTANT', 'department': 'Finance', 'status': 'approved'}),
            HiringPlan.fromJson({'_id': 'p2', 'designation': 'PERSONAL ASSISTANT', 'department': 'Ops', 'status': 'draft'}),
          ]),
      jobPostsProvider.overrideWith((ref) async => [
            JobPost.fromJson({'_id': 'j1', 'title': 'AI Developer', 'department': 'IT', 'status': 'open'}),
          ]),
      offersProvider.overrideWith((ref) async => <Offer>[]),
      jobRolesProvider.overrideWith((ref) async => <JobRole>[]),
    ],
    child: MaterialApp(theme: AppTheme.lightTheme, home: const HrRecruitmentScreen()),
  ));
  await tester.pumpAndSettle();
  return fake;
}

Future<void> _openTab(WidgetTester tester, String tab) async {
  await tester.tap(find.text(tab).first);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Overview lists applicants by role; tapping one filters Candidates', (tester) async {
    await _pump(tester);
    expect(find.text('Applicants by Role'), findsOneWidget);
    await tester.tap(find.text('AI Developer').first);
    await tester.pumpAndSettle();
    expect(find.text('Showing 3 of 29 candidates'), findsOneWidget);
    expect(find.text('AI Person 0'), findsOneWidget);
    expect(find.text('PA Person 0'), findsNothing);
  });

  testWidgets('Applied-for dropdown filters, Clear filters resets', (tester) async {
    await _pump(tester);
    await _openTab(tester, 'Candidates');
    expect(find.text('Showing 29 of 29 candidates'), findsOneWidget);

    await tester.tap(find.text('All roles (29)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Personal Assistant · no post (26)').last);
    await tester.pumpAndSettle();
    expect(find.text('Showing 26 of 29 candidates'), findsOneWidget);

    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    expect(find.text('Showing 29 of 29 candidates'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Select all shown + Delete selected asks for DELETE and sends the ids', (tester) async {
    final fake = await _pump(tester);
    await _openTab(tester, 'Candidates');
    await tester.tap(find.text('Select'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select all 29 shown'));
    await tester.pumpAndSettle();
    expect(find.text('Delete selected (29)'), findsOneWidget);

    await tester.tap(find.text('Delete selected (29)'));
    await tester.pumpAndSettle();
    expect(find.text('Delete 29 candidates?'), findsOneWidget);
    expect(find.textContaining('1 of them is HIRED'), findsOneWidget);

    // Delete stays disabled until DELETE is typed.
    final deleteBtn = find.widgetWithText(FilledButton, 'Delete');
    expect(tester.widget<FilledButton>(deleteBtn).onPressed, isNull);
    await tester.enterText(find.byType(TextField).last, 'delete');
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(deleteBtn).onPressed, isNotNull);
    await tester.tap(deleteBtn);
    await tester.pumpAndSettle();

    expect(fake.deletedIds, hasLength(29));
    expect(fake.includeHired, isFalse);
  });

  testWidgets('Hiring Plans: approved plan has a delete button for HR', (tester) async {
    final fake = await _pump(tester);
    await _openTab(tester, 'Hiring Plans');
    expect(find.byTooltip('Delete plan'), findsNWidgets(2));
    await tester.tap(find.byTooltip('Delete plan').first);
    await tester.pumpAndSettle();
    expect(find.text('Delete approved plan?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(fake.deletedPlan, 'p1');
  });

  test('CSV "Job Title" / "Position" column goes to jobTitle, not notes', () {
    const csv = 'Name,Phone,Position,Remarks\nAnu,9876543210,Personal Assistant,good\n';
    final res = parseCandidateFile(Uint8List.fromList(utf8.encode(csv)), 'leads.csv');
    expect(res.candidates, hasLength(1));
    expect(res.candidates.first.jobTitle, 'Personal Assistant');
    expect(res.candidates.first.toJson()['jobTitle'], 'Personal Assistant');
    expect(res.candidates.first.notes, isNull);
  });
}
