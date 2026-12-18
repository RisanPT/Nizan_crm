// Job post Delete (2026-12-16). Fake service — no server, no database.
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

class _Fake extends RecruitmentService {
  _Fake({this.fail}) : super(Dio());
  final String? fail;
  final deleted = <String>[];

  @override
  Future<void> deleteJobPost(String id) async {
    if (fail != null) throw Exception(fail);
    deleted.add(id);
  }
}

Future<_Fake> _pump(WidgetTester tester, _Fake fake) async {
  tester.view.physicalSize = const Size(1440, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      authSessionProvider.overrideWith((ref) => AuthSession(token: 't', userId: 'u', name: 'HR', email: 'hr@x.in', role: 'hr')),
      recruitmentServiceProvider.overrideWithValue(fake),
      candidatesProvider.overrideWith((ref) async => <Candidate>[]),
      hiringPlansProvider.overrideWith((ref) async => <HiringPlan>[]),
      // The "server" keeps returning both posts, so the list must hide a deleted one itself.
      jobPostsProvider.overrideWith((ref) async => [
            JobPost.fromJson({'_id': 'j1', 'title': 'Old Receptionist Post', 'department': 'Front Office', 'status': 'open'}),
            JobPost.fromJson({'_id': 'j2', 'title': 'Bridal Artist', 'department': 'Artist', 'status': 'open', 'candidateCount': 4}),
          ]),
      offersProvider.overrideWith((ref) async => <Offer>[]),
      jobRolesProvider.overrideWith((ref) async => <JobRole>[]),
    ],
    child: MaterialApp(theme: AppTheme.lightTheme, home: const HrRecruitmentScreen()),
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Job Posts').first);
  await tester.pumpAndSettle();
  return fake;
}

Finder _deleteOf(String title) => find.descendant(
      of: find.ancestor(of: find.text(title), matching: find.byType(Container)).first,
      matching: find.widgetWithText(OutlinedButton, 'Delete'),
    );

void main() {
  testWidgets('delete → confirm → the post leaves the list at once', (tester) async {
    final fake = await _pump(tester, _Fake());
    expect(find.text('Old Receptionist Post'), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Delete').first);
    await tester.pumpAndSettle();
    expect(find.text('Delete job post?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(fake.deleted, ['j1']);
    expect(find.text('Old Receptionist Post'), findsNothing);
    expect(find.text('Bridal Artist'), findsOneWidget);
  });

  testWidgets('a refused delete shows the reason in a box and keeps the post', (tester) async {
    await _pump(tester, _Fake(fail: 'Cannot delete: 2 candidate(s) are linked to this post'));
    await tester.tap(find.widgetWithText(OutlinedButton, 'Delete').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Job post not deleted'), findsOneWidget);
    expect(find.textContaining('2 candidate(s) are linked'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('Old Receptionist Post'), findsOneWidget);
  });

  testWidgets('a post with applicants can be deleted; the box says applicants are kept', (tester) async {
    final fake = await _pump(tester, _Fake());
    final buttons = tester.widgetList<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Delete')).toList();
    expect(buttons.length, 2);
    expect(buttons.every((b) => b.onPressed != null), isTrue);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Delete').last); // Bridal Artist, 4 applicants
    await tester.pumpAndSettle();
    expect(find.textContaining('4 applicant(s) will stay in Candidates'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(fake.deleted, ['j2']);
    expect(find.text('Bridal Artist'), findsNothing);
    expect(_deleteOf('Old Receptionist Post'), findsWidgets);
  });
}
