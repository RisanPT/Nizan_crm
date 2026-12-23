// The main phone screens of the layout audit (test/layout_overflow_test.dart),
// each with the login that uses it and long, realistic fake data.
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/features/accounts/presentation/screens/accounts_invoices_screen.dart';
import 'package:nizan_crm/features/accounts/presentation/screens/accounts_collections_screen.dart';
import 'package:nizan_crm/features/accounts/presentation/screens/combined_accounts_dashboard_screen.dart';
import 'package:nizan_crm/features/bookings/presentation/screens/add_booking_screen.dart';
import 'package:nizan_crm/features/bookings/presentation/screens/booking_requests_screen.dart';
import 'package:nizan_crm/features/bookings/presentation/screens/calendar_screen.dart';
import 'package:nizan_crm/features/bookings/presentation/screens/manage_booking_screen.dart';
import 'package:nizan_crm/features/ceo/presentation/screens/ceo_home_screen.dart';
import 'package:nizan_crm/features/consultations/presentation/screens/consultations_dashboard_screen.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/driver/driver_dashboard.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/driver/driver_works_screen.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/fleet_assignments_screen.dart';
import 'package:nizan_crm/features/hr/home/presentation/screens/hr_home_screen.dart';
import 'package:nizan_crm/features/inventory/presentation/screens/inventory_stock_screen.dart';
import 'package:nizan_crm/features/marketing/presentation/screens/marketing_dashboard_screen.dart';
import 'package:nizan_crm/features/notifications/presentation/screens/notifications_screen.dart';
import 'package:nizan_crm/features/portfolio/presentation/portfolio_screen.dart';
import 'package:nizan_crm/features/sales/presentation/screens/sales_invoices_screen.dart';
import 'package:nizan_crm/features/sales/presentation/screens/sales_person_dashboard_screen.dart';
import 'package:nizan_crm/features/sales/presentation/screens/sales_workspace_screen.dart';
import 'package:nizan_crm/presentation/screens/artist_finance_screen.dart';
import 'package:nizan_crm/presentation/screens/artist_works_screen.dart';
import 'package:nizan_crm/presentation/screens/clients_directory_screen.dart';
import 'package:nizan_crm/presentation/screens/dashboard_screen.dart';
import 'package:nizan_crm/presentation/screens/profile_screen.dart';

import 'fixtures.dart';
import 'marketing_fixtures.dart';
import 'phone_harness.dart';

AuthSession session(
  String role, {
  String name = 'Sreelakshmi Unnikrishnan Nair',
}) => AuthSession(
  token: 't',
  userId: 'u1',
  name: name,
  email: 'sreelakshmi.unnikrishnan@teamnmakeovers.com',
  role: role,
  employeeId: 'e1',
);

/// Every screen of the audit, built fresh for each test.
List<PhoneScreen> phoneScreens() => [
  PhoneScreen(
    name: 'sales leads',
    file: 'lib/features/sales/presentation/screens/sales_workspace_screen.dart',
    route: '/sales/leads',
    session: session('sales'),
    api: fakeApi,
    build: (_) => const SalesWorkspaceScreen(),
  ),
  PhoneScreen(
    name: 'sales home',
    file:
        'lib/features/sales/presentation/screens/sales_person_dashboard_screen.dart',
    route: '/sales/home',
    shellAppBar: false,
    session: session('sales'),
    api: fakeApi,
    build: (_) => const SalesPersonDashboardScreen(),
  ),
  PhoneScreen(
    name: 'bookings list',
    file: 'lib/features/sales/presentation/screens/sales_invoices_screen.dart',
    route: '/sales',
    session: session('sales'),
    api: fakeApi,
    build: (_) => const SalesBookingsScreen(),
  ),
  PhoneScreen(
    name: 'booking requests',
    file:
        'lib/features/bookings/presentation/screens/booking_requests_screen.dart',
    route: '/booking/requests',
    session: session('crm'),
    api: fakeApi,
    build: (_) => const BookingRequestsScreen(),
  ),
  PhoneScreen(
    name: 'manage booking',
    file:
        'lib/features/bookings/presentation/screens/manage_booking_screen.dart',
    route: '/booking/manage/:id',
    location: '/booking/manage/b1',
    session: session('admin'),
    api: fakeApi,
    build: (s) => ManageBookingScreen(bookingId: s.pathParameters['id'] ?? ''),
  ),
  PhoneScreen(
    name: 'add booking',
    file: 'lib/features/bookings/presentation/screens/add_booking_screen.dart',
    route: '/booking/add',
    session: session('admin'),
    api: fakeApi,
    build: (_) => const AddBookingScreen(),
  ),
  PhoneScreen(
    name: 'calendar',
    file: 'lib/features/bookings/presentation/screens/calendar_screen.dart',
    route: '/calendar',
    session: session('admin'),
    api: fakeApi,
    build: (_) => const CalendarScreen(),
  ),
  PhoneScreen(
    name: 'admin dashboard',
    file: 'lib/presentation/screens/dashboard_screen.dart',
    route: '/',
    session: session('admin'),
    api: fakeApi,
    build: (_) => const DashboardScreen(),
  ),
  PhoneScreen(
    name: 'clients list',
    file: 'lib/presentation/screens/clients_directory_screen.dart',
    route: '/clients',
    session: session('manager'),
    api: fakeApi,
    build: (_) => const ClientsDirectoryScreen(),
  ),
  PhoneScreen(
    name: 'artist works',
    file: 'lib/presentation/screens/artist_works_screen.dart',
    route: '/works',
    session: session('artist'),
    api: fakeApi,
    build: (_) => const ArtistWorksScreen(),
  ),
  PhoneScreen(
    name: 'artist finance',
    file: 'lib/presentation/screens/artist_finance_screen.dart',
    route: '/finance',
    session: session('artist'),
    api: fakeApi,
    build: (_) => const ArtistFinanceScreen(),
  ),
  PhoneScreen(
    name: 'artist portfolio',
    file: 'lib/features/portfolio/presentation/portfolio_screen.dart',
    route: '/portfolio',
    session: session('artist'),
    api: fakeApi,
    // its own top bar on phones: name, search, ＋, bell, menu (Phase 3)
    shellAppBar: false,
    build: (_) => const ArtistPortfolioScreen(),
  ),
  PhoneScreen(
    name: 'accounts dashboard',
    file:
        'lib/features/accounts/presentation/screens/combined_accounts_dashboard_screen.dart',
    route: '/accounts/dashboard',
    session: session('accounts'),
    api: fakeApi,
    build: (_) => const CombinedAccountsDashboardScreen(),
  ),
  PhoneScreen(
    name: 'accounts collections',
    file:
        'lib/features/accounts/presentation/screens/accounts_collections_screen.dart',
    route: '/accounts/artist-collections',
    session: session('accounts'),
    api: fakeApi,
    build: (_) => const AccountsCollectionsScreen(),
  ),
  PhoneScreen(
    name: 'accounts invoices',
    file:
        'lib/features/accounts/presentation/screens/accounts_invoices_screen.dart',
    route: '/accounts/invoices',
    session: session('accounts'),
    api: fakeApi,
    build: (_) => const AccountsInvoicesScreen(),
  ),
  PhoneScreen(
    name: 'driver jobs',
    file:
        'lib/features/fleet/presentation/screens/driver/driver_dashboard.dart',
    route: '/driver/jobs',
    session: session('driver'),
    api: fakeApi,
    // the shell bar steps aside on phones; the screen's own header has the menu and bell (audit row 17)
    shellAppBar: false,
    build: (_) => const DriverDashboard(),
  ),
  PhoneScreen(
    name: 'driver works',
    file:
        'lib/features/fleet/presentation/screens/driver/driver_works_screen.dart',
    route: '/driver/works',
    session: session('driver'),
    api: fakeApi,
    // the shell bar steps aside on phones; the screen's own header has the menu and bell (audit row 17)
    shellAppBar: false,
    build: (_) => const DriverWorksScreen(),
  ),
  PhoneScreen(
    name: 'fleet assignments',
    file:
        'lib/features/fleet/presentation/screens/fleet_assignments_screen.dart',
    route: '/fleet/assignments',
    session: session('fleet_manager'),
    api: fakeApi,
    build: (_) => const FleetAssignmentsScreen(),
  ),
  PhoneScreen(
    name: 'HR home',
    file: 'lib/features/hr/home/presentation/screens/hr_home_screen.dart',
    route: '/hr/home',
    session: session('admin'),
    api: fakeApi,
    build: (_) => const HrHomeScreen(),
  ),
  PhoneScreen(
    name: 'inventory stock',
    file:
        'lib/features/inventory/presentation/screens/inventory_stock_screen.dart',
    route: '/inventory/stock',
    session: session('inventory_manager'),
    api: fakeApi,
    build: (_) => const InventoryStockScreen(),
  ),
  PhoneScreen(
    name: 'marketing dashboard',
    file:
        'lib/features/marketing/presentation/screens/marketing_dashboard_screen.dart',
    route: '/marketing/dashboard',
    session: session('marketing_admin'),
    api: fakeApi,
    overrides: marketingOverrides(),
    build: (_) => const MarketingDashboardScreen(),
  ),
  PhoneScreen(
    name: 'CEO home',
    file: 'lib/features/ceo/presentation/screens/ceo_home_screen.dart',
    route: '/ceo',
    session: session('ceo'),
    api: fakeApi,
    build: (_) => const CeoHomeScreen(),
  ),
  PhoneScreen(
    name: 'stylist dashboard',
    file:
        'lib/features/consultations/presentation/screens/consultations_dashboard_screen.dart',
    route: '/consultations/dashboard',
    session: session('stylist'),
    api: fakeApi,
    build: (_) => const ConsultationsDashboardScreen(),
  ),
  PhoneScreen(
    name: 'notifications',
    file:
        'lib/features/notifications/presentation/screens/notifications_screen.dart',
    route: '/notifications',
    session: session('admin'),
    api: fakeApi,
    build: (_) => const NotificationsScreen(),
  ),
  PhoneScreen(
    name: 'profile',
    file: 'lib/presentation/screens/profile_screen.dart',
    route: '/profile',
    session: session('artist'),
    api: fakeApi,
    build: (_) => const ProfileScreen(),
  ),
];
