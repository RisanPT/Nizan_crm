// For a phone screen that draws its own header where the shell's app bar would be (MainLayout's _mobileOwnAppBarRoutes):
// the two things that bar carried, the menu (the shell's drawer, the full menu) and the bell with the unread count.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nizan_crm/features/notifications/controllers/notification_providers.dart'
    show unreadCountProvider;

/// Opens the shell's drawer (the full menu): the nearest Scaffold above [context] with a drawer, past the screen's own Scaffold.
/// False when there is none.
bool openShellDrawer(BuildContext context) {
  ScaffoldState? found;
  context.visitAncestorElements((e) {
    final state = e is StatefulElement ? e.state : null;
    if (state is ScaffoldState && state.hasDrawer) {
      found = state;
      return false;
    }
    return true;
  });
  found?.openDrawer();
  return found != null;
}

/// The menu: opens the shell's drawer ([openShellDrawer]).
class ShellMenuButton extends StatelessWidget {
  const ShellMenuButton({super.key, this.color});

  final Color? color;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Menu',
    icon: Icon(Icons.menu, color: color),
    onPressed: () => openShellDrawer(context),
  );
}

/// The bell: the unread count, and Notifications on a tap.
class ShellBellButton extends ConsumerWidget {
  const ShellBellButton({super.key, this.color});

  final Color? color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(unreadCountProvider).asData?.value ?? 0;
    return IconButton(
      tooltip: 'Notifications',
      onPressed: () => context.go('/notifications'),
      icon: Badge(
        isLabelVisible: count > 0,
        label: Text(count > 99 ? '99+' : '$count'),
        child: Icon(Icons.notifications_none, color: color),
      ),
    );
  }
}
