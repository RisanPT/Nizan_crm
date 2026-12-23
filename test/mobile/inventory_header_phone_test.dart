// Audit row 37: on phones the inventory page header squeezed its title beside three icon buttons and "Add" ("Stock / List"
// one word per line, the subtitle in 4 lines). The header is shared (InvHeader); on phones its actions sit on a second row.
// (Since row 44 the title itself is left to the app bar on phones; the subtitle leads.) Desktop: golden 'inventory stock'.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

void main() {
  setUpAll(loadRealFonts);
  final screen = phoneScreens().firstWhere((s) => s.name == 'inventory stock');

  for (final config in const [phone360, phone360Large]) {
    testWidgets(
      '${config.label}: the subtitle has the width; the actions are under it',
      (t) async {
        final run = await pumpPhoneScreen(
          t,
          screen,
          config,
          inspect: (t) {
            final subtitle = find.textContaining('· sorted by');
            expect(subtitle, findsOneWidget);
            final p = t.renderObject<RenderParagraph>(
              find.descendant(of: subtitle, matching: find.byType(RichText)),
            );
            final lines = p
                .getBoxesForSelection(
                  TextSelection(
                    baseOffset: 0,
                    extentOffset: p.text.toPlainText().length,
                  ),
                )
                .map((b) => b.top.round())
                .toSet();
            expect(
              lines.length,
              lessThanOrEqualTo(2),
              reason: 'was 4 lines beside the buttons',
            );
            final add = find.widgetWithText(FilledButton, 'Add');
            expect(add, findsOneWidget);
            expect(
              t.getRect(add).top,
              greaterThan(t.getRect(subtitle).bottom),
              reason: 'on a second row',
            );
          },
        );
        expect(run.summaries, isEmpty, reason: 'no overflow');
      },
    );
  }
}
