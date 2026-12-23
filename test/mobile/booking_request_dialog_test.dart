// Phase 2, audit row 2: on a phone the booking request's Accept / Reject dialog did not scroll — it filled the screen with a
// blank gap, and a long package name or 1.3x text pushed the buttons off. Now the details scroll and the buttons stay under
// them. (Desktop: the side panel keeps its layout — test/goldens "booking requests".)
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/features/bookings/presentation/screens/booking_requests_screen.dart';

import '../layout_overflow/fixtures.dart';
import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

PhoneScreen _screen() => PhoneScreen(
  name: 'booking requests',
  file:
      'lib/features/bookings/presentation/screens/booking_requests_screen.dart',
  route: '/booking/requests',
  session: session('crm'),
  api: fakeApi,
  build: (_) => const BookingRequestsScreen(),
);

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [phone360, phone360Large]) {
    testWidgets(
      '${config.label}: the dialog fits its content and its buttons are on screen',
      (t) async {
        late Rect dialog, accept, reject;
        final run = await pumpPhoneScreen(
          t,
          _screen(),
          config,
          inspect: (t) async {
            await t.tap(find.text(clientNames[1]).first);
            for (var i = 0; i < 10; i++) {
              await t.pump(const Duration(milliseconds: 100));
            }
            dialog = t.getRect(
              find
                  .descendant(
                    of: find.byType(Dialog),
                    matching: find.byType(Card),
                  )
                  .first,
            );
            accept = t.getRect(find.text('Accept & Confirm'));
            reject = t.getRect(find.text('Reject').last);
            // the details scroll: the last one can be reached
            await t.dragUntilVisible(
              find.text('ADVANCE'),
              find.byType(SingleChildScrollView).last,
              const Offset(0, -200),
            );
            await t.tapAt(const Offset(4, 4)); // the barrier closes it
            for (var i = 0; i < 5; i++) {
              await t.pump(const Duration(milliseconds: 100));
            }
          },
        );
        expect(run.summaries, isEmpty);
        expect(accept.bottom, lessThanOrEqualTo(dialog.bottom));
        expect(reject.bottom, lessThanOrEqualTo(config.size.height));
        if (config.textScale == 1) {
          expect(
            dialog.height,
            lessThan(config.size.height - 2 * 20),
            reason:
                'no blank gap: it fits its content (it was stretched to the 760 maximum)',
          );
        }
      },
    );
  }
}
