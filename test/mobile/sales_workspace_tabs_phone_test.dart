// Audit row 26: on phones the Sales Workspace tab bar had an icon above every label (~72 px under the shell's own bar). On
// phones the tabs are text only. Desktop: golden 'sales leads'.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

void main() {
  setUpAll(loadRealFonts);
  final screen = phoneScreens().firstWhere((s) => s.name == 'sales leads');

  testWidgets('360x800: the tabs are text only and the bar is short', (
    t,
  ) async {
    final run = await pumpPhoneScreen(
      t,
      screen,
      phone360,
      inspect: (t) {
        final bar = find.byType(TabBar).first;
        expect(
          find.descendant(of: bar, matching: find.text('Lead Calendar')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: bar, matching: find.byType(Icon)),
          findsNothing,
        );
        expect(
          t.getRect(bar).height,
          lessThanOrEqualTo(50),
          reason: 'was ~72 px',
        );
      },
    );
    expect(run.summaries, isEmpty, reason: 'no overflow');
  });
}
