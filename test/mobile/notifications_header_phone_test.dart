// Audit row 32: on phones the Notifications header cut "4 unread" to "4 unr…" between "Mark all read" and "Clear all". On
// phones those are icon buttons with tooltips. Desktop: same-day golden 'notifications'.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

void main() {
  setUpAll(loadRealFonts);
  final screen = phoneScreens().firstWhere((s) => s.name == 'notifications');

  for (final config in const [phone360, phone360Large]) {
    testWidgets(
      '${config.label}: the unread count shows whole; the actions are icons with tooltips',
      (t) async {
        final run = await pumpPhoneScreen(
          t,
          screen,
          config,
          inspect: (t) {
            expect(find.byTooltip('Mark all read'), findsOneWidget);
            expect(find.byTooltip('Clear all'), findsOneWidget);
            final count = find.text('4 unread');
            expect(count, findsOneWidget);
            final p = t.renderObject<RenderParagraph>(
              find.descendant(of: count, matching: find.byType(RichText)),
            );
            expect(p.didExceedMaxLines, isFalse, reason: 'was "4 unr…"');
          },
        );
        expect(run.summaries, isEmpty, reason: 'no overflow');
      },
    );
  }
}
