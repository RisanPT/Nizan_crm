// Audit row 27: on a phone the leads page built every lead card of the page at once, in one Column under the add-lead card,
// the stats and the filters. Now the page is one CustomScrollView and the cards are a SliverList, built as they scroll in;
// the header, stats, filters and the pager are unchanged. (Desktop and tablet keep the Column: the "sales leads" desktop
// goldens.)
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/features/sales/presentation/screens/sales_workspace_screen.dart';

import '../layout_overflow/fixtures.dart';
import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

/// A full page: 20 leads of 57 (3 pages).
Object? _api(RequestOptions r) {
  if (r.path == '/leads') {
    final first = fakeApi(r)! as Map<String, dynamic>;
    return {
      ...first,
      ...page([for (var i = 0; i < 20; i++) lead(i)]),
      'totalItems': 57,
      'totalPages': 3,
    };
  }
  return fakeApi(r);
}

PhoneScreen _screen() => PhoneScreen(
  name: 'sales leads',
  file: 'lib/features/sales/presentation/screens/sales_leads_screen.dart',
  route: '/sales/leads',
  session: session('sales'),
  api: _api,
  build: (_) => const SalesWorkspaceScreen(),
);

/// One ⋯ button per lead card.
Finder get _cards => find.byTooltip('More actions');

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [phone360, phone360Large]) {
    testWidgets('${config.label}: lead cards are built as they scroll in; the pager is still at the end', (t) async {
      late int builtAtTop;
      late bool lazy;
      var pagerAtEnd = false;
      final run = await pumpPhoneScreen(
        t,
        _screen(),
        config,
        inspect: (t) async {
          lazy = find.byType(CustomScrollView).evaluate().isNotEmpty;
          builtAtTop = _cards.evaluate().length;
          // to the end of the page: the pager is there and works
          final page = t.state<ScrollableState>(
            find.ancestor(of: find.text('All Leads'), matching: find.byType(Scrollable)).first,
          );
          for (var i = 0; i < 60 && page.position.pixels < page.position.maxScrollExtent; i++) {
            page.position.jumpTo((page.position.pixels + 600).clamp(0, page.position.maxScrollExtent));
            await t.pump(const Duration(milliseconds: 50));
          }
          await t.pump(const Duration(milliseconds: 200));
          pagerAtEnd = find.text('Page 1 of 3').evaluate().isNotEmpty;
        },
      );
      expect(run.summaries, isEmpty);
      expect(lazy, isTrue, reason: 'the page is one CustomScrollView on phones');
      expect(builtAtTop, lessThan(20), reason: 'not every card of the page is built before it is scrolled to');
      expect(pagerAtEnd, isTrue);
    });
  }
}
