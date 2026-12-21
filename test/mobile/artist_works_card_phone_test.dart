// Audit rows 28 and 29 (artist My Works cards on phones). Row 28: a long POC or CAPTURE chip ran past the card; now it ends
// with "…". Row 29: the bride's name was cut to ~12 letters by the time and the status; now it has two lines. Desktop: golden
// 'artist works (server day 17 November 2025)'.
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_overflow/fixtures.dart' show fakeApi;
import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

const _poc = 'Thomas Kuruvilla Kunnumpurathu Varghese (bride\'s uncle)';
const _capture = 'Arjun Photography — candid + drone team, 4 people';

void main() {
  setUpAll(loadRealFonts);
  final base = phoneScreens().firstWhere((s) => s.name == 'artist works');
  // the first work has a long POC and CAPTURE
  final screen = PhoneScreen(
    name: base.name,
    file: base.file,
    route: base.route,
    session: base.session,
    build: base.build,
    api: (r) {
      final v = fakeApi(r);
      if (r.path == '/bookings/my-works' && v is Map<String, dynamic>) {
        final items = [...(v['items'] as List)];
        final first = Map<String, dynamic>.from(items.first as Map);
        first['booking'] = {
          ...(first['booking'] as Map<String, dynamic>),
          'pocName': _poc,
          'captureStaffDetails': _capture,
        };
        items[0] = first;
        return {...v, 'items': items};
      }
      return v;
    },
  );

  testWidgets(
    '360x800: long POC / CAPTURE chips end with "…"; the name has two lines',
    (t) async {
      final run = await pumpPhoneScreen(
        t,
        screen,
        phone360,
        inspect: (t) {
          for (final text in ['POC: $_poc', 'CAPTURE: $_capture']) {
            final chip = find.text(text, skipOffstage: false);
            expect(chip, findsOneWidget, reason: text);
            final p = t.renderObject<RenderParagraph>(
              find.descendant(of: chip, matching: find.byType(RichText)),
            );
            expect(p.maxLines, 1);
            expect(
              p.didExceedMaxLines,
              isTrue,
              reason: 'ends with "…" inside the card: $text',
            );
          }
          final name = t.renderObject<RenderParagraph>(
            find
                .descendant(
                  of: find
                      .text(
                        'Sreelakshmi Unnikrishnan Nair',
                        skipOffstage: false,
                      )
                      .first,
                  matching: find.byType(RichText),
                )
                .first,
          );
          expect(name.maxLines, 2);
          expect(
            name.didExceedMaxLines,
            isFalse,
            reason: 'the whole name shows',
          );
        },
      );
      expect(run.summaries, isEmpty, reason: 'no overflow');
    },
  );
}
