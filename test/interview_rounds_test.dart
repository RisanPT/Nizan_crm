// Interview rounds per job post (2026-12-03). Fake data and service — no server.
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
  _Fake() : super(Dio());
  List<String>? ids;
  String? decision;
  int? rating;

  @override
  Future<Map<String, dynamic>> roundDecision(List<String> ids, String decision, {String notes = '', int rating = 0}) async {
    this.ids = ids;
    this.decision = decision;
    this.rating = rating;
    return {'message': '${ids.length} moved to the next round'};
  }
}

Candidate _c(String id, String name, {String stage = 'interview', int round = 1, String status = 'pending', String post = 'j1'}) =>
    Candidate.fromJson({
      '_id': id,
      'name': name,
      'jobTitle': post == 'j1' ? 'Finance Manager' : 'Bridal Artist',
      'jobPostId': post,
      'stage': stage,
      'interviewRound': round,
      'roundStatus': status,
      'roundHistory': round > 1
          ? [
              {'round': 1, 'roundName': 'HR screening', 'decision': 'shortlist', 'rating': 4, 'notes': 'Strong', 'byName': 'Hana', 'at': '2026-12-02T10:00:00Z'},
            ]
          : [],
    });

Future<_Fake> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1440, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final fake = _Fake();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      authSessionProvider.overrideWith((ref) => const AuthSession(token: 't', userId: 'u', name: 'Hana', email: 'h@x.in', role: 'hr')),
      recruitmentServiceProvider.overrideWithValue(fake),
      candidatesProvider.overrideWith((ref) async => [
            _c('a1', 'Anu', round: 1),
            _c('a2', 'Bina', round: 2),
            _c('a3', 'Chitra', round: 3, status: 'hold'),
            _c('a4', 'Devi', stage: 'screening'),
            _c('a5', 'Elsa', round: 1, post: 'j2'),
          ]),
      jobPostsProvider.overrideWith((ref) async => [
            JobPost.fromJson({'_id': 'j1', 'title': 'Finance Manager', 'department': 'Finance', 'interviewRounds': ['HR screening', 'Practical', 'Final']}),
            JobPost.fromJson({'_id': 'j2', 'title': 'Bridal Artist', 'department': 'Bridal'}), // no rounds → default three
          ]),
      hiringPlansProvider.overrideWith((ref) async => <HiringPlan>[]),
      offersProvider.overrideWith((ref) async => <Offer>[]),
      jobRolesProvider.overrideWith((ref) async => <JobRole>[]),
    ],
    child: MaterialApp(theme: AppTheme.lightTheme, home: const HrRecruitmentScreen()),
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Candidates').first);
  await tester.pumpAndSettle();
  return fake;
}

void main() {
  test('job post rounds: own list, or the default three', () {
    expect(JobPost.fromJson({'_id': 'x', 'interviewRounds': ['One']}).interviewRounds, ['One']);
    expect(JobPost.fromJson({'_id': 'x'}).interviewRounds, kDefaultInterviewRounds);
    final c = _c('a', 'A', round: 9);
    expect(roundLabel(c, const ['HR', 'Final']), 'Round 2 of 2 · Final');
  });

  testWidgets('Interview shows round chips with counts and round badges', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Interview (4)'));
    await tester.pumpAndSettle();
    expect(find.text('All rounds (4)'), findsOneWidget);
    expect(find.text('Round 1 (2)'), findsOneWidget);
    expect(find.text('Round 2 (1)'), findsOneWidget);
    expect(find.text('On hold (1)'), findsOneWidget);
    expect(find.text('Round 2 of 3 · Practical'), findsOneWidget);
    expect(find.text('Round 1 of 3 · Practical / Technical'), findsNothing);
    expect(find.text('Round 1 of 3 · HR screening'), findsNWidgets(2)); // own post + default rounds
    expect(find.text('On hold'), findsOneWidget);

    await tester.tap(find.text('Round 2 (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Showing 1 of 5 candidates'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Shortlist from the card menu asks for a rating and sends it', (tester) async {
    final fake = await _pump(tester);
    await tester.tap(find.text('Interview (4)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Round 2 (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('More').first);
    await tester.pumpAndSettle();
    expect(find.text('Interview history'), findsOneWidget);
    await tester.tap(find.text('Shortlist → next round'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Moves from Round 2 of 3 · Practical'), findsOneWidget);
    await tester.tap(find.byTooltip('4'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Shortlist'));
    await tester.pumpAndSettle();
    expect(fake.ids, ['a2']);
    expect(fake.decision, 'shortlist');
    expect(fake.rating, 4);
  });

  testWidgets('bulk: select all in Interview and shortlist them together', (tester) async {
    final fake = await _pump(tester);
    await tester.tap(find.text('Interview (4)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select all 4 shown'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Shortlist to next round (4)'));
    await tester.pumpAndSettle();
    expect(find.text('Shortlist 4 candidates'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Shortlist'));
    await tester.pumpAndSettle();
    expect(fake.ids!.toSet(), {'a1', 'a2', 'a3', 'a5'});
  });

  testWidgets('Board view: round badge on the card and round actions in its menu', (tester) async {
    final fake = await _pump(tester);
    await tester.tap(find.text('Board'));
    await tester.pumpAndSettle();
    expect(find.text('Round 2 of 3 · Practical'), findsOneWidget);
    expect(find.text('Round 1 of 3 · HR screening'), findsWidgets); // the column scrolls; the 2nd may be below
    expect(find.text('On hold'), findsOneWidget);
    // Bina (round 2) card menu
    final bina = find.ancestor(of: find.text('Bina'), matching: find.byType(Row)).first;
    await tester.tap(find.descendant(of: bina, matching: find.byIcon(Icons.more_horiz_rounded)));
    await tester.pumpAndSettle();
    expect(find.text('Interview history'), findsOneWidget);
    await tester.tap(find.text('Shortlist → next round'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Shortlist'));
    await tester.pumpAndSettle();
    expect(fake.ids, ['a2']);
    expect(fake.decision, 'shortlist');
    expect(tester.takeException(), isNull);
  });
}
