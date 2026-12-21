// Phase 2, audit row 17: on a phone the driver's Home (/driver/jobs) and Works (/driver/works) showed two headers: the
// shell's app bar ("Driver Dashboard" / "Driver Works") above the screen's own 120–160 px purple header. The shell bar now
// steps aside on those two routes (as on /sales/home), and the screen's own header carries what it had: the menu (the full
// drawer) and the bell. (Desktop: test/goldens "driver jobs / works (same day)" compared before and after on 21 Dec 2026.)
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nizan_crm/core/auth/access_control.dart';
import 'package:nizan_crm/core/auth/app_role.dart';
import 'package:nizan_crm/core/auth/workspace.dart'
    show effectiveAccessProvider, effectiveRoleProvider, isDualRoleProvider;
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/core/widgets/app_pull_to_refresh.dart'
    show pullRefreshObserver;
import 'package:nizan_crm/features/ceo/services/decision_service.dart'
    show leadershipOpenCountProvider;
import 'package:nizan_crm/features/client_chat/controllers/live_client_chat.dart'
    show clientChatUnreadProvider;
import 'package:nizan_crm/features/crm/services/crm_service.dart'
    show crmOverdueCasesProvider;
import 'package:nizan_crm/features/fleet/controllers/fleet_controller.dart'
    show driverJobsProvider;
import 'package:nizan_crm/features/fleet/data/fleet_models.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/driver/driver_dashboard.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/driver/driver_works_screen.dart';
import 'package:nizan_crm/features/hr/approvals/service/approval_service.dart'
    show approvalInboxProvider;
import 'package:nizan_crm/features/mail/controllers/mail_api_service.dart'
    show mailUnreadProvider;
import 'package:nizan_crm/features/notifications/controllers/live_notifications.dart'
    show liveNotificationsProvider;
import 'package:nizan_crm/features/notifications/controllers/notification_providers.dart'
    show unreadCountProvider;
import 'package:nizan_crm/presentation/common_widgets/main_layout.dart';

import '../layout_overflow/phone_harness.dart' show loadRealFonts;

const _driver = Access(AppRole.driver, {
  'driver_jobs',
  'driver_works',
}, roleKey: 'driver');

/// The real shell (MainLayout) around the two driver screens, on a 360 px phone.
Future<GoRouter> _pump(
  WidgetTester t,
  String start, {
  int unread = 3,
  Size size = const Size(360, 800),
  double textScale = 1,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({});
  final router = GoRouter(
    initialLocation: start,
    routes: [
      ShellRoute(
        builder: (_, state, child) => MainLayout(
          title: state.uri.path == '/driver/works'
              ? 'Driver Works'
              : 'Driver Dashboard',
          child: child,
        ),
        routes: [
          GoRoute(
            path: '/driver/jobs',
            builder: (_, _) => const DriverDashboard(),
          ),
          GoRoute(
            path: '/driver/works',
            builder: (_, _) => const DriverWorksScreen(),
          ),
          GoRoute(
            path: '/notifications',
            builder: (_, _) => const Center(child: Text('NOTIFICATIONS PAGE')),
          ),
        ],
      ),
    ],
  );
  await t.pumpWidget(
    ProviderScope(
      observers: [pullRefreshObserver],
      overrides: <Override>[
        authSessionProvider.overrideWithValue(
          const AuthSession(
            token: 't',
            userId: 'u7',
            name: 'Ravi Kumar',
            email: 'r@x',
            role: 'driver',
            employeeId: 'd1',
          ),
        ),
        effectiveAccessProvider.overrideWithValue(_driver),
        effectiveRoleProvider.overrideWithValue(AppRole.driver),
        isDualRoleProvider.overrideWithValue(false),
        unreadCountProvider.overrideWith((ref) async => unread),
        mailUnreadProvider.overrideWith((ref) => Stream.value(0)),
        clientChatUnreadProvider.overrideWith((ref) => Stream.value(0)),
        crmOverdueCasesProvider.overrideWith((ref) async => 0),
        approvalInboxProvider.overrideWith((ref) async => const []),
        leadershipOpenCountProvider.overrideWithValue(0),
        liveNotificationsProvider.overrideWith((ref) => const Stream.empty()),
        driverJobsProvider.overrideWith((ref) async => const <FleetJob>[]),
      ],
      child: MaterialApp.router(
        theme: AppTheme.lightTheme,
        routerConfig: router,
      ),
    ),
  );
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  return router;
}

void main() {
  // the app's fonts, so widths are real (the default test font is about 1.8x wider)
  setUpAll(loadRealFonts);
  setUp(() => WidgetController.hitTestWarningShouldBeFatal = true);
  tearDown(() => WidgetController.hitTestWarningShouldBeFatal = false);

  for (final (route, shellTitle, ownTitle, scale) in const [
    ('/driver/jobs', 'Driver Dashboard', 'Hello, Ravi 👋', 1.0),
    ('/driver/works', 'Driver Works', 'My Works', 1.0),
    ('/driver/jobs', 'Driver Dashboard', 'Hello, Ravi 👋', 1.3),
    ('/driver/works', 'Driver Works', 'My Works', 1.3),
  ]) {
    testWidgets(
      '$route on a phone at ${scale}x text: one header, with the menu and the bell in it',
      (t) async {
        final router = await _pump(t, route, textScale: scale);
        expect(
          find.byWidgetPredicate(
            (w) =>
                w is AppBar &&
                w.title is Text &&
                (w.title! as Text).data == shellTitle,
          ),
          findsNothing,
          reason: 'the shell bar steps aside',
        );
        expect(find.text(ownTitle), findsOneWidget);
        expect(
          find.text(shellTitle),
          route == '/driver/jobs' ? findsOneWidget : findsNothing,
          reason: "only the screen's own title (Home names itself)",
        );
        final ownHeaderBottom = t.getRect(find.text(ownTitle)).bottom;
        expect(
          ownHeaderBottom,
          lessThan(170),
          reason: 'the header starts at the top',
        );

        // The bell shows the unread count and opens Notifications.
        expect(find.text('3'), findsOneWidget);
        await t.tap(find.byTooltip('Notifications'));
        for (var i = 0; i < 4; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        expect(router.state.uri.path, '/notifications');

        // The menu opens the full drawer.
        router.go(route);
        for (var i = 0; i < 4; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        await t.tap(find.byTooltip('Menu'));
        for (var i = 0; i < 6; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        expect(find.byType(Drawer), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'a tablet keeps the shell as it was: no extra menu or bell in the screen',
    (t) async {
      await _pump(t, '/driver/works', size: const Size(800, 1000));
      expect(find.byTooltip('Menu'), findsNothing);
      expect(find.text('My Works'), findsOneWidget);
    },
  );
}
