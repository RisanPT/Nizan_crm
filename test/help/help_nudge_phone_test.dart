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
    'on a phone the nudge goes at the first touch on the page, and the touch reaches the page',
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

      await t.tap(find.byKey(const Key('pageButton')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500)); // its fade-out
      expect(taps, 1, reason: 'the touch still reaches the page');
      expect(find.text(_nudgeText), findsNothing);
    },
  );
}
