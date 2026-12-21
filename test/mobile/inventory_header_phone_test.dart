// Audit row 37: on phones the inventory page header squeezed its title beside three icon buttons and "Add" ("Stock / List"
// one word per line, the subtitle in 4 lines). The header is shared (InvHeader); on phones its actions sit on a second row.
// Desktop: golden 'inventory stock'.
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
      '${config.label}: the title is on one line; the actions are under it',
      (t) async {
        final run = await pumpPhoneScreen(
          t,
          screen,
          config,
          inspect: (t) {
            final title = find.text('Stock List');
            expect(title, findsOneWidget);
            final p = t.renderObject<RenderParagraph>(
              find.descendant(of: title, matching: find.byType(RichText)),
            );
            final oneLine = p.getBoxesForSelection(
              TextSelection(
                baseOffset: 0,
                extentOffset: p.text.toPlainText().length,
              ),
            );
            expect(
              oneLine.map((b) => b.top.round()).toSet(),
              hasLength(1),
              reason: 'one line, was "Stock / List"',
            );
            final add = find.widgetWithText(FilledButton, 'Add');
            expect(add, findsOneWidget);
            expect(
              t.getRect(add).top,
              greaterThan(t.getRect(title).bottom),
              reason: 'on a second row',
            );
          },
        );
        expect(run.summaries, isEmpty, reason: 'no overflow');
      },
    );
  }
}
