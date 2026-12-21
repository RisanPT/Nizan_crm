// Audit row 41 (not a bug): Artist Finance's icon buttons (verify / reject at 36 px, close and clear-date with no padding)
// look small, but on phones Material pads every IconButton's tap area to 48 px. This keeps it that way, as the artist and as
// Accounts (who verifies and rejects).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

void main() {
  setUpAll(loadRealFonts);
  final base = phoneScreens().firstWhere((s) => s.name == 'artist finance');

  for (final role in const ['artist', 'accounts']) {
    testWidgets('360x800 as $role: every icon button has a 48 px tap area', (
      t,
    ) async {
      final screen = PhoneScreen(
        name: base.name,
        file: base.file,
        route: base.route,
        session: session(role),
        api: base.api,
        build: base.build,
      );
      var seen = 0;
      final run = await pumpPhoneScreen(
        t,
        screen,
        phone360,
        inspect: (t) {
          for (final e in find.byType(IconButton).hitTestable().evaluate()) {
            final box = e.renderObject! as RenderBox;
            final tip = (e.widget as IconButton).tooltip ?? '(no tooltip)';
            expect(box.size.width, greaterThanOrEqualTo(48), reason: tip);
            expect(box.size.height, greaterThanOrEqualTo(48), reason: tip);
            seen++;
          }
        },
      );
      expect(seen, greaterThan(0));
      expect(run.summaries, isEmpty, reason: 'no overflow');
    });
  }
}
