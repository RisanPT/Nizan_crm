// Phase 2, audit row 3: on a phone each lead card had up to 8 icon actions of 32x32 px, with Edit beside Delete. Now the 3 main
// actions (Call, WhatsApp, Record Outcome) are 44 px and the rest sit in a ⋯ menu, Delete last. (Desktop: test/goldens
// "sales leads" keeps the row of icons.)
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/features/sales/presentation/screens/sales_workspace_screen.dart';

import '../layout_overflow/fixtures.dart';
import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

PhoneScreen _screen() => PhoneScreen(
  name: 'sales leads',
  file: 'lib/features/sales/presentation/screens/sales_workspace_screen.dart',
  route: '/sales/leads',
  session: session('sales'),
  api: fakeApi,
  build: (_) => const SalesWorkspaceScreen(),
);

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [phone360, phone360Large]) {
    testWidgets(
      '${config.label}: 3 main actions at 44 px; the rest in the ⋯ menu, Delete last',
      (t) async {
        final sizes = <String, Size>{};
        var menu = <String>[];
        final run = await pumpPhoneScreen(
          t,
          _screen(),
          config,
          inspect: (t) async {
            // the cards are built as they scroll in (audit row 27): scroll down until the first one is built
            final page = t.state<ScrollableState>(
              find.ancestor(of: find.text('All Leads'), matching: find.byType(Scrollable)).first,
            );
            for (var i = 0; i < 20 && find.byTooltip('Record Outcome').evaluate().isEmpty; i++) {
              page.position.jumpTo(page.position.pixels + 300);
              await t.pump(const Duration(milliseconds: 50));
            }
            await t.ensureVisible(find.byTooltip('Record Outcome').first);
            await t.pump(const Duration(milliseconds: 100));
            for (final name in const [
              'Call (Cloud/SIM)',
              'WhatsApp Message',
              'Record Outcome',
            ]) {
              sizes[name] = t.getSize(find.byTooltip(name).first);
            }
            expect(
              find.byTooltip('Delete'),
              findsNothing,
              reason: 'no Delete icon on the card',
            );
            expect(find.byTooltip('Edit'), findsNothing);
            final more = find.byTooltip('More actions').first;
            await t.ensureVisible(more);
            await t.pump();
            await t.tap(more);
            for (var i = 0; i < 5; i++) {
              await t.pump(const Duration(milliseconds: 100));
            }
            menu = [
              for (final item in t.widgetList<PopupMenuItem<Object?>>(
                find.byWidgetPredicate((w) => w is PopupMenuItem),
              ))
                t
                        .widget<Text>(
                          find
                              .descendant(
                                of: find.byWidget(item),
                                matching: find.byType(Text),
                              )
                              .first,
                        )
                        .data ??
                    '',
            ];
            await t.tapAt(const Offset(4, 4));
            for (var i = 0; i < 5; i++) {
              await t.pump(const Duration(milliseconds: 100));
            }
          },
        );
        expect(run.summaries, isEmpty);
        for (final e in sizes.entries) {
          expect(e.value.width, greaterThanOrEqualTo(44), reason: e.key);
          expect(e.value.height, greaterThanOrEqualTo(44), reason: e.key);
        }
        expect(menu.first, 'View Details');
        expect(menu, containsAll(['Edit', 'Delete']));
        expect(menu.last, 'Delete');
      },
    );
  }
}
