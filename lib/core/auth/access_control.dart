import '../models/auth_session.dart';
import 'app_role.dart';

/// The client bridal app (phone sign-in, the concierge chat) is not live yet — its server runs apart (nizan_bride_backend) — so
/// Client Chat and App Clients stay out of the CRM: no menu item, no page, no chat figures on the CRM Dashboard. Set to true when
/// the app launches; everything comes back as it was.
const kClientAppLive = false;

/// Resolves what the signed-in user may access.
///
/// Permissions come from the backend `Role` record, so an administrator can
/// change a role's features without a code change. When the session carries no
/// permissions — an older stored session, or a backend that predates roles —
/// this falls back to the built-in [AppRole] matrix, so access never silently
/// disappears for an existing user.
class Access {
  final AppRole role;
  final Set<String> granted;

  /// Landing page from the role record; blank falls back to [AppRole.homeRoute]
  /// so built-in roles behave exactly as before.
  final String configuredHomeRoute;

  /// Mirrors [AuthSession.isDepartmentHead] — true when this user can manage
  /// their own department's staff members.
  final bool isDepartmentHead;

  /// Mirrors [AuthSession.artistHead] — an artist who also leads the artist
  /// team, granting the Artist Head dashboard on top of their artist role.
  final bool artistHead;

  /// Mirrors [AuthSession.creativeDirector] — the "Also Creative Director" switch: the Creative Director dashboard and the creative
  /// side of Marketing (Creative Portfolio, Socials), never campaigns, Meta or reports.
  final bool creativeDirector;

  /// Mirrors [AuthSession.reelReviewer] — on the reel review panel (any department): "Reels to review".
  final bool reelReviewer;

  /// Mirrors [AuthSession.marketingManager] — the Marketing Manager through the team, whatever the login's own role (the server already
  /// lets them run Marketing — audit TM-18).
  final bool marketingManager;

  /// The raw role key (e.g. 'finance_head'), for the few screens that belong
  /// to one specific role rather than to an [AppRole] group.
  final String roleKey;

  const Access(this.role, this.granted,
      {this.configuredHomeRoute = '',
      this.isDepartmentHead = false,
      this.artistHead = false,
      this.creativeDirector = false,
      this.reelReviewer = false,
      this.marketingManager = false,
      this.roleKey = ''});

  factory Access.of(AuthSession? session) {
    final role = AppRole.fromString(session?.role);
    return Access(
      role,
      (session?.permissions ?? const []).toSet(),
      configuredHomeRoute: session?.homeRoute ?? '',
      // The real "department head" flag only (2026-11-26). It used to be
      // guessed from the role name (anything ending in manager/admin), which
      // opened HRMS to e.g. fleet / inventory / marketing logins by name.
      isDepartmentHead: session?.isDepartmentHead ?? false,
      artistHead: session?.artistHead ?? false,
      creativeDirector: session?.creativeDirector ?? false,
      reelReviewer: session?.reelReviewer ?? false,
      marketingManager: session?.marketingManager ?? false,
      roleKey: session?.role.trim().toLowerCase() ?? '',
    );
  }

  bool get _usesFallback => granted.isEmpty;

  /// True when [key] is granted; falls back to the hard-coded default.
  /// Admin/Manager always have blanket access across all features.
  /// Parent-aware: a module counts as visible if either the parent key OR any
  /// of its sub-keys (`parent.child`) is granted.
  bool has(String key, bool fallback) {
    if (isFullAccess) return true;
    if (_usesFallback) return fallback;
    if (key == 'consultations' || key == 'stylist') {
      return role == AppRole.stylist ||
          granted.contains('consultations') ||
          granted.contains('stylist') ||
          granted.any((k) => k.startsWith('consultations.') || k.startsWith('stylist.'));
    }
    return granted.contains(key) || granted.any((k) => k.startsWith('$key.'));
  }

  /// True when a specific sub-section (`sales.leads`, `it.projects`) is allowed.
  /// Admin/Manager always have blanket access across all sub-features.
  /// Backward compatible:
  ///  • a role with NO explicit permissions uses the parent's role default;
  ///  • granting the parent key alone means the whole module (all sub-sections);
  ///  • otherwise the exact sub-key must be present.
  bool canSeeSub(String subKey) {
    if (isFullAccess) return true;
    final dot = subKey.indexOf('.');
    final parent = dot == -1 ? subKey : subKey.substring(0, dot);
    final child = dot == -1 ? '' : subKey.substring(dot + 1);
    // the Marketing Manager through the team runs the whole module, as the server lets them (audit TM-18)
    if (parent == 'marketing' && marketingManager) return true;
    if (_usesFallback) return _parentFallback(parent);
    if (parent == 'consultations' || parent == 'stylist') {
      if (role == AppRole.stylist || granted.contains('consultations') || granted.contains('stylist')) {
        return true;
      }
      return granted.contains(subKey) ||
          (child.isNotEmpty && (granted.contains('consultations.$child') || granted.contains('stylist.$child')));
    }
    if (granted.contains(parent)) return true;
    return granted.contains(subKey);
  }

  bool _parentFallback(String parent) {
    switch (parent) {
      case 'dashboard':
        return role.canSeeDashboard;
      case 'clients':
        return role.canSeeClients;
      case 'calendar':
        return role.canSeeCalendar;
      case 'bookings':
      case 'trials':
        return role.canSeeBookings;
      case 'services':
        return role.canSeeServices;
      case 'staff':
        return role.canSeeStaff;
      case 'sales':
        return role.canSeeSales;
      case 'finance':
        return role.canSeeFinance;
      case 'company_finance':
        return role.canSeeCompanyFinance;
      case 'company_reports':
        return role.canSeeCompanyReports;
      case 'payables':
        return role.canSeePayables;
      case 'fleet':
        return role.canSeeFleet;
      case 'inventory':
        return role.canManageInventory;
      case 'marketing':
        return role.canManageMarketing;
      case 'reports':
        return role.canSeeCEOReport;
      case 'it':
        return role.canSeeIt;
      case 'planning':
        return role.canSeePlanning;
      case 'leave':
        return role.canSeeLeaveRequests;
      case 'consultations':
      case 'stylist':
        return role == AppRole.stylist;
      default:
        return false;
    }
  }

  // Admin and manager keep blanket access regardless of the matrix, so an
  // administrator can never lock themselves out of Settings.
  bool get isFullAccess => role.isFullAccess;

  /// The company-wide Dashboard (Operations / Sales / Marketing / Finance). Never the CRM Head's, even with the permission ticked:
  /// they see only their own CRM Dashboard, and '/' sends them there.
  bool get canSeeDashboard => !isCrmHead && has('dashboard', role.canSeeDashboard);
  bool get canSeeClients => has('clients', role.canSeeClients);
  bool get canSeeCalendar =>
      isFullAccess || canSeeArtistHead || has('calendar', role.canSeeCalendar);
  bool get canSeeBookings => has('bookings', role.canSeeBookings);
  bool get canSeeTrials => has('trials', role.canSeeBookings);

  // Stylist / consultations module. Accessible via 'stylist' or 'consultations'
  // permission, or by any user with role 'stylist' / 'stylist_lead'.
  bool get canSeeConsultations =>
      role == AppRole.stylist ||
      roleKey == 'stylist' ||
      roleKey == 'stylist_lead' ||
      has('consultations', role == AppRole.stylist) ||
      has('stylist', role == AppRole.stylist);

  /// Consultation notes, preferences and next steps — the sensitive part of a
  /// consultation. Server-side redaction is the real gate; this hides the UI.
  bool get canSeeConsultationNotes =>
      canSeeSub('consultations.notes') || canSeeSub('stylist.notes');

  /// Stylist dashboard / reports.
  bool get canSeeConsultationReports =>
      canSeeSub('consultations.reports') || canSeeSub('stylist.reports');
  bool get canSeeServices => has('services', role.canSeeServices);
  /// Company-wide HR (2026-11-26): admin/manager, the `hr` role, or the WHOLE
  /// `staff` module. A lone sub-key such as `staff.slots` no longer counts — it
  /// opens only its own screen (see canSeeSub) — matching the server rule in
  /// utils/hrDeptScope.js.
  bool get canSeeStaff {
    if (isFullAccess || isHrRole) return true;
    if (_usesFallback) return role.canSeeStaff;
    return granted.contains('staff');
  }

  /// Company-wide HR for one module (mirrors the server's getHrScope "wide"):
  /// admin/manager, the hr role, the whole staff module, or the module's own
  /// key. Department heads are NOT this — they act on their own team only.
  bool isHrWideFor(String moduleKey) =>
      canSeeStaff || (!_usesFallback && granted.contains(moduleKey));

  /// May see / change pay company-wide (server canSeeAllEmployeePay): HR,
  /// payroll and finance — never a department head on their own.
  bool get canManagePay =>
      isFullAccess ||
      isHrRole ||
      roleKey == 'accounts' ||
      roleKey == 'finance_head' ||
      canSeeSub('staff.salaries') ||
      canSeeSub('payables.admin_salaries') ||
      canSeeSub('payables.operations_salaries');

  /// May mark expense claims paid (server reimbursement canPay): Finance / HR
  /// / admin, or the staff / reimbursement / payables keys.
  bool get canPayClaims =>
      isFullAccess ||
      isHrRole ||
      roleKey == 'accounts' ||
      roleKey == 'finance_head' ||
      (!_usesFallback &&
          (granted.contains('staff') || granted.contains('reimbursement') || granted.contains('payables')));

  /// Show the HRMS menu group at all: company-wide HR, a department head (team
  /// view), or anyone holding at least one staff.* screen (its item is then
  /// filtered by the route guard).
  bool get canSeeHrmsMenu =>
      canSeeStaff || isDepartmentHead || has('staff', role.canSeeStaff);
  bool get canSeeSales => has('sales', role.canSeeSales);
  bool get canSeeFinance => isFullAccess || isCeo || has('finance', role.canSeeFinance);
  // isFullAccess bypass so a brand-new section is never invisible to admin /
  // manager before the `company_finance` key has been granted to their role.
  bool get canSeeCompanyFinance =>
      isFullAccess || isCeo || has('company_finance', role.canSeeCompanyFinance);
  bool get canSeeCompanyReports =>
      isFullAccess || isCeo || has('company_reports', role.canSeeCompanyReports);
  bool get canSeePayables =>
      isFullAccess || isCeo || has('payables', role.canSeePayables);

  /// The HR role (owner decision 2026-11-16): manages staff logins, approvals
  /// and the leave desk on top of its Staff / HR module.
  bool get isHrRole => roleKey == 'hr';

  /// May change booking slot capacity — mirrors backend slotController
  /// MANAGE_ROLES exactly (admin / manager / hr role); others read only.
  bool get canManageSlotCapacity =>
      roleKey == 'admin' || roleKey == 'manager' || roleKey == 'hr';

  /// Finance Head dashboard — the finance_head role, or full-access management.
  bool get canSeeFinanceHeadDashboard =>
      isFullAccess || roleKey == 'finance_head';

  /// The Administrative Expenses screen. Accounts/Admin reach it through the
  /// normal payables permission; any department head also reaches it to SUBMIT
  /// their own department's expenses for Accounts to approve.
  bool get canSeeAdminExpenses =>
      isFullAccess || canSeeSub('payables.admin_expenses') || isDepartmentHead;
  bool get canSeeFleet => has('fleet', role.canSeeFleet);
  bool get canManageInventory => has('inventory', role.canManageInventory);
  bool get canManageMarketing => has('marketing', role.canManageMarketing) || marketingManager;

  /// The Team Dashboard and the EOD screen — the menu and the route use this same rule (audit TM-11: the menu showed them to roles the
  /// route then sent home). The `marketing.eod` key (or the whole module), or the Marketing Manager through the team.
  bool get canSeeMarketingTeam => canSeeSub('marketing.eod') || marketingManager;

  /// Team N Website (public site CMS). Matches the backend rule exactly
  /// (middleware/websiteAccess.js): the admin role, or the `website` key, or a
  /// `website.*` sub-key. Unlike other modules, Manager does NOT get it by
  /// default — it is admin + marketing_admin only unless granted.
  bool get canSeeWebsite =>
      roleKey == 'admin' ||
      granted.contains('website') ||
      granted.any((k) => k.startsWith('website.'));

  /// One area of Team N Website: content | gallery | packages | enquiries.
  bool canSeeWebsiteArea(String area) =>
      roleKey == 'admin' ||
      granted.contains('website') ||
      granted.contains('website.$area');
  bool get canSeeCEOReport => has('reports', role.canSeeCEOReport);

  /// The Associate Works report: Operations (CRM), the artist head, Accounts and the owners. Sales and artists do not see it (the server
  /// refuses them too). Operations sees the works; only Accounts and the owners also see the fees.
  bool get canSeeAssociateWorks =>
      isFullAccess ||
      isCeo ||
      role == AppRole.crm ||
      role == AppRole.accounts ||
      canSeeArtistHead;

  /// Converting the old free-text "temporary staff" names into associates (it rewrites many bookings at once): Operations (CRM), managers and
  /// admins — the server enforces the same list.
  bool get canConvertTempStaff => isFullAccess || role == AppRole.crm;

  /// On the CRM (Client Relations) team: a CRM member or the CRM Head.
  bool get isCrmTeam => role == AppRole.crm;

  /// The CRM Head: the crm_manager role ("CRM Head"), or a CRM login marked as the department's head. Assigns the team's work and
  /// sees everyone's figures (the server decides the same way — backend utils/crmAccess.js).
  bool get isCrmHead => role == AppRole.crm && (roleKey == 'crm_manager' || isDepartmentHead);

  /// Deleting a booking (user 2026-12-18): managers only — the admin, a manager, a sales manager, a regional manager or the CRM Head
  /// (the server decides the same way — backend utils/bookingDelete.js). Everyone else cancels.
  bool get canDeleteBookings =>
      const {'admin', 'manager', 'sales_manager', 'regional_manager'}.contains(roleKey) || isCrmHead;

  /// The CRM Head's dashboard (team figures, assigning work, reports): the head and management.
  // not the CEO / Executive Director: the user took the CRM out of the leadership login (2026-12-04)
  bool get canSeeCrmDashboard => isFullAccess || isCrmHead;

  /// The CRM work screens (my work, cases): the CRM team, plus everyone who sees the dashboard.
  bool get canSeeCrmWork => isCrmTeam || canSeeCrmDashboard;

  /// May hand CRM work to a team member (or move it): the CRM Head and management. The leaders read only.
  bool get canAssignCrmWork => isFullAccess || isCrmHead;

  /// The smart booking allocation (Allocation Board, Artist Management, the suggestions on confirm) — the server decides the same way
  /// (backend utils/allocationAccess.js). The CEO / Executive Director read it.
  bool get canSeeAllocation => isFullAccess || isCeo || isCrmTeam || canSeeArtistHead;

  /// The Artist Head proper (not the regional one): the artist_head role, or an artist flagged as head.
  bool get _isArtistHeadProper => (role == AppRole.artistHead && roleKey != 'regional_artist_head') || artistHead;

  /// May give a new work to an artist team (confirm a suggestion): the CRM team, the Artist Head, managers.
  bool get canAllocateArtists => isFullAccess || isCrmTeam || _isArtistHeadProper;

  /// May OK an EXTRA (4th) slot on a peak day: the Artist Head and managers.
  bool get canApproveExtraSlots => isFullAccess || _isArtistHeadProper;

  /// May set up the teams (main artist, assistants, preferred places, rotation, slots): the whole CRM team, the Artist Head, managers.
  bool get canManageArtistTeams => isFullAccess || isCrmTeam || _isArtistHeadProper;

  /// May read a booking's artist allocation (who has it, or why it waits): the allocation's readers and the salespeople.
  bool get canSeeBookingAllocation => canSeeAllocation || role == AppRole.sales;

  /// Add Booking's "Artist" step: the salespeople choose (or change) the artist while making the booking; CRM, the Artist Head and
  /// managers too. (The server re-checks every choice — backend utils/allocationAccess.js.)
  bool get canPickArtistAtBooking => canAllocateArtists || role == AppRole.sales;

  /// Booking intelligence (backend utils/bookingIntelAccess.js): the day levels, the dead slots and the date chip on leads — the
  /// people who sell, fill and plan artist slots.
  bool get canSeeBookingIntel => isFullAccess || isCeo || isCrmTeam || role == AppRole.artistHead || role == AppRole.sales || role == AppRole.marketingAdmin || isHrRole;

  /// Work the dead slots and the "Leads for open dates" list.
  bool get canActOnBookingIntel => isFullAccess || isCrmTeam || _isArtistHeadProper || role == AppRole.sales || role == AppRole.marketingAdmin;

  /// Change the booking-intelligence rules, alerts and auspicious days.
  bool get canEditBookingIntel => isFullAccess || isCrmHead || _isArtistHeadProper || roleKey == 'sales_manager' || roleKey == 'salesmanager';

  /// May change who works a booking on Manage Booking. The user's rule (2026-12-01): a salesperson chooses the artist only AT BOOKING
  /// TIME — after that, CRM / the Artist Head / managers (the server refuses a salesperson's change: ARTIST_EDIT_NOT_ALLOWED).
  bool get canEditBookingArtists => role != AppRole.sales;

  /// Artist Head dashboard — only the dedicated artist_head role, or an artist flagged
  /// as also-head.
  bool get canSeeArtistHead =>
      role == AppRole.artistHead || artistHead;

  /// Every artist's work times (the day-of flow): admin / manager and the Artist Head. An artist sees her own in My Works → My Time.
  /// The server decides the same (controllers/workVisitController.js getWorkTimeReport).
  bool get canSeeWorkTimeReport => isFullAccess || canSeeArtistHead;

  /// The artists' portfolio (her works — finished on Instagram, raw in Dropbox —, colleagues' work, her reviews): an artist or
  /// assistant login (backend utils/portfolioAccess.js isPortfolioArtist; the server also needs her linked artist profile).
  bool get canSeePortfolio => role == AppRole.artist;

  /// May write the Artist Head's review of the artists' work and read every kind of review (backend canHeadReview): the Artist Head,
  /// the Creative Director, management.
  bool get canReviewArtists => isFullAccess || _isArtistHeadProper || creativeDirector; // not the regional head: the server refuses her

  /// The Creative Director dashboard: the Creative Director, Marketing managers / admins, and leadership (read-only).
  bool get canSeeCreativeDirector =>
      creativeDirector || isFullAccess || isCeo || roleKey == 'marketing_admin' || roleKey == 'marketing_manager';

  /// The creative screens of Marketing (Creative Portfolio, Socials and its posts): Marketing, or the Creative Director — whose own
  /// role may have no Marketing access at all (an artist).
  bool get canSeeCreativeWork => canManageMarketing || creativeDirector;

  /// Adds finished works to the Artist Gallery — from Instagram (Meta) or from Dropbox links — and takes Dropbox works out (backend
  /// artistGalleryController mayManageGallery): ONLY the Creative Director and admin / management (the owner's rule, 2026-12-03).
  /// Marketing sees the gallery but does not add to it.
  bool get canManageArtistGallery => isFullAccess || creativeDirector;

  /// Ready to post — the approved videos Marketing posts on Instagram, marking each posted (its link) or not posting (backend
  /// readyToPostController mayPostWork): Marketing, the Creative Director, admin / management; never leadership (they post nothing).
  bool get canPostArtistWork => (canManageArtistGallery || canSeeCreativeWork) && !isCeo;

  /// Sets what an artist / assistant does on a work (Makeup / Hair / Saree draping — her portfolio is credited by part; backend
  /// portfolioAccess.maySetSkills): the Creative Director, management, the Artist Head and HR.
  bool get canSetArtistSkills => canManageArtistGallery || _isArtistHeadProper || isHrRole;

  /// The reel review panel (backend controllers/reelReviewController.js). Who reviews — everyone, chosen departments and people, left
  /// out, paused — is the Creative Director's (and management's) alone.
  bool get canManageReviewPanel => canManageArtistGallery;

  /// Sends reels (old ones too) to the panel, to random or hand-picked reviewers: the Creative Director, management, the Artist Head.
  bool get canSendReelReviews => canManageArtistGallery || canReviewArtists;

  /// The panel's results, with each reviewer's name: those who send, and leadership (read only).
  bool get canSeePanelResults => canSendReelReviews || isCeo;

  /// The Artist Gallery (every artist's finished work): those who add to it, the reviewers (the Artist Head), Marketing (view only) and
  /// the CEO / Executive Director (view only — the user, 2026-12-04: "CEO needs show the portfolio"; backend isGalleryViewer).
  bool get canSeeArtistGallery => canManageArtistGallery || canReviewArtists || canSeeCreativeWork || isCeo;

  /// The CEO login: sees the whole company and changes nothing but its decisions (the server enforces it —
  /// backend middleware/ceoGuard.js). This flag only tidies the screens: it never grants anything.
  bool get isCeo => role == AppRole.ceo;

  /// The Executive Director login — the CEO's rules and screens, a second leader (see [isCeo]).
  bool get isExecutiveDirector => isCeo && roleKey == 'executive_director';

  /// How the leader's role reads on screen: "CEO" or "Executive Director".
  String get leadershipTitle => isExecutiveDirector ? 'Executive Director' : 'CEO';

  /// A leadership login looks and decides; the server refuses every other write, so screens hide their write controls from it.
  bool get isViewOnly => isCeo;

  /// May change the status of an entry in the manual decisions log: the leaders and the administrators (not Accounts).
  bool get canSettleDecisionLog => isCeo || roleKey == 'admin' || roleKey == 'manager';

  /// May change the Decision rules (what needs the CEO / Executive Director): an administrator or a leader — never a manager.
  bool get canEditDecisionRules => roleKey == 'admin' || isCeo;

  /// The CEO home (decisions inbox + company at a glance): the CEO, or full-access management who want to see what the CEO sees.
  bool get canSeeCeoHome => isFullAccess || isCeo || has('ceo', false);

  /// Client reviews & chat — accessible to CRM, Sales, Accounts, and full-access management.
  bool get canSeeClientReviews =>
      isFullAccess ||
      isCeo || // read-only: the server refuses every write
      role == AppRole.crm ||
      role == AppRole.accounts ||
      canSeeSales;

  bool get canSeeClientChat => kClientAppLive && canSeeClientReviews;
  bool get canSeeAppClients => kClientAppLive && canSeeClientReviews;

  // IT hub (projects, task board, and — later — helpdesk tickets). No AppRole
  // matrix entry yet, so it's driven by the granted 'it' permission (admin/
  // manager see it via the isFullAccess bypass).
  bool get canSeeIt => isFullAccess || has('it', false);

  /// Company-wide Projects / Planning — a top-level, department-scoped module
  /// (content is scoped server-side). Visible to all roles by default, like
  /// Company Reports; admins can still gate it via the `planning` permission.
  bool get canSeePlanning => isFullAccess || has('planning', role.canSeePlanning);

  /// Full command over the Company Projects portfolio — sees the leadership
  /// Planning Dashboard and can create/manage projects in ANY department.
  /// Admin/manager, or a role granted `planning.manage` (e.g. Executive
  /// Coordinator). Mirrors backend `projectAccess.seesAllProjects`.
  bool get canManageAllPlanning => isFullAccess || canSeeSub('planning.manage');

  /// True when user is an IT Project Manager who can create, edit, delete, and
  /// control all projects across the organization.
  bool get isITManager =>
      isFullAccess ||
      role == AppRole.admin ||
      role == AppRole.manager ||
      isDepartmentHead ||
      canSeeSub('it.manage');

  bool get canSeeLeaveRequests => has('leave', role.canSeeLeaveRequests);

  /// Settings stays admin/manager-only even if granted, to protect the role
  /// editor itself from being handed out accidentally.
  bool get canSeeSettings => isFullAccess && has('settings', true);

  // ── Behavioural flags (not feature toggles) ───────────────────────────────
  bool get canVerifyFinance => role.canVerifyFinance;
  bool get isScopedToOwnEntries => role.isScopedToOwnEntries;
  String get homeRoute =>
      configuredHomeRoute.isNotEmpty ? configuredHomeRoute : role.homeRoute;

  // ── Department Head team management ───────────────────────────────────────

  /// True when this user may add/edit/deactivate staff in their own department.
  /// Full-access roles (admin/manager) always qualify.
  bool get canManageTeam => isFullAccess || isDepartmentHead;

  /// The set of role keys this user is allowed to assign when creating a new
  /// team member. An empty set means "no restriction" (admin / manager can
  /// assign any role — the caller shows the full list).
  Set<String> get creatableRoles {
    if (isFullAccess) return {};
    if (isDepartmentHead) return role.allowedSubordinateRoles;
    return {};
  }
}
