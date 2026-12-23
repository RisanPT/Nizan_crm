import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/app_role.dart';
import '../../core/auth/access_control.dart';
import '../../core/auth/workspace.dart';
import '../../core/extensions/space_extension.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/routing/app_router.dart' show isRouteAllowed;
import '../../core/theme/crm_theme.dart';
import '../../core/utils/responsive_builder.dart';
import 'workspace_switcher.dart';
import '../../features/notifications/controllers/notification_providers.dart';
import 'package:nizan_crm/features/crm/services/crm_service.dart';
import 'package:nizan_crm/features/ceo/services/decision_service.dart';
import 'package:nizan_crm/features/client_chat/controllers/live_client_chat.dart';
import 'package:nizan_crm/features/sales/services/goal_service.dart';
import 'package:nizan_crm/features/sales/services/sales_target_service.dart';
import 'package:nizan_crm/features/hr/approvals/service/approval_service.dart';
import 'package:nizan_crm/features/hr/shared/hr_services_launcher.dart';
import 'package:nizan_crm/features/community/controllers/community_api_service.dart';
import 'package:nizan_crm/features/mail/controllers/mail_api_service.dart';
import 'package:nizan_crm/features/portfolio/services/reel_review_service.dart';

class Sidebar extends ConsumerWidget {
  final bool fleetExpanded;
  final bool fleetUserCollapsed;
  final ValueChanged<bool> onFleetExpandToggle;
  final bool accountsExpanded;
  final bool accountsUserCollapsed;
  final ValueChanged<bool> onAccountsExpandToggle;
  final bool operationsExpanded;
  final bool operationsUserCollapsed;
  final ValueChanged<bool> onOperationsExpandToggle;
  final bool administrativeExpanded;
  final bool administrativeUserCollapsed;
  final ValueChanged<bool> onAdministrativeExpandToggle;
  final bool inventoryExpanded;
  final bool inventoryUserCollapsed;
  final ValueChanged<bool> onInventoryExpandToggle;
  final bool salesExpanded;
  final bool salesUserCollapsed;
  final ValueChanged<bool> onSalesExpandToggle;
  final bool hrExpanded;
  final bool hrUserCollapsed;
  final ValueChanged<bool> onHrExpandToggle;
  final bool financeExpanded;
  final bool financeUserCollapsed;
  final ValueChanged<bool> onFinanceExpandToggle;
  final bool itExpanded;
  final bool itUserCollapsed;
  final ValueChanged<bool> onItExpandToggle;
  final bool stylistExpanded;
  final bool stylistUserCollapsed;
  final ValueChanged<bool> onStylistExpandToggle;
  final bool marketingExpanded;
  final bool marketingUserCollapsed;
  final ValueChanged<bool> onMarketingExpandToggle;
  final bool contentExpanded;
  final bool contentUserCollapsed;
  final ValueChanged<bool> onContentExpandToggle;

  const Sidebar({
    super.key,
    required this.fleetExpanded,
    required this.fleetUserCollapsed,
    required this.onFleetExpandToggle,
    required this.accountsExpanded,
    required this.accountsUserCollapsed,
    required this.onAccountsExpandToggle,
    required this.operationsExpanded,
    required this.operationsUserCollapsed,
    required this.onOperationsExpandToggle,
    required this.administrativeExpanded,
    required this.administrativeUserCollapsed,
    required this.onAdministrativeExpandToggle,
    required this.inventoryExpanded,
    required this.inventoryUserCollapsed,
    required this.onInventoryExpandToggle,
    required this.salesExpanded,
    required this.salesUserCollapsed,
    required this.onSalesExpandToggle,
    required this.hrExpanded,
    required this.hrUserCollapsed,
    required this.onHrExpandToggle,
    required this.financeExpanded,
    required this.financeUserCollapsed,
    required this.onFinanceExpandToggle,
    required this.itExpanded,
    required this.itUserCollapsed,
    required this.onItExpandToggle,
    required this.stylistExpanded,
    required this.stylistUserCollapsed,
    required this.onStylistExpandToggle,
    required this.marketingExpanded,
    required this.marketingUserCollapsed,
    required this.onMarketingExpandToggle,
    required this.contentExpanded,
    required this.contentUserCollapsed,
    required this.onContentExpandToggle,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final crmColors = context.crmColors;
    final isMobile = ResponsiveBuilder.isMobile(context);
    final isTablet = ResponsiveBuilder.isTablet(context);
    final currentPath = GoRouterState.of(context).uri.path;
    final session = ref.watch(authSessionProvider);
    final role = ref.watch(effectiveRoleProvider);
    final access = ref.watch(effectiveAccessProvider);
    final isFleetRoute = currentPath.startsWith('/fleet');
    // Operations (Dashboard / Artist Finance / Artist Collection / Fleet Expenses / Operations Salaries) live under Accounts.
    final isOperationsRoute = currentPath == '/accounts/operations-dashboard' ||
        currentPath == '/finance' ||
        currentPath == '/accounts/artist-collections' ||
        currentPath == '/accounts/artist-payouts' ||
        currentPath == '/accounts/fleet-expenses' ||
        currentPath == '/accounts/work-profit' ||
        currentPath == '/accounts/operations-salaries';
    // Administrative (Expenses / Subscriptions / Salaries) live under Accounts.
    final isAdministrativeRoute = currentPath == '/accounts/administrative-dashboard' ||
        currentPath == '/accounts/admin-expenses' ||
        currentPath == '/accounts/subscriptions' ||
        currentPath == '/accounts/admin-salaries' ||
        currentPath == '/accounts/attendance-payroll' ||
        currentPath == '/accounts/sales-returns' ||
        currentPath == '/accounts/hra';
    final isAccountsRoute =
        currentPath.startsWith('/accounts') || currentPath == '/finance';
    final isInventoryRoute = currentPath.startsWith('/inventory');
    final isFinanceRoute = currentPath.startsWith('/company-finance') ||
        currentPath == '/reports/analyst' ||
        currentPath == '/finance-head';
    final isItRoute = currentPath.startsWith('/it/') || currentPath.startsWith('/helpdesk');
    final isStylistRoute = currentPath.startsWith('/consultations') || currentPath.startsWith('/stylist');
    final isMarketingRoute = currentPath.startsWith('/marketing');
    final isContentRoute = currentPath.startsWith('/marketing/content');
    final isSalesRoute = currentPath.startsWith('/sales');
    // The HRMS group: full HR (staff module) or a department head (team scope —
    // each item below is filtered by the router rule, so they see only what
    // they can open).
    final showHrGroup = access.canSeeHrmsMenu;
    bool hrOk(String route) => isRouteAllowed(route, access);
    // Leave and HR Home are standalone items (HR Home for everyone, Leave for
    // ESS employees who don't get the HRMS group).
    final isHrRoute = (currentPath.startsWith('/staff') || currentPath.startsWith('/hr')) &&
        currentPath != '/hr/home' &&
        (!showHrGroup ? currentPath != '/hr/leave' : true);
    final isCollapsed = isTablet && !isMobile && !ResponsiveBuilder.isTwoPane(context);
    final effectiveFleetExpanded =
        !isCollapsed && (fleetExpanded || (isFleetRoute && !fleetUserCollapsed));
    final effectiveAccountsExpanded =
        !isCollapsed && (accountsExpanded || (isAccountsRoute && !accountsUserCollapsed));
    final effectiveOperationsExpanded = !isCollapsed &&
        (operationsExpanded || (isOperationsRoute && !operationsUserCollapsed));
    final effectiveAdministrativeExpanded = !isCollapsed &&
        (administrativeExpanded || (isAdministrativeRoute && !administrativeUserCollapsed));
    final effectiveInventoryExpanded = !isCollapsed &&
        (inventoryExpanded || (isInventoryRoute && !inventoryUserCollapsed));
    final effectiveSalesExpanded =
        !isCollapsed && (salesExpanded || (isSalesRoute && !salesUserCollapsed));
    final effectiveHrExpanded =
        !isCollapsed && (hrExpanded || (isHrRoute && !hrUserCollapsed));
    final effectiveFinanceExpanded = !isCollapsed &&
        (financeExpanded || (isFinanceRoute && !financeUserCollapsed));
    // Paired with the IT sidebar group below, which is currently commented out.
    // Uncomment both together to re-enable the IT menu.
    // ignore: unused_local_variable
    final effectiveItExpanded =
        !isCollapsed && (itExpanded || (isItRoute && !itUserCollapsed));
    final effectiveStylistExpanded = !isCollapsed &&
        (stylistExpanded || (isStylistRoute && !stylistUserCollapsed) || role == AppRole.stylist);
    final effectiveMarketingExpanded = !isCollapsed &&
        (marketingExpanded || (isMarketingRoute && !marketingUserCollapsed));
    final effectiveContentExpanded = !isCollapsed &&
        (contentExpanded || (isContentRoute && !contentUserCollapsed));
    final width = isCollapsed ? 80.0 : 250.0;

    // PROJECTS — everything to do with running projects, together: the portfolio and My Tasks (Company Projects
    // permission), each department's Monthly Objectives (every team member — the server scopes it, so it is not behind the
    // Company Projects permission), the finance head's Project budgets and HR's Manpower requests (the server decides who may
    // see and do what). [core] is false for menus that have no portfolio of their own, [header] false to sit under a heading
    // the menu already has. The CEO only looks at objectives: budgets and manpower are not his screens.
    // MY HR — self-service for every staff member (owner 2026-11-26), in the
    // artist, inventory and driver menus too: HR Home (leave balance, claims,
    // documents, learning…), my leave and my payslips. The server returns only
    // the caller's own records.
    List<Widget> selfServiceGroup() => [
      _buildSectionTitle('MY HR', isCollapsed: isCollapsed, theme: theme),
      _SidebarItem(
        icon: Icons.home_work_outlined,
        title: 'HR Home',
        isCollapsed: isCollapsed,
        isSelected: currentPath == '/hr/home',
        onTap: () => context.go('/hr/home'),
      ),
      _SidebarItem(
        icon: Icons.event_busy_outlined,
        title: 'My Leave',
        isCollapsed: isCollapsed,
        isSelected: currentPath == '/hr/leave',
        onTap: () => context.go('/hr/leave'),
      ),
      _SidebarItem(
        icon: Icons.receipt_long,
        title: 'My Payslips',
        isCollapsed: isCollapsed,
        isSelected: currentPath == '/hr/my-payslips',
        onTap: () => context.go('/hr/my-payslips'),
      ),
      // the trainings set for her (2026-12-08) — the training notification opens it too
      _SidebarItem(
        key: const Key('sidebar_my_training'),
        icon: Icons.model_training_outlined,
        title: 'My Training',
        isCollapsed: isCollapsed,
        isSelected: currentPath == '/hr/my-training',
        onTap: () => context.go('/hr/my-training'),
      ),
    ];

    List<Widget> projectGroup({bool core = true, bool header = true}) => [
      if (header) _buildSectionTitle('PROJECTS', isCollapsed: isCollapsed, theme: theme),
      if (core && access.canSeePlanning) ...[
        _SidebarItem(
          icon: Icons.hub_outlined,
          title: 'Company Projects',
          isCollapsed: isCollapsed,
          isSelected: currentPath == '/projects' || currentPath.startsWith('/projects/'),
          onTap: () => context.go('/projects'),
        ),
        _SidebarItem(
          icon: Icons.assignment_ind_outlined,
          title: 'My Tasks',
          isCollapsed: isCollapsed,
          isSelected: currentPath == '/my-tasks' || currentPath == '/it/my-tasks',
          onTap: () => context.go('/my-tasks'),
        ),
      ],
      _SidebarItem(
        icon: Icons.flag_outlined,
        title: 'Monthly Objectives',
        isCollapsed: isCollapsed,
        isSelected: currentPath.startsWith('/monthly-objectives'),
        onTap: () => context.go('/monthly-objectives'),
      ),
      // project costs waiting for the finance head
      if (!access.isCeo && (access.isFullAccess || access.roleKey == 'finance_head' || access.roleKey == 'accounts'))
        _SidebarItem(
          icon: Icons.payments_outlined,
          title: 'Project budgets',
          isCollapsed: isCollapsed,
          isSelected: currentPath.startsWith('/project-budgets'),
          onTap: () => context.go('/project-budgets'),
        ),
      // projects asking HR for more people: HR (staff access) covers them, a department head answers the ones that borrow
      // their people, a project manager follows theirs
      if (!access.isCeo && (access.isFullAccess || access.isDepartmentHead || access.canSeeStaff))
        _SidebarItem(
          icon: Icons.groups_2_outlined,
          title: 'Manpower',
          isCollapsed: isCollapsed,
          isSelected: currentPath.startsWith('/manpower'),
          onTap: () => context.go('/manpower'),
        ),
    ];

    return Container(
      width: width,
      color: crmColors.sidebar,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          16.h,
          _buildLogo(context, isCollapsed: isCollapsed),
          if (ref.watch(isDualRoleProvider)) ...[
            12.h,
            Padding(
              padding: EdgeInsets.symmetric(horizontal: isCollapsed ? 10 : 14),
              child: WorkspaceSwitchTile(collapsed: isCollapsed),
            ),
          ],
          14.h,
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              children: [
                // Notifications — available to every role.
                _SidebarItem(
                  icon: Icons.notifications_none,
                  title: 'Notifications',
                  isCollapsed: isCollapsed,
                  isSelected: currentPath == '/notifications',
                  onTap: () => context.go('/notifications'),
                  trailing: _unreadBadge(ref, crmColors, isCollapsed),
                ),
                // Internal staff mail — available to every role.
                _SidebarItem(
                  icon: Icons.mail_outline_rounded,
                  title: 'N Mail',
                  isCollapsed: isCollapsed,
                  isSelected: currentPath == '/mail' || currentPath.startsWith('/mail/'),
                  onTap: () => context.go('/mail'),
                  trailing: _mailUnreadBadge(ref, crmColors, isCollapsed),
                ),
                // Community groups — available to every role.
                _SidebarItem(
                  key: const Key('sidebar_community'),
                  icon: Icons.forum_outlined,
                  title: 'Community',
                  isCollapsed: isCollapsed,
                  isSelected: currentPath == '/community' || currentPath.startsWith('/community/'),
                  onTap: () => context.go('/community'),
                  trailing: _countBadge(ref.watch(communityUnreadProvider).asData?.value ?? 0, const Key('sidebar_community_badge'), crmColors, isCollapsed),
                ),
                // Reels to review — anyone of any department the Creative Director put on the review panel
                if (access.reelReviewer)
                  _SidebarItem(
                    key: const Key('sidebar_reel_reviews'),
                    icon: Icons.star_rate_rounded,
                    title: 'Reels to review',
                    isCollapsed: isCollapsed,
                    isSelected: currentPath == '/reel-reviews',
                    onTap: () => context.go('/reel-reviews'),
                    trailing: _reelReviewBadge(ref, crmColors, isCollapsed),
                  ),
                // Personal dashboard — the Sales Executive's landing screen.
                if (role == AppRole.sales)
                  _SidebarItem(
                    icon: Icons.dashboard_outlined,
                    title: 'My Dashboard',
                    isCollapsed: isCollapsed,
                    isSelected: currentPath == '/sales/home',
                    onTap: () => context.go('/sales/home'),
                  ),
                if (role == AppRole.artist) ...[
                  // ── ARTIST VIEW ───────────────────────────────────────────
                  // Reels — her first screen: every artist's videos, the last uploaded first (the user, 2026-12-09)
                  if (access.canSeePortfolio)
                    _SidebarItem(
                      key: const Key('sidebar_reels'),
                      icon: Icons.slow_motion_video_rounded,
                      title: 'Reels',
                      isCollapsed: isCollapsed,
                      isSelected: currentPath == '/reels',
                      onTap: () => context.go('/reels'),
                    ),
                  _SidebarItem(
                    icon: Icons.dashboard_outlined,
                    title: 'Dashboard',
                    isCollapsed: isCollapsed,
                    isSelected: currentPath == '/',
                    onTap: () => context.go('/'),
                  ),
                  _SidebarItem(
                    icon: Icons.event_note_outlined,
                    title: 'My Works',
                    isCollapsed: isCollapsed,
                    isSelected: currentPath == '/works',
                    onTap: () => context.go('/works'),
                  ),
                  if (access.canSeePortfolio)
                    _SidebarItem(
                      key: const Key('sidebar_portfolio'),
                      icon: Icons.auto_awesome_mosaic_outlined,
                      title: 'My Portfolio',
                      isCollapsed: isCollapsed,
                      isSelected: currentPath.startsWith('/portfolio') && currentPath != '/portfolio-submissions',
                      onTap: () => context.go('/portfolio'),
                    ),
                  if (access.canSeeCalendar)
                    _SidebarItem(
                      icon: Icons.calendar_month,
                      title: 'Calendar',
                      isCollapsed: isCollapsed,
                      isSelected: currentPath == '/calendar',
                      onTap: () => context.go('/calendar'),
                    ),
                  _SidebarItem(
                    icon: Icons.account_balance_wallet_outlined,
                    title: 'Finance & Claims',
                    isCollapsed: isCollapsed,
                    isSelected: currentPath.startsWith('/finance'),
                    onTap: () => context.go('/finance'),
                  ),
                  // Dual-role: an artist who also leads the team gets the
                  // org-wide Artist Head dashboard alongside their own view.
                  if (access.canSeeArtistHead) ...[
                    _SidebarItem(
                      icon: Icons.insights_outlined,
                      title: 'Artist Head',
                      isCollapsed: isCollapsed,
                      isSelected: currentPath == '/artist-head',
                      onTap: () => context.go('/artist-head'),
                    ),
                    _SidebarItem(
                      icon: Icons.groups_2_outlined,
                      title: 'Artists',
                      isCollapsed: isCollapsed,
                      isSelected:
                          currentPath.startsWith('/artist-head/artist'),
                      onTap: () => context.go('/artist-head/artists'),
                    ),
                    // The Artist Head assigns trainings (2026-12-14).
                    _SidebarItem(
                      icon: Icons.school_outlined,
                      title: 'Training',
                      isCollapsed: isCollapsed,
                      isSelected: currentPath == '/hr/lms',
                      onTap: () => context.go('/hr/lms?tab=training'),
                    ),
                  ],
                  // every artist's finished work (the Creative Director, an Artist Head who is an artist)
                  if (access.canSeeArtistGallery)
                    _SidebarItem(
                      key: const Key('sidebar_artist_gallery'),
                      icon: Icons.photo_library_outlined,
                      title: 'Artist Gallery',
                      isCollapsed: isCollapsed,
                      isSelected: currentPath == '/artist-gallery' || currentPath == '/portfolio-submissions' || currentPath == '/ready-to-post',
                      onTap: () => context.go('/artist-gallery'),
                    ),
                  // the reel review panel: who reviews (the Creative Director), sending and the results (and the Artist Head)
                  if (access.canSeePanelResults)
                    _SidebarItem(
                      key: const Key('sidebar_review_panel'),
                      icon: Icons.reviews_outlined,
                      title: 'Review panel',
                      isCollapsed: isCollapsed,
                      isSelected: currentPath == '/review-panel',
                      onTap: () => context.go('/review-panel'),
                    ),
                  // the head's reviews of the artists' work (the Artist Head, the Creative Director)
                  if (access.canReviewArtists)
                    _SidebarItem(
                      key: const Key('sidebar_head_reviews'),
                      icon: Icons.rate_review_outlined,
                      title: 'Review artists\' work',
                      isCollapsed: isCollapsed,
                      isSelected: currentPath == '/artist-head/reviews',
                      onTap: () => context.go('/artist-head/reviews'),
                    ),
                  // Dual-role: an artist who is also the Creative Director gets the creative dashboard (it opens the Marketing area, where
                  // the Creative Portfolio and Socials sit beside it)
                  if (access.creativeDirector)
                    _SidebarItem(
                      key: const Key('sidebar_creative_director'),
                      icon: Icons.palette_outlined,
                      title: 'Creative Director',
                      isCollapsed: isCollapsed,
                      isSelected: currentPath.startsWith('/marketing/creative'),
                      onTap: () => context.go('/marketing/creative'),
                    ),
                  if (session?.inventoryAccess ?? false) ...[
                    _SidebarItem(
                      icon: Icons.inventory_2_outlined,
                      title: 'My Inventory',
                      isCollapsed: isCollapsed,
                      isSelected: currentPath == '/inventory/my',
                      onTap: () => context.go('/inventory/my'),
                    ),
                    _SidebarItem(
                      icon: Icons.work_outline,
                      title: 'My Kits',
                      isCollapsed: isCollapsed,
                      isSelected: currentPath == '/inventory/kits',
                      onTap: () => context.go('/inventory/kits'),
                    ),
                  ],
                  ...selfServiceGroup(),
                  ...projectGroup(core: false),
                ] else if (role == AppRole.inventoryManager) ...[
                  // ── INVENTORY MANAGER VIEW ────────────────────────────────
                  _SidebarItem(
                    icon: Icons.dashboard_outlined,
                    title: 'Dashboard',
                    isCollapsed: isCollapsed,
                    isSelected: currentPath == '/inventory',
                    onTap: () => context.go('/inventory'),
                  ),
                  _SidebarItem(
                    icon: Icons.list_alt_outlined,
                    title: 'Stock List',
                    isCollapsed: isCollapsed,
                    isSelected: currentPath == '/inventory/stock',
                    onTap: () => context.go('/inventory/stock'),
                  ),
                  _SidebarItem(
                    icon: Icons.work_outline,
                    title: 'Staff Kits',
                    isCollapsed: isCollapsed,
                    isSelected: currentPath == '/inventory/kits',
                    onTap: () => context.go('/inventory/kits'),
                  ),
                  _SidebarItem(
                    icon: Icons.warning_amber_rounded,
                    title: 'Restock Alerts',
                    isCollapsed: isCollapsed,
                    isSelected: currentPath == '/inventory/alerts',
                    onTap: () => context.go('/inventory/alerts'),
                  ),
                  _SidebarItem(
                    icon: Icons.hourglass_bottom_outlined,
                    title: 'Expiry Tracker',
                    isCollapsed: isCollapsed,
                    isSelected: currentPath == '/inventory/expiry',
                    onTap: () => context.go('/inventory/expiry'),
                  ),
                  _SidebarItem(
                    icon: Icons.bar_chart_outlined,
                    title: 'Reports',
                    isCollapsed: isCollapsed,
                    isSelected: currentPath == '/inventory/reports',
                    onTap: () => context.go('/inventory/reports'),
                  ),
                  _SidebarItem(
                    icon: Icons.add_shopping_cart_outlined,
                    title: 'Purchases',
                    isCollapsed: isCollapsed,
                    isSelected: currentPath == '/inventory/purchases',
                    onTap: () => context.go('/inventory/purchases'),
                  ),
                  _SidebarItem(
                    icon: Icons.storefront_outlined,
                    title: 'Vendors',
                    isCollapsed: isCollapsed,
                    isSelected: currentPath == '/inventory/vendors',
                    onTap: () => context.go('/inventory/vendors'),
                  ),
                  // Extra pages ticked for this role in Roles & Permissions.
                  // Only when the role has configured permissions — a dual-role
                  // artist in the inventory workspace keeps the plain menu.
                  if (access.granted.isNotEmpty) ...[
                    if (access.canSeeCalendar)
                      _SidebarItem(
                        icon: Icons.calendar_month,
                        title: 'Calendar',
                        isCollapsed: isCollapsed,
                        isSelected: currentPath == '/calendar',
                        onTap: () => context.go('/calendar'),
                      ),
                    if (access.canSeeClients)
                      _SidebarItem(
                        icon: Icons.people_outline,
                        title: 'Clients',
                        isCollapsed: isCollapsed,
                        isSelected: currentPath.startsWith('/client'),
                        onTap: () => context.go('/clients'),
                      ),
                    if (access.canSeeBookings)
                      _SidebarItem(
                        icon: Icons.receipt_long_outlined,
                        title: 'Booking',
                        isCollapsed: isCollapsed,
                        isSelected: currentPath.startsWith('/booking'),
                        onTap: () => context.go('/booking/requests'),
                      ),
                    if (access.canSeeTrials)
                      _SidebarItem(
                        icon: Icons.event_available_outlined,
                        title: 'Trials',
                        isCollapsed: isCollapsed,
                        isSelected: currentPath == '/trials' ||
                            currentPath.startsWith('/trials/'),
                        onTap: () => context.go('/trials'),
                      ),
                  ],
                  ...selfServiceGroup(),
                  ...projectGroup(core: false),
                ] else if (role == AppRole.ceo) ...[
                  // ── CEO VIEW ──────────────────────────────────────────────
                  // Everything here is read-only (the server refuses writes) except the decisions.
                  _SidebarItem(
                    icon: Icons.space_dashboard_outlined,
                    title: 'Home',
                    isCollapsed: isCollapsed,
                    isSelected: currentPath == '/ceo',
                    onTap: () => context.go('/ceo'),
                  ),
                  _SidebarItem(
                    icon: Icons.gavel_rounded,
                    title: 'Decisions',
                    isCollapsed: isCollapsed,
                    isSelected: currentPath == '/ceo/decisions',
                    onTap: () => context.go('/ceo/decisions'),
                    // how many wait for a decision
                    trailing: ref.watch(leadershipOpenCountProvider) > 0
                        ? Container(
                            key: const Key('sidebar_decisions_badge'),
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                            decoration: BoxDecoration(color: const Color(0xFFE5484D), borderRadius: BorderRadius.circular(10)),
                            child: Text('${ref.watch(leadershipOpenCountProvider)}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                          )
                        : null,
                  ),
                  _SidebarItem(
                    icon: Icons.rule_rounded,
                    title: 'Decision rules',
                    isCollapsed: isCollapsed,
                    isSelected: currentPath == '/ceo/rules',
                    onTap: () => context.go('/ceo/rules'),
                  ),
                  // the bookings calendar, when the role has been given it (Roles & Permissions → Calendar); read-only for leadership
                  if (access.canSeeCalendar)
                    _SidebarItem(
                      key: const Key('sidebar_ceo_calendar'),
                      icon: Icons.calendar_month,
                      title: 'Calendar',
                      isCollapsed: isCollapsed,
                      isSelected: currentPath == '/calendar',
                      onTap: () => context.go('/calendar'),
                    ),
                  8.h,
                  _buildSectionTitle('MONEY', isCollapsed: isCollapsed, theme: theme),
                  4.h,
                  _SidebarItem(
                    icon: Icons.account_balance_wallet_outlined,
                    title: 'Accounts',
                    isCollapsed: isCollapsed,
                    isSelected: currentPath == '/accounts/dashboard',
                    onTap: () => context.go('/accounts/dashboard'),
                  ),
                  _SidebarItem(
                    icon: Icons.show_chart_rounded,
                    title: 'Profit per work',
                    isCollapsed: isCollapsed,
                    isSelected: currentPath == '/accounts/work-profit',
                    onTap: () => context.go('/accounts/work-profit'),
                  ),
                  _SidebarItem(
                    icon: Icons.fact_check_outlined,
                    title: 'Month-end review',
                    isCollapsed: isCollapsed,
                    isSelected: currentPath == '/company-finance/month-end',
                    onTap: () => context.go('/company-finance/month-end'),
                  ),
                  _SidebarItem(
                    icon: Icons.apartment_outlined,
                    title: 'Department reviews',
                    isCollapsed: isCollapsed,
                    isSelected: currentPath.startsWith('/company-finance/department'),
                    onTap: () => context.go('/company-finance/department/sales'),
                  ),
                  if (access.canSeeCEOReport)
                    _SidebarItem(
                      icon: Icons.summarize_outlined,
                      title: 'CEO report',
                      isCollapsed: isCollapsed,
                      isSelected: currentPath.startsWith('/reports'),
                      onTap: () => context.go('/reports/analyst'),
                    ),
                  8.h,
                  _buildSectionTitle('SALES & CUSTOMERS', isCollapsed: isCollapsed, theme: theme),
                  4.h,
                  if (access.canSeeDashboard)
                    _SidebarItem(
                      icon: Icons.dashboard_outlined,
                      // Operations, Sales, Marketing, Finance — the company's main dashboard
                      title: 'Company dashboard',
                      isCollapsed: isCollapsed,
                      isSelected: currentPath == '/',
                      onTap: () => context.go('/'),
                    ),
                  if (access.canSeeSub('marketing.insights'))
                    _SidebarItem(
                      icon: Icons.insights_outlined,
                      title: 'Marketing insights',
                      isCollapsed: isCollapsed,
                      isSelected: currentPath == '/marketing/insights',
                      onTap: () => context.go('/marketing/insights'),
                    ),
                  // every artist's finished work, Instagram-style — to watch (the user, 2026-12-04: "CEO needs show the portfolio")
                  if (access.canSeeArtistGallery)
                    _SidebarItem(
                      key: const Key('sidebar_ceo_artist_gallery'),
                      icon: Icons.photo_library_outlined,
                      title: 'Artist gallery',
                      isCollapsed: isCollapsed,
                      isSelected: currentPath == '/artist-gallery' || currentPath == '/portfolio-submissions' || currentPath == '/ready-to-post',
                      onTap: () => context.go('/artist-gallery'),
                    ),
                  // the reel review panel's results — to read
                  if (access.canSeePanelResults)
                    _SidebarItem(
                      key: const Key('sidebar_ceo_review_panel'),
                      icon: Icons.reviews_outlined,
                      title: 'Review panel',
                      isCollapsed: isCollapsed,
                      isSelected: currentPath == '/review-panel',
                      onTap: () => context.go('/review-panel'),
                    ),
                  // (no Client reviews, CRM team or CRM weekly report: the user took them out of the leadership login, 2026-12-04;
                  // the sales dashboard is the Sales tab of Home)
                  8.h,
                  _buildSectionTitle('PEOPLE & STRATEGY', isCollapsed: isCollapsed, theme: theme),
                  4.h,
                  if (access.canSeeSub('hr_analytics'))
                    _SidebarItem(
                      icon: Icons.groups_2_outlined,
                      title: 'Team snapshot',
                      isCollapsed: isCollapsed,
                      isSelected: currentPath == '/hr/analytics',
                      onTap: () => context.go('/hr/analytics'),
                    ),
                  if (access.canSeeSub('staff.evaluation'))
                    _SidebarItem(
                      icon: Icons.stars_outlined,
                      title: 'Team scores',
                      isCollapsed: isCollapsed,
                      isSelected: currentPath == '/hr/evaluation',
                      onTap: () => context.go('/hr/evaluation'),
                    ),
                  if (access.canSeePlanning)
                    _SidebarItem(
                      icon: Icons.layers_outlined,
                      title: 'Company projects',
                      isCollapsed: isCollapsed,
                      isSelected: currentPath.startsWith('/projects'),
                      onTap: () => context.go('/projects'),
                    ),
                  ...projectGroup(core: false, header: false),
                ] else if (role == AppRole.driver) ...[
                  // ── DRIVER VIEW ───────────────────────────────────────────
                  _SidebarItem(
                    icon: Icons.dashboard_outlined,
                    title: 'Dashboard',
                    isCollapsed: isCollapsed,
                    isSelected: currentPath == '/driver/jobs',
                    onTap: () => context.go('/driver/jobs'),
                  ),
                  _SidebarItem(
                    icon: Icons.list_alt_outlined,
                    title: 'Works',
                    isCollapsed: isCollapsed,
                    isSelected: currentPath == '/driver/works',
                    onTap: () => context.go('/driver/works'),
                  ),
                  _SidebarItem(
                    icon: Icons.route_outlined,
                    title: 'My Day',
                    isCollapsed: isCollapsed,
                    isSelected: currentPath == '/driver/day',
                    onTap: () => context.go('/driver/day'),
                  ),
                  _SidebarItem(
                    icon: Icons.receipt_long_outlined,
                    title: 'Add Expense',
                    isCollapsed: isCollapsed,
                    isSelected: currentPath == '/driver/expenses',
                    onTap: () => context.go('/driver/expenses'),
                  ),
                  ...selfServiceGroup(),
                  ...projectGroup(core: false),
                ] else ...[
                  // ── STANDARD/ADMIN VIEW ────────────────────────────────────
                  // ── CRM SECTION ──────────────────────────────────────────────
                  if (access.canSeeDashboard ||
                      access.canSeeClients ||
                      access.canSeeClientReviews ||
                      access.canSeeBookings ||
                      access.canSeeCalendar ||
                      access.canSeeTrials ||
                      access.canSeeCrmWork ||
                      access.canSeeArtistHead) ...[
                    _buildSectionTitle('CRM', isCollapsed: isCollapsed, theme: theme),
                    4.h,
                  ],
                  // in four small groups, the daily work first (see _crmSection)
                  ..._crmSection(context, ref, access, currentPath, isCollapsed, crmColors, theme),

                  // ── ERP SECTION ──────────────────────────────────────────────
                  // always titled: My Payslips below is everyone's, so the section is never empty (without the title, a CRM login's
                  // payslips and approvals read as part of the CRM's last group)
                  ...[
                    32.h,
                    _buildSectionTitle('ERP', isCollapsed: isCollapsed, theme: theme),
                    8.h,
                  ],
                  if (access.canSeeServices) ...[
                    _SidebarItem(
                      icon: Icons.design_services_outlined,
                      title: 'Services',
                      isCollapsed: isCollapsed,
                      isSelected: currentPath == '/services',
                      onTap: () => context.go('/services'),
                    ),
                    _SidebarItem(
                      icon: Icons.map_outlined,
                      title: 'Geographics',
                      isCollapsed: isCollapsed,
                      isSelected: currentPath.startsWith('/services/regions'),
                      onTap: () => context.go('/services/regions'),
                    ),
                  ],
                  // HR Home — the ESS / HR landing page, for everyone it admits.
                  if (hrOk('/hr/home'))
                    _SidebarItem(
                      icon: Icons.home_work_outlined,
                      title: 'HR Home',
                      isCollapsed: isCollapsed,
                      isSelected: currentPath == '/hr/home',
                      onTap: () => context.go('/hr/home'),
                    ),
                  // Leave — every employee (ESS) without the HRMS group
                  if (!showHrGroup)
                    _SidebarItem(
                      icon: Icons.event_busy_outlined,
                      title: 'Leave',
                      isCollapsed: isCollapsed,
                      isSelected: currentPath == '/hr/leave',
                      onTap: () => context.go('/hr/leave'),
                    ),
                  // My payslips — every staff member's own slips.
                  _SidebarItem(
                    icon: Icons.receipt_long,
                    title: 'My Payslips',
                    isCollapsed: isCollapsed,
                    isSelected: currentPath == '/hr/my-payslips',
                    onTap: () => context.go('/hr/my-payslips'),
                  ),
                  // My training — the trainings set for every staff member (and the ones they give)
                  _SidebarItem(
                    icon: Icons.model_training_outlined,
                    title: 'My Training',
                    isCollapsed: isCollapsed,
                    isSelected: currentPath == '/hr/my-training',
                    onTap: () => context.go('/hr/my-training'),
                  ),
                  // Approvals — managers, department heads and HR.
                  if (access.isFullAccess ||
                      access.isDepartmentHead ||
                      access.isHrRole ||
                      access.has('approvals', false))
                    _SidebarItem(
                      icon: Icons.fact_check_outlined,
                      title: 'Approvals',
                      isCollapsed: isCollapsed,
                      isSelected: currentPath == '/hr/approvals',
                      trailing: _approvalsBadge(ref, crmColors, isCollapsed),
                      onTap: () => context.go('/hr/approvals'),
                    ),
                  if (showHrGroup) ...[
                    _SidebarItem(
                      icon: Icons.groups_outlined,
                      title: 'HRMS',
                      isCollapsed: isCollapsed,
                      isSelected: isHrRoute,
                      trailing: isCollapsed
                          ? null
                          : Icon(
                              effectiveHrExpanded
                                  ? Icons.expand_less
                                  : Icons.expand_more,
                              color: Colors.white.withValues(alpha: 0.7),
                            ),
                      onTap: () {
                        onHrExpandToggle(!hrExpanded || hrUserCollapsed);
                      },
                    ),
                    if (!isCollapsed && effectiveHrExpanded) ...[
                      // Quick "All HR Services" launcher
                      Container(
                        margin: const EdgeInsets.fromLTRB(14, 4, 8, 8),
                        child: InkWell(
                          onTap: () {
                            final scaffold = Scaffold.maybeOf(context);
                            if (scaffold?.isDrawerOpen ?? false) {
                              scaffold!.closeDrawer();
                            }
                            showHrServicesLauncher(context);
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFF601A29).withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFFC9A66B).withValues(alpha: 0.45),
                                width: 1,
                              ),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.grid_view_rounded, size: 16, color: Color(0xFFC9A66B)),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'All HR Services',
                                    style: TextStyle(
                                      color: Color(0xFFF5F3EF),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Icon(Icons.open_in_new_rounded, size: 13, color: Color(0xFFC9A66B)),
                              ],
                            ),
                          ),
                        ),
                      ),
                      // 1. Hiring & Lifecycle (FIRST in HRMS)
                      _SidebarSection(
                        title: 'Hiring & Lifecycle',
                        defaultExpanded: true,
                        hasActive: _hrSectionActive(currentPath, const [
                          '/hr/recruitment', '/hr/onboarding', '/hr/offboarding', '/hr/assets',
                        ]),
                        children: [
                          if (hrOk('/hr/recruitment')) _HrNavItem(icon: Icons.work_outline, title: 'Recruitment', route: '/hr/recruitment', selected: currentPath == '/hr/recruitment'),
                          if (hrOk('/hr/onboarding')) _HrNavItem(icon: Icons.assignment_turned_in_outlined, title: 'Onboarding', route: '/hr/onboarding', selected: currentPath == '/hr/onboarding'),
                          if (hrOk('/hr/offboarding')) _HrNavItem(icon: Icons.logout_outlined, title: 'Offboarding', route: '/hr/offboarding', selected: currentPath == '/hr/offboarding'),
                          if (hrOk('/hr/assets')) _HrNavItem(icon: Icons.devices_other_rounded, title: 'Employee Assets', route: '/hr/assets', selected: currentPath == '/hr/assets'),
                        ],
                      ),
                      // 2. People & Organization
                      _SidebarSection(
                        title: 'People & Organization',
                        hasActive: _hrSectionActive(currentPath, const [
                          '/staff', '/hr/org', '/hr/designations', '/hr/files', '/hr/logins',
                        ]),
                        children: [
                          if (hrOk('/staff')) _HrNavItem(icon: Icons.badge_outlined, title: 'Staff Directory', route: '/staff', selected: currentPath.startsWith('/staff')),
                          if (hrOk('/hr/org')) _HrNavItem(icon: Icons.account_tree_outlined, title: 'Organization Chart', route: '/hr/org', selected: currentPath == '/hr/org'),
                          if (hrOk('/hr/designations')) _HrNavItem(icon: Icons.workspace_premium_outlined, title: 'Designations', route: '/hr/designations', selected: currentPath == '/hr/designations'),
                          if (hrOk('/hr/files')) _HrNavItem(icon: Icons.folder_shared_outlined, title: 'Employee Files', route: '/hr/files', selected: currentPath == '/hr/files'),
                          if (hrOk('/hr/logins')) _HrNavItem(icon: Icons.key_outlined, title: 'Employee Logins', route: '/hr/logins', selected: currentPath == '/hr/logins'),
                        ],
                      ),
                      // 3. Time & Attendance
                      _SidebarSection(
                        title: 'Time & Attendance',
                        hasActive: _hrSectionActive(currentPath, const [
                          '/hr/attendance', '/hr/leave', '/hr/regularization', '/hr/shift', '/hr/timesheet', '/hr/slots', '/hr/slot-capacity',
                        ]),
                        children: [
                          if (hrOk('/hr/attendance')) _HrNavItem(icon: Icons.fingerprint_outlined, title: 'Attendance', route: '/hr/attendance', selected: currentPath.startsWith('/hr/attendance')),
                          if (hrOk('/hr/leave')) _HrNavItem(icon: Icons.event_busy_outlined, title: 'Leave Management', route: '/hr/leave', selected: currentPath == '/hr/leave'),
                          if (hrOk('/hr/regularization')) _HrNavItem(icon: Icons.event_available_outlined, title: 'Regularization', route: '/hr/regularization', selected: currentPath == '/hr/regularization'),
                          if (hrOk('/hr/shift')) _HrNavItem(icon: Icons.schedule_outlined, title: 'Shifts & Roster', route: '/hr/shift', selected: currentPath == '/hr/shift'),
                          if (hrOk('/hr/timesheet')) _HrNavItem(icon: Icons.timer_outlined, title: 'Time Tracker', route: '/hr/timesheet', selected: currentPath == '/hr/timesheet'),
                          if (hrOk('/hr/slots')) _HrNavItem(icon: Icons.event_seat_outlined, title: 'Slot Management', route: '/hr/slots', selected: currentPath == '/hr/slots'),
                          if (hrOk('/hr/slot-capacity')) _HrNavItem(icon: Icons.tune_outlined, title: 'Slot Capacity', route: '/hr/slot-capacity', selected: currentPath.startsWith('/hr/slot-capacity')),
                        ],
                      ),
                      // 4. Payroll & Compensation
                      _SidebarSection(
                        title: 'Payroll & Compensation',
                        hasActive: _hrSectionActive(currentPath, const [
                          '/hr/salaries', '/hr/compensation', '/hr/reimbursements', '/hr/travel',
                        ]),
                        children: [
                          if (hrOk('/hr/salaries')) _HrNavItem(icon: Icons.payments_outlined, title: 'Salaries & Payroll', route: '/hr/salaries', selected: currentPath.startsWith('/hr/salaries')),
                          if (hrOk('/hr/compensation')) _HrNavItem(icon: Icons.account_balance_wallet_outlined, title: 'Compensation', route: '/hr/compensation', selected: currentPath == '/hr/compensation'),
                          if (hrOk('/hr/reimbursements')) _HrNavItem(icon: Icons.receipt_long_outlined, title: 'Reimbursements', route: '/hr/reimbursements', selected: currentPath == '/hr/reimbursements'),
                          if (hrOk('/hr/travel')) _HrNavItem(icon: Icons.flight_takeoff_outlined, title: 'Travel Expenses', route: '/hr/travel', selected: currentPath == '/hr/travel'),
                        ],
                      ),
                      // 5. Growth & Performance
                      _SidebarSection(
                        title: 'Growth & Performance',
                        hasActive: _hrSectionActive(currentPath, const [
                          '/hr/evaluation', '/hr/department-scoring', '/hr/lms', '/hr/artist-training',
                        ]),
                        children: [
                          if (hrOk('/hr/evaluation')) _HrNavItem(icon: Icons.star_outline, title: '5-Pillar Evaluation', route: '/hr/evaluation', selected: currentPath.startsWith('/hr/evaluation')),
                          if (hrOk('/hr/department-scoring')) _HrNavItem(icon: Icons.leaderboard_outlined, title: 'Department Scoring', route: '/hr/department-scoring', selected: currentPath == '/hr/department-scoring'),
                          if (hrOk('/hr/lms')) _HrNavItem(icon: Icons.school_outlined, title: 'Orientation & Training', route: '/hr/lms', selected: currentPath == '/hr/lms'),
                          if (hrOk('/hr/artist-training')) _HrNavItem(icon: Icons.video_library_outlined, title: 'Artist Training', route: '/hr/artist-training', selected: currentPath == '/hr/artist-training'),
                        ],
                      ),
                      // 6. Workplace & Culture
                      _SidebarSection(
                        title: 'Workplace & Culture',
                        hasActive: _hrSectionActive(currentPath, const [
                          '/hr/engagement', '/hr/policies', '/hr/grievance', '/hr/letters',
                        ]),
                        children: [
                          if (hrOk('/hr/engagement')) _HrNavItem(icon: Icons.campaign_outlined, title: 'Engagement', route: '/hr/engagement', selected: currentPath == '/hr/engagement'),
                          if (hrOk('/hr/policies')) _HrNavItem(icon: Icons.policy_outlined, title: 'Policies & Handbook', route: '/hr/policies', selected: currentPath == '/hr/policies'),
                          if (hrOk('/hr/grievance')) _HrNavItem(icon: Icons.report_gmailerrorred_outlined, title: 'Grievances', route: '/hr/grievance', selected: currentPath == '/hr/grievance'),
                          if (hrOk('/hr/letters')) _HrNavItem(icon: Icons.description_outlined, title: 'HR Letters', route: '/hr/letters', selected: currentPath == '/hr/letters'),
                        ],
                      ),
                      // 7. Insights & Analytics
                      _SidebarSection(
                        title: 'Insights & Analytics',
                        hasActive: currentPath == '/hr/analytics',
                        children: [
                          if (hrOk('/hr/analytics')) _HrNavItem(icon: Icons.insights_outlined, title: 'HR Analytics', route: '/hr/analytics', selected: currentPath == '/hr/analytics'),
                        ],
                      ),
                    ],
                  ],
                  if (access.canSeeSales) ...[
                    _SidebarItem(
                      icon: Icons.bar_chart_outlined,
                      title: 'Sales',
                      isCollapsed: isCollapsed,
                      isSelected: isSalesRoute,
                      trailing: isCollapsed
                          ? null
                          : Icon(
                              effectiveSalesExpanded
                                  ? Icons.expand_less
                                  : Icons.expand_more,
                              color: Colors.white.withValues(alpha: 0.7),
                            ),
                      onTap: () {
                        onSalesExpandToggle(!salesExpanded || salesUserCollapsed);
                      },
                    ),
                    if (!isCollapsed && effectiveSalesExpanded) ...[
                      if (access.canSeeSub('sales.dashboard'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.dashboard_outlined,
                            title: 'Sales Dashboard',
                            isCollapsed: false,
                            isSelected: currentPath == '/sales/dashboard',
                            onTap: () => context.go('/sales/dashboard'),
                          ),
                        ),
                      if (access.canSeeSub('sales.invoices'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.receipt_long_outlined,
                            title: 'Invoices & Bookings',
                            isCollapsed: false,
                            isSelected: currentPath == '/sales',
                            onTap: () => context.go('/sales'),
                          ),
                        ),
                      if (access.canSeeSub('sales.leads'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.person_add_alt_1_outlined,
                            title: 'Leads Data Entry',
                            isCollapsed: false,
                            isSelected: currentPath == '/sales/leads',
                            onTap: () => context.go('/sales/leads'),
                          ),
                        ),
                      if (access.canSeeBookingIntel && !access.canSeeAllocation)
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            key: const Key('sidebar_sales_booking_intel'),
                            icon: Icons.insights_outlined,
                            title: 'Booking Intelligence',
                            isCollapsed: false,
                            isSelected: currentPath == '/booking-intel',
                            onTap: () => context.go('/booking-intel'),
                          ),
                        ),
                      if (access.canSeeSub('sales.monthly'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.calendar_month_outlined,
                            title: 'Monthly Bookings',
                            isCollapsed: false,
                            isSelected: currentPath == '/sales/monthly',
                            onTap: () => context.go('/sales/monthly'),
                          ),
                        ),
                      if (access.canSeeSub('sales.cancelled'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.event_busy_outlined,
                            title: 'Cancelled Works',
                            isCollapsed: false,
                            isSelected: currentPath == '/sales/cancelled',
                            onTap: () => context.go('/sales/cancelled'),
                          ),
                        ),
                      if (access.canSeeSub('sales.booking_map'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.travel_explore_rounded,
                            title: 'Booking Map',
                            isCollapsed: false,
                            isSelected: currentPath == '/sales/booking-map',
                            onTap: () => context.go('/sales/booking-map'),
                          ),
                        ),
                      // Monthly targets — set by sales managers (and admin/manager).
                      if (canSetSalesTargets(access.roleKey) && access.canSeeSub('sales.targets'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.flag_outlined,
                            title: 'Sales Targets',
                            isCollapsed: false,
                            isSelected: currentPath == '/sales/targets',
                            onTap: () => context.go('/sales/targets'),
                          ),
                        ),
                      // Day / week / month report against company goals, MTD, print.
                      if (canViewGoalReport(access.roleKey) && access.canSeeSub('sales.report'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.bar_chart_rounded,
                            title: 'Report & Goals',
                            isCollapsed: false,
                            isSelected: currentPath == '/sales/report' || currentPath == '/sales/goals',
                            onTap: () => context.go('/sales/report'),
                          ),
                        ),
                      // Same YoY Sales Calendar the Marketing team has.
                      Padding(
                        padding: const EdgeInsets.only(left: 14),
                        child: _SidebarItem(
                          icon: Icons.calendar_today_outlined,
                          title: 'Sales Calendar',
                          isCollapsed: false,
                          isSelected: currentPath == '/sales/calendar',
                          onTap: () => context.go('/sales/calendar'),
                        ),
                      ),
                    ],
                  ],

                  // Stylist department — consultation calls with clients.
                  if (access.canSeeConsultations) ...[
                    _SidebarItem(
                      icon: Icons.face_retouching_natural_outlined,
                      title: 'Stylist',
                      isCollapsed: isCollapsed,
                      isSelected: isStylistRoute,
                      trailing: isCollapsed
                          ? null
                          : Icon(
                              effectiveStylistExpanded
                                  ? Icons.expand_less
                                  : Icons.expand_more,
                              color: Colors.white.withValues(alpha: 0.7),
                            ),
                      onTap: () => onStylistExpandToggle(
                          !stylistExpanded || stylistUserCollapsed),
                    ),
                    if (!isCollapsed && effectiveStylistExpanded) ...[
                      Padding(
                        padding: const EdgeInsets.only(left: 14),
                        child: _SidebarItem(
                          icon: Icons.dashboard_outlined,
                          title: 'Dashboard',
                          isCollapsed: false,
                          isSelected: currentPath == '/consultations/dashboard',
                          onTap: () => context.go('/consultations/dashboard'),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(left: 14),
                        child: _SidebarItem(
                          icon: Icons.people_alt_outlined,
                          title: 'Clients',
                          isCollapsed: false,
                          isSelected: currentPath.startsWith('/stylist/clients'),
                          onTap: () => context.go('/stylist/clients'),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(left: 14),
                        child: _SidebarItem(
                          icon: Icons.workspace_premium_outlined,
                          title: 'Royal Clients',
                          isCollapsed: false,
                          isSelected: currentPath == '/stylist/royal',
                          onTap: () => context.go('/stylist/royal'),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(left: 14),
                        child: _SidebarItem(
                          icon: Icons.calendar_month_outlined,
                          title: 'Calendar',
                          isCollapsed: false,
                          // Calendar covers its list view and the call pages.
                          isSelected: currentPath.startsWith('/consultations') &&
                              currentPath != '/consultations/dashboard',
                          onTap: () => context.go('/consultations'),
                        ),
                      ),
                    ],
                  ],

                  // IT department hub — Projects & Tickets are IT-only; Help Desk
                  // is open to every department. Grouped under one "IT" parent.
                  _SidebarItem(
                    icon: Icons.computer_outlined,
                    title: 'IT',
                    isCollapsed: isCollapsed,
                    isSelected: isItRoute,
                    trailing: isCollapsed
                        ? null
                        : Icon(
                            effectiveItExpanded
                                ? Icons.expand_less
                                : Icons.expand_more,
                            color: Colors.white.withValues(alpha: 0.7),
                          ),
                    onTap: () => onItExpandToggle(!itExpanded || itUserCollapsed),
                  ),
                  if (!isCollapsed && effectiveItExpanded) ...[
                    if (access.canSeeSub('it.projects'))
                      Padding(
                        padding: const EdgeInsets.only(left: 14),
                        child: _SidebarItem(
                          icon: Icons.folder_special_outlined,
                          title: 'Projects',
                          isCollapsed: false,
                          isSelected: currentPath.startsWith('/it/projects'),
                          onTap: () => context.go('/it/projects'),
                        ),
                      ),
                    if (access.canSeeSub('it.roadmap'))
                      Padding(
                        padding: const EdgeInsets.only(left: 14),
                        child: _SidebarItem(
                          icon: Icons.timeline_outlined,
                          title: 'Roadmap',
                          isCollapsed: false,
                          isSelected: currentPath.startsWith('/it/roadmap'),
                          onTap: () => context.go('/it/roadmap'),
                        ),
                      ),
                    if (access.canSeeSub('it.my_tasks'))
                      Padding(
                        padding: const EdgeInsets.only(left: 14),
                        child: _SidebarItem(
                          icon: Icons.assignment_ind_outlined,
                          title: 'My Tasks',
                          isCollapsed: false,
                          isSelected: currentPath.startsWith('/it/my-tasks'),
                          onTap: () => context.go('/it/my-tasks'),
                        ),
                      ),
                    if (access.canSeeSub('it.tickets'))
                      Padding(
                        padding: const EdgeInsets.only(left: 14),
                        child: _SidebarItem(
                          icon: Icons.confirmation_number_outlined,
                          title: 'Tickets',
                          isCollapsed: false,
                          isSelected: currentPath.startsWith('/it/tickets'),
                          onTap: () => context.go('/it/tickets'),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(left: 14),
                      child: _SidebarItem(
                        icon: Icons.support_agent_outlined,
                        title: 'Help Desk',
                        isCollapsed: false,
                        isSelected: currentPath.startsWith('/helpdesk'),
                        onTap: () => context.go('/helpdesk'),
                      ),
                    ),
                  ],
                  if (access.canSeeCompanyFinance || access.canSeeCEOReport) ...[
                    _SidebarItem(
                      icon: Icons.savings_outlined,
                      title: 'Finance',
                      isCollapsed: isCollapsed,
                      isSelected: isFinanceRoute || currentPath == '/reports/analyst',
                      trailing: isCollapsed
                          ? null
                          : Icon(
                              effectiveFinanceExpanded
                                  ? Icons.expand_less
                                  : Icons.expand_more,
                              color: Colors.white.withValues(alpha: 0.7),
                            ),
                      onTap: () => onFinanceExpandToggle(
                          !financeExpanded || financeUserCollapsed),
                    ),
                    if (!isCollapsed && effectiveFinanceExpanded) ...[
                      if (access.canSeeFinanceHeadDashboard)
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.space_dashboard_outlined,
                            title: 'Finance Head',
                            isCollapsed: false,
                            isSelected: currentPath == '/finance-head',
                            onTap: () => context.go('/finance-head'),
                          ),
                        ),
                      // Monthly Financial-Analyst report (Sales + CR + receivables).
                      if (access.canSeeCEOReport)
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.insights_outlined,
                            title: 'Financial Report',
                            isCollapsed: false,
                            isSelected: currentPath == '/reports/analyst',
                            onTap: () => context.go('/reports/analyst'),
                          ),
                        ),
                      if (access.canSeeCompanyFinance)
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.donut_small_outlined,
                            title: 'Dashboard',
                            isCollapsed: false,
                            isSelected: currentPath == '/company-finance',
                            onTap: () => context.go('/company-finance'),
                          ),
                        ),
                      if (access.canSeeCompanyFinance)
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.assessment_outlined,
                            title: 'Reports',
                            isCollapsed: false,
                            isSelected: currentPath == '/company-finance/reports',
                            onTap: () => context.go('/company-finance/reports'),
                          ),
                        ),
                      if (access.canSeeCompanyFinance)
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.inventory_outlined,
                            title: 'Assets',
                            isCollapsed: false,
                            isSelected: currentPath == '/company-finance/assets',
                            onTap: () => context.go('/company-finance/assets'),
                          ),
                        ),
                      if (access.canSeeCompanyFinance)
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.account_balance_outlined,
                            title: 'Bank Balance',
                            isCollapsed: false,
                            isSelected: currentPath.startsWith('/company-finance/bank-balance'),
                            onTap: () => context.go('/company-finance/bank-balance'),
                          ),
                        ),
                    ],
                  ],
                  if (access.canSeeFinance || access.canSeePayables) ...[
                    _SidebarItem(
                      icon: Icons.account_balance,
                      title: 'Accounts',
                      isCollapsed: isCollapsed,
                      isSelected: isAccountsRoute,
                      trailing: isCollapsed
                          ? null
                          : Icon(
                              effectiveAccountsExpanded
                                  ? Icons.expand_less
                                  : Icons.expand_more,
                              color: Colors.white.withValues(alpha: 0.7),
                            ),
                      onTap: () {
                        onAccountsExpandToggle(!accountsExpanded || accountsUserCollapsed);
                      },
                    ),
                    if (!isCollapsed && effectiveAccountsExpanded) ...[
                      if (access.canSeeSub('payables.dashboard'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.dashboard_outlined,
                            title: 'Combined Dashboard',
                            isCollapsed: false,
                            isSelected: currentPath == '/accounts/dashboard',
                            onTap: () => context.go('/accounts/dashboard'),
                          ),
                        ),
                      if (access.canSeeSub('payables.transactions'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.swap_vert_rounded,
                            title: 'Cash In / Out',
                            isCollapsed: false,
                            isSelected: currentPath == '/accounts/transactions',
                            onTap: () => context.go('/accounts/transactions'),
                          ),
                        ),
                      // Operations — nested expandable group.
                      Padding(
                        padding: const EdgeInsets.only(left: 14),
                        child: _SidebarItem(
                          icon: Icons.dashboard_customize_outlined,
                          title: 'Operations',
                          isCollapsed: false,
                          isSelected: isOperationsRoute,
                          trailing: Icon(
                            effectiveOperationsExpanded
                                ? Icons.expand_less
                                : Icons.expand_more,
                            color: Colors.white.withValues(alpha: 0.7),
                            size: 18,
                          ),
                          onTap: () => onOperationsExpandToggle(
                              !operationsExpanded || operationsUserCollapsed),
                        ),
                      ),
                      if (effectiveOperationsExpanded) ...[
                        if (access.canSeeSub('payables.dashboard'))
                          Padding(
                            padding: const EdgeInsets.only(left: 32),
                            child: _SidebarItem(
                              icon: Icons.donut_small_outlined,
                              title: 'Dashboard',
                              isCollapsed: false,
                              isSelected: currentPath == '/accounts/operations-dashboard',
                              onTap: () => context.go('/accounts/operations-dashboard'),
                            ),
                          ),
                        if (access.canSeeSub('payables.dashboard'))
                          Padding(
                            padding: const EdgeInsets.only(left: 32),
                            child: _SidebarItem(
                              icon: Icons.query_stats_outlined,
                              title: 'Work Profit',
                              isCollapsed: false,
                              isSelected: currentPath == '/accounts/work-profit',
                              onTap: () => context.go('/accounts/work-profit'),
                            ),
                          ),
                        if (access.canSeeFinance)
                          Padding(
                            padding: const EdgeInsets.only(left: 32),
                            child: _SidebarItem(
                              icon: Icons.receipt_outlined,
                              title: 'Artist Finance',
                              isCollapsed: false,
                              isSelected: currentPath == '/finance',
                              onTap: () => context.go('/finance'),
                            ),
                          ),
                        if (access.canSeeSub('payables.collections'))
                          Padding(
                            padding: const EdgeInsets.only(left: 32),
                            child: _SidebarItem(
                              icon: Icons.account_balance_wallet_outlined,
                              title: 'Artist Collection',
                              isCollapsed: false,
                              isSelected:
                                  currentPath == '/accounts/artist-collections',
                              onTap: () =>
                                  context.go('/accounts/artist-collections'),
                            ),
                          ),
                        if (access.canSeeFinance)
                          Padding(
                            padding: const EdgeInsets.only(left: 32),
                            child: _SidebarItem(
                              icon: Icons.volunteer_activism_outlined,
                              title: 'Artist Payouts',
                              isCollapsed: false,
                              isSelected:
                                  currentPath == '/accounts/artist-payouts',
                              onTap: () =>
                                  context.go('/accounts/artist-payouts'),
                            ),
                          ),
                        if (access.canSeeSub('payables.fleet_expenses'))
                          Padding(
                            padding: const EdgeInsets.only(left: 32),
                            child: _SidebarItem(
                              icon: Icons.local_shipping_outlined,
                              title: 'Fleet Expenses',
                              isCollapsed: false,
                              isSelected:
                                  currentPath == '/accounts/fleet-expenses',
                              onTap: () =>
                                  context.go('/accounts/fleet-expenses'),
                            ),
                          ),
                        if (access.canSeeSub('payables.operations_salaries'))
                          Padding(
                            padding: const EdgeInsets.only(left: 32),
                            child: _SidebarItem(
                              icon: Icons.payments_outlined,
                              title: 'Staff Payouts',
                              isCollapsed: false,
                              isSelected:
                                  currentPath == '/accounts/operations-salaries',
                              onTap: () =>
                                  context.go('/accounts/operations-salaries'),
                            ),
                          ),
                      ],
                      // Administrative — nested expandable group.
                      Padding(
                        padding: const EdgeInsets.only(left: 14),
                        child: _SidebarItem(
                          icon: Icons.admin_panel_settings_outlined,
                          title: 'Administrative',
                          isCollapsed: false,
                          isSelected: isAdministrativeRoute,
                          trailing: Icon(
                            effectiveAdministrativeExpanded
                                ? Icons.expand_less
                                : Icons.expand_more,
                            color: Colors.white.withValues(alpha: 0.7),
                            size: 18,
                          ),
                          onTap: () => onAdministrativeExpandToggle(
                              !administrativeExpanded || administrativeUserCollapsed),
                        ),
                      ),
                      if (effectiveAdministrativeExpanded) ...[
                        if (access.canSeeSub('payables.dashboard'))
                          Padding(
                            padding: const EdgeInsets.only(left: 32),
                            child: _SidebarItem(
                              icon: Icons.donut_small_outlined,
                              title: 'Dashboard',
                              isCollapsed: false,
                              isSelected: currentPath == '/accounts/administrative-dashboard',
                              onTap: () => context.go('/accounts/administrative-dashboard'),
                            ),
                          ),
                        if (access.canSeeSub('payables.admin_expenses'))
                          Padding(
                            padding: const EdgeInsets.only(left: 32),
                            child: _SidebarItem(
                              icon: Icons.payments_outlined,
                              title: 'Expenses',
                              isCollapsed: false,
                              isSelected: currentPath == '/accounts/admin-expenses',
                              onTap: () => context.go('/accounts/admin-expenses'),
                            ),
                          ),
                        if (access.canSeeSub('payables.subscriptions'))
                          Padding(
                            padding: const EdgeInsets.only(left: 32),
                            child: _SidebarItem(
                              icon: Icons.cloud_sync_outlined,
                              title: 'Subscriptions',
                              isCollapsed: false,
                              isSelected: currentPath == '/accounts/subscriptions',
                              onTap: () => context.go('/accounts/subscriptions'),
                            ),
                          ),
                        if (access.canSeeSub('payables.admin_salaries'))
                          Padding(
                            padding: const EdgeInsets.only(left: 32),
                            child: _SidebarItem(
                              icon: Icons.payments_outlined,
                              title: 'Salaries',
                              isCollapsed: false,
                              isSelected: currentPath == '/accounts/admin-salaries',
                              onTap: () => context.go('/accounts/admin-salaries'),
                            ),
                          ),
                        if (access.canSeeSub('payables.admin_salaries'))
                          Padding(
                            padding: const EdgeInsets.only(left: 32),
                            child: _SidebarItem(
                              icon: Icons.fact_check_outlined,
                              title: 'Attendance Payroll',
                              isCollapsed: false,
                              isSelected: currentPath == '/accounts/attendance-payroll',
                              onTap: () => context.go('/accounts/attendance-payroll'),
                            ),
                          ),
                        if (access.canSeeSub('payables.sales_returns'))
                          Padding(
                            padding: const EdgeInsets.only(left: 32),
                            child: _SidebarItem(
                              icon: Icons.assignment_return_outlined,
                              title: 'Sales Returns',
                              isCollapsed: false,
                              isSelected: currentPath == '/accounts/sales-returns',
                              onTap: () => context.go('/accounts/sales-returns'),
                            ),
                          ),
                        if (access.canSeeSub('payables.hra'))
                          Padding(
                            padding: const EdgeInsets.only(left: 32),
                            child: _SidebarItem(
                              icon: Icons.home_work_outlined,
                              title: 'HRA',
                              isCollapsed: false,
                              isSelected: currentPath == '/accounts/hra',
                              onTap: () => context.go('/accounts/hra'),
                            ),
                          ),
                      ],
                      if (access.canSeeSub('payables.bills'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.request_quote_outlined,
                            title: 'Bills & Payables',
                            isCollapsed: false,
                            isSelected: currentPath == '/accounts/bills',
                            onTap: () => context.go('/accounts/bills'),
                          ),
                        ),
                      if (access.canSeeSub('payables.invoices'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.receipt_long_outlined,
                            title: 'Invoice',
                            isCollapsed: false,
                            isSelected: currentPath == '/accounts/invoices',
                            onTap: () => context.go('/accounts/invoices'),
                          ),
                        ),
                      if (access.canSeeSub('payables.dashboard'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.upload_file_outlined,
                            title: 'Uploaded Reports',
                            isCollapsed: false,
                            isSelected: currentPath == '/accounts/reports',
                            onTap: () => context.go('/accounts/reports'),
                          ),
                        ),
                      if (access.canSeePayables)
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.pie_chart_outline,
                            title: 'Budget',
                            isCollapsed: false,
                            isSelected: currentPath == '/accounts/budget',
                            onTap: () => context.go('/accounts/budget'),
                          ),
                        ),
                    ],
                  ],
                  if (access.canManageInventory) ...[
                    _SidebarItem(
                      icon: Icons.inventory_2_outlined,
                      title: 'Inventory',
                      isCollapsed: isCollapsed,
                      isSelected: isInventoryRoute,
                      trailing: isCollapsed
                          ? null
                          : Icon(
                              effectiveInventoryExpanded
                                  ? Icons.expand_less
                                  : Icons.expand_more,
                              color: Colors.white.withValues(alpha: 0.7),
                            ),
                      onTap: () {
                        onInventoryExpandToggle(
                            !inventoryExpanded || inventoryUserCollapsed);
                      },
                    ),
                    if (!isCollapsed && effectiveInventoryExpanded) ...[
                      if (access.canSeeSub('inventory.dashboard'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.donut_small_outlined,
                            title: 'Dashboard',
                            isCollapsed: false,
                            isSelected: currentPath == '/inventory',
                            onTap: () => context.go('/inventory'),
                          ),
                        ),
                      if (access.canSeeSub('inventory.stock'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.list_alt_outlined,
                            title: 'Stock List',
                            isCollapsed: false,
                            isSelected: currentPath == '/inventory/stock',
                            onTap: () => context.go('/inventory/stock'),
                          ),
                        ),
                      if (access.canSeeSub('inventory.kits'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.work_outline,
                            title: 'Staff Kits',
                            isCollapsed: false,
                            isSelected: currentPath == '/inventory/kits',
                            onTap: () => context.go('/inventory/kits'),
                          ),
                        ),
                      if (access.canSeeSub('inventory.alerts'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.warning_amber_rounded,
                            title: 'Restock Alerts',
                            isCollapsed: false,
                            isSelected: currentPath == '/inventory/alerts',
                            onTap: () => context.go('/inventory/alerts'),
                          ),
                        ),
                      if (access.canSeeSub('inventory.expiry'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.hourglass_bottom_outlined,
                            title: 'Expiry Tracker',
                            isCollapsed: false,
                            isSelected: currentPath == '/inventory/expiry',
                            onTap: () => context.go('/inventory/expiry'),
                          ),
                        ),
                      if (access.canSeeSub('inventory.reports'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.bar_chart_outlined,
                            title: 'Reports',
                            isCollapsed: false,
                            isSelected: currentPath == '/inventory/reports',
                            onTap: () => context.go('/inventory/reports'),
                          ),
                        ),
                      if (access.canSeeSub('inventory.purchases'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.add_shopping_cart_outlined,
                            title: 'Purchases',
                            isCollapsed: false,
                            isSelected: currentPath == '/inventory/purchases',
                            onTap: () => context.go('/inventory/purchases'),
                          ),
                        ),
                      if (access.canSeeSub('inventory.vendors'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.storefront_outlined,
                            title: 'Vendors',
                            isCollapsed: false,
                            isSelected: currentPath == '/inventory/vendors',
                            onTap: () => context.go('/inventory/vendors'),
                          ),
                        ),
                    ],
                  ],
                  // the Creative Director on any other non-Marketing login: the creative dashboard (Marketing logins find it in the Marketing menu)
                  if (access.creativeDirector && !access.canManageMarketing)
                    _SidebarItem(
                      key: const Key('sidebar_creative_director'),
                      icon: Icons.palette_outlined,
                      title: 'Creative Director',
                      isCollapsed: isCollapsed,
                      isSelected: currentPath.startsWith('/marketing/creative'),
                      onTap: () => context.go('/marketing/creative'),
                    ),
                  if (access.canManageMarketing) ...[
                    _SidebarItem(
                      icon: Icons.campaign_outlined,
                      title: 'Marketing',
                      isCollapsed: isCollapsed,
                      isSelected: isMarketingRoute,
                      trailing: isCollapsed
                          ? null
                          : Icon(
                              effectiveMarketingExpanded
                                  ? Icons.expand_less
                                  : Icons.expand_more,
                              color: Colors.white.withValues(alpha: 0.7),
                            ),
                      onTap: () => onMarketingExpandToggle(
                          !marketingExpanded || marketingUserCollapsed),
                    ),
                    if (!isCollapsed && effectiveMarketingExpanded) ...[
                      if (access.canSeeSub('marketing.dashboard'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.donut_small_outlined,
                            title: 'Dashboard',
                            isCollapsed: false,
                            isSelected: currentPath == '/marketing/dashboard',
                            onTap: () => context.go('/marketing/dashboard'),
                          ),
                        ),
                      if (access.canSeeMarketingTeam)
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.groups_2_outlined,
                            title: 'Team Dashboard',
                            isCollapsed: false,
                            isSelected: currentPath == '/marketing/team',
                            onTap: () => context.go('/marketing/team'),
                          ),
                        ),
                      if (access.canSeeMarketingTeam)
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.assignment_outlined,
                            title: 'EOD & Team Log',
                            isCollapsed: false,
                            isSelected: currentPath == '/marketing/eod',
                            onTap: () => context.go('/marketing/eod'),
                          ),
                        ),
                      if (access.canSeeSub('marketing.competitors'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.dataset_outlined,
                            title: 'Competitors',
                            isCollapsed: false,
                            isSelected: currentPath == '/marketing/competitors',
                            onTap: () => context.go('/marketing/competitors'),
                          ),
                        ),
                      if (access.canSeeSub('marketing.scores'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.leaderboard_outlined,
                            title: 'Weekly Score',
                            isCollapsed: false,
                            isSelected: currentPath == '/marketing/scores',
                            onTap: () => context.go('/marketing/scores'),
                          ),
                        ),
                      if (access.canSeeSub('marketing.insights'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.insights_outlined,
                            title: 'Insights',
                            isCollapsed: false,
                            isSelected:
                                currentPath == '/marketing/insights' ||
                                    currentPath == '/marketing/re-engagement',
                            onTap: () => context.go('/marketing/insights'),
                          ),
                        ),
                      if (access.canSeeSub('marketing.analytics'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.analytics_outlined,
                            title: 'Analytics',
                            isCollapsed: false,
                            isSelected: currentPath == '/marketing/analytics',
                            onTap: () => context.go('/marketing/analytics'),
                          ),
                        ),
                      if (access.canSeeSub('marketing.calendar'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.calendar_month_outlined,
                            title: 'Sales Calendar',
                            isCollapsed: false,
                            isSelected: currentPath == '/marketing/calendar',
                            onTap: () => context.go('/marketing/calendar'),
                          ),
                        ),
                      if (access.canSeeSub('marketing.leads_report'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.assessment_outlined,
                            title: 'Leads Report',
                            isCollapsed: false,
                            isSelected: currentPath == '/marketing/leads-report',
                            onTap: () => context.go('/marketing/leads-report'),
                          ),
                        ),
                      if (access.canSeeSub('marketing.campaigns'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.campaign_outlined,
                            title: 'Campaigns',
                            isCollapsed: false,
                            isSelected: currentPath == '/marketing/campaigns',
                            onTap: () => context.go('/marketing/campaigns'),
                          ),
                        ),
                      // every artist's finished work: add from Instagram (Meta) or Dropbox links
                      if (access.canSeeArtistGallery)
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            key: const Key('sidebar_marketing_artist_gallery'),
                            icon: Icons.photo_library_outlined,
                            title: 'Artist Gallery',
                            isCollapsed: false,
                            isSelected: currentPath == '/artist-gallery' || currentPath == '/portfolio-submissions' || currentPath == '/ready-to-post',
                            onTap: () => context.go('/artist-gallery'),
                          ),
                        ),
                      // Content Planning — nested group (click to expand →
                      // Dashboard + Calendar).
                      Padding(
                        padding: const EdgeInsets.only(left: 14),
                        child: _SidebarItem(
                          icon: Icons.post_add_outlined,
                          title: 'Content',
                          isCollapsed: false,
                          isSelected: isContentRoute,
                          trailing: Icon(
                            effectiveContentExpanded
                                ? Icons.expand_less
                                : Icons.expand_more,
                            color: Colors.white.withValues(alpha: 0.7),
                          ),
                          onTap: () => onContentExpandToggle(
                              !contentExpanded || contentUserCollapsed),
                        ),
                      ),
                      if (effectiveContentExpanded) ...[
                        Padding(
                          padding: const EdgeInsets.only(left: 30),
                          child: _SidebarItem(
                            icon: Icons.insights_outlined,
                            title: 'Dashboard',
                            isCollapsed: false,
                            isSelected: currentPath == '/marketing/content/dashboard',
                            onTap: () => context.go('/marketing/content/dashboard'),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(left: 30),
                          child: _SidebarItem(
                            icon: Icons.event_note_outlined,
                            title: 'Calendar',
                            isCollapsed: false,
                            isSelected: currentPath == '/marketing/content/calendar',
                            onTap: () => context.go('/marketing/content/calendar'),
                          ),
                        ),
                      ],
                    ],
                  ],
                  // Team N Website — one entry; its screen has tabs per area.
                  if (access.canSeeWebsite)
                    _SidebarItem(
                      icon: Icons.language_outlined,
                      title: 'Team N Website',
                      isCollapsed: isCollapsed,
                      isSelected: currentPath.startsWith('/website'),
                      onTap: () => context.go('/website'),
                    ),
                  if (access.canSeeFleet) ...[
                    _SidebarItem(
                      icon: Icons.local_shipping_outlined,
                      title: 'Fleet',
                      isCollapsed: isCollapsed,
                      isSelected: isFleetRoute,
                      trailing: isCollapsed
                          ? null
                          : Icon(
                              effectiveFleetExpanded
                                  ? Icons.expand_less
                                  : Icons.expand_more,
                              color: Colors.white.withValues(alpha: 0.7),
                            ),
                      onTap: () {
                        onFleetExpandToggle(!fleetExpanded || fleetUserCollapsed);
                      },
                    ),
                    if (!isCollapsed && effectiveFleetExpanded) ...[
                      if (access.canSeeSub('fleet.vehicles'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.directions_car_outlined,
                            title: 'Cars',
                            isCollapsed: false,
                            isSelected: currentPath == '/fleet/vehicles',
                            onTap: () => context.go('/fleet/vehicles'),
                          ),
                        ),
                      if (access.canSeeSub('fleet.drivers'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.badge_outlined,
                            title: 'Drivers',
                            isCollapsed: false,
                            isSelected: currentPath == '/fleet/drivers',
                            onTap: () => context.go('/fleet/drivers'),
                          ),
                        ),
                      if (access.canSeeSub('fleet.assignments'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.assignment_outlined,
                            title: 'Assignments',
                            isCollapsed: false,
                            isSelected: currentPath == '/fleet/assignments',
                            onTap: () => context.go('/fleet/assignments'),
                          ),
                        ),
                      if (access.canSeeSub('fleet.fuel'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.local_gas_station_outlined,
                            title: 'Expenses',
                            isCollapsed: false,
                            isSelected: currentPath == '/fleet/fuel',
                            onTap: () => context.go('/fleet/fuel'),
                          ),
                        ),
                      if (access.canSeeSub('fleet.accidents'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.warning_amber_rounded,
                            title: 'Accidents',
                            isCollapsed: false,
                            isSelected: currentPath == '/fleet/accidents',
                            onTap: () => context.go('/fleet/accidents'),
                          ),
                        ),
                      if (access.canSeeSub('fleet.completed'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.task_alt_rounded,
                            title: 'Completed Works',
                            isCollapsed: false,
                            isSelected: currentPath == '/fleet/completed-works',
                            onTap: () => context.go('/fleet/completed-works'),
                          ),
                        ),
                      if (access.canSeeSub('fleet.km_report'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.speed_rounded,
                            title: 'Km Report',
                            isCollapsed: false,
                            isSelected: currentPath == '/fleet/km-report',
                            onTap: () => context.go('/fleet/km-report'),
                          ),
                        ),
                      if (access.canSeeSub('fleet.km_report'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.route_outlined,
                            title: 'Day Sheet',
                            isCollapsed: false,
                            isSelected: currentPath == '/fleet/day-sheet',
                            onTap: () => context.go('/fleet/day-sheet'),
                          ),
                        ),
                      if (access.canSeeSub('fleet.km_report'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.satellite_alt_rounded,
                            title: 'GPS Km Check',
                            isCollapsed: false,
                            isSelected: currentPath == '/fleet/gps-check',
                            onTap: () => context.go('/fleet/gps-check'),
                          ),
                        ),
                      if (access.canSeeSub('fleet.reminders'))
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: _SidebarItem(
                            icon: Icons.build_circle_outlined,
                            title: 'Service Reminders',
                            isCollapsed: false,
                            isSelected: currentPath == '/fleet/service-reminders',
                            onTap: () => context.go('/fleet/service-reminders'),
                          ),
                        ),
                    ],
                  ],
                  ...projectGroup(),
                  if (access.canSeeCompanyReports)
                    _SidebarItem(
                      icon: Icons.folder_shared_outlined,
                      title: 'Company Reports',
                      isCollapsed: isCollapsed,
                      isSelected: currentPath.startsWith('/company-reports'),
                      onTap: () => context.go('/company-reports'),
                    ),

                  // ── MY TEAM (Department Heads only) ─────────────────────────
                  if (access.canManageTeam && !access.isFullAccess) ...[
                    32.h,
                    _buildSectionTitle('MY DEPARTMENT', isCollapsed: isCollapsed, theme: theme),
                    8.h,
                    _SidebarItem(
                      icon: Icons.group_outlined,
                      title: 'My Team',
                      isCollapsed: isCollapsed,
                      isSelected: currentPath.startsWith('/team'),
                      onTap: () => context.go('/team/manage'),
                    ),
                    // Department heads submit their own department's expenses
                    // here; Accounts approves the payment. Accounts/Admin reach
                    // the same screen via Accounts → Administrative → Expenses.
                    _SidebarItem(
                      icon: Icons.receipt_long_outlined,
                      title: 'Department Expenses',
                      isCollapsed: isCollapsed,
                      isSelected: currentPath == '/accounts/admin-expenses',
                      onTap: () => context.go('/accounts/admin-expenses'),
                    ),
                  ],

                  // ── BUSINESS SECTION ─────────────────────────────────────────
                  if (access.canSeeSettings || access.isFullAccess) ...[
                    32.h,
                    _buildSectionTitle('BUSINESS', isCollapsed: isCollapsed, theme: theme),
                    8.h,
                    // Roles & Permissions and Departments are tabs inside
                    // Settings, so they aren't listed separately here.
                    if (access.canSeeSettings)
                      _SidebarItem(
                        icon: Icons.settings_outlined,
                        title: 'Settings',
                        isCollapsed: isCollapsed,
                        isSelected: currentPath.startsWith('/settings'),
                        onTap: () => context.go('/settings'),
                      ),
                  ],
                ],
              ],
            ),
          ),
          // ── BOTTOM SECTION (pinned) — account & support quick actions, kept
          //    visually SEPARATE from the scrolling feature nav above so they
          //    don't read as "more features". ──────────────────────────────────
          Container(height: 1, color: Colors.white.withValues(alpha: 0.12)),
          if (isCollapsed)
            // Icon-rail (tablet): keep the vertical icon stack.
            Padding(
              padding: 12.p,
              child: Column(children: [
                if (!access.isCeo) ...[
                  _SidebarItem(
                    icon: Icons.bug_report_outlined,
                    title: 'Report Bug',
                    isCollapsed: true,
                    isSelected: currentPath.startsWith('/helpdesk'),
                    onTap: () => context.go('/helpdesk'),
                  ),
                  8.h,
                  _SidebarItem(
                    icon: Icons.cloud_download_outlined,
                    title: 'Backup Data',
                    isCollapsed: true,
                    isSelected: currentPath.startsWith('/backup'),
                    onTap: () => context.go('/backup'),
                  ),
                  8.h,
                ],
                _SidebarItem(
                  icon: Icons.account_circle_outlined,
                  title: 'My Profile',
                  isCollapsed: true,
                  isSelected: currentPath == '/profile',
                  onTap: () => context.go('/profile'),
                ),
                8.h,
                _SidebarItem(
                  icon: Icons.logout_rounded,
                  title: 'Logout',
                  isCollapsed: true,
                  isSelected: false,
                  onTap: () => _confirmLogout(context, ref),
                ),
              ]),
            )
          else
            // Full sidebar / mobile drawer: a compact, tinted action bar.
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(children: [
                  // the CEO / Executive Director have no help desk or backup to open
                  if (!access.isCeo) ...[
                    _footerAction(context, Icons.bug_report_outlined, 'Support',
                        currentPath.startsWith('/helpdesk'), () => context.go('/helpdesk')),
                    _footerAction(context, Icons.cloud_download_outlined, 'Backup',
                        currentPath.startsWith('/backup'), () => context.go('/backup')),
                  ],
                  _footerAction(context, Icons.account_circle_outlined, 'Profile',
                      currentPath == '/profile', () => context.go('/profile')),
                  _footerAction(context, Icons.logout_rounded, 'Logout', false,
                      () => _confirmLogout(context, ref), keepDrawer: true),
                ]),
              ),
            ),
          8.h,
        ],
      ),
    );
  }

  /// A compact icon+label action tile for the pinned footer bar. Navigation
  /// actions also close the mobile drawer (skipped for Logout).
  Widget _footerAction(BuildContext context, IconData icon, String label,
      bool selected, VoidCallback onTap,
      {bool keepDrawer = false}) {
    final color =
        selected ? Colors.white : Colors.white.withValues(alpha: 0.72);
    return Expanded(
      child: Tooltip(
        message: label,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            onTap();
            if (!keepDrawer) {
              final s = Scaffold.maybeOf(context);
              if (s?.isDrawerOpen ?? false) s!.closeDrawer();
            }
          },
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: selected ? Colors.white.withValues(alpha: 0.10) : null,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 20, color: color),
                3.h,
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                        color: color)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Logout'),
        content: const Text('Are you sure you want to log out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await ref.read(authControllerProvider).logout();
    }
  }

  Widget _buildLogo(BuildContext context, {required bool isCollapsed}) {
    final crmColors = context.crmColors;
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: isCollapsed ? 10 : 14, vertical: 2),
      child: Row(
        mainAxisAlignment: isCollapsed
            ? MainAxisAlignment.center
            : MainAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: crmColors.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.12),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.20),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Image.asset(
              'assets/images/teamn_logo.png',
              height: isCollapsed ? 36 : 42,
              width: isCollapsed ? 36 : 42,
            ),
          ),
          if (!isCollapsed) ...[
            12.w,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Team N',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFC9A66B).withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: const Color(0xFFC9A66B).withValues(alpha: 0.38),
                        width: 0.8,
                      ),
                    ),
                    child: const Text(
                      'ERP SUITE',
                      style: TextStyle(
                        color: Color(0xFFE8C88A),
                        fontWeight: FontWeight.w700,
                        fontSize: 8.5,
                        letterSpacing: 0.9,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// The CRM section in four small groups, ordered by how often the team opens them — Overview (the dashboards and the weekly
  /// report), Bookings (requests, the calendar, who takes each work, trials), Client Care (clients, cases, reviews) and Artist Teams
  /// (the teams, outsourced artists' works, the Artist Head's view). A group shows only when it has something for this login; Client
  /// Chat and App Clients join Client Care when the client app is live (kClientAppLive).
  List<Widget> _crmSection(BuildContext context, WidgetRef ref, Access access, String currentPath, bool isCollapsed, CrmTheme crmColors, ThemeData theme) {
    final overview = <Widget>[
      if (access.canSeeDashboard)
        _SidebarItem(
          key: const Key('sidebar_dashboard'),
          icon: Icons.dashboard_outlined,
          title: 'Dashboard',
          isCollapsed: isCollapsed,
          isSelected: currentPath == '/',
          onTap: () => context.go('/'),
        ),
      // The CRM team's own work: the head's dashboard, or a member's queue.
      if (access.canSeeCrmDashboard)
        _SidebarItem(
          key: const Key('sidebar_crm_dashboard'),
          icon: Icons.support_agent_outlined,
          title: 'CRM Dashboard',
          isCollapsed: isCollapsed,
          isSelected: currentPath == '/crm/dashboard' || currentPath.startsWith('/crm/team'),
          onTap: () => context.go('/crm/dashboard'),
        )
      else if (access.isCrmTeam)
        _SidebarItem(
          key: const Key('sidebar_crm_my_work'),
          icon: Icons.assignment_ind_outlined,
          title: 'My CRM Work',
          isCollapsed: isCollapsed,
          isSelected: currentPath == '/crm/my-work',
          onTap: () => context.go('/crm/my-work'),
        ),
      // the CRM report's weekly form and registers: the whole CRM team fills them in
      if (access.canSeeCrmWork)
        _SidebarItem(
          key: const Key('sidebar_crm_weekly'),
          icon: Icons.summarize_outlined,
          title: 'CRM Weekly Report',
          isCollapsed: isCollapsed,
          isSelected: currentPath == '/crm/weekly',
          onTap: () => context.go('/crm/weekly'),
        ),
    ];
    final bookings = <Widget>[
      if (access.canSeeBookings)
        _SidebarItem(
          key: const Key('sidebar_booking'),
          icon: Icons.receipt_long_outlined,
          title: 'Booking',
          isCollapsed: isCollapsed,
          // the allocation board and emergency cover live under /booking too: they have their own items
          isSelected: currentPath.startsWith('/booking') && !currentPath.startsWith('/booking/allocation') && currentPath != '/booking/cover',
          onTap: () => context.go('/booking/requests'),
        ),
      if (access.canSeeCalendar)
        _SidebarItem(
          key: const Key('sidebar_calendar'),
          icon: Icons.calendar_month,
          title: 'Calendar',
          isCollapsed: isCollapsed,
          isSelected: currentPath == '/calendar',
          onTap: () => context.go('/calendar'),
        ),
      // the smart booking allocation: who takes each new work
      if (access.canSeeAllocation)
        _SidebarItem(
          key: const Key('sidebar_allocation_board'),
          icon: Icons.view_timeline_outlined,
          title: 'Allocation Board',
          isCollapsed: isCollapsed,
          isSelected: currentPath.startsWith('/booking/allocation'),
          onTap: () => context.go('/booking/allocation'),
        ),
      // works whose artist is on leave (emergency or approved): find another artist
      if (access.canSeeAllocation)
        _SidebarItem(
          key: const Key('sidebar_emergency_cover'),
          icon: Icons.person_off_outlined,
          title: 'Emergency Cover',
          isCollapsed: isCollapsed,
          isSelected: currentPath == '/booking/cover',
          onTap: () => context.go('/booking/cover'),
        ),
      // booking intelligence: day levels, dead slots, leads for open dates
      if (access.canSeeBookingIntel)
        _SidebarItem(
          key: const Key('sidebar_booking_intel'),
          icon: Icons.insights_outlined,
          title: 'Booking Intelligence',
          isCollapsed: isCollapsed,
          isSelected: currentPath == '/booking-intel',
          onTap: () => context.go('/booking-intel'),
        ),
      if (access.canSeeTrials) ...[
        _SidebarItem(
          key: const Key('sidebar_trials'),
          icon: Icons.event_available_outlined,
          title: 'Trials',
          isCollapsed: isCollapsed,
          isSelected: currentPath == '/trials' || currentPath.startsWith('/trials/'),
          onTap: () => context.go('/trials'),
        ),
        _SidebarItem(
          key: const Key('sidebar_trial_packages'),
          icon: Icons.auto_awesome_mosaic_outlined,
          title: 'Trial Packages',
          isCollapsed: isCollapsed,
          isSelected: currentPath.startsWith('/trial-packages'),
          onTap: () => context.go('/trial-packages'),
        ),
      ],
    ];
    final care = <Widget>[
      if (access.canSeeClients)
        _SidebarItem(
          key: const Key('sidebar_clients'),
          icon: Icons.people_outline,
          title: 'Clients',
          isCollapsed: isCollapsed,
          isSelected: currentPath.startsWith('/client') && !currentPath.startsWith('/client-chat'),
          onTap: () => context.go('/clients'),
        ),
      // has each coming client checked and filled in her booking page
      if (access.canSeeCrmWork)
        _SidebarItem(
          key: const Key('sidebar_client_verification'),
          icon: Icons.fact_check_outlined,
          title: 'Client Verification',
          isCollapsed: isCollapsed,
          isSelected: currentPath == '/crm/verification',
          onTap: () => context.go('/crm/verification'),
        ),
      if (access.canSeeCrmWork)
        _SidebarItem(
          key: const Key('sidebar_crm_cases'),
          icon: Icons.report_problem_outlined,
          title: 'CRM Cases',
          isCollapsed: isCollapsed,
          isSelected: currentPath.startsWith('/crm/cases') || currentPath == '/crm/re-engagement',
          trailing: _crmOverdueBadge(ref, crmColors, isCollapsed),
          onTap: () => context.go('/crm/cases'),
        ),
      if (access.canSeeClientReviews)
        _SidebarItem(
          key: const Key('sidebar_client_reviews'),
          icon: Icons.reviews_outlined,
          title: 'Client Reviews',
          isCollapsed: isCollapsed,
          isSelected: currentPath.startsWith('/reviews'),
          onTap: () => context.go('/reviews'),
        ),
      if (access.canSeeClientChat)
        _SidebarItem(
          key: const Key('sidebar_client_chat'),
          icon: Icons.forum_outlined,
          title: 'Client Chat',
          isCollapsed: isCollapsed,
          isSelected: currentPath.startsWith('/client-chat'),
          trailing: _clientChatBadge(ref, crmColors, isCollapsed),
          onTap: () => context.go('/client-chat'),
        ),
      if (access.canSeeAppClients)
        _SidebarItem(
          key: const Key('sidebar_app_clients'),
          icon: Icons.diversity_1_outlined,
          title: 'App Clients',
          isCollapsed: isCollapsed,
          isSelected: currentPath.startsWith('/app-clients'),
          onTap: () => context.go('/app-clients'),
        ),
    ];
    final artists = <Widget>[
      if (access.canSeeAllocation)
        _SidebarItem(
          key: const Key('sidebar_artist_management'),
          icon: Icons.groups_outlined,
          title: 'Artist Management',
          isCollapsed: isCollapsed,
          isSelected: currentPath == '/artist-management',
          onTap: () => context.go('/artist-management'),
        ),
      if (access.canSeeAssociateWorks && access.canSeeBookings)
        _SidebarItem(
          key: const Key('sidebar_associate_works'),
          icon: Icons.how_to_reg_outlined,
          title: 'Associate Works',
          isCollapsed: isCollapsed,
          isSelected: currentPath == '/associate-works',
          onTap: () => context.go('/associate-works'),
        ),
      // Artist Head org-wide dashboard — shown ONLY if user is artist head
      if (access.canSeeArtistHead) ...[
        _SidebarItem(
          key: const Key('sidebar_artist_head'),
          icon: Icons.insights_outlined,
          title: 'Artist Head',
          isCollapsed: isCollapsed,
          isSelected: currentPath == '/artist-head',
          onTap: () => context.go('/artist-head'),
        ),
        _SidebarItem(
          key: const Key('sidebar_artist_head_artists'),
          icon: Icons.groups_2_outlined,
          title: 'Artists',
          isCollapsed: isCollapsed,
          isSelected: currentPath.startsWith('/artist-head/artist'),
          onTap: () => context.go('/artist-head/artists'),
        ),
        // The Artist Head assigns trainings (2026-12-14).
        _SidebarItem(
          key: const Key('sidebar_artist_head_training'),
          icon: Icons.school_outlined,
          title: 'Training',
          isCollapsed: isCollapsed,
          isSelected: currentPath == '/hr/lms',
          onTap: () => context.go('/hr/lms?tab=training'),
        ),
      ],
      // every artist's work times from the day-of flow (admin / manager / the Artist Head)
      if (access.canSeeWorkTimeReport)
        _SidebarItem(
          key: const Key('sidebar_work_time'),
          icon: Icons.timer_outlined,
          title: 'Work Time',
          isCollapsed: isCollapsed,
          isSelected: currentPath == '/work-time',
          onTap: () => context.go('/work-time'),
        ),
      // every artist's finished work (the Artist Head, management)
      if (access.canSeeArtistGallery && !access.isCeo)
        _SidebarItem(
          key: const Key('sidebar_crm_artist_gallery'),
          icon: Icons.photo_library_outlined,
          title: 'Artist Gallery',
          isCollapsed: isCollapsed,
          isSelected: currentPath == '/artist-gallery' || currentPath == '/portfolio-submissions' || currentPath == '/ready-to-post',
          onTap: () => context.go('/artist-gallery'),
        ),
      // the reel review panel (the Artist Head, management)
      if (access.canSeePanelResults && !access.isCeo)
        _SidebarItem(
          key: const Key('sidebar_crm_review_panel'),
          icon: Icons.reviews_outlined,
          title: 'Review panel',
          isCollapsed: isCollapsed,
          isSelected: currentPath == '/review-panel',
          onTap: () => context.go('/review-panel'),
        ),
      // the head's reviews of the artists' work: the Artist Head, the Creative Director and management
      if (access.canReviewArtists && !access.isCeo)
        _SidebarItem(
          key: const Key('sidebar_head_reviews'),
          icon: Icons.rate_review_outlined,
          title: 'Review artists\' work',
          isCollapsed: isCollapsed,
          isSelected: currentPath == '/artist-head/reviews',
          onTap: () => context.go('/artist-head/reviews'),
        ),
    ];
    // a group's small heading only when the section has more than one group (a login with one group sees just its items)
    final groups = [('OVERVIEW', overview), ('BOOKINGS', bookings), ('CLIENT CARE', care), ('ARTIST TEAMS', artists)].where((g) => g.$2.isNotEmpty).toList();
    return [
      for (final (name, items) in groups) ...[
        if (groups.length > 1) _buildGroupTitle(name, isCollapsed: isCollapsed, theme: theme, first: name == groups.first.$1),
        ...items,
      ],
    ];
  }

  /// A small heading for a group inside a section ("BOOKINGS" under "CRM"): quieter than the section's own title, no rule beside it.
  /// Collapsed to icons, a little space stands in for it.
  Widget _buildGroupTitle(String title, {required bool isCollapsed, required ThemeData theme, bool first = false}) {
    final crmColors = theme.extension<CrmTheme>()!;
    if (isCollapsed) return SizedBox(height: first ? 0 : 10);
    return Padding(
      key: Key('sidebar_group_${title.toLowerCase().replaceAll(' ', '_')}'),
      padding: EdgeInsets.fromLTRB(14, first ? 2 : 12, 10, 4),
      child: Text(
        title,
        style: TextStyle(
          color: crmColors.sidebarForeground.withValues(alpha: 0.36),
          fontWeight: FontWeight.w600,
          fontSize: 9.5,
          letterSpacing: 1.1,
        ),
      ),
    );
  }

  Widget _buildSectionTitle(
    String title, {
    required bool isCollapsed,
    required ThemeData theme,
  }) {
    final crmColors = theme.extension<CrmTheme>()!;
    if (isCollapsed) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Center(
          child: Container(
            width: 24,
            height: 1,
            color: crmColors.sidebarForeground.withValues(alpha: 0.16),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 14, 10, 6),
      child: Row(
        children: [
          Text(
            title,
            style: TextStyle(
              color: crmColors.sidebarForeground.withValues(alpha: 0.50),
              fontWeight: FontWeight.w700,
              fontSize: 10,
              letterSpacing: 1.3,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              height: 1,
              color: crmColors.sidebarForeground.withValues(alpha: 0.10),
            ),
          ),
        ],
      ),
    );
  }
}

/// Unread-count badge for the sidebar Notifications item. A count pill when the
/// sidebar is expanded, a small dot when collapsed, nothing when all read.
Widget? _unreadBadge(WidgetRef ref, CrmTheme crm, bool collapsed) {
  final count = ref.watch(unreadCountProvider).asData?.value ?? 0;
  if (count <= 0) return null;
  if (collapsed) {
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: crm.destructive, shape: BoxShape.circle),
    );
  }
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: crm.destructive,
      borderRadius: BorderRadius.circular(10),
    ),
    constraints: const BoxConstraints(minWidth: 18),
    child: Text(
      count > 99 ? '99+' : '$count',
      textAlign: TextAlign.center,
      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
    ),
  );
}

/// The reels the signed-in reviewer has still to rate, for the sidebar's Reels to review item.
Widget? _reelReviewBadge(WidgetRef ref, CrmTheme crm, bool collapsed) {
  final count = ref.watch(reelReviewCountProvider).asData?.value ?? 0;
  if (count <= 0) return null;
  if (collapsed) {
    return Container(width: 8, height: 8, decoration: BoxDecoration(color: crm.primary, shape: BoxShape.circle));
  }
  return Container(
    key: const Key('sidebar_reel_reviews_badge'),
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(color: crm.primary, borderRadius: BorderRadius.circular(10)),
    constraints: const BoxConstraints(minWidth: 18),
    child: Text(count > 99 ? '99+' : '$count', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
  );
}

/// Unread internal-mail badge for the sidebar Mail item (polled by [mailUnreadProvider]).
Widget? _mailUnreadBadge(WidgetRef ref, CrmTheme crm, bool collapsed) =>
    _countBadge(ref.watch(mailUnreadProvider).asData?.value ?? 0, const Key('sidebar_mail_unread_badge'), crm, collapsed);

Widget? _countBadge(int count, Key key, CrmTheme crm, bool collapsed) {
  if (count <= 0) return null;
  if (collapsed) {
    return Container(width: 8, height: 8, decoration: BoxDecoration(color: crm.primary, shape: BoxShape.circle));
  }
  return Container(
    key: key,
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(color: crm.primary, borderRadius: BorderRadius.circular(10)),
    constraints: const BoxConstraints(minWidth: 18),
    child: Text(
      count > 99 ? '99+' : '$count',
      textAlign: TextAlign.center,
      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
    ),
  );
}

/// Unread client-message badge for the sidebar Client Chat item. Polls
/// `/chat/unread-count` every 15s via [clientChatUnreadProvider].
/// Overdue CRM cases, for the sidebar's CRM Cases item.
Widget? _crmOverdueBadge(WidgetRef ref, CrmTheme crm, bool collapsed) {
  final count = ref.watch(crmOverdueCasesProvider).asData?.value ?? 0;
  if (count <= 0) return null;
  if (collapsed) {
    return Container(width: 8, height: 8, decoration: BoxDecoration(color: crm.destructive, shape: BoxShape.circle));
  }
  return Container(
    key: const Key('sidebar_crm_overdue_badge'),
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(color: crm.destructive, borderRadius: BorderRadius.circular(10)),
    constraints: const BoxConstraints(minWidth: 18),
    child: Text(count > 99 ? '99+' : '$count', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
  );
}

Widget? _clientChatBadge(WidgetRef ref, CrmTheme crm, bool collapsed) {
  final count = ref.watch(clientChatUnreadProvider).asData?.value ?? 0;
  if (count <= 0) return null;
  if (collapsed) {
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: crm.destructive, shape: BoxShape.circle),
    );
  }
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: crm.destructive,
      borderRadius: BorderRadius.circular(10),
    ),
    constraints: const BoxConstraints(minWidth: 18),
    child: Text(
      count > 99 ? '99+' : '$count',
      textAlign: TextAlign.center,
      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
    ),
  );
}


/// True when the active route belongs to one of a sidebar section's routes, so
/// that section can auto-expand.
bool _hrSectionActive(String path, List<String> routes) =>
    routes.any((r) => path == r || path.startsWith('$r/'));

/// A single navigation row inside a collapsed HR category (indented a level
/// deeper than the section label).
class _HrNavItem extends StatelessWidget {
  const _HrNavItem({
    required this.icon,
    required this.title,
    required this.route,
    required this.selected,
  });
  final IconData icon;
  final String title;
  final String route;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 22),
      child: _SidebarItem(
        icon: icon,
        title: title,
        isCollapsed: false,
        isSelected: selected,
        onTap: () => context.go(route),
      ),
    );
  }
}

/// A collapsible category inside the HR group: an uppercase label with a chevron
/// that reveals its [children]. Auto-expands when it holds the active route, and
/// keeps the user's manual toggle afterwards. Renders nothing when empty (so a
/// restricted user never sees a bare category label).
class _SidebarSection extends StatefulWidget {
  const _SidebarSection({
    required this.title,
    required this.children,
    this.hasActive = false,
    this.defaultExpanded = false,
  });
  final String title;
  final List<Widget> children;
  final bool hasActive;
  final bool defaultExpanded;

  @override
  State<_SidebarSection> createState() => _SidebarSectionState();
}

class _SidebarSectionState extends State<_SidebarSection> {
  late bool _expanded = widget.hasActive || widget.defaultExpanded;

  @override
  void didUpdateWidget(_SidebarSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Navigating into this section (e.g. from HR Home) opens it.
    if (widget.hasActive && !_expanded) _expanded = true;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.children.isEmpty) return const SizedBox.shrink();
    final muted = Colors.white.withValues(alpha: 0.55);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: () => setState(() => _expanded = !_expanded),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.title.toUpperCase(),
                    style: TextStyle(
                      fontSize: 10.5,
                      letterSpacing: 0.8,
                      fontWeight: FontWeight.w700,
                      color: muted,
                    ),
                  ),
                ),
                Icon(_expanded ? Icons.expand_less : Icons.expand_more, size: 15, color: muted),
              ],
            ),
          ),
        ),
        if (_expanded) ...widget.children,
      ],
    );
  }
}

/// Pending-count badge for the sidebar Approvals item.
/// Gold accent dot when collapsed, maroon pill with gold border when expanded.
Widget? _approvalsBadge(WidgetRef ref, CrmTheme crm, bool collapsed) {
  final count = ref.watch(approvalInboxProvider).asData?.value.length ?? 0;
  if (count <= 0) return null;
  if (collapsed) {
    return Container(
      width: 8,
      height: 8,
      decoration: const BoxDecoration(
        color: Color(0xFFC9A66B),
        shape: BoxShape.circle,
      ),
    );
  }
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: const Color(0xFF601A29),
      border: Border.all(color: const Color(0xFFC9A66B), width: 1),
      borderRadius: BorderRadius.circular(10),
    ),
    constraints: const BoxConstraints(minWidth: 18),
    child: Text(
      count > 99 ? '99+' : '$count',
      textAlign: TextAlign.center,
      style: const TextStyle(
        color: Color(0xFFF5F3EF),
        fontSize: 11,
        fontWeight: FontWeight.bold,
      ),
    ),
  );
}

class _SidebarItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final bool isCollapsed;
  final bool isSelected;
  final VoidCallback? onTap;
  final Widget? trailing;

  const _SidebarItem({
    super.key,
    required this.icon,
    required this.title,
    required this.isCollapsed,
    this.isSelected = false,
    this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final itemWidget = AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      margin: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        color: isSelected
            ? Colors.white.withValues(alpha: 0.12)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        border: isSelected
            ? Border.all(
                color: const Color(0xFFC9A66B).withValues(alpha: 0.40),
                width: 1,
              )
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap == null
              ? null
              : () {
                  onTap!();
                  if (trailing == null) {
                    final scaffold = Scaffold.maybeOf(context);
                    if (scaffold?.isDrawerOpen ?? false) scaffold!.closeDrawer();
                  }
                },
          borderRadius: BorderRadius.circular(9),
          hoverColor: Colors.white.withValues(alpha: 0.06),
          splashColor: Colors.white.withValues(alpha: 0.08),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isCollapsed ? 8 : 10,
              vertical: 8,
            ),
            child: Row(
              mainAxisAlignment: isCollapsed
                  ? MainAxisAlignment.center
                  : MainAxisAlignment.start,
              children: [
                Icon(
                  icon,
                  color: isSelected
                      ? const Color(0xFFF5E6CA)
                      : Colors.white.withValues(alpha: 0.72),
                  size: 20,
                ),
                if (!isCollapsed) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: isSelected
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.75),
                        fontWeight: isSelected
                            ? FontWeight.w600
                            : FontWeight.w400,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  ?trailing,
                ],
              ],
            ),
          ),
        ),
      ),
    );

    if (isCollapsed) {
      return Tooltip(
        message: title,
        waitDuration: const Duration(milliseconds: 300),
        child: itemWidget,
      );
    }
    return itemWidget;
  }
}
