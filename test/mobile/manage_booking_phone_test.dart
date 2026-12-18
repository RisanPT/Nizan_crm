// Phase 2, audit rows 5, 6 and 21 — Manage booking on a phone:
//  #5  the floating "Save changes" covered the form's own SAVE CHANGES at the end: the form now ends with room for it;
//  #6  the core fields sat in fixed ~66 px grid tiles (an error line or 1.3x text overflowed): they now stack at their height;
//  #21 a long artist name pushed REMOVE off the row: it now shortens with "…".
// (Desktop: test/goldens "manage booking" is unchanged; the overflow check of this screen now runs in
// test/layout_overflow_test.dart.)
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/features/bookings/presentation/screens/manage_booking_screen.dart';

import '../layout_overflow/fixtures.dart';
import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

PhoneScreen _screen() => PhoneScreen(
  name: 'manage booking',
  file: 'lib/features/bookings/presentation/screens/manage_booking_screen.dart',
  route: '/booking/manage/:id',
  location: '/booking/manage/b1',
  session: session('admin'),
  api: fakeApi,
  build: (s) => ManageBookingScreen(bookingId: s.pathParameters['id'] ?? ''),
);

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [phone360, phone360Large]) {
    testWidgets(
      '${config.label}: at the end of the form the floating Save is clear of SAVE CHANGES',
      (t) async {
        late Rect fab, formSave;
        final run = await pumpPhoneScreen(
          t,
          _screen(),
          config,
          inspect: (t) async {
            final save = find.widgetWithText(ElevatedButton, 'SAVE CHANGES');
            await t.scrollUntilVisible(
              save,
              400,
              scrollable: find.byType(Scrollable).first,
            );
            // to the very end of the page
            await t.drag(find.byType(Scrollable).first, const Offset(0, -3000));
            for (var i = 0; i < 10; i++) {
              await t.pump(const Duration(milliseconds: 100));
            }
            fab = t.getRect(find.byType(FloatingActionButton));
            formSave = t.getRect(save);
          },
        );
        expect(run.summaries, isEmpty);
        expect(
          formSave.overlaps(fab),
          isFalse,
          reason: 'SAVE CHANGES $formSave under the floating Save $fab',
        );
      },
    );
  }
}
