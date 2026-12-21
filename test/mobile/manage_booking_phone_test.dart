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
            greaterThan(100),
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

  // Row 23: the Logistics & Location grid went to one column only below 400 px, so 412–599 px phones got two cramped columns.
  // Row 24 (not a bug): a look card's remove (✕) is a 16 px icon with no padding, but Material pads its tap area to 48 px on
  // phones; this keeps it that way.
  testWidgets(
    '560x900: Logistics is one column; a look\'s remove keeps a 48 px tap area',
    (t) async {
      final run = await pumpPhoneScreen(
        t,
        _screen,
        const PhoneConfig('560x900', Size(560, 900), 1),
        inspect: (t) async {
          final logistics = find.text(
            'Logistics & Location',
            skipOffstage: false,
          );
          await t.ensureVisible(logistics);
          await t.pump();
          await t.tap(logistics);
          await t.pumpAndSettle();
          final grids = find.byWidgetPredicate(
            (w) =>
                w is GridView &&
                w.gridDelegate is SliverGridDelegateWithFixedCrossAxisCount,
            skipOffstage: false,
          );
          final counts = [
            for (final e in grids.evaluate())
              ((e.widget as GridView).gridDelegate
                      as SliverGridDelegateWithFixedCrossAxisCount)
                  .crossAxisCount,
          ];
          expect(counts, isNotEmpty);
          expect(
            counts.every((c) => c == 1),
            isTrue,
            reason: 'one column on phones: $counts',
          );

          // the looks are in the collapsed "Service Specifics & Media" section

          final media = find.text(
            'Service Specifics & Media',
            skipOffstage: false,
          );

          await Scrollable.ensureVisible(t.element(media), alignment: 0.3);

          await t.pumpAndSettle();

          await t.tap(media);

          await t.pumpAndSettle();

          final looks = find.byWidgetPredicate(
            (w) => w.runtimeType.toString() == '_LookCard',
            skipOffstage: false,
          );
          final addLook = find.text('+ Add Look', skipOffstage: false);
          final before = looks.evaluate().length;
          // mid-screen: the save bar covers the bottom edge
          await Scrollable.ensureVisible(t.element(addLook), alignment: 0.5);
          await t.pumpAndSettle();
          await t.tap(addLook);
          await t.pumpAndSettle();
          expect(looks.evaluate().length, before + 1);
          final remove = find.byTooltip(
            'Remove this look',
            skipOffstage: false,
          );
          expect(remove, findsWidgets);
          await Scrollable.ensureVisible(
            t.element(remove.first),
            alignment: 0.5,
          );
          await t.pumpAndSettle();
          // the IconButton's whole box: the 40 px button and the tap padding around it
          final r = t.getRect(
            find
                .ancestor(of: remove.first, matching: find.byType(IconButton))
                .first,
          );
          expect(r.width, greaterThanOrEqualTo(48));
          expect(r.height, greaterThanOrEqualTo(48));
        },
      );
      expect(run.summaries, isEmpty, reason: 'no overflow');
    },
  );

  // Row 50: the page's cards stood against the screen edges; on phones the page has the usual 16 px sides.
  testWidgets('360x800: the page keeps 16 px from the screen edges', (t) async {
    final run = await pumpPhoneScreen(
      t,
      _screen,
      phone360,
      inspect: (t) {
        final title = find.text('Logistics & Location', skipOffstage: false);
        final page = find
            .ancestor(
              of: title,
              matching: find.byWidgetPredicate(
                (w) =>
                    w is SingleChildScrollView &&
                    w.scrollDirection == Axis.vertical,
              ),
            )
            .first;
        final body = t.getRect(
          find
              .descendant(
                of: page,
                matching: find.byType(Column),
                skipOffstage: false,
              )
              .first,
        );
        expect(body.left, greaterThanOrEqualTo(16));
        expect(body.right, lessThanOrEqualTo(360 - 16));
      },
    );
    expect(run.summaries, isEmpty, reason: 'no overflow');
  });
}
