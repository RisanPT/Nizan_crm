// Audit row 63 (code reading: "rows stack below 560, 2 columns at 560–599"): not a bug. The 560 px rule measures the row,
// not the screen, and after the page and card padding a row is under 560 px on every phone (even 599 px wide), so Phone and
// Email always stack. This test keeps it that way.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [
    phone360,
    PhoneConfig('599x900', Size(599, 900), 1.0),
    PhoneConfig('599x900 @1.3x', Size(599, 900), 1.3),
  ]) {
    testWidgets('${config.label}: Phone and Email are one under the other', (t) async {
      late Rect phone, email;
      final run = await pumpPhoneScreen(
        t,
        phoneScreens().firstWhere((s) => s.name == 'add booking'),
        config,
        inspect: (t) async {
          final field = find.widgetWithText(TextFormField, 'Phone').first;
          await t.ensureVisible(field);
          await t.pump();
          phone = t.getRect(field);
          email = t.getRect(find.widgetWithText(TextFormField, 'Email').first);
        },
      );
      expect(run.summaries, isEmpty);
      expect(email.top, greaterThan(phone.bottom), reason: 'stacked: Phone $phone, Email $email');
    });
  }
}
