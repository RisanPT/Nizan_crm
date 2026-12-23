import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nizan_crm/features/portfolio/presentation/reels_home_screen.dart' show reelsMenuOpenProvider;
import 'package:nizan_crm/features/ceo/services/decision_service.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/app_role.dart';
import '../../core/auth/workspace.dart';
import '../../core/utils/responsive_builder.dart';
import '../../core/widgets/app_pull_to_refresh.dart';
import '../../core/theme/crm_theme.dart';
import 'accounts_menu_sheet.dart';
import 'phone_nav_labels.dart';
import 'phone_titles.dart';
import 'fleet_menu_sheet.dart';
import 'inventory_menu_sheet.dart';
import 'sales_menu_sheet.dart';
import 'sidebar.dart';
import '../../features/marketing/presentation/kit/mkt_kit.dart' show Mkt;
import '../../features/marketing/presentation/shell/marketing_sidebar.dart';
import 'workspace_switcher.dart';
import '../../features/notifications/controllers/notification_providers.dart';
import '../../features/notifications/presentation/widgets/notification_watcher.dart';

/// Tab-root screens that render their OWN AppBar — the mobile shell bar is
/// suppressed for these so they don't show two stacked bars.
// screens with their own top bar on a phone (one bar, not two stacked titles)
// (/works is NOT one: on a phone it shows the app's bar — menu, title, notifications — with only its tabs under it)
const _mobileOwnAppBarRoutes = {
  '/hr/slots',
  '/sales/home',
  '/hr/my-payslips',
  // the driver's Home and Works draw their own purple header, with the menu and bell (shell_header_buttons.dart)
  '/driver/jobs',
  '/driver/works',
  // the artist's Portfolio: its own top bar with her name, search, ＋, the bell and the menu (mobile/phone_portfolio.dart)
  '/portfolio',
};

/// Which bottom tab the CEO / Executive Director shows as selected on [location]: Home, Decisions, Money — and for every other
/// screen (projects, people, reports, the rules…) More, the tab that opens the full menu, so no tab claims a screen it does not own.
int leadershipTabIndex(String location) {
  if (location == '/ceo') return 0;
  if (location == '/ceo/decisions' || location == '/ceo/rules') return 1;
  if (location.startsWith('/accounts') || location.startsWith('/company-finance')) return 2;
  return 3;
}

/// Which bottom tab the Marketing login shows as selected on [location]: Overview, Competitors, Score, and for every other marketing screen
/// (portfolio, socials, campaigns, lead report…) More, the tab that opens the full menu, so no tab claims a screen it does not own.
int marketingTabIndex(String location) {
  if (location == '/marketing/dashboard') return 0;
  if (location.startsWith('/marketing/competitors')) return 1;
  if (location.startsWith('/marketing/scores')) return 2;
  return 3;
}

/// The Marketing login's bottom bar on a phone: Overview, Competitors, Score, and More (the full menu, as a drawer).
/// Which bottom tab an artist's phone shows as selected on [location]: Home, Works, Portfolio, Finance — and More (the tab that
/// opens the full menu) for everything else (profile, calendar, HR, leave, payslips, kit…), so Home never claims a screen it is not.
int artistTabIndex(String location) {
  if (location == '/') return 0;
  if (location == '/works') return 1;
  if (location.startsWith('/portfolio') && location != '/portfolio-submissions') return 2; // the CD's list is under Artist Gallery
  if (location == '/finance') return 3;
  return 4;
}

/// The artist's bottom tabs: a distinct icon AND its name on each (an icon alone was a guess).
List<NavigationDestination> artistDestinations() => const [
      NavigationDestination(key: Key('artist_nav_home'), icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Home'),
      NavigationDestination(key: Key('artist_nav_works'), icon: Icon(Icons.work_outline_rounded), selectedIcon: Icon(Icons.work_rounded), label: 'Works'),
      NavigationDestination(key: Key('bottom_nav_portfolio'), icon: Icon(Icons.photo_library_outlined), selectedIcon: Icon(Icons.photo_library_rounded), label: 'Portfolio'),
      NavigationDestination(
        key: Key('artist_nav_finance'),
        icon: Icon(Icons.account_balance_wallet_outlined),
        selectedIcon: Icon(Icons.account_balance_wallet_rounded),
        label: 'Finance',
      ),
      // profile, calendar, HR, leave, payslips, objectives and (with kit access) the kit: the full menu
      NavigationDestination(key: Key('artist_nav_more'), icon: Icon(Icons.menu_rounded), selectedIcon: Icon(Icons.menu_open_rounded), label: 'More'),
    ];

List<NavigationDestination> marketingDestinations() => const [
      NavigationDestination(key: Key('mkt_bar_overview'), icon: Icon(Icons.donut_small_outlined), selectedIcon: Icon(Icons.donut_small), label: 'Overview'),
      NavigationDestination(key: Key('mkt_bar_competitors'), icon: Icon(Icons.dataset_outlined), selectedIcon: Icon(Icons.dataset), label: 'Competitors'),
      NavigationDestination(key: Key('mkt_bar_score'), icon: Icon(Icons.leaderboard_outlined), selectedIcon: Icon(Icons.leaderboard), label: 'Score'),
      NavigationDestination(key: Key('mkt_bar_more'), icon: Icon(Icons.menu), selectedIcon: Icon(Icons.menu_open), label: 'More'),
    ];

/// The CEO / Executive Director's bottom bar: Home, Decisions (with the number waiting), Money, and More (the full menu).
List<NavigationDestination> leadershipDestinations(int waiting) => [
      const NavigationDestination(
        key: Key('ceo_nav_home'),
        icon: Icon(Icons.space_dashboard_outlined),
        selectedIcon: Icon(Icons.space_dashboard),
        label: 'Home',
      ),
      NavigationDestination(
        key: const Key('ceo_nav_decisions'),
        icon: Badge(key: const Key('ceo_nav_badge'), isLabelVisible: waiting > 0, label: Text('$waiting'), child: const Icon(Icons.gavel_outlined)),
        selectedIcon: Badge(isLabelVisible: waiting > 0, label: Text('$waiting'), child: const Icon(Icons.gavel)),
        label: 'Decisions',
      ),
      const NavigationDestination(
        key: Key('ceo_nav_money'),
        icon: Icon(Icons.account_balance_wallet_outlined),
        selectedIcon: Icon(Icons.account_balance_wallet),
        label: 'Money',
      ),
      const NavigationDestination(
        key: Key('ceo_nav_more'),
        icon: Icon(Icons.menu),
        selectedIcon: Icon(Icons.menu_open),
        label: 'More',
      ),
    ];

class MainLayout extends ConsumerStatefulWidget {
  final Widget child;
  final String title;

  const MainLayout({
    super.key,
    required this.child,
    required this.title,
  });

  @override
  ConsumerState<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends ConsumerState<MainLayout> {
  bool _fleetExpanded = false;
  bool _fleetUserCollapsed = false;
  bool _accountsExpanded = false;
  bool _accountsUserCollapsed = false;
  bool _operationsExpanded = false;
  bool _operationsUserCollapsed = false;
  bool _administrativeExpanded = false;
  bool _administrativeUserCollapsed = false;
  bool _inventoryExpanded = false;
  bool _inventoryUserCollapsed = false;
  bool _salesExpanded = false;
  bool _salesUserCollapsed = false;
  bool _hrExpanded = false;
  bool _hrUserCollapsed = false;
  bool _financeExpanded = false;
  bool _financeUserCollapsed = false;
  bool _itExpanded = false;
  bool _itUserCollapsed = false;
  bool _stylistExpanded = false;
  bool _stylistUserCollapsed = false;
  bool _marketingExpanded = false;
  bool _marketingUserCollapsed = false;
  bool _contentExpanded = false;
  bool _contentUserCollapsed = false;
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  int _calculateSelectedIndex(BuildContext context, AppRole role) {
    final location = GoRouterState.of(context).uri.path;
    if (role == AppRole.artist) {
      return artistTabIndex(location);
    } else if (role == AppRole.inventoryManager) {
      if (location == '/inventory') return 0;
      if (location == '/inventory/stock') return 1;
      if (location == '/inventory/kits') return 2;
      return 3; // Alerts / Expiry / Reports / Profile live in the Menu sheet.
    } else if (role == AppRole.sales) {
      if (location.startsWith('/sales/home')) return 0;
      if (location.startsWith('/sales/leads')) return 1;
      if (location == '/calendar') return 2;
      if (location.startsWith('/booking')) return 3;
      // Targets, reports, clients, profile… live in the Menu sheet.
      return 4;
    } else if (role == AppRole.fleetManager) {
      if (location.startsWith('/fleet/assignments')) return 0;
      if (location.startsWith('/fleet/vehicles')) return 1;
      if (location.startsWith('/fleet/drivers')) return 2;
      if (location == '/calendar') return 3;
      // Everything else the fleet manager can reach (profile + the fleet
      // sections that live in the "Menu" sheet) highlights the Menu tab.
      return 4;
    } else if (role == AppRole.driver) {
      if (location.startsWith('/driver/jobs')) return 0;
      if (location.startsWith('/driver/works')) return 1;
      if (location.startsWith('/driver/expenses')) return 2;
      if (location == '/profile') return 3;
    } else if (role == AppRole.ceo) {
      return leadershipTabIndex(location);
    } else if (role == AppRole.accounts) {
      if (location == '/accounts/dashboard') return 0;
      if (location.startsWith('/finance')) return 1;
      if (location == '/accounts/artist-collections') return 2;
      // Invoice / Budget / Profile live in the Menu sheet.
      return 3;
    } else if (role == AppRole.marketingAdmin) {
      return marketingTabIndex(location);
    } else if (role == AppRole.stylist) {
      if (location == '/consultations/dashboard') return 0;
      if (location.startsWith('/stylist/clients')) return 1;
      if (location.startsWith('/consultations')) return 2;
      return 0;
    } else {
      if (location == '/') return 0;
      if (location.startsWith('/clients')) return 1;
      if (location == '/calendar') return 2;
      if (location.startsWith('/booking')) return 3;
      if (location.startsWith('/finance')) return 4;
    }
    return 0;
  }

  void _onItemTapped(int index, AppRole role) {
    if (role == AppRole.artist) {
      switch (index) {
        case 0: context.go('/'); break;
        case 1: context.go('/works'); break;
        case 2: context.go('/portfolio'); break;
        case 3: context.go('/finance'); break;
        case 4: _scaffoldKey.currentState?.openDrawer(); break; // More: the full menu (profile, calendar, HR, kit…)
      }
    } else if (role == AppRole.inventoryManager) {
      switch (index) {
        case 0: context.go('/inventory'); break;
        case 1: context.go('/inventory/stock'); break;
        case 2: context.go('/inventory/kits'); break;
        case 3: showInventoryMenuSheet(context, ref); break;
      }
    } else if (role == AppRole.sales) {
      switch (index) {
        case 0: context.go('/sales/home'); break;
        case 1: context.go('/sales/leads'); break;
        case 2: context.go('/calendar'); break;
        case 3: context.go('/booking/requests'); break;
        case 4: showSalesMenuSheet(context, ref); break; // opens the menu
      }
    } else if (role == AppRole.fleetManager) {
      switch (index) {
        case 0: context.go('/fleet/assignments'); break;
        case 1: context.go('/fleet/vehicles'); break;
        case 2: context.go('/fleet/drivers'); break;
        case 3: context.go('/calendar'); break;
        case 4: showFleetMenuSheet(context, ref); break; // opens the hamburger menu
      }
    } else if (role == AppRole.driver) {
      switch (index) {
        case 0: context.go('/driver/jobs'); break;
        case 1: context.go('/driver/works'); break;
        case 2: context.go('/driver/expenses'); break;
        case 3: context.go('/profile'); break;
      }
    } else if (role == AppRole.ceo) {
      switch (index) {
        case 0: context.go('/ceo'); break;
        case 1: context.go('/ceo/decisions'); break;
        case 2: context.go('/accounts/dashboard'); break;
        case 3: _scaffoldKey.currentState?.openDrawer(); break; // More: the full menu
      }
    } else if (role == AppRole.accounts) {
      switch (index) {
        case 0: context.go('/accounts/dashboard'); break;
        case 1: context.go('/finance'); break;
        case 2: context.go('/accounts/artist-collections'); break;
        case 3: showAccountsMenuSheet(context, ref); break; // opens the menu
      }
    } else if (role == AppRole.marketingAdmin) {
      switch (index) {
        case 0: context.go('/marketing/dashboard'); break;
        case 1: context.go('/marketing/competitors'); break;
        case 2: context.go('/marketing/scores'); break;
        case 3: _scaffoldKey.currentState?.openDrawer(); break; // More: the full Marketing menu
      }
    } else if (role == AppRole.stylist) {
      switch (index) {
        case 0: context.go('/consultations/dashboard'); break;
        case 1: context.go('/stylist/clients'); break;
        case 2: context.go('/consultations'); break;
      }
    } else {
      switch (index) {
        case 0: context.go('/'); break;
        case 1: context.go('/clients'); break;
        case 2: context.go('/calendar'); break;
        case 3: context.go('/booking/requests'); break;
        case 4: context.go('/finance'); break;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = ResponsiveBuilder.isMobile(context);
    // Honour the active workspace: a dual-role artist who has switched to the
    // inventory workspace drives the inventory-manager shell, and vice-versa.
    final role = ref.watch(effectiveRoleProvider);
    // The artist's first screen, Reels: only the video and its ☰, which opens this menu as a drawer (phone AND desktop); no app bar, no
    // bottom bar, no sidebar beside it. While the menu is open the video waits (reels_home_screen.dart).
    final onReels = GoRouterState.of(context).uri.path == '/reels';
    void menuChanged(bool open) => ref.read(reelsMenuOpenProvider.notifier).state = open;
    if (onReels) {
      return Scaffold(
        key: _scaffoldKey,
        backgroundColor: Colors.black,
        onDrawerChanged: menuChanged,
        drawer: Drawer(
          width: (MediaQuery.sizeOf(context).width * 0.85).clamp(0.0, 288.0),
          backgroundColor: context.crmColors.sidebar,
          child: SafeArea(bottom: false, child: _buildSidebar()),
        ),
        body: NotificationWatcher(child: widget.child),
      );
    }

    if (isMobile) {
      // Pushed detail screens (canPop) carry their own AppBar with a back
      // button; only tab-root screens get the shell bar with the bell.
      final canPop = Navigator.of(context).canPop();
      final currentPath = GoRouterState.of(context).uri.path;
      final showShellBar =
          !canPop && !_mobileOwnAppBarRoutes.contains(currentPath);
      final unread = ref.watch(unreadCountProvider).asData?.value ?? 0;

      return Scaffold(
        key: _scaffoldKey,
        // The full role-gated sidebar as a slide-out drawer, so EVERY feature a
        // role can reach on desktop is reachable on mobile too (fixes the admin
        // shell exposing only 5 bottom-nav tabs). Opened by the AppBar hamburger.
        drawer: Drawer(
          width: (MediaQuery.sizeOf(context).width * 0.85).clamp(0.0, 288.0),
          backgroundColor: context.crmColors.sidebar,
          child: SafeArea(bottom: false, child: _buildSidebar()),
        ),
        appBar: showShellBar
            ? AppBar(
                // shrinks to fit, never cut; long titles have a shorter phone version (audit row 62)
                title: PhoneAppBarTitle(widget.title),
                actions: [
                  const WorkspaceSwitchAction(),
                  _MobileBell(
                    count: unread,
                    onPressed: () => context.go('/notifications'),
                  ),
                ],
              )
            : null,
        // pull down at the top of any page to reload it (app_pull_to_refresh.dart)
        body: SafeArea(child: AppPullToRefresh(child: NotificationWatcher(child: widget.child))),
        // every tab says what it is (the theme's alwaysShow): an icon alone was a guess; one line each, even on the
        // smallest phones at large text (phone_nav_labels.dart)
        bottomNavigationBar: PhoneNavLabelsFit(bar: NavigationBar(
          selectedIndex: _calculateSelectedIndex(context, role),
          onDestinationSelected: (index) => _onItemTapped(index, role),
          destinations: role == AppRole.artist
              ? artistDestinations()
              : role == AppRole.inventoryManager
                  ? const [
                      NavigationDestination(
                        icon: Icon(Icons.dashboard_outlined),
                        selectedIcon: Icon(Icons.dashboard),
                        label: 'Dashboard',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.list_alt_outlined),
                        selectedIcon: Icon(Icons.list_alt),
                        label: 'Stock',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.work_outline),
                        selectedIcon: Icon(Icons.work),
                        label: 'Kits',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.menu),
                        selectedIcon: Icon(Icons.menu_open),
                        label: 'Menu',
                      ),
                    ]
              : role == AppRole.sales
                  ? const [
                      NavigationDestination(
                        icon: Icon(Icons.dashboard_outlined),
                        selectedIcon: Icon(Icons.dashboard),
                        label: 'Home',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.person_add_alt_1_outlined),
                        selectedIcon: Icon(Icons.person_add_alt_1),
                        label: 'Leads',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.calendar_month_outlined),
                        selectedIcon: Icon(Icons.calendar_month),
                        label: 'Calendar',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.receipt_long_outlined),
                        selectedIcon: Icon(Icons.receipt_long),
                        label: 'Bookings',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.menu),
                        selectedIcon: Icon(Icons.menu_open),
                        label: 'Menu',
                      ),
                    ]
                  : role == AppRole.fleetManager
                      ? const [
                          NavigationDestination(
                            icon: Icon(Icons.assignment_outlined),
                            selectedIcon: Icon(Icons.assignment),
                            label: 'Assign',
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.directions_car_outlined),
                            selectedIcon: Icon(Icons.directions_car),
                            label: 'Cars',
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.badge_outlined),
                            selectedIcon: Icon(Icons.badge),
                            label: 'Drivers',
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.calendar_month_outlined),
                            selectedIcon: Icon(Icons.calendar_month),
                            label: 'Calendar',
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.menu),
                            selectedIcon: Icon(Icons.menu_open),
                            label: 'Menu',
                          ),
                        ]
                  : role == AppRole.driver
                      ? const [
                          NavigationDestination(
                            icon: Icon(Icons.dashboard_outlined),
                            selectedIcon: Icon(Icons.dashboard),
                            label: 'Home',
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.list_alt_outlined),
                            selectedIcon: Icon(Icons.list_alt),
                            label: 'Works',
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.receipt_long_outlined),
                            selectedIcon: Icon(Icons.receipt_long),
                            label: 'Expense',
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.person_outline),
                            selectedIcon: Icon(Icons.person),
                            label: 'Profile',
                          ),
                        ]
                      : role == AppRole.ceo
                          ? leadershipDestinations(ref.watch(leadershipOpenCountProvider))
                      : role == AppRole.accounts
                          ? const [
                              NavigationDestination(
                                icon: Icon(Icons.donut_small_outlined),
                                selectedIcon: Icon(Icons.donut_small),
                                label: 'Dashboard',
                              ),
                              NavigationDestination(
                                icon: Icon(Icons.receipt_outlined),
                                selectedIcon: Icon(Icons.receipt),
                                label: 'Finance',
                              ),
                              NavigationDestination(
                                icon: Icon(
                                    Icons.account_balance_wallet_outlined),
                                selectedIcon:
                                    Icon(Icons.account_balance_wallet),
                                label: 'Collection',
                              ),
                              NavigationDestination(
                                icon: Icon(Icons.menu),
                                selectedIcon: Icon(Icons.menu_open),
                                label: 'Menu',
                              ),
                            ]
                          : role == AppRole.marketingAdmin
                          ? marketingDestinations()
                          : role == AppRole.stylist
                          ? const [
                              NavigationDestination(
                                icon: Icon(Icons.dashboard_outlined),
                                selectedIcon: Icon(Icons.dashboard),
                                label: 'Dashboard',
                              ),
                              NavigationDestination(
                                icon: Icon(Icons.people_alt_outlined),
                                selectedIcon: Icon(Icons.people_alt),
                                label: 'Clients',
                              ),
                              NavigationDestination(
                                icon: Icon(Icons.calendar_month_outlined),
                                selectedIcon: Icon(Icons.calendar_month),
                                label: 'Calendar',
                              ),
                            ]
                          : const [
                          NavigationDestination(
                            icon: Icon(Icons.dashboard_outlined),
                            selectedIcon: Icon(Icons.dashboard),
                            label: 'Home',
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.people_outline),
                            selectedIcon: Icon(Icons.people),
                            label: 'Clients',
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.calendar_month_outlined),
                            selectedIcon: Icon(Icons.calendar_month),
                            label: 'Calendar',
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.receipt_long_outlined),
                            selectedIcon: Icon(Icons.receipt_long),
                            label: 'Bookings',
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.account_balance_wallet_outlined),
                            selectedIcon: Icon(Icons.account_balance_wallet),
                            label: 'Finance',
                          ),
                        ],
        )),
      );
    }

    return Scaffold(
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildSidebar(),
          Expanded(
            child: Container(
              color: _inMarketing() ? Mkt.bg : null,
              padding: _inMarketing() ? const EdgeInsets.only(top: 14) : const EdgeInsets.all(24.0),
              // a tablet (the phone app on a big screen) can pull to reload too; not the desktop / web
              child: AppPullToRefresh(
                enabled: !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS),
                child: NotificationWatcher(child: widget.child),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// True on the Marketing login and on any /marketing screen: they use the Marketing ERP shell.
  bool _inMarketing() {
    final role = ref.watch(effectiveRoleProvider);
    final path = GoRouterState.of(context).uri.path;
    return role == AppRole.marketingAdmin || path.startsWith('/marketing');
  }

  /// The full role-gated navigation sidebar. Rendered inline on desktop/tablet
  /// and as a Drawer on mobile, so every feature a role can access stays
  /// reachable on phones (including foldables) — not just the bottom-nav tabs.
  Widget _buildSidebar() {
    // The Marketing ERP has its own menu (the one in the marketing team's document): the Marketing login always gets it, and anyone
    // else gets it while they are inside /marketing (with a "Main menu" way back).
    if (_inMarketing()) return const MarketingSidebar();
    return Sidebar(
      fleetExpanded: _fleetExpanded,
      fleetUserCollapsed: _fleetUserCollapsed,
      onFleetExpandToggle: (expanded) {
        setState(() {
          _fleetExpanded = expanded;
          _fleetUserCollapsed = !expanded;
        });
      },
      accountsExpanded: _accountsExpanded,
      accountsUserCollapsed: _accountsUserCollapsed,
      onAccountsExpandToggle: (expanded) {
        setState(() {
          _accountsExpanded = expanded;
          _accountsUserCollapsed = !expanded;
        });
      },
      operationsExpanded: _operationsExpanded,
      operationsUserCollapsed: _operationsUserCollapsed,
      onOperationsExpandToggle: (expanded) {
        setState(() {
          _operationsExpanded = expanded;
          _operationsUserCollapsed = !expanded;
        });
      },
      administrativeExpanded: _administrativeExpanded,
      administrativeUserCollapsed: _administrativeUserCollapsed,
      onAdministrativeExpandToggle: (expanded) {
        setState(() {
          _administrativeExpanded = expanded;
          _administrativeUserCollapsed = !expanded;
        });
      },
      inventoryExpanded: _inventoryExpanded,
      inventoryUserCollapsed: _inventoryUserCollapsed,
      onInventoryExpandToggle: (expanded) {
        setState(() {
          _inventoryExpanded = expanded;
          _inventoryUserCollapsed = !expanded;
        });
      },
      salesExpanded: _salesExpanded,
      salesUserCollapsed: _salesUserCollapsed,
      onSalesExpandToggle: (expanded) {
        setState(() {
          _salesExpanded = expanded;
          _salesUserCollapsed = !expanded;
        });
      },
      hrExpanded: _hrExpanded,
      hrUserCollapsed: _hrUserCollapsed,
      onHrExpandToggle: (expanded) {
        setState(() {
          _hrExpanded = expanded;
          _hrUserCollapsed = !expanded;
        });
      },
      financeExpanded: _financeExpanded,
      financeUserCollapsed: _financeUserCollapsed,
      onFinanceExpandToggle: (expanded) {
        setState(() {
          _financeExpanded = expanded;
          _financeUserCollapsed = !expanded;
        });
      },
      itExpanded: _itExpanded,
      itUserCollapsed: _itUserCollapsed,
      onItExpandToggle: (expanded) {
        setState(() {
          _itExpanded = expanded;
          _itUserCollapsed = !expanded;
        });
      },
      stylistExpanded: _stylistExpanded,
      stylistUserCollapsed: _stylistUserCollapsed,
      onStylistExpandToggle: (expanded) {
        setState(() {
          _stylistExpanded = expanded;
          _stylistUserCollapsed = !expanded;
        });
      },
      marketingExpanded: _marketingExpanded,
      marketingUserCollapsed: _marketingUserCollapsed,
      onMarketingExpandToggle: (expanded) {
        setState(() {
          _marketingExpanded = expanded;
          _marketingUserCollapsed = !expanded;
        });
      },
      contentExpanded: _contentExpanded,
      contentUserCollapsed: _contentUserCollapsed,
      onContentExpandToggle: (expanded) {
        setState(() {
          _contentExpanded = expanded;
          _contentUserCollapsed = !expanded;
        });
      },
    );
  }
}

/// Bell + unread badge for the mobile shell app bar.
class _MobileBell extends StatelessWidget {
  final int count;
  final VoidCallback onPressed;

  const _MobileBell({required this.count, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        IconButton(
          tooltip: 'Notifications',
          icon: const Icon(Icons.notifications_none),
          onPressed: onPressed,
        ),
        if (count > 0)
          Positioned(
            right: 6,
            top: 6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.error,
                borderRadius: BorderRadius.circular(10),
              ),
              constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
              child: Text(
                count > 99 ? '99+' : '$count',
                style: const TextStyle(color: Colors.white, fontSize: 10),
                textAlign: TextAlign.center,
              ),
            ),
          ),
      ],
    );
  }
}
