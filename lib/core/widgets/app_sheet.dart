import 'package:flutter/material.dart';

import 'package:nizan_crm/core/utils/responsive_builder.dart';

/// Opens a bottom sheet: on tablets and desktop exactly as `showModalBottomSheet` with the same arguments; on a phone (narrower
/// than 600 px) the way a phone sheet should open.
///
/// `showModalBottomSheet` opens on the nearest navigator, which in this app is the shell's (the page area between the app bar and
/// the bottom tabs). On a phone that left the bottom tabs showing and tappable under the sheet, and the sheet got at most 9/16 of
/// the page area. Here, on a phone, the sheet:
///  • opens over the whole app (root navigator): it covers the bottom tabs and the dimmed barrier covers everything;
///  • sizes to its content up to [phoneMaxHeight] of the screen (scroll-controlled), so a long form is not cut at 9/16;
///  • stays clear of the notch and the home bar (safe area) and moves above the keyboard. Content that already pads itself by
///    `MediaQuery.viewInsetsOf(context)` keeps working: it sees no keyboard inset inside, so nothing is padded twice.
///
/// Move a sheet to this helper only together with a look at it on a phone (screenshots, keyboard up): content that relied on the
/// 9/16 cap for its height (an `Expanded` list) now gets up to [phoneMaxHeight].
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool useRootNavigator = false,
  bool useSafeArea = false,
  bool? showDragHandle,
  bool isDismissible = true,
  bool enableDrag = true,
  Color? backgroundColor,
  ShapeBorder? shape,
  Clip? clipBehavior,
  BoxConstraints? constraints,
  RouteSettings? routeSettings,
  double phoneMaxHeight = 0.9,
}) {
  if (!context.isPhone) {
    return showModalBottomSheet<T>(
      context: context,
      builder: builder,
      isScrollControlled: isScrollControlled,
      useRootNavigator: useRootNavigator,
      useSafeArea: useSafeArea,
      showDragHandle: showDragHandle,
      isDismissible: isDismissible,
      enableDrag: enableDrag,
      backgroundColor: backgroundColor,
      shape: shape,
      clipBehavior: clipBehavior,
      constraints: constraints,
      routeSettings: routeSettings,
    );
  }
  final screen = MediaQuery.sizeOf(context);
  return showModalBottomSheet<T>(
    context: context,
    builder: (sheetContext) => _PhoneSheetBody(builder: builder),
    isScrollControlled: true,
    useRootNavigator: true,
    useSafeArea: true,
    showDragHandle: showDragHandle,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    backgroundColor: backgroundColor,
    shape: shape,
    clipBehavior: clipBehavior,
    constraints: (constraints ?? const BoxConstraints()).copyWith(
      maxHeight: screen.height * phoneMaxHeight,
    ),
    routeSettings: routeSettings,
  );
}

/// Lifts the sheet's content above the keyboard, and hides the keyboard inset from the content so it is not padded twice.
class _PhoneSheetBody extends StatelessWidget {
  const _PhoneSheetBody({required this.builder});

  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: MediaQuery.removeViewInsets(
        context: context,
        removeBottom: true,
        child: Builder(builder: builder),
      ),
    );
  }
}
