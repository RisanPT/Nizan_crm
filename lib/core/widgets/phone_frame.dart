import 'package:flutter/material.dart';

import 'package:nizan_crm/core/utils/responsive_builder.dart';

/// Phone-only, app-wide adjustments, applied once around every route (main.dart's MaterialApp.builder).
///
/// On a phone (narrower than 600 px):
///  • dialogs keep a [dialogSideMargin] side margin instead of Material's 40, so on a 360 px phone a dialog may be 328 px wide
///    instead of 280 — the fixed-width dialogs (380–460 px) were squeezed to 280;
///  • the phone's text size setting is capped at [maxTextScale]: every main phone screen is checked at that size
///    (test/layout_overflow_test.dart); bigger sizes broke fixed-height tiles. Smaller settings are kept as they are.
///    On phones narrower than [checkedWidth] the cap shrinks with the width ([maxTextScaleFor]), so text never takes
///    more of the screen than on the 360 px phone the screens are checked on (a 320 px phone: 1.16×, still larger
///    than normal). At 1.3× on 320 px, text squeezed into columns broke words letter by letter on screen after screen.
///
/// Tablets and desktop (600 px and wider) get the very same theme object and text size as before. The Theme and MediaQuery are
/// always in the tree, so crossing 600 px (resizing a window) does not rebuild the app from scratch.
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, required this.child});

  final Widget child;

  static const dialogSideMargin = 16.0;
  static const maxTextScale = 1.3;

  /// The phone width every screen is checked on at [maxTextScale].
  static const checkedWidth = 360.0;

  /// The text size cap on a phone [width] px wide: [maxTextScale] from [checkedWidth] up; narrower, in proportion to the
  /// width (never below the normal size).
  static double maxTextScaleFor(double width) =>
      width >= checkedWidth ? maxTextScale : (maxTextScale * width / checkedWidth).clamp(1.0, maxTextScale);

  // One phone theme per app theme, so a rebuild (the keyboard opening, a rotation) does not make a new ThemeData each time.
  static final _phoneThemes = Expando<ThemeData>('phoneTheme');

  static ThemeData _phoneTheme(ThemeData base) =>
      _phoneThemes[base] ??= base.copyWith(
        dialogTheme: base.dialogTheme.copyWith(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: dialogSideMargin,
            vertical: 24,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final theme = Theme.of(context);
    final phone = media.size.width < ResponsiveBreakpoints.mobile;
    return MediaQuery(
      data: phone
          ? media.copyWith(
              textScaler: media.textScaler.clamp(maxScaleFactor: maxTextScaleFor(media.size.width)),
            )
          : media,
      child: Theme(data: phone ? _phoneTheme(theme) : theme, child: child),
    );
  }
}
