// The "Need help?" nudge on a phone, left alone (mobile fix-up, Phase 1, 2026-12-18). See help_nudge_phone_test.dart.
// The "Need help?" nudge on a phone (mobile fix-up, Phase 1, 2026-12-18): it used to sit over the page for 10 s — over the
// driver's Start Trip, KPI cards. On a phone it now shows for 5 s and goes at the first touch on the page; the touch still
// reaches the page. Tablets and desktop keep 10 s.
//
// The nudge shows once per app run (a static flag), so each case runs in its own test file: the timing is in
// help_nudge_phone_timing_test.dart.
// (No pumpAndSettle: the tab's glow animates forever.)
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/features/help/presentation/help_assistant.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _nudgeText = '👋 Need help? Ask Team N';

void main() {
  testWidgets(
    'left alone on a phone, the nudge goes after 5 s (it shows 1.5 s after the page opens)',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      t.view.physicalSize = const Size(360, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      var taps = 0;
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => HelpAssistantOverlay(
              child: Scaffold(
                body: Center(
                  child: TextButton(
                    key: const Key('pageButton'),
                    onPressed: () => taps++,
                    child: const Text('Start Trip'),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
      await t.pumpWidget(
        ProviderScope(
          overrides: [authSessionProvider.overrideWithValue(null)],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await t.pump(const Duration(milliseconds: 1600));
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text(_nudgeText), findsOneWidget);
      await t.pump(const Duration(milliseconds: 3800)); // 5.9 s after it opened
      await t.pump(const Duration(milliseconds: 100));
      expect(
        find.text(_nudgeText),
        findsOneWidget,
        reason: 'still there before 5 s',
      );
      await t.pump(const Duration(milliseconds: 700)); // 6.6 s
      await t.pump(const Duration(milliseconds: 500)); // its fade-out
      expect(find.text(_nudgeText), findsNothing);
      expect(taps, 0);
    },
  );
}
