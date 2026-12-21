// Manage booking on phones (audit rows 20, 22, 23, 24, 50). Desktop: golden 'manage booking (BK-1001)'.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/widgets/side_scroll_hint.dart';

import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

PhoneScreen get _screen =>
    phoneScreens().firstWhere((s) => s.name == 'manage booking');

void main() {
  setUpAll(loadRealFonts);

  // Row 20: the header actions (Print, WhatsApp, Mail, Review…) scroll sideways; at 430 px "WhatsApp" was cut with no sign of
  // more. Now the edge fades and "Swipe for more →" shows under them.
  for (final config in const [
    phone360,
    PhoneConfig('430x932', Size(430, 932), 1),
  ]) {
    testWidgets(
      '${config.label}: the header actions say there are more to swipe to',
      (t) async {
        final run = await pumpPhoneScreen(
          t,
          _screen,
          config,
          inspect: (t) {
            final print = find.text('Print');
            expect(print, findsOneWidget);
            final hint = find.ancestor(
              of: print,
              matching: find.byType(SideScrollHint),
            );
            expect(hint, findsOneWidget);
            expect(
              find.descendant(
                of: hint,
                matching: find.text(SideScrollHint.hintText),
              ),
              findsOneWidget,
            );
          },
        );
        expect(run.summaries, isEmpty, reason: 'no overflow');
      },
    );
  }

  // Row 22: a package row left ~55 px for its name beside the price and three small icons. On phones the price is under the
  // name and edit / PDF / remove are in one ⋯ menu.
  testWidgets(
    '360x800: a package row gives its name the room; its actions are in a menu',
    (t) async {
      final run = await pumpPhoneScreen(
        t,
        _screen,
        phone360,
        inspect: (t) async {
          final menu = find.byKey(
            const Key('package_menu_0'),
            skipOffstage: false,
          );
          expect(menu, findsOneWidget);
          await t.ensureVisible(menu);
          await t.pump();
          expect(
            find.byTooltip('Print single PDF'),
            findsNothing,
            reason: 'no small icons on the row',
          );
          // the name column: from after the checkbox to before the menu
          final row = find.ancestor(of: menu, matching: find.byType(Row)).first;
          final name = find
              .descendant(of: row, matching: find.byType(Expanded))
              .first;
          expect(
            t.getRect(name).width,
            greaterThan(120),
            reason: "was about 55 px",
          );
          await t.tap(menu);
          await t.pumpAndSettle();
          expect(find.text('Print single PDF'), findsOneWidget);
          await t.tapAt(const Offset(10, 10));
          await t.pumpAndSettle();
        },
      );
      expect(run.summaries, isEmpty, reason: 'no overflow');
    },
  );
}
