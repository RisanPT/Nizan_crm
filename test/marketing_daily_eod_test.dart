// The marketing Daily EOD (Social Media / Production template): what the form sends, what it fills in from the day's data,
// the read view's "–" and NOT REPORTED, the PDF, the Setup panel — and no overflow at phone (390) or desktop (1440) width.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/marketing/data/daily_report_models.dart';
import 'package:nizan_crm/features/marketing/data/marketing_eod_models.dart';
import 'package:nizan_crm/features/marketing/presentation/eod/daily_eod_panel.dart';
import 'package:nizan_crm/features/marketing/presentation/eod/report_pages_panel.dart';
import 'package:nizan_crm/features/marketing/services/marketing_eod_service.dart';
import 'package:nizan_crm/features/marketing/utils/marketing_daily_report_pdf.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/daily_eod_fake.dart';

const _desktop = Size(1440, 1400);
const _phone = Size(390, 1400);

// Run with --dart-define=LOCATE=true to let an overflow print its culprit instead of failing on the first one.
const _locate = bool.fromEnvironment('LOCATE');

void _check(WidgetTester tester, String reason) {
  if (_locate) return;
  expect(tester.takeException(), isNull, reason: reason);
}

Future<FakeDailyEodService> _pump(
  WidgetTester tester, {
  Size size = _desktop,
  required Map<String, dynamic> payload,
  Widget? child,
  MarketingEodAccess access = const MarketingEodAccess(isManager: false, canViewTeam: false, memberId: 'm0'),
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final fake = FakeDailyEodService();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        marketingEodServiceProvider.overrideWithValue(fake),
        marketingEodAccessProvider.overrideWith((ref) async => access),
        dailyReportProvider.overrideWith((ref, q) async => DailyReportPayload.fromJson(payload)),
        dailyReportsTeamProvider.overrideWith((ref, d) async => TeamDailyReports.fromJson(teamDailyJson())),
        dailyReportSetupProvider.overrideWith((ref) async => ReportSetup.fromJson(reportSetupJson())),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(body: child ?? const DailyEodPanel(initialDate: '2026-12-10')),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return fake;
}

/// Scrolls the first vertical list to its end, checking for overflow on the way.
Future<void> _scrollThrough(WidgetTester tester, String reason) async {
  final lists = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).hitTestable();
  if (lists.evaluate().isEmpty) return;
  for (var i = 0; i < 14; i++) {
    await tester.drag(lists.first, const Offset(0, -500), warnIfMissed: false);
    await tester.pumpAndSettle();
    _check(tester, '$reason (scrolled)');
  }
}

Future<void> _tapSubmit(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const ValueKey('daily-submit')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('daily-submit')));
  await tester.pumpAndSettle();
}

void main() {
  group('the report model', () {
    test('a new report fills itself from the day\'s data and says where each part came from', () {
      final r = DailyReportPayload.fromJson(dailyPayloadJson()).draft();
      expect(r.status, 'new');
      expect([r.inTime, r.outTime, r.hours], ['09:30', '18:30', 9.0]);
      expect(r.social!.pages['main']!.reels, 2);
      expect(r.social!.adsFilled, isTrue);
      expect(r.sources['social.ads'], 'Meta ads');
      expect(r.production, isNull, reason: 'an intern files only the Social Media page');
    });

    test('a saved draft keeps what was typed; only a blank In / Out is filled in', () {
      final draft = savedReportJson(status: 'draft', pages: const ['social']);
      (draft['header'] as Map)['outTime'] = '';
      final r = DailyReportPayload.fromJson(dailyPayloadJson(report: draft)).draft();
      expect(r.outTime, '18:30');
      expect(r.social!.pages['main']!.reels, 12345, reason: 'the typed count, not the Socials one');
    });

    test('what is sent: blank numbers stay blank, empty rows are dropped, no competitor → no watch', () {
      final r = DailyReport.blank('2026-12-10', const ['social', 'production']);
      r.inTime = '09:00';
      r.outTime = '17:00';
      r.social!.pages['main']!.reels = 3;
      r.production!.editorLog = [EditorRow(), EditorRow(video: 'Bride reel', status: 'Assigned')];
      r.alsoDone[0] = '  Replied to DMs ';
      final j = r.toJson(action: 'submit');
      final main = ((j['social'] as Map)['pages'] as List).first as Map;
      expect(main['reels'], 3);
      expect(main['posts'], isNull);
      expect((j['production'] as Map)['editorLog'], hasLength(1));
      expect(j['alsoDone'], ['Replied to DMs']);
      expect(j['priorities'], isEmpty);
      expect(j['competitorWatch'], isNull);
      expect(j.containsKey('memberId'), isFalse);
    });

    test('the credit preview counts only the pages a person handles, reels with trial reels', () {
      final r = DailyReport.blank('2026-12-10', const ['social', 'production']);
      r.social!.pages['main']!
        ..reels = 2
        ..trialReels = 1;
      r.social!.pages['kerala']!.reels = 5;
      r.production!.assigned = 4;
      const metrics = [
        CreditMetric(5, 'Reels posted', ''),
        CreditMetric(19, 'Videos to editors', ''),
        CreditMetric(6, 'Stories posted', ''),
      ];
      expect(creditPreview(r, metrics, const ['main']).map((c) => '${c.name}:${c.value}'), ['Reels posted:3', 'Videos to editors:4']);
      expect(creditPreview(r, metrics, const []).first.value, 8, reason: 'no pages set = every page');
    });

    test('a watch reads back from the server and works out the engagement rate', () {
      final w = CompetitorWatch.fromJson(savedReportJson()['competitorWatch'] as Map<String, dynamic>);
      expect([w.competitorId, w.category, w.tier, w.followers, w.trendingAudio, w.daysLive], ['c1', 'Bridal', 'direct', 123456, true, 9]);
      expect(w.liveEngagementRate, 0.32);
      expect((w.toJson()!)['competitorId'], 'c1');
      final fresh = CompetitorWatch()..newName = 'Fresh Face Studio';
      expect((fresh.toJson()!)['newCompetitor'], {'name': 'Fresh Face Studio', 'instagram': ''});
    });
  });

  group('the form', () {
    testWidgets('an intern gets the Social Media page, filled in and labelled; Submit sends it', (tester) async {
      final fake = await _pump(tester, payload: dailyPayloadJson());
      expect(find.text('Social Media'), findsOneWidget);
      expect(find.text('Production'), findsNothing);
      expect(find.text('from Socials'), findsWidgets);
      expect(find.text('from Meta ads'), findsOneWidget);
      expect(find.text('from Sales enquiry counts'), findsOneWidget);
      expect(find.text('from Timebox'), findsOneWidget);
      expect(find.textContaining('Reels posted 4'), findsOneWidget, reason: 'credit preview: 2 + 1 trial on Makeovers, 1 on Kerala');
      await _tapSubmit(tester);
      final body = fake.saved.single;
      expect(body['action'], 'submit');
      expect(body['header'], {'inTime': '09:30', 'outTime': '18:30', 'managerName': 'Mohammed Risan Abdul Rahman'});
      expect((((body['social'] as Map)['pages'] as List).first as Map)['reels'], 2);
      expect(((body['social'] as Map)['ads'] as Map)['spend'], 123456.5);
      expect(body['competitorWatch'], isNull);
      expect((body['sources'] as Map)['social.ads'], 'Meta ads');
    });

    testWidgets('no ad figures for the day → NOT REPORTED', (tester) async {
      await _pump(tester, payload: dailyPayloadJson(ads: false));
      expect(find.text('NOT REPORTED'), findsOneWidget);
    });

    testWidgets('a new competitor name is sent to be added to the Tracker', (tester) async {
      final fake = await _pump(tester, payload: dailyPayloadJson());
      await tester.ensureVisible(find.byKey(const ValueKey('watch-competitor')));
      await tester.enterText(find.byKey(const ValueKey('watch-competitor')), 'Fresh Face Studio');
      await tester.pumpAndSettle();
      expect(find.textContaining('is added to the Competitor Tracker when you submit'), findsOneWidget);
      await tester.tap(find.text('Academy'));
      await tester.pumpAndSettle();
      await _tapSubmit(tester);
      final w = fake.saved.single['competitorWatch'] as Map;
      expect(w['newCompetitor'], {'name': 'Fresh Face Studio', 'instagram': ''});
      expect(w['category'], 'Academy');
    });

    testWidgets('submit is refused without an Out time', (tester) async {
      final payload = dailyPayloadJson();
      ((payload['prefill'] as Map)['values'] as Map)['header'] = {'inTime': '09:30', 'outTime': ''};
      final fake = await _pump(tester, payload: payload);
      await _tapSubmit(tester);
      expect(fake.saved, isEmpty);
      expect(find.text('Add your In and Out times before you submit.'), findsOneWidget);
    });

    testWidgets('the video editing head gets the Production page, filled in from the Shoot Planner', (tester) async {
      await _pump(
        tester,
        payload: dailyPayloadJson(pages: const ['production'], creditMetrics: const []),
      );
      expect(find.text('Production'), findsOneWidget);
      expect(find.text('Posted today'), findsNothing);
      expect(find.text('Editor assignment log'), findsOneWidget);
      expect(find.text('from Shoot Planner'), findsWidgets);
      expect(find.textContaining('No activity numbers'), findsOneWidget);
    });
  });

  group('the read view', () {
    testWidgets('a submitted report reads like the template: "–" for blanks, NOT REPORTED ads, the blocker', (tester) async {
      await _pump(
        tester,
        payload: dailyPayloadJson(pages: const ['social', 'production'], report: savedReportJson(), canEdit: false),
      );
      expect(find.text('NOT REPORTED'), findsOneWidget);
      expect(find.text('–'), findsWidgets);
      expect(find.text('Waiting for the edited cut from the editor since Monday'), findsOneWidget);
      expect(find.byKey(const ValueKey('daily-edit')), findsNothing, reason: 'cannot edit');
      expect(find.text('PDF'), findsOneWidget);
    });

    testWidgets('a submitted report you may change opens read-only with Edit', (tester) async {
      await _pump(
        tester,
        payload: dailyPayloadJson(
          pages: const ['social'],
          report: savedReportJson(pages: const ['social']),
        ),
      );
      expect(find.byKey(const ValueKey('daily-submit')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('daily-edit')));
      await tester.pumpAndSettle();
      expect(find.text('Save changes'), findsOneWidget);
    });

    testWidgets('a manager on the team whose role files no daily EOD starts on the team, not on an empty "My report"', (tester) async {
      await _pump(
        tester,
        payload: dailyPayloadJson(pages: const [], report: null),
        access: const MarketingEodAccess(isManager: true, canViewTeam: true, memberId: 'mgr'),
      );
      expect(find.text('Team daily EODs'), findsOneWidget);
      expect(find.text('No daily EOD'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('daily-mine')));
      await tester.pumpAndSettle();
      expect(find.text('No daily EOD'), findsOneWidget, reason: '"My report" still opens when chosen');
    });

    test('the PDF builds', () async {
      final r = DailyReportPayload.fromJson(
        dailyPayloadJson(pages: const ['social', 'production'], report: savedReportJson(), canEdit: false),
      ).draft();
      final bytes = await buildDailyReportPdfBytes(r, memberName: kLongName, roleName: kLongRole);
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });
  });

  testWidgets('Setup: turning on Production for a role saves it', (tester) async {
    final fake = await _pump(
      tester,
      payload: dailyPayloadJson(),
      child: const SingleChildScrollView(child: EodReportPagesPanel()),
    );
    final internRow = find.ancestor(of: find.text('Marketing Intern'), matching: find.byType(Wrap)).first;
    await tester.tap(find.descendant(of: internRow, matching: find.text('Production')));
    await tester.pumpAndSettle();
    expect(fake.setupSaves.single, {
      'roleId': 'r0',
      'pages': ['social', 'production'],
    });
  });

  for (final (label, size) in [('desktop 1440', _desktop), ('phone 390', _phone)]) {
    group(label, () {
      testWidgets('the form with both pages and every watch section open lays out', (tester) async {
        final payload = dailyPayloadJson(
          pages: const ['social', 'production'],
          report: savedReportJson(status: 'draft'),
        );
        await _pump(tester, size: size, payload: payload);
        _check(tester, 'layout');
        for (final fold in [
          'Content',
          'Highlights and collaborations',
          'Other platforms',
          'Paid ads',
          'Online presence',
          'Client feedback',
          'Team and operations',
        ]) {
          final f = find.textContaining(fold).last;
          await tester.ensureVisible(f);
          await tester.pumpAndSettle();
          await tester.tap(f);
          await tester.pumpAndSettle();
          _check(tester, fold);
        }
        await _scrollThrough(tester, 'form');
      });

      testWidgets('the read view lays out', (tester) async {
        await _pump(
          tester,
          size: size,
          payload: dailyPayloadJson(pages: const ['social', 'production'], report: savedReportJson(ads: true), canEdit: false),
        );
        _check(tester, 'layout');
        await _scrollThrough(tester, 'view');
      });

      testWidgets('the team list lays out, and a row opens that person', (tester) async {
        await _pump(
          tester,
          size: size,
          payload: dailyPayloadJson(report: savedReportJson(pages: const ['social']), canEdit: false, self: false),
          access: const MarketingEodAccess(isManager: true, canViewTeam: true),
        );
        expect(find.text('Team daily EODs'), findsOneWidget, reason: 'a manager without their own report starts on the team');
        _check(tester, 'layout');
        await tester.tap(find.byKey(const ValueKey('daily-row-m0')));
        await tester.pumpAndSettle();
        expect(find.textContaining('Viewing'), findsOneWidget);
        _check(tester, 'layout');
      });

      testWidgets('the Setup panel lays out', (tester) async {
        await _pump(
          tester,
          size: size,
          payload: dailyPayloadJson(),
          child: const SingleChildScrollView(child: EodReportPagesPanel()),
        );
        expect(find.text('Daily EOD pages'), findsOneWidget);
        _check(tester, 'layout');
      });
    });
  }
}
