// Audit rows 39 and 40 (Booking Requests on phones). Row 39: the page touched the screen edges and "Bulk Accept (0)" always
// took a full row; now 16 px sides and Bulk Accept only once a request is ticked. Row 40: a card's checkbox was compact and
// shrink-wrapped (~32 px); now the usual 48 px. Desktop: golden 'booking requests'.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

void main() {
  setUpAll(loadRealFonts);
  final screen = phoneScreens().firstWhere((s) => s.name == 'booking requests');

  testWidgets(
    '360x800: 16 px sides; Bulk Accept only after ticking; 48 px checkboxes',
    (t) async {
      final run = await pumpPhoneScreen(
        t,
        screen,
        phone360,
        inspect: (t) async {
          final newBooking = find.text('New Booking');
          expect(newBooking, findsOneWidget);
          final button = find
              .ancestor(of: newBooking, matching: find.byType(SizedBox))
              .first;
          expect(t.getRect(button).left, greaterThanOrEqualTo(16));
          expect(t.getRect(button).right, lessThanOrEqualTo(360 - 16));

          expect(
            find.textContaining('Bulk Accept'),
            findsNothing,
            reason: 'nothing ticked yet',
          );
          final box = find.byType(Checkbox).first;
          final r = t.getRect(box);
          expect(r.width, greaterThanOrEqualTo(48));
          expect(r.height, greaterThanOrEqualTo(48));

          await t.tap(box);
          await t.pumpAndSettle();
          expect(find.text('Bulk Accept (1)'), findsOneWidget);
        },
      );
      expect(run.summaries, isEmpty, reason: 'no overflow');
    },
  );
}
