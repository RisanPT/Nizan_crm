// Phase 2, audit row 4: on a phone the lead's Record Outcome dialog put Cancel and "Request Lost Approval" in one row that needs
// ~290 px in a ~232 px body, so the main button was cut off. Now they stack (main one on top) when they don't fit. (Desktop:
// one row as before.)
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

Future<void> _steps(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [phone360, phone360Large]) {
    testWidgets(
      '${config.label}: Lost → "Request Lost Approval" fits, above Cancel',
      (t) async {
        late Rect dialog, main, cancel;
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
            final record = find.byTooltip('Record Outcome').first;
            await t.ensureVisible(record);
            await _steps(t, 3);
            await t.tap(record);
            await _steps(t);
            await t.tap(find.text('Select Status / Outcome *'));
            await _steps(t);
            await t.tap(find.text('Lost').last);
            await _steps(t);
            final button = find.widgetWithText(
              ElevatedButton,
              'Request Lost Approval',
            );
            await t.ensureVisible(button);
            await _steps(t, 3);
            dialog = t.getRect(
              find
                  .descendant(
                    of: find.byType(Dialog),
                    matching: find.byType(Container),
                  )
                  .first,
            );
            main = t.getRect(button);
            cancel = t.getRect(find.widgetWithText(TextButton, 'Cancel'));
            await t.tap(find.widgetWithText(TextButton, 'Cancel'));
            await _steps(t);
          },
        );
        expect(run.summaries, isEmpty);
        expect(main.left, greaterThanOrEqualTo(dialog.left));
        expect(main.right, lessThanOrEqualTo(dialog.right));
        expect(cancel.right, lessThanOrEqualTo(dialog.right));
      },
    );
  }
}
