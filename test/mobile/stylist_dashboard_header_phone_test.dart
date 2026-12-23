// Audit row 31: on phones the stylist dashboard's date line ("… · Whole…") and greeting ("Good after…") were cut beside the
// Report and Schedule buttons. On phones the buttons sit on a second row. Desktop: same-day golden 'stylist dashboard'.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

void main() {
  setUpAll(loadRealFonts);
  final base = phoneScreens().firstWhere((s) => s.name == 'stylist dashboard');
  // a short first name, as most are: the greeting then fits on one line
  final screen = PhoneScreen(
    name: base.name,
    file: base.file,
    route: base.route,
    session: session('stylist', name: 'Ameena Fathima'),
    api: base.api,
    build: base.build,
  );

  testWidgets(
    '360x800: the greeting and date show whole; the buttons are under them',
    (t) async {
      final run = await pumpPhoneScreen(
        t,
        screen,
        phone360,
        inspect: (t) {
          final greeting = find.textContaining(
            RegExp(r'^Good (morning|afternoon|evening), Ameena$'),
          );
          expect(greeting, findsOneWidget);
          final date = find.textContaining(
            RegExp(r'^\w{3}, \d{1,2} \w{3}  ·  (Whole team|Your calls)$'),
          );
          expect(date, findsOneWidget);
          for (final f in [greeting, date]) {
            final p = t.renderObject<RenderParagraph>(
              find.descendant(of: f, matching: find.byType(RichText)),
            );
            expect(p.didExceedMaxLines, isFalse, reason: 'shows whole');
          }
          final report = find.byKey(const Key('stylist_report_open'));
          expect(
            t.getRect(report).top,
            greaterThan(t.getRect(greeting).bottom),
            reason: 'on a second row',
          );
        },
      );
      expect(run.summaries, isEmpty, reason: 'no overflow');
    },
  );
}
