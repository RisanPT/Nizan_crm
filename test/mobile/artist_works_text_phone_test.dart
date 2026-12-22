// Audit row 51 (found in code): on My Works the work card's date and time sit in one row with Spacers and no flex,
// so at 1.3× text on a narrow phone they could run past the card. That row is only built for a card without an agenda
// row (`row == null`), and My Works now builds every card from its agenda row (one per work day), so it is not reached.
// Guarded here: every agenda card (Upcoming and Completed) and the month picker, at 320 and 360 px, 1.0× and 1.3×.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/widgets/phone_frame.dart';
import 'package:nizan_crm/presentation/screens/artist_works_screen.dart';

import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [
    PhoneConfig('320x640 @1.3x', Size(320, 640), 1.3),
    phone360Large,
    phone360,
  ]) {
    testWidgets('${config.label}: My Works — every card, the Completed tab and the month picker without overflow', (t) async {
      final base = phoneScreens().firstWhere((s) => s.name == 'artist works');
      var picker = false;
      final run = await pumpPhoneScreen(
        t,
        PhoneScreen(
          name: base.name,
          file: base.file,
          route: base.route,
          session: base.session,
          api: base.api,
          // the app's phone dialog margin (MaterialApp.builder)
          build: (_) => const PhoneFrame(child: ArtistWorksScreen()),
        ),
        config,
        inspect: (t) async {
          await t.tap(find.widgetWithText(Tab, 'Completed'));
          for (var i = 0; i < 6; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
          await t.tap(find.textContaining(RegExp(r'^(January|February|March|April|May|June|July|August|September|October|November|December) \d{4}$')).first);
          for (var i = 0; i < 6; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
          picker = find.byType(Dialog).evaluate().isNotEmpty;
          await t.tapAt(const Offset(4, 4));
          for (var i = 0; i < 6; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
        },
      );
      expect(picker, isTrue, reason: 'the month picker opened');
      expect(run.summaries, isEmpty);
    });
  }
}
