// The phone Portfolio's look (Instagram-style profile, phones < 600 px only): every colour, text size and corner radius the
// files in this folder use. tool/check_mobile_tokens.sh fails if one is written anywhere else in mobile/.
import 'package:flutter/material.dart';

abstract final class PT {
  // ── Colours ──
  /// The page: white, no coloured block.
  static const ground = Color(0xFFFFFFFF);

  /// Hairlines between parts (the tab strip, list rows).
  static const hairline = Color(0xFFEFEFEF);

  /// Text: main and secondary.
  static const ink = Color(0xFF0F0F0F);
  static const muted = Color(0xFF737373);

  /// The one brand colour: the primary button and the selected tab only.
  static const maroon = Color(0xFF601A29);

  /// Gold: story and highlight accents only.
  static const gold = Color(0xFFC9A66B);

  /// The secondary buttons' fill (Edit profile, Share).
  static const buttonFill = Color(0xFFEFEFEF);

  /// Counts on the To add tab.
  static const alert = Color(0xFFDC2626);
  static const onAlert = Color(0xFFFFFFFF);

  /// The loading skeleton.
  static const skeleton = Color(0xFFF2F2F2);

  // ── Text sizes ──
  static const title = 20.0; // the top bar: her name
  static const stat = 17.0; // the three numbers
  static const statLabel = 13.0;
  static const name = 14.0;
  static const body = 13.5;
  static const buttonText = 13.5;
  static const small = 12.0;
  static const badge = 10.0;

  // ── Sizes ──
  static const avatar = 86.0;
  static const gutter = 16.0;
  static const buttonHeight = 36.0;
  static const tabHeight = 46.0;
  static const tapTarget = 44.0;

  // ── Corner radii ──
  static const buttonRadius = 8.0;
  static const sheetRadius = 16.0;
  static const badgeRadius = 9.0;
}
