// Audit row 58: on Cash In / Out with no entries, the floating "New entry" button covered the "No entries for this
// period." text (at 360×800 the text sat 10 px under it). On phones with no entries the empty state now carries its own
// "New entry" button (the same Cash In / Cash Out / Transfer menu) and nothing floats over it; with entries the floating
// button is back and the list's 96 px bottom padding lets the last entry scroll above it.
// Also (found here, the page wasn't in the phone set): the four total tiles had a fixed grid height and overflowed 7.8 px
// at 1.3× text; on phones they are now as tall as their text needs.
// Desktop is unchanged (desktop golden 'cash in / out').
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/features/accounts/presentation/screens/cash_transactions_screen.dart';

import '../layout_overflow/fixtures.dart' show fakeApi;
import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart' show session;

ApiRoute _api(int rows) => (RequestOptions r) {
  if (r.path == '/cash-transactions') {
    return {
      'rows': [
        for (var i = 0; i < rows; i++)
          {
            '_id': 't$i',
            'type': i.isEven ? 'in' : 'out',
            'date': '2026-12-${(i % 20 + 1).toString().padLeft(2, '0')}T10:00:00.000Z',
            'amount': 1500 + i * 250,
            'paymentMode': 'cash',
            'party': 'Party $i',
            'notes': 'Entry $i',
          },
      ],
      'totals': {'moneyIn': 12500, 'moneyOut': 4300, 'net': 8200, 'transfer': 0},
    };
  }
  if (r.path == '/cash-transactions/accounts') return <Object>[];
  return fakeApi(r);
};

PhoneScreen _screen(int rows) => PhoneScreen(
  name: 'cash in / out',
  file: 'lib/features/accounts/presentation/screens/cash_transactions_screen.dart',
  route: '/accounts/transactions',
  title: 'Cash In / Out',
  session: session('accounts'),
  api: _api(rows),
  build: (_) => const CashTransactionsScreen(),
);

const _configs = [
  phone360,
  phone360Large,
  PhoneConfig('390x844', Size(390, 844), 1.0),
  PhoneConfig('412x915', Size(412, 915), 1.0),
  PhoneConfig('360x690', Size(360, 690), 1.0),
];

void main() {
  setUpAll(loadRealFonts);

  for (final config in _configs) {
    testWidgets('${config.label}: no entries — nothing floats over the message; its own New entry opens the menu', (t) async {
      late bool floating;
      late Rect text, button;
      final menu = <String>[];
      final run = await pumpPhoneScreen(
        t,
        _screen(0),
        config,
        inspect: (t) async {
          floating = find.byType(FloatingActionButton).evaluate().isNotEmpty;
          final b = find.byKey(const Key('cash_empty_new_entry'));
          await t.ensureVisible(b);
          await t.pump();
          text = t.getRect(find.text('No entries for this period.'));
          button = t.getRect(b);
          await t.tap(b);
          for (var i = 0; i < 5; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
          for (final item in const ['Cash In', 'Cash Out', 'Transfer']) {
            if (find.widgetWithText(ListTile, item).evaluate().isNotEmpty) menu.add(item);
          }
          await t.tapAt(const Offset(4, 4));
          for (var i = 0; i < 5; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
        },
      );
      expect(run.summaries, isEmpty);
      expect(floating, isFalse, reason: 'no floating button over the empty state');
      expect(button.top, greaterThan(text.bottom), reason: 'the button is under the message');
      expect(button.height, greaterThanOrEqualTo(48));
      expect(menu, ['Cash In', 'Cash Out', 'Transfer']);
    });
  }

  for (final config in const [phone360, phone360Large]) {
    testWidgets('${config.label}: with entries the floating button is back and the last entry scrolls above it', (t) async {
      late Rect fab, last;
      final run = await pumpPhoneScreen(
        t,
        _screen(12),
        config,
        inspect: (t) async {
          final list = t.state<ScrollableState>(
            find.descendant(of: find.byType(CashTransactionsScreen), matching: find.byType(Scrollable)).first,
          );
          list.position.jumpTo(list.position.maxScrollExtent);
          for (var i = 0; i < 5; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
          fab = t.getRect(find.byType(FloatingActionButton));
          last = t.getRect(find.textContaining('Entry 11').last);
        },
      );
      expect(run.summaries, isEmpty);
      expect(last.bottom, lessThanOrEqualTo(fab.top), reason: 'last entry $last, button $fab');
    });
  }
}
