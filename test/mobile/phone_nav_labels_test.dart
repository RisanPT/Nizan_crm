// Text-scale pass, part 2: on the smallest phones (320 px) at 1.3× text the bottom bar's labels broke in two
// ("Booking / s" for admin, manager, CRM, sales and the artist head; "Competit / ors" for marketing). Now each label is
// on one line: the bar's text is made only as much smaller as its widest label needs. At 360 px every role's labels
// already fit, and the bar's text size is left exactly as the user set it.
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

import 'package:flutter/rendering.dart';

import '../layout_overflow/phone_harness.dart' show loadRealFonts;


const _roles = [AppRole.admin, AppRole.manager, AppRole.crm, AppRole.sales, AppRole.artist, AppRole.artistHead, AppRole.ceo,
  AppRole.accounts, AppRole.fleetManager, AppRole.driver, AppRole.inventoryManager, AppRole.marketingAdmin, AppRole.stylist];

Future<void> _pump(WidgetTester t, AppRole role, double width, double scale) async {
  t.view.physicalSize = Size(width, 800);
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({});
  final router = GoRouter(initialLocation: '/x', routes: [
    ShellRoute(builder: (_, s, child) => MainLayout(title: 'X', child: child), routes: [
      GoRoute(path: '/x', builder: (_, _) => const SizedBox()),
    ]),
  ]);
  await t.pumpWidget(ProviderScope(
    observers: [pullRefreshObserver],
    overrides: <Override>[
      authSessionProvider.overrideWithValue(
        AuthSession(token: 't', userId: 'u7', name: 'Ravi Kumar', email: 'r@x', role: role.name, employeeId: 'd1'),
      ),
      effectiveAccessProvider.overrideWithValue(Access(role, const {}, roleKey: role.name)),
      effectiveRoleProvider.overrideWithValue(role),
      isDualRoleProvider.overrideWithValue(false),
      unreadCountProvider.overrideWith((ref) async => 0),
      mailUnreadProvider.overrideWith((ref) => Stream.value(0)),
      clientChatUnreadProvider.overrideWith((ref) => Stream.value(0)),
      crmOverdueCasesProvider.overrideWith((ref) async => 0),
      approvalInboxProvider.overrideWith((ref) async => const []),
      leadershipOpenCountProvider.overrideWithValue(0),
      liveNotificationsProvider.overrideWith((ref) => const Stream.empty()),
      driverJobsProvider.overrideWith((ref) async => const <FleetJob>[]),
    ],
    child: MaterialApp.router(theme: AppTheme.lightTheme, routerConfig: router),
  ));
  for (var i = 0; i < 4; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// The bar's labels that take more than one line.
List<String> _wrapped(WidgetTester t) => [
      for (final el in find.descendant(of: find.byType(NavigationBar), matching: find.byType(RichText)).evaluate())
        if (el.renderObject case final RenderParagraph p when p.text.toPlainText().trim().length > 1)
          if ({
                for (final b in p.getBoxesForSelection(
                    TextSelection(baseOffset: 0, extentOffset: p.text.toPlainText().length)))
                  b.top.round(),
              }.length >
              1)
            p.text.toPlainText(),
    ];

void main() {
  setUpAll(loadRealFonts);

  for (final role in _roles) {
    for (final (width, scale) in const [(320.0, 1.3), (320.0, 1.0), (360.0, 1.3), (360.0, 1.0)]) {
      testWidgets('${role.name} at $width px, ${scale}x text: every bottom-bar label on one line', (t) async {
        await _pump(t, role, width, scale);
        expect(_wrapped(t), isEmpty);
        if (width == 360) {
          // labels that fit: the bar's text size is the user's
          final bar = t.element(find.byType(NavigationBar));
          expect(MediaQuery.textScalerOf(bar).scale(10), closeTo(10 * scale, 0.001));
        }
      });
    }
  }

  testWidgets('sales at 320 px, 1.3x: the bar is only as much smaller as "Bookings" needs', (t) async {
    await _pump(t, AppRole.sales, 320, 1.3);
    final scaled = MediaQuery.textScalerOf(t.element(find.byType(NavigationBar))).scale(10);
    expect(scaled, inExclusiveRange(10, 13), reason: 'smaller than 1.3x, never below the normal size');
    expect(_wrapped(t), isEmpty);
  });
}
