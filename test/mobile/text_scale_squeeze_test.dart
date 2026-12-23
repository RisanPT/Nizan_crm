// Phase 4 text-scale pass. The overflow sweep (test/layout_overflow_test.dart) only sees widgets running past their
// box; text squeezed into a narrow column does not overflow, it breaks words letter by letter ("Thiru / van / anth…",
// "Forecas / t Sa…"). This test reads every phone screen at 360 px and 1.3× text (PhoneFrame's cap) and fails on a word
// broken across lines inside text narrower than 40 % of the screen. A long word in wide text (an email across the card)
// is not flagged: nothing fits it. It also fails on a ₹ amount cut short ("₹21…."): a figure is shown whole (scaled
// down if it must be) or not at all.
//
// The smallest phones (320 px, at the most text PhoneFrame lets through there, 1.16×) are read too: no overflow, no
// amount cut, no number broken ("12 / 84"). Words breaking there are allowed only on the known list (audit row 77:
// readable, 320 px only); anything new fails.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nizan_crm/core/widgets/phone_frame.dart';

import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

final _wordChar = RegExp(r'[A-Za-z0-9]');

/// Texts on screen with a word broken across lines while squeezed below [narrow] px.
List<String> squeezedWords(WidgetTester t, double narrow) {
  final out = <String>{};
  for (final el in find.byType(RichText).evaluate()) {
    final p = el.renderObject;
    if (p is! RenderParagraph || !p.hasSize || p.size.width == 0 || p.size.width >= narrow) continue;
    final text = p.text.toPlainText();
    for (var i = 1; i < text.length; i++) {
      if (!_wordChar.hasMatch(text[i - 1]) || !_wordChar.hasMatch(text[i])) continue;
      final before = p.getOffsetForCaret(TextPosition(offset: i, affinity: TextAffinity.upstream), Rect.zero);
      final after = p.getOffsetForCaret(TextPosition(offset: i), Rect.zero);
      if ((after.dy - before.dy).abs() > 1) {
        out.add('"${text.replaceAll('\n', ' ')}" broken at "${text.substring(i - 1, i + 1)}" '
            '(${p.size.width.toStringAsFixed(0)} px wide)');
        break;
      }
    }
  }
  return out.toList();
}

/// ₹ amounts on screen cut short by their line limit.
List<String> cutAmounts(WidgetTester t) => [
      for (final el in find.byType(RichText).evaluate())
        if (el.renderObject case final RenderParagraph p
            when p.hasSize && p.size.width > 0 && p.didExceedMaxLines && p.text.toPlainText().trimLeft().startsWith('₹'))
          '"${p.text.toPlainText()}" cut at ${p.size.width.toStringAsFixed(0)} px',
    ];

void main() {
  setUpAll(loadRealFonts);

  for (final screen in phoneScreens()) {
    testWidgets('${screen.name} @ ${phone360Large.label}: no word broken in squeezed text, no amount cut', (t) async {
      late List<String> found, cut;
      await pumpPhoneScreen(t, screen, phone360Large, inspect: (t) async {
        found = squeezedWords(t, 360 * 0.4);
        cut = cutAmounts(t);
      });
      expect(found, isEmpty, reason: found.join('\n'));
      expect(cut, isEmpty, reason: cut.join('\n'));
    });
  }

  // audit row 77: words that still break on a 320 px phone (readable; open)
  const known320 = {
    'sales home': ['Quote & Invoice'],
    'bookings list': ['Sales & Invoices'],
    'manage booking': ['Muhurtham'],
    'accounts dashboard': ['Income vs Expense Trend'],
    'driver jobs': ['Sreelakshmi Unnikrishnan Nair'],
    'driver works': ['Sreelakshmi Unnikrishnan Nair'],
  };
  final smallest = PhoneConfig('320x640 @max', const Size(320, 640), PhoneFrame.maxTextScaleFor(320));
  for (final screen in phoneScreens()) {
    testWidgets('${screen.name} @ ${smallest.label}: no overflow, no amount cut, no number broken', (t) async {
      late List<String> found, cut;
      final run = await pumpPhoneScreen(t, screen, smallest, inspect: (t) async {
        found = squeezedWords(t, 320 * 0.4);
        cut = cutAmounts(t);
      });
      expect(run.summaries, isEmpty, reason: 'no overflow');
      expect(cut, isEmpty, reason: cut.join('\n'));
      final known = known320[screen.name] ?? const <String>[];
      final unexpected = [for (final f in found) if (!known.any(f.contains)) f];
      expect(unexpected, isEmpty, reason: unexpected.join('\n'));
    });
  }
}
