import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:nizan_crm/core/auth/access_control.dart';
import 'package:nizan_crm/core/auth/app_role.dart';
import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/routing/app_router.dart' show isRouteAllowed;
import 'package:nizan_crm/core/utils/responsive_builder.dart';
import 'package:nizan_crm/features/marketing/presentation/kit/mkt_kit.dart';
import 'package:nizan_crm/features/marketing/services/marketing_eod_service.dart' show marketingEodAccessProvider;

/// One entry of the Marketing menu: where it goes, and which route decides whether this login may see it.
class MktNavItem {
  const MktNavItem(this.id, this.label, this.icon, this.route, {this.matches = const [], this.children = const [], this.built = true});
  final String id;
  final String label;
  final IconData icon;
  final String route;

  /// Other path prefixes that keep this item lit (a detail screen under it).
  final List<String> matches;

  /// Sub-items (Team Dashboard → its tabs), each a [MktNavItem] whose [route] carries `?tab=`.
  final List<MktNavItem> children;

  /// False while the module's screens are not built yet: it stays out of the menu (no dead links) and comes in when its phase ships.
  final bool built;
}

/// The modules, in the order the marketing team's document draws its sidebar. Each section's own screens are tabs inside it.
const kMarketingNav = <MktNavItem>[
  MktNavItem('overview', 'Overview', Icons.space_dashboard_outlined, '/marketing/dashboard'),
  // the Creative Director's dashboard: the Creative Director, Marketing managers and leadership (a plain member does not see it)
  MktNavItem('creative', 'Creative Director', Icons.palette_outlined, '/marketing/creative'),
  MktNavItem('portfolio', 'Portfolio Management', Icons.videocam_outlined, '/marketing/portfolio', children: [
    MktNavItem('portfolio.planner', 'Shoot Planner', Icons.video_camera_back_outlined, '/marketing/portfolio?tab=planner'),
    MktNavItem('portfolio.calendar', 'Production Calendar', Icons.calendar_month_outlined, '/marketing/portfolio?tab=calendar'),
    MktNavItem('portfolio.reports', 'Shoot Reports', Icons.bar_chart_rounded, '/marketing/portfolio?tab=reports'),
    MktNavItem('portfolio.gallery', 'Gallery', Icons.photo_library_outlined, '/marketing/portfolio?tab=gallery'),
    MktNavItem('portfolio.footage', 'Footage', Icons.video_library_outlined, '/marketing/portfolio?tab=footage'),
    MktNavItem('portfolio.quality', 'Artist Quality', Icons.star_half_rounded, '/marketing/portfolio?tab=quality'),
    MktNavItem('portfolio.celebrities', 'Celebrities', Icons.star_outline_rounded, '/marketing/portfolio?tab=celebrities'),
    MktNavItem('portfolio.vendors', 'Vendors', Icons.storefront_outlined, '/marketing/portfolio?tab=vendors'),
    // every artist's finished work — add from Instagram (Meta) or Dropbox links (lib/features/portfolio/presentation/artist_gallery_screen.dart)
    MktNavItem('portfolio.artists', 'Artist Gallery', Icons.collections_outlined, '/artist-gallery'),
  ]),
  MktNavItem('socials', 'Socials', Icons.share_outlined, '/marketing/socials', children: [
    MktNavItem('socials.overview', 'Overview', Icons.home_outlined, '/marketing/socials?tab=overview'),
    MktNavItem('socials.calendar', 'Content Calendar', Icons.calendar_month_outlined, '/marketing/socials?tab=calendar'),
    MktNavItem('socials.assets', 'Content & Assets', Icons.photo_library_outlined, '/marketing/socials?tab=assets'),
    MktNavItem('socials.publishing', 'Publishing & Accounts', Icons.send_outlined, '/marketing/socials?tab=publishing'),
    MktNavItem('socials.performance', 'Performance', Icons.bar_chart_rounded, '/marketing/socials?tab=performance'),
    MktNavItem('socials.reports', 'Reports & Insights', Icons.insights_outlined, '/marketing/socials?tab=reports'),
  ]),
  MktNavItem('coordinations', 'Coordinations', Icons.hub_outlined, '/marketing/coordinations', children: [
    MktNavItem('coordinations.overview', 'Overview', Icons.home_outlined, '/marketing/coordinations?tab=overview'),
    MktNavItem('coordinations.requests', 'Requests & Tasks', Icons.assignment_outlined, '/marketing/coordinations?tab=requests'),
    MktNavItem('coordinations.interdepartment', 'Inter-Department', Icons.swap_horiz_rounded, '/marketing/coordinations?tab=interdepartment'),
    MktNavItem('coordinations.approvals', 'Approvals', Icons.verified_outlined, '/marketing/coordinations?tab=approvals'),
    MktNavItem('coordinations.meetings', 'Meetings', Icons.event_outlined, '/marketing/coordinations?tab=meetings'),
    MktNavItem('coordinations.followups', 'Follow-ups', Icons.notifications_active_outlined, '/marketing/coordinations?tab=followups'),
  ]),
  MktNavItem('strategies', 'Strategies & Developments', Icons.flag_outlined, '/marketing/strategies', children: [
    MktNavItem('strategies.overview', 'Overview', Icons.home_outlined, '/marketing/strategies?tab=overview'),
    MktNavItem('strategies.plans', 'Strategic Plans', Icons.map_outlined, '/marketing/strategies?tab=plans'),
    MktNavItem('strategies.projects', 'Development Projects', Icons.construction_outlined, '/marketing/strategies?tab=projects'),
    MktNavItem('strategies.roadmap', 'Roadmap', Icons.timeline_rounded, '/marketing/strategies?tab=roadmap'),
    MktNavItem('strategies.initiatives', 'Initiatives', Icons.rocket_launch_outlined, '/marketing/strategies?tab=initiatives'),
    MktNavItem('strategies.research', 'Research & Insights', Icons.travel_explore_outlined, '/marketing/strategies?tab=research'),
    MktNavItem('strategies.reviews', 'Reviews', Icons.fact_check_outlined, '/marketing/strategies?tab=reviews'),
  ]),
  MktNavItem('campaigns', 'Campaigns', Icons.campaign_outlined, '/marketing/campaigns', children: [
    MktNavItem('campaigns.overview', 'Overview', Icons.home_outlined, '/marketing/campaigns?tab=overview'),
    MktNavItem('campaigns.campaigns', 'All Campaigns', Icons.list_alt_rounded, '/marketing/campaigns?tab=campaigns'),
    MktNavItem('campaigns.performance', 'Performance', Icons.bar_chart_rounded, '/marketing/campaigns?tab=performance'),
    MktNavItem('campaigns.creatives', 'Creatives & Ads', Icons.image_outlined, '/marketing/campaigns?tab=creatives'),
    MktNavItem('campaigns.budget', 'Budget & Spend', Icons.account_balance_wallet_outlined, '/marketing/campaigns?tab=budget'),
    MktNavItem('campaigns.leads', 'Leads & Conversions', Icons.filter_alt_outlined, '/marketing/campaigns?tab=leads'),
    MktNavItem('campaigns.revenue', 'Revenue & ROI', Icons.currency_rupee_rounded, '/marketing/campaigns?tab=revenue'),
    MktNavItem('campaigns.reports', 'Reports & Insights', Icons.insights_outlined, '/marketing/campaigns?tab=reports'),
  ]),
  MktNavItem('leads', 'Lead Report', Icons.person_search_outlined, '/marketing/leads-report', matches: ['/marketing/re-engagement'], children: [
    MktNavItem('leads.overview', 'Overview', Icons.home_outlined, '/marketing/leads-report?tab=overview'),
    MktNavItem('leads.leads', 'All Leads', Icons.people_alt_outlined, '/marketing/leads-report?tab=leads'),
    MktNavItem('leads.stages', 'Lead Stages', Icons.filter_alt_outlined, '/marketing/leads-report?tab=stages'),
    MktNavItem('leads.sources', 'Sources', Icons.hub_outlined, '/marketing/leads-report?tab=sources'),
    MktNavItem('leads.followups', 'Follow-ups', Icons.notifications_active_outlined, '/marketing/leads-report?tab=followups'),
    MktNavItem('leads.speed', 'Speed to lead', Icons.timer_outlined, '/marketing/leads-report?tab=speed'),
    MktNavItem('leads.conversion', 'Conversion', Icons.trending_up_rounded, '/marketing/leads-report?tab=conversion'),
    MktNavItem('leads.reports', 'Reports', Icons.description_outlined, '/marketing/leads-report?tab=reports'),
  ]),
  MktNavItem('markets', 'Countries & Cities', Icons.public_outlined, '/marketing/markets'),
  MktNavItem('clients', 'Clients & Reviews', Icons.reviews_outlined, '/marketing/clients'),
  MktNavItem('team', 'Team Dashboard', Icons.groups_2_outlined, '/marketing/team', matches: ['/marketing/eod'], children: [
    MktNavItem('team.overview', 'Overview', Icons.home_outlined, '/marketing/team?tab=overview'),
    MktNavItem('team.activity', 'Team Activity', Icons.bolt_outlined, '/marketing/team?tab=activity'),
    MktNavItem('team.tasks', 'Task & Deliverables', Icons.checklist_rtl_rounded, '/marketing/team?tab=tasks'),
    MktNavItem('team.timesheet', 'Logs & Timesheet', Icons.schedule_rounded, '/marketing/team?tab=timesheet'),
    MktNavItem('team.performance', 'Performance', Icons.leaderboard_outlined, '/marketing/team?tab=performance'),
    MktNavItem('team.attendance', 'Attendance', Icons.event_available_outlined, '/marketing/team?tab=attendance'),
    MktNavItem('team.reports', 'Reports', Icons.description_outlined, '/marketing/team?tab=reports'),
  ]),
  MktNavItem('content', 'Content', Icons.photo_library_outlined, '/marketing/content/dashboard', matches: ['/marketing/content']),
  MktNavItem('analytics', 'Analytics', Icons.insights_outlined, '/marketing/analytics'),
  MktNavItem('calendar', 'Sales Calendar', Icons.calendar_month_outlined, '/marketing/calendar'),
  MktNavItem('weekly', 'Weekly Report', Icons.summarize_outlined, '/marketing/weekly'),
  MktNavItem('competitors', 'Competitors', Icons.radar_outlined, '/marketing/competitors'),
  MktNavItem('scores', 'Weekly Score', Icons.speed_outlined, '/marketing/scores'),
  MktNavItem('insights', 'Insights', Icons.lightbulb_outline_rounded, '/marketing/insights'),
];

/// Where the sidebar's Setup link goes: the EOD screen, whose Setup tab holds the team, roles, activities, targets and calendar.
const kMarketingSetupRoute = '/marketing/eod';

/// The route a menu entry is gated by (a few go through a different permission than their own path).
@visibleForTesting
String? marketingNavTab(String route) => Uri.tryParse(route)?.queryParameters['tab'];

/// The sidebar for the Marketing ERP: deep maroon, the modules from the document, then **My Department** and the account strip.
/// Shown for the Marketing role everywhere and for anyone else while they are inside `/marketing` (with a way back to their own menu).
/// A main-menu feature an admin granted to the Marketing role.
typedef GrantedExtra = ({String label, IconData icon, String route});

/// The main-menu features this login's role is granted in Settings, each
/// checked the same way the main menu checks it, plus the route guard
/// ([allowed]). Only what is ticked shows.
List<GrantedExtra> grantedExtras(Access access, bool Function(String route) allowed) {
  final all = <(GrantedExtra, bool)>[
    ((label: 'Calendar', icon: Icons.calendar_month_outlined, route: '/calendar'), access.canSeeCalendar),
    ((label: 'Clients', icon: Icons.people_alt_outlined, route: '/clients'), access.canSeeClients),
    ((label: 'Booking', icon: Icons.receipt_long_outlined, route: '/booking/requests'), access.canSeeBookings),
    ((label: 'Trials', icon: Icons.event_available_outlined, route: '/trials'), access.canSeeTrials),
    ((label: 'Services', icon: Icons.design_services_outlined, route: '/services'), access.canSeeServices),
    ((label: 'Stylist', icon: Icons.face_retouching_natural_outlined, route: '/consultations/dashboard'), access.canSeeConsultations),
    ((label: 'Sales Dashboard', icon: Icons.trending_up_rounded, route: '/sales/dashboard'), access.canSeeSub('sales.dashboard')),
    ((label: 'Invoices & Bookings', icon: Icons.request_quote_outlined, route: '/sales'), access.canSeeSub('sales.invoices')),
    ((label: 'Leads', icon: Icons.person_add_alt_outlined, route: '/sales/leads'), access.canSeeSub('sales.leads')),
    ((label: 'Monthly Bookings', icon: Icons.calendar_view_month_outlined, route: '/sales/monthly'), access.canSeeSub('sales.monthly')),
    ((label: 'Cancelled Works', icon: Icons.event_busy_outlined, route: '/sales/cancelled'), access.canSeeSub('sales.cancelled')),
    ((label: 'Booking Map', icon: Icons.map_outlined, route: '/sales/booking-map'), access.canSeeSub('sales.booking_map')),
    ((label: 'Sales Targets', icon: Icons.flag_outlined, route: '/sales/targets'), access.canSeeSub('sales.targets')),
    ((label: 'Report & Goals', icon: Icons.assessment_outlined, route: '/sales/report'), access.canSeeSub('sales.report')),
    ((label: 'Sales Calendar', icon: Icons.event_note_outlined, route: '/sales/calendar'), access.canSeeSub('sales.calendar')),
    ((label: 'Company Reports', icon: Icons.folder_copy_outlined, route: '/company-reports'), access.canSeeCompanyReports),
    ((label: 'Artist Finance', icon: Icons.account_balance_wallet_outlined, route: '/finance'), access.canSeeFinance),
    ((label: 'Finance', icon: Icons.account_balance_outlined, route: '/company-finance'), access.canSeeCompanyFinance),
    ((label: 'Accounts', icon: Icons.receipt_outlined, route: '/accounts/dashboard'), access.canSeePayables),
    ((label: 'Inventory', icon: Icons.inventory_2_outlined, route: '/inventory'), access.canManageInventory),
    ((label: 'Fleet', icon: Icons.local_shipping_outlined, route: '/fleet/vehicles'), access.canSeeFleet),
  ];
  return [for (final (g, ok) in all) if (ok && allowed(g.route)) g];
}

class MarketingSidebar extends ConsumerStatefulWidget {
  const MarketingSidebar({super.key});

  @override
  ConsumerState<MarketingSidebar> createState() => _MarketingSidebarState();
}

class _MarketingSidebarState extends ConsumerState<MarketingSidebar> {
  // which parents the person has opened or closed by hand; a parent not in here follows the route (open while you are inside it)
  final Map<String, bool> _open = {};

  static const _active = Color(0xFF6E2234); // the selected item: a lighter burgundy on the deep-burgundy sidebar

  bool _selected(MktNavItem item, String path, String? tab) {
    if (item.children.isNotEmpty) return path == item.route || item.matches.any(path.startsWith);
    final base = Uri.parse(item.route).path;
    if (path == base || item.matches.any(path.startsWith)) return true;
    return false;
  }

  Future<void> _logout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Logout'),
        content: const Text('Are you sure you want to log out?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), style: TextButton.styleFrom(foregroundColor: Colors.redAccent), child: const Text('Logout')),
        ],
      ),
    );
    if (ok == true && mounted) await ref.read(authControllerProvider).logout();
  }

  void _go(BuildContext context, String route) {
    context.go(route);
    final s = Scaffold.maybeOf(context);
    if (s?.isDrawerOpen ?? false) s!.closeDrawer();
  }

  @override
  Widget build(BuildContext context) {
    final state = GoRouterState.of(context);
    final path = state.uri.path;
    final tab = state.uri.queryParameters['tab'];
    final access = ref.watch(effectiveAccessProvider);
    final role = ref.watch(effectiveRoleProvider);
    final isMobile = ResponsiveBuilder.isMobile(context);
    final collapsed = ResponsiveBuilder.isTablet(context) && !isMobile && !ResponsiveBuilder.isTwoPane(context);
    final width = collapsed ? 76.0 : 250.0;

    bool allowed(String route) => isRouteAllowed(Uri.parse(route).path, access);
    // the EOD Setup (team, roles, activities, targets, calendar) — for the Marketing Manager / admin, the people the server lets change it
    final isManager = ref.watch(marketingEodAccessProvider).maybeWhen(data: (a) => a.isManager, orElse: () => false);
    final showSetup = isManager && allowed(kMarketingSetupRoute);

    bool insideParent(MktNavItem it) => path == Uri.parse(it.route).path || it.matches.any(path.startsWith);
    bool isOpen(MktNavItem it) => !collapsed && (_open[it.id] ?? insideParent(it));

    Widget item(MktNavItem it, {MktNavItem? parent}) {
      final child = parent != null;
      // a sub-item is the current one when its ?tab= is the open tab of its parent's screen (the first tab when none is given)
      final sel = child ? (insideParent(parent) && (tab ?? Uri.parse(parent.children.first.route).queryParameters['tab']) == marketingNavTab(it.route)) : _selected(it, path, tab);
      final hasKids = it.children.isNotEmpty;
      final open = hasKids && isOpen(it);
      return _NavTile(
        key: Key('mkt_nav_${it.id}'),
        icon: it.icon,
        label: it.label,
        // on the EOD screen the Team Dashboard stays lit; the Setup link (when it is shown) carries the highlight
        selected: sel && (!hasKids || !open || (path == kMarketingSetupRoute && !showSetup)),
        lit: sel,
        collapsed: collapsed,
        child: child,
        trailing: hasKids && !collapsed ? Icon(open ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, size: 18, color: Colors.white70) : null,
        onTap: () {
          if (hasKids && !collapsed) {
            if (!insideParent(it)) _go(context, it.route);
            setState(() => _open[it.id] = insideParent(it) ? !open : true);
          } else {
            _go(context, it.route);
          }
        },
      );
    }

    final visible = [for (final it in kMarketingNav) if (it.built && allowed(it.route)) it];
    final hasDepartment = access.canManageTeam && !access.isFullAccess;

    return Container(
      width: width,
      decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Mkt.sidebarTop, Mkt.maroonDeep])),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SizedBox(height: 18),
        _Logo(collapsed: collapsed),
        const SizedBox(height: 14),
        // anyone who is not on the Marketing login gets a way back to their own menu
        if (role != AppRole.marketingAdmin) Padding(padding: const EdgeInsets.fromLTRB(10, 0, 10, 4), child: _NavTile(key: const Key('mkt_nav_back'), icon: Icons.arrow_back_rounded, label: 'Main menu', selected: false, lit: false, collapsed: collapsed, onTap: () => _go(context, '/'))),
        Expanded(
          child: ListView(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), children: [
            for (final it in visible) ...[
              item(it),
              if (it.children.isNotEmpty && isOpen(it)) for (final c in it.children) item(c, parent: it),
            ],
            // Team N Website (public-site CMS) — the Marketing login has no main menu, so its link lives here.
            if (access.canSeeWebsite)
              _NavTile(key: const Key('mkt_nav_website'), icon: Icons.language_outlined, label: 'Team N Website', selected: path.startsWith('/website'), lit: path.startsWith('/website'), collapsed: collapsed, onTap: () => _go(context, '/website')),
            if (showSetup) ...[
              const SizedBox(height: 18),
              if (!collapsed) Padding(padding: const EdgeInsets.fromLTRB(10, 0, 10, 6), child: Text('SETTINGS', style: mktText(10.5, weight: FontWeight.w800, color: Colors.white54, spacing: 1.2))),
              _NavTile(key: const Key('mkt_nav_setup'), icon: Icons.tune_rounded, label: 'Setup', selected: path == kMarketingSetupRoute, lit: path == kMarketingSetupRoute, collapsed: collapsed, onTap: () => _go(context, '$kMarketingSetupRoute?tab=setup')),
            ],
            if (hasDepartment) ...[
              const SizedBox(height: 18),
              if (!collapsed) Padding(padding: const EdgeInsets.fromLTRB(10, 0, 10, 6), child: Text('MY DEPARTMENT', style: mktText(10.5, weight: FontWeight.w800, color: Colors.white54, spacing: 1.2))),
              _NavTile(key: const Key('mkt_nav_my_team'), icon: Icons.group_outlined, label: 'My Team', selected: path.startsWith('/team'), lit: path.startsWith('/team'), collapsed: collapsed, onTap: () => _go(context, '/team/manage')),
              _NavTile(key: const Key('mkt_nav_dept_expenses'), icon: Icons.receipt_long_outlined, label: 'Department Expenses', selected: path == '/accounts/admin-expenses', lit: path == '/accounts/admin-expenses', collapsed: collapsed, onTap: () => _go(context, '/accounts/admin-expenses')),
            ],
            // MORE ACCESS — only the features an admin has ticked for this
            // role in Settings → Roles (Calendar, Sales sections, Services…).
            // The Marketing login has no main menu, so without this those
            // grants were invisible (2026-11-26). Nothing un-ticked shows here.
            if (role == AppRole.marketingAdmin && grantedExtras(access, allowed).isNotEmpty) ...[
              const SizedBox(height: 18),
              if (!collapsed) Padding(padding: const EdgeInsets.fromLTRB(10, 0, 10, 6), child: Text('MORE ACCESS', style: mktText(10.5, weight: FontWeight.w800, color: Colors.white54, spacing: 1.2))),
              for (final g in grantedExtras(access, allowed))
                _NavTile(
                  key: Key('mkt_nav_extra_${g.route}'),
                  icon: g.icon,
                  label: g.label,
                  selected: path == g.route,
                  lit: path == g.route || (g.route != '/sales' && path.startsWith('${g.route}/')),
                  collapsed: collapsed,
                  onTap: () => _go(context, g.route),
                ),
            ],
            // MY HR — self-service for every staff member (2026-11-26).
            const SizedBox(height: 18),
            if (!collapsed) Padding(padding: const EdgeInsets.fromLTRB(10, 0, 10, 6), child: Text('MY HR', style: mktText(10.5, weight: FontWeight.w800, color: Colors.white54, spacing: 1.2))),
            _NavTile(key: const Key('mkt_nav_hr_home'), icon: Icons.home_work_outlined, label: 'HR Home', selected: path == '/hr/home', lit: path == '/hr/home', collapsed: collapsed, onTap: () => _go(context, '/hr/home')),
            _NavTile(key: const Key('mkt_nav_my_leave'), icon: Icons.event_busy_outlined, label: 'My Leave', selected: path == '/hr/leave', lit: path == '/hr/leave', collapsed: collapsed, onTap: () => _go(context, '/hr/leave')),
            _NavTile(key: const Key('mkt_nav_my_payslips'), icon: Icons.receipt_long, label: 'My Payslips', selected: path == '/hr/my-payslips', lit: path == '/hr/my-payslips', collapsed: collapsed, onTap: () => _go(context, '/hr/my-payslips')),
            // Internal staff mail — every login has it.
            const SizedBox(height: 18),
            _NavTile(key: const Key('mkt_nav_mail'), icon: Icons.mail_outline_rounded, label: 'N Mail', selected: path.startsWith('/mail'), lit: path.startsWith('/mail'), collapsed: collapsed, onTap: () => _go(context, '/mail')),
            _NavTile(key: const Key('mkt_nav_community'), icon: Icons.forum_outlined, label: 'Community', selected: path.startsWith('/community'), lit: path.startsWith('/community'), collapsed: collapsed, onTap: () => _go(context, '/community')),
          ]),
        ),
        Container(height: 1, color: Colors.white12),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(14)),
            child: collapsed
                ? Column(children: [
                    _FooterAction(icon: Icons.account_circle_outlined, label: 'Profile', selected: path == '/profile', onTap: () => _go(context, '/profile')),
                    _FooterAction(icon: Icons.logout_rounded, label: 'Logout', selected: false, onTap: () => _logout(context)),
                  ])
                : Row(children: [
                    Expanded(child: _FooterAction(icon: Icons.bug_report_outlined, label: 'Support', selected: path.startsWith('/helpdesk'), onTap: () => _go(context, '/helpdesk'))),
                    Expanded(child: _FooterAction(icon: Icons.cloud_download_outlined, label: 'Backup', selected: path.startsWith('/backup'), onTap: () => _go(context, '/backup'))),
                    Expanded(child: _FooterAction(icon: Icons.account_circle_outlined, label: 'Profile', selected: path == '/profile', onTap: () => _go(context, '/profile'))),
                    Expanded(child: _FooterAction(icon: Icons.logout_rounded, label: 'Logout', selected: false, onTap: () => _logout(context))),
                  ]),
          ),
        ),
      ]),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo({required this.collapsed});
  final bool collapsed;

  @override
  Widget build(BuildContext context) {
    final mark = Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(11), border: Border.all(color: const Color(0xFFC9A66B).withValues(alpha: 0.55))),
      child: Text('N', style: mktText(19, weight: FontWeight.w900, color: const Color(0xFFF5E6CA))),
    );
    if (collapsed) return Center(child: mark);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(children: [
        mark,
        const SizedBox(width: 10),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Team N', style: mktText(17, weight: FontWeight.w800, color: Colors.white, spacing: -0.2)),
          Text('ERP SUITE', style: mktText(9.5, weight: FontWeight.w700, color: Colors.white60, spacing: 1.6)),
        ]),
      ]),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({super.key, required this.icon, required this.label, required this.selected, required this.lit, required this.collapsed, required this.onTap, this.child = false, this.trailing});
  final IconData icon;
  final String label;
  final bool selected;

  /// Section is the current one even when its sub-item carries the highlight (icon/text stay bright).
  final bool lit;
  final bool collapsed;
  final bool child;
  final Widget? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected || lit ? Colors.white : Colors.white.withValues(alpha: 0.74);
    // an open tile shows its own label; only the icon-only (collapsed) sidebar needs a tooltip to say what the icon is
    Widget maybeTip(Widget w) => collapsed ? Tooltip(message: label, child: w) : w;
    return Padding(
      padding: EdgeInsets.only(left: child && !collapsed ? 14 : 0, top: 1.5, bottom: 1.5),
      child: Material(
        color: selected ? _MarketingSidebarState._active : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          hoverColor: Colors.white.withValues(alpha: 0.06),
          onTap: onTap,
          child: maybeTip(
            Padding(
              padding: EdgeInsets.symmetric(horizontal: collapsed ? 8 : 11, vertical: child ? 7 : 9),
              child: Row(mainAxisAlignment: collapsed ? MainAxisAlignment.center : MainAxisAlignment.start, children: [
                Icon(icon, size: child ? 17 : 20, color: fg),
                if (!collapsed) ...[
                  const SizedBox(width: 11),
                  Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: mktText(child ? 12.5 : 13.5, weight: selected ? FontWeight.w700 : FontWeight.w500, color: fg))),
                  ?trailing,
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _FooterAction extends StatelessWidget {
  const _FooterAction({required this.icon, required this.label, required this.selected, required this.onTap});
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? Colors.white : Colors.white.withValues(alpha: 0.72);
    final body = InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(color: selected ? Colors.white.withValues(alpha: 0.10) : null, borderRadius: BorderRadius.circular(10)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(height: 3),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: mktText(9.5, weight: selected ? FontWeight.w700 : FontWeight.w500, color: color)),
        ]),
      ),
    );
    return Tooltip(message: label, child: body);
  }
}
