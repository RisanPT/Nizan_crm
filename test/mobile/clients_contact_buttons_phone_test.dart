// Audit row 52: on Clients each client's Call and WhatsApp buttons were compact, a 40 px tap area. On phones they now use
// the default size, a 48 px tap area. Desktop keeps the compact buttons (desktop golden 'clients').
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [phone360, phone360Large]) {
    testWidgets('${config.label}: Call and WhatsApp have a 48 px tap area', (t) async {
      final sizes = <String, Size>{};
      final run = await pumpPhoneScreen(
        t,
        phoneScreens().firstWhere((s) => s.name == 'clients list'),
        config,
        inspect: (t) async {
          // the client cards are built as they scroll in: scroll the page (the tallest list) until the first one is
          final page = t
              .stateList<ScrollableState>(find.byType(Scrollable))
              .where((s) => s.position.axis == Axis.vertical)
              .reduce((a, b) => a.position.viewportDimension >= b.position.viewportDimension ? a : b);
          for (var i = 0; i < 20 && find.byTooltip('Call').evaluate().isEmpty; i++) {
            page.position.jumpTo(page.position.pixels + 300);
            await t.pump(const Duration(milliseconds: 50));
          }
          for (final name in const ['Call', 'WhatsApp']) {
            // the whole IconButton: the tap area Material pads around the visible button
            final button = find.ancestor(of: find.byTooltip(name).first, matching: find.byType(IconButton)).first;
            await t.ensureVisible(button);
            await t.pump();
            sizes[name] = t.getSize(button);
          }
        },
      );
      expect(run.summaries, isEmpty);
      for (final e in sizes.entries) {
        expect(e.value.width, greaterThanOrEqualTo(48), reason: e.key);
        expect(e.value.height, greaterThanOrEqualTo(48), reason: e.key);
      }
    });
  }
}
