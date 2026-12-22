// Phase 4 item "Clients filter fold" (seen in the Phase 2 after-shots): on phones the Status, Event date and Date added
// filters filled most of the first screen before the first client. They now fold under one "Filters" row (closed at
// first; it says how many are on); search, sort and the stat cards stay. Desktop: unchanged ("clients directory" golden).
// Folded, they free 290–425 px. Also: the status pill under a client's name ran 23 px over at 320 px, 1.3× (on phones it
// now shrinks to fit).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_overflow/fixtures.dart' show clientNames;
import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

Future<void> _steps(WidgetTester t, [int n = 5]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [phone360, phone360Large, PhoneConfig('320x640 @1.3x', Size(320, 640), 1.3)]) {
    testWidgets('${config.label}: filters folded; the first client on the first screen; open, pick, count', (t) async {
      late bool statusShownAtFirst, statusShownOpen;
      late double firstClientTop, screenHeight, foldedHeight, openHeight;
      late List<String> badges;
      final run = await pumpPhoneScreen(
        t,
        phoneScreens().firstWhere((s) => s.name == 'clients list'),
        config,
        inspect: (t) async {
          screenHeight = t.view.physicalSize.height / t.view.devicePixelRatio;
          statusShownAtFirst = find.text('STATUS').evaluate().isNotEmpty;
          final first = find.text(clientNames[0]);
          firstClientTop = first.evaluate().isEmpty ? double.infinity : t.getRect(first.first).top;
          final toggle = find.byKey(const Key('clients_filters_toggle'));
          await t.ensureVisible(toggle);
          await t.pump();
          expect(t.getSize(toggle).height, greaterThanOrEqualTo(48));
          final toolbar = find.ancestor(
            of: toggle,
            matching: find.byWidgetPredicate((w) => w.runtimeType.toString() == '_Card'),
          );
          foldedHeight = t.getSize(toolbar.first).height;
          await t.tap(toggle);
          await _steps(t);
          openHeight = t.getSize(toolbar.first).height;
          statusShownOpen = find.text('STATUS').evaluate().isNotEmpty && find.text('EVENT DATE').evaluate().isNotEmpty;
          // the Status chip (the stat card says "Prospects"; client rows show their status too)
          final prospect = find.descendant(
            of: find.ancestor(of: find.text('STATUS'), matching: find.byType(Column)).first,
            matching: find.text('Prospect'),
          );
          await t.ensureVisible(prospect);
          await t.pump();
          await t.tap(prospect);
          await _steps(t);
          await t.ensureVisible(toggle);
          await t.pump();
          await t.tap(toggle);
          await _steps(t);
          badges = [
            for (final w in t.widgetList<Text>(find.descendant(of: toggle, matching: find.byType(Text)))) w.data ?? '',
          ];
        },
      );
      expect(run.summaries, isEmpty);
      expect(statusShownAtFirst, isFalse, reason: 'the filters start folded');
      expect(openHeight - foldedHeight, greaterThan(150), reason: 'folded, the filters free over 150 px');
      if (screenHeight >= 800) {
        // a 640 px phone at 1.3× is filled by the header and the stat cards alone
        expect(firstClientTop, lessThan(screenHeight), reason: 'the first client starts on the first screen');
      }
      expect(statusShownOpen, isTrue, reason: 'the row opens them');
      expect(badges, contains('1 on'), reason: 'folded again, it says a filter is on');
    });
  }
}
