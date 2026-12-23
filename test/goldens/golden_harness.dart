// Shared set-up for the desktop golden tests (desktop_goldens_test.dart): one 1440×900 window, the app's light theme, fixed data,
// and a check that nothing on screen comes from the real clock.
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/ceo/services/decision_service.dart'
    show leadershipOpenCountProvider;
import 'package:nizan_crm/features/client_chat/controllers/live_client_chat.dart'
    show clientChatUnreadProvider;
import 'package:nizan_crm/features/crm/services/crm_service.dart'
    show crmOverdueCasesProvider;
import 'package:nizan_crm/features/hr/approvals/data/approval_models.dart';
import 'package:nizan_crm/features/hr/approvals/service/approval_service.dart'
    show approvalInboxProvider;
import 'package:nizan_crm/features/mail/controllers/mail_api_service.dart'
    show mailUnreadProvider;
import 'package:nizan_crm/features/notifications/controllers/live_notifications.dart'
    show liveNotificationsProvider;
import 'package:nizan_crm/features/notifications/controllers/notification_providers.dart'
    show unreadCountProvider;
import 'package:nizan_crm/features/portfolio/services/reel_review_service.dart'
    show reelReviewCountProvider;
import 'package:nizan_crm/presentation/common_widgets/main_layout.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

/// The desktop window every golden is taken at (logical px, device pixel ratio 1).
const kDesktopSize = Size(1440, 900);

/// Pixel goldens differ slightly between operating systems' renderers; these were made on macOS, so they are only compared there.
final bool kGoldensSkipped = !Platform.isMacOS;

const _goldenKey = ValueKey('desktop_golden');

/// Pumps a whole router at 1440×900 with the app's light theme.
Future<void> pumpDesktopRouter(
  WidgetTester tester,
  RouterConfig<Object> router, {
  List<Override> overrides = const [],
  Map<String, Object> prefs = const {},
}) async {
  tester.view.physicalSize = kDesktopSize;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _tolerateTestFontOverflow();
  SharedPreferences.setMockInitialValues(prefs);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _goldenKey,
      child: ProviderScope(
        overrides: overrides,
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          routerConfig: router,
        ),
      ),
    ),
  );
  await settle(tester);
}

/// Pumps [screen] inside the app's real desktop shell (MainLayout: the sidebar for [session]'s role beside the page), at its real
/// route [location] (matched by [pattern]), so the page gets the width it really has at 1440 px. The shell's badges (notifications,
/// mail, chat, CRM cases, leadership, reel reviews) are fixed counts and the approvals inbox is [approvals]; [overrides] stand in
/// for the page's own services.
Future<void> pumpInShell(
  WidgetTester tester, {
  required String location,
  String? pattern,
  required Widget Function(GoRouterState state) screen,
  required AuthSession session,
  List<Override> overrides = const [],
  List<ApprovalRequest> approvals = const [],
  Map<String, Object> prefs = const {},
}) async {
  final router = GoRouter(
    initialLocation: location,
    routes: [
      ShellRoute(
        builder: (_, _, child) => MainLayout(title: 'Team N', child: child),
        routes: [
          GoRoute(
            path: pattern ?? Uri.parse(location).path,
            builder: (_, state) => screen(state),
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  await pumpDesktopRouter(
    tester,
    router,
    prefs: prefs,
    overrides: [
      // anything not stood in for below gets an empty answer from no server at all (never the network)
      dioProvider.overrideWithValue(
        Dio(BaseOptions(baseUrl: 'http://golden.test/api'))
          ..httpClientAdapter = _NoServer(),
      ),
      authSessionProvider.overrideWithValue(session),
      unreadCountProvider.overrideWith((ref) async => 3),
      mailUnreadProvider.overrideWith((ref) => Stream.value(1)),
      clientChatUnreadProvider.overrideWith((ref) => Stream.value(0)),
      crmOverdueCasesProvider.overrideWith((ref) async => 0),
      leadershipOpenCountProvider.overrideWithValue(0),
      reelReviewCountProvider.overrideWith((ref) async => 0),
      liveNotificationsProvider.overrideWith((ref) => const Stream.empty()),
      approvalInboxProvider.overrideWith((ref) async => approvals),
      ...overrides,
    ],
  );
}

/// Answers every request with an empty JSON object, at once.
class _NoServer implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromString(
    jsonEncode(<String, dynamic>{}),
    200,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}

/// The test font's glyphs are wider than Inter's, so a few rows that fit in the app overflow here. Like the existing layout tests,
/// such reports do not fail a golden: the overflow stripe is simply part of the picture (a phone fix that changes it on desktop
/// still shows up as a golden difference). Any other error still fails the test.
void _tolerateTestFontOverflow() {
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.toString().contains('overflowed')) return;
    original?.call(details);
  };
  addTearDown(() => FlutterError.onError = original);
}

/// Lets the stand-in loads finish and the entrance animations end. A screen with an endless animation (a spinner) does not
/// settle: it then gets a fixed number of fake-clock frames, which is just as repeatable.
Future<void> settle(WidgetTester tester) async {
  try {
    await tester.pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 10),
    );
  } on FlutterError {
    // A screen with an endless animation never settles: give it a fixed second of frames instead (fake time,
    // so the frame captured is the same on every run).
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
}

/// Compares the whole window with test/goldens/desktop/[name].png — after checking that no text on screen was made from the real
/// clock (today's date, this month, the time of day), which would make the golden change by itself.
Future<void> expectDesktopGolden(WidgetTester tester, String name) async {
  expect(
    tester.takeException(),
    isNull,
    reason: 'the screen drew without an error',
  );
  // Pictures (the logo) decode outside the fake clock: wait for every one on screen, so none is caught half-loaded.
  await tester.runAsync(() async {
    for (final element in find.byType(Image).evaluate().toList()) {
      await precacheImage((element.widget as Image).image, element);
    }
  });
  await tester.pump();
  final leaks = clockTextOnScreen(tester);
  expect(
    leaks,
    isEmpty,
    reason:
        'text from the real clock would make "$name" change by itself: $leaks',
  );
  await expectLater(
    find.byKey(_goldenKey),
    matchesGoldenFile('desktop/$name.png'),
  );
}

/// A folder outside the repo for same-day goldens, given with `--dart-define=SAME_DAY_GOLDENS=<absolute folder>`; empty = those
/// tests are skipped.
const kSameDayGoldens = String.fromEnvironment('SAME_DAY_GOLDENS');

/// For a screen that shows the real date (this month, days to an event), which can't keep a stored golden: the phone work proves
/// its desktop is unchanged on one day. Run with `--update-goldens` before the change, then without it after the change, the same
/// day; the files go to [kSameDayGoldens].
Future<void> expectSameDayDesktopGolden(
  WidgetTester tester,
  String name,
) async {
  expect(
    tester.takeException(),
    isNull,
    reason: 'the screen drew without an error',
  );
  await tester.runAsync(() async {
    for (final element in find.byType(Image).evaluate().toList()) {
      await precacheImage((element.widget as Image).image, element);
    }
  });
  await tester.pump();
  await expectLater(
    find.byKey(_goldenKey),
    matchesGoldenFile(Uri.file('$kSameDayGoldens/$name.png')),
  );
}

/// Every text on screen that shows the real today: its date in the app's usual formats, this month with its year, or a
/// time-of-day greeting. (Fixed test data is dated 2025 – early 2026, so it never matches.)
List<String> clockTextOnScreen(WidgetTester tester) {
  final now = DateTime.now();
  final patterns = <String>{
    for (final f in const [
      'd MMM yyyy',
      'dd MMM yyyy',
      'd MMMM yyyy',
      'MMM d, yyyy',
      'MMMM d, yyyy',
      'MMMM yyyy',
      'MMM yyyy',
      "MMM ''yy",
      'yyyy-MM-dd',
      'dd/MM/yyyy',
      'd/M/yyyy',
      'dd-MM-yyyy',
      'dd-MMM-yyyy',
      'd-MMM-yyyy',
      'MM/dd/yyyy',
      'dd.MM.yyyy',
      'd MMM',
      'dd MMM',
      'MMM d',
      'EEEE, d MMMM',
      'EEE, d MMM',
      'EEEE d MMMM',
    ])
      DateFormat(f).format(now),
    'Good morning',
    'Good afternoon',
    'Good evening',
  };
  // Text that is built but never painted (e.g. a dropdown's other options, kept in an IndexedStack only to size
  // the button by its widest label) cannot change a golden, so it is left out.
  bool painted(Element e) {
    var shown = Visibility.of(e);
    e.visitAncestorElements((a) {
      final w = a.widget;
      if (w is Offstage && w.offstage) shown = false;
      return shown;
    });
    return shown;
  }

  final texts = <String>[
    for (final e in find.byType(RichText, skipOffstage: false).evaluate())
      if (painted(e)) (e.widget as RichText).text.toPlainText(),
    for (final e in find.byType(EditableText, skipOffstage: false).evaluate())
      if (painted(e)) (e.widget as EditableText).controller.text,
  ];
  // A pattern counts only as a whole token: on 20 Dec, "Dec 20" must not match inside a fixed "6 Dec 2025". A day and month
  // followed by a year ("21 Dec 2025") is a fixed full date; today's full date is caught by the patterns with the year.
  final matchers = {
    for (final p in patterns)
      p: RegExp(
        "(?<![0-9A-Za-z])${RegExp.escape(p)}(?![0-9])(?!,? ?(?:[0-9]{4}|'[0-9]{2}))",
      ),
  };
  return [
    for (final t in texts)
      for (final p in patterns)
        if (matchers[p]!.hasMatch(t)) '"$t" shows "$p"',
  ];
}

/// Sets a date field that starts at today to [day] through the Material date picker it opens on tap — typed in
/// the picker's input mode (US format, as the tests run in en_US), so the result never depends on today.
Future<void> typeDateInPicker(
  WidgetTester tester,
  Finder opener,
  DateTime day,
) async {
  await tester.ensureVisible(opener);
  await tester.tap(opener);
  await settle(tester);
  await tester.tap(find.byTooltip('Switch to input'));
  await settle(tester);
  await tester.enterText(
    find.descendant(of: find.byType(Dialog), matching: find.byType(TextField)),
    DateFormat('MM/dd/yyyy').format(day),
  );
  await tester.tap(
    find.descendant(of: find.byType(Dialog), matching: find.text('OK')),
  );
  await settle(tester);
}

/// Scrolls the page that holds [inside] back to its top.
Future<void> scrollPageToTop(WidgetTester tester, Finder inside) async {
  final page = find
      .ancestor(of: inside, matching: find.byType(Scrollable))
      .first;
  tester.state<ScrollableState>(page).position.jumpTo(0);
  await settle(tester);
}
