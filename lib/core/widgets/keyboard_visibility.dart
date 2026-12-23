import 'package:flutter/widgets.dart';

/// Builds with whether the on-screen keyboard is up, and rebuilds when it comes or goes.
///
/// Inside a Scaffold's body `MediaQuery.viewInsetsOf` is always 0 (the Scaffold takes the keyboard off and shrinks the body
/// instead), so a page cannot tell from it that the keyboard is up. This reads the window's own insets.
class KeyboardVisibilityBuilder extends StatefulWidget {
  const KeyboardVisibilityBuilder({super.key, required this.builder});

  final Widget Function(BuildContext context, bool keyboardUp) builder;

  @override
  State<KeyboardVisibilityBuilder> createState() =>
      _KeyboardVisibilityBuilderState();
}

class _KeyboardVisibilityBuilderState extends State<KeyboardVisibilityBuilder>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, View.of(context).viewInsets.bottom > 0);
}
