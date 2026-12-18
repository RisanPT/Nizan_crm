// Phase 2, audit row 7: on a phone Add Booking's fixed summary bar (Total · Advance · Balance + Next, ~110 px) stayed over the
// form when the keyboard came up, leaving ~170 px of form. With the keyboard up it is now one short line: the balance and the
// main button. Without the keyboard, and on desktop, the full bar as before.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/features/bookings/presentation/screens/add_booking_screen.dart';

import '../layout_overflow/fixtures.dart';
import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

PhoneScreen _screen() => PhoneScreen(
  name: 'add booking',
  file: 'lib/features/bookings/presentation/screens/add_booking_screen.dart',
  route: '/booking/add',
  session: session('admin'),
  api: fakeApi,
  build: (_) => const AddBookingScreen(),
);

final _bar = find.byWidgetPredicate((w) => w is Material && w.elevation == 8);

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [phone360, phone360Large]) {
    testWidgets(
      '${config.label}: with the keyboard up the summary bar is one short line',
      (t) async {
        late double full, compact;
        late bool totalWithKeyboard, balanceWithKeyboard, primaryWithKeyboard;
        final run = await pumpPhoneScreen(
          t,
          _screen(),
          config,
          inspect: (t) async {
            expect(find.text('Total'), findsOneWidget);
            full = t.getSize(_bar).height;
            t.view.viewInsets = const FakeViewPadding(bottom: 300);
            for (var i = 0; i < 5; i++) {
              await t.pump(const Duration(milliseconds: 100));
            }
            compact = t.getSize(_bar).height;
            totalWithKeyboard = find.text('Total').evaluate().isNotEmpty;
            balanceWithKeyboard = find.text('Balance').evaluate().isNotEmpty;
            primaryWithKeyboard = find
                .byKey(const Key('ab_primary'))
                .evaluate()
                .isNotEmpty;
            t.view.resetViewInsets();
            for (var i = 0; i < 5; i++) {
              await t.pump(const Duration(milliseconds: 100));
            }
          },
        );
        expect(run.summaries, isEmpty);
        expect(totalWithKeyboard, isFalse);
        expect(balanceWithKeyboard, isTrue);
        expect(primaryWithKeyboard, isTrue);
        expect(compact, lessThan(full));
        expect(
          compact,
          lessThanOrEqualTo(72),
          reason: 'one line: the balance and the button',
        );
      },
    );
  }
}
