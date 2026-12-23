// Audit row 35: on the driver's Works list the POC row (name + Call) overflowed 18 px at 360 px and 84 px at 1.3× text with a
// long name. On phones the name now ends in "…" and the Call button stays whole on the card. Desktop: same-day golden
// 'driver works with jobs'.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [phone360, phone360Large]) {
    testWidgets(
      '${config.label}: a long POC name ends in "…"; Call is whole on the card',
      (t) async {
        final screen = phoneScreens().firstWhere(
          (s) => s.name == 'driver works',
        );
        final run = await pumpPhoneScreen(
          t,
          screen,
          config,
          inspect: (t) {
            final calls = find.text('Call');
            expect(calls, findsWidgets);
            for (final e in calls.evaluate()) {
              final r = t.getRect(find.byWidget(e.widget).first);
              expect(
                r.right,
                lessThanOrEqualTo(360 - 16),
                reason: 'inside the card',
              );
            }
            final name = t.widget<Text>(
              find.text('Thomas Kuruvilla Kunnumpurathu').first,
            );
            expect(name.overflow, TextOverflow.ellipsis);
          },
        );
        expect(run.summaries, isEmpty, reason: 'no overflow');
      },
    );
  }
}
