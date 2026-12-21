// Phase 2, audit rows 12-15 — Accounts → Artist Collections on a phone:
//  #12 the Collections table (680 px, actions in the last, off-screen column) is a list of cards, with the actions on each;
//  #13 the Invoice Balances table (~1225 px) is a list of cards plus a totals card;
//  #14 the pager's Previous / Next were inside a sideways scroll, off screen: they now fit on their own line;
//  #15 no breadcrumb line, and a 16 px page gutter (the title and cards touched the screen edge).
// (Desktop: test/goldens "accounts collections", "…scrolled to the pager" and "…invoice balances tab" unchanged.)
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/features/accounts/presentation/screens/accounts_collections_screen.dart';

import '../layout_overflow/fixtures.dart';
import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

PhoneScreen _screen() => PhoneScreen(
  name: 'accounts collections',
  file:
      'lib/features/accounts/presentation/screens/accounts_collections_screen.dart',
  route: '/accounts/artist-collections',
  session: session('accounts'),
  api: fakeApi,
  build: (_) => const AccountsCollectionsScreen(),
);

Future<void> _steps(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// The visible tab's own list, which builds its rows lazily.
Finder _list() => find
    .byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    )
    .hitTestable()
    .first;

/// Scrolls the visible tab's list until [f] is built and on screen; false if it never is.
Future<bool> _reach(WidgetTester t, Finder f) async {
  for (var i = 0; i < 30 && f.evaluate().isEmpty; i++) {
    await t.drag(_list(), const Offset(0, -250));
    await _steps(t, 2);
  }
  if (f.evaluate().isEmpty) return false;
  await t.ensureVisible(f.first);
  await _steps(t);
  return true;
}

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [phone360, phone360Large]) {
    testWidgets(
      '${config.label}: Collections — header, cards with their actions, pager on screen',
      (t) async {
        final out = <String, Object?>{};
        late double width;
        final run = await pumpPhoneScreen(
          t,
          _screen(),
          config,
          inspect: (t) async {
            width = t.view.physicalSize.width / t.view.devicePixelRatio;
            out['breadcrumb'] = find
                .byIcon(Icons.home_outlined)
                .evaluate()
                .length;
            out['titleLeft'] = t.getRect(find.text('Finance & Invoices')).left;
            final menus = find.byTooltip('Actions');
            if (await _reach(t, menus)) {
              out['menuRight'] = t.getRect(menus.first).right;
            }
            out['tables'] = find.byType(DataTable).evaluate().length;
            final verify = find.widgetWithText(FilledButton, 'Verify');
            if (await _reach(t, verify)) {
              out['verifyRight'] = t.getRect(verify.first).right;
            }
            final next = find.widgetWithText(OutlinedButton, 'Next');
            if (await _reach(t, next)) {
              out['nextRight'] = t.getRect(next.first).right;
              out['nextHeight'] = t.getSize(next.first).height;
            }
          },
        );
        expect(run.summaries, isEmpty);
        expect(out['breadcrumb'], 0, reason: 'no breadcrumb line on phones');
        expect(
          out['titleLeft'] as double,
          greaterThanOrEqualTo(16),
          reason: 'a 16 px page gutter',
        );
        expect(out['tables'], 0, reason: 'cards, not the 680 px table');
        expect(
          out['menuRight'],
          isNotNull,
          reason: 'the cards have their ⋯ actions',
        );
        expect(
          out['menuRight'] as double,
          lessThanOrEqualTo(width),
          reason: 'each card shows its ⋯ actions',
        );
        expect(
          out['verifyRight'],
          isNotNull,
          reason: 'a pending collection has Verify / Reject on its card',
        );
        expect(out['verifyRight'] as double, lessThanOrEqualTo(width));
        expect(out['nextRight'], isNotNull);
        expect(
          out['nextRight'] as double,
          lessThanOrEqualTo(width),
          reason: 'the pager fits the screen',
        );
        expect(out['nextHeight'] as double, greaterThanOrEqualTo(44));
      },
    );

    testWidgets(
      '${config.label}: Invoice Balances — cards with their actions and a totals card',
      (t) async {
        final out = <String, Object?>{};
        late double width;
        final run = await pumpPhoneScreen(
          t,
          _screen(),
          config,
          inspect: (t) async {
            width = t.view.physicalSize.width / t.view.devicePixelRatio;
            await t.tap(find.text('Invoice Balances'));
            await _steps(t, 12);
            final menus = find.byTooltip('Actions');
            if (await _reach(t, menus)) {
              out['menuRight'] = t.getRect(menus.first).right;
            }
            final total = find.text('TOTAL');
            if (await _reach(t, total)) {
              out['totalLeft'] = t.getRect(total.first).left;
              out['totalRight'] = t.getRect(find.text('Balance ').last).right;
            }
          },
        );
        expect(run.summaries, isEmpty);
        expect(
          out['menuRight'],
          isNotNull,
          reason: 'the fixtures have verified collections',
        );
        expect(
          out['menuRight'] as double,
          lessThanOrEqualTo(width),
          reason: 'each card shows its ⋯ actions',
        );
        expect(out['totalLeft'], isNotNull);
        expect(
          out['totalLeft'] as double,
          lessThan(width / 2),
          reason: 'the totals card is on screen',
        );
        expect(out['totalRight'] as double, lessThanOrEqualTo(width));
      },
    );
  }
}
