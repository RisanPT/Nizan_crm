// DESKTOP GOLDENS (1440×900 logical px): the desktop layout of key screens, frozen BEFORE the phone-only (< 600 px) fixes, so those
// fixes can prove the desktop did not change.
//
// The goldens are generated on macOS (they are compared on macOS only). Regenerate them ONLY when a desktop change is intended:
//   flutter test --update-goldens test/goldens/
// Run:  flutter test test/goldens/
//
// Each screen sits in the app's real desktop shell (MainLayout + sidebar) at its real route, on the macOS target platform, with fixed
// stand-in data (no network, no backend) dated 2025 – Nov 2026, so nothing depends on the real today; every golden first checks that
// no text on screen came from the real clock. Text uses Flutter's test font (see flutter_test_config.dart).
import 'package:flutter/services.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nizan_crm/features/consultations/controllers/consultation_provider.dart' show consultationSummaryProvider;
import 'package:nizan_crm/features/consultations/data/consultation_summary.dart' show ConsultationSummary;
import 'package:nizan_crm/features/consultations/presentation/screens/consultations_dashboard_screen.dart';
import 'package:nizan_crm/features/notifications/controllers/notification_providers.dart' show notificationsProvider;
import 'package:nizan_crm/features/notifications/data/app_notification.dart' show NotificationPage;
import 'package:nizan_crm/features/notifications/presentation/screens/notifications_screen.dart';
import 'package:nizan_crm/features/sales/presentation/screens/sales_invoices_screen.dart';
import 'package:nizan_crm/features/sales/presentation/screens/sales_person_dashboard_screen.dart';
import 'package:nizan_crm/presentation/screens/dashboard_screen.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart'
    show currentEmployeeProvider;
import 'package:nizan_crm/presentation/screens/profile_screen.dart';
import 'package:nizan_crm/core/models/employee.dart';
import 'package:nizan_crm/features/accounts/presentation/screens/accounts_invoices_screen.dart';
import 'package:nizan_crm/features/accounts/presentation/screens/accounts_collections_screen.dart';
import 'package:nizan_crm/features/accounts/presentation/screens/combined_accounts_dashboard_screen.dart';
import 'package:nizan_crm/features/bookings/presentation/screens/add_booking_screen.dart';
import 'package:nizan_crm/features/bookings/presentation/screens/booking_requests_screen.dart';
import 'package:nizan_crm/features/bookings/presentation/screens/calendar_screen.dart';
import 'package:nizan_crm/features/bookings/presentation/screens/manage_booking_screen.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/fleet_assignments_screen.dart';
import 'package:nizan_crm/features/hr/home/presentation/screens/hr_home_screen.dart';
import 'package:nizan_crm/features/inventory/presentation/screens/inventory_stock_screen.dart';
import 'package:nizan_crm/features/marketing/presentation/screens/marketing_dashboard_screen.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/features/fleet/controllers/fleet_controller.dart'
    show driverJobsProvider;
import 'package:nizan_crm/features/fleet/data/fleet_models.dart' show FleetJob;
import 'package:nizan_crm/features/fleet/presentation/screens/driver/driver_dashboard.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/driver/driver_works_screen.dart';
import 'package:nizan_crm/features/portfolio/presentation/portfolio_screen.dart';
import 'package:nizan_crm/features/sales/presentation/screens/sales_workspace_screen.dart';
import 'package:nizan_crm/presentation/screens/artist_head_dashboard_screen.dart';
import 'package:nizan_crm/presentation/screens/artist_works_screen.dart';
import 'package:nizan_crm/presentation/screens/clients_directory_screen.dart';
import 'package:nizan_crm/presentation/screens/staff_details_screen.dart';
import 'package:nizan_crm/features/accounts/data/cash_transaction.dart';
import 'package:nizan_crm/features/accounts/presentation/screens/cash_transactions_screen.dart';
import 'package:nizan_crm/features/accounts/services/cash_transaction_service.dart' show cashTransactionsProvider;
import 'package:nizan_crm/core/models/salary_increment.dart';
import 'package:nizan_crm/features/hr/data/evaluation_models.dart';
import 'package:nizan_crm/features/hr/service/evaluation_service.dart' show employeeEvaluationsProvider;

import 'fakes/clients_fakes.dart';
import 'fakes/common_fakes.dart';
import 'fakes/finance_fakes.dart';
import 'fakes/ops_fakes.dart';
import 'fakes/portfolio_fakes.dart';
import 'fakes/sales_fakes.dart';
import 'golden_harness.dart';
import '../layout_overflow/fixtures.dart' show consultationSummary, driverJobs, employee, notifications;

/// Desktop goldens run as the macOS target platform (desktop scroll bars and density), and only on macOS hosts.
final _macOS = TargetPlatformVariant.only(TargetPlatform.macOS);

void main() {
  testWidgets('artist portfolio', skip: kGoldensSkipped, variant: _macOS, (
    tester,
  ) async {
    await pumpInShell(
      tester,
      location: '/portfolio',
      screen: (_) => const ArtistPortfolioScreen(),
      session: artistSession,
      overrides: portfolioOverrides(),
    );
    await expectDesktopGolden(tester, 'artist_portfolio');
  });

  testWidgets('HR home', skip: kGoldensSkipped, variant: _macOS, (
    tester,
  ) async {
    await pumpInShell(
      tester,
      location: '/hr/home',
      screen: (_) => const HrHomeScreen(),
      session: adminSession,
      overrides: hrHomeOverrides(),
      approvals: hrApprovals,
    );
    await expectDesktopGolden(tester, 'hr_home');
  });

  testWidgets('inventory stock', skip: kGoldensSkipped, variant: _macOS, (
    tester,
  ) async {
    await pumpInShell(
      tester,
      location: '/inventory/stock',
      screen: (_) => const InventoryStockScreen(),
      session: adminSession,
      overrides: inventoryOverrides(),
    );
    await expectDesktopGolden(tester, 'inventory_stock');
  });

  testWidgets(
    'accounts dashboard (November 2025, picked as a custom range)',
    skip: kGoldensSkipped,
    variant: _macOS,
    (tester) async {
      await pumpInShell(
        tester,
        location: '/accounts/dashboard',
        screen: (_) => const CombinedAccountsDashboardScreen(),
        session: adminSession,
        overrides: accountsDashboardOverrides(),
      );
      // The screen opens on the real month; pick November 2025 in its range calendar so the page never shows the real month.
      await tester.tap(find.byKey(const Key('period_custom')));
      await settle(tester);
      for (
        var i = 0;
        i < 240 &&
            find.byKey(const Key('rangeCalDay_2025-11-01')).evaluate().isEmpty;
        i++
      ) {
        await tester.tap(find.byKey(const Key('rangeCalPrev')));
        await tester.pump();
      }
      await tester.tap(find.byKey(const Key('rangeCalDay_2025-11-01')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('rangeCalDay_2025-11-30')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('rangeCalApply')));
      await settle(tester);
      await expectDesktopGolden(tester, 'accounts_dashboard');
    },
  );

  testWidgets(
    'fleet assignments (November 2025)',
    skip: kGoldensSkipped,
    variant: _macOS,
    (tester) async {
      await pumpInShell(
        tester,
        location: '/fleet/assignments',
        screen: (_) => const FleetAssignmentsScreen(),
        session: adminSession,
        overrides: fleetOverrides(),
      );
      // The screen opens on the real month; step back to the works' month.
      final now = DateTime.now();
      final steps = (now.year * 12 + now.month) - (2025 * 12 + 11);
      for (var i = 0; i < steps; i++) {
        await tester.tap(find.byTooltip('Previous Month').first);
        await tester.pump();
      }
      await settle(tester);
      await expectDesktopGolden(tester, 'fleet_assignments');
    },
  );

  testWidgets('marketing dashboard', skip: kGoldensSkipped, variant: _macOS, (
    tester,
  ) async {
    await pumpInShell(
      tester,
      location: '/marketing/dashboard',
      screen: (_) => const MarketingDashboardScreen(),
      session: adminSession,
      overrides: marketingDashboardOverrides(),
    );
    await expectDesktopGolden(tester, 'marketing_dashboard');
  });

  testWidgets(
    'calendar (week of 17 November 2025)',
    skip: kGoldensSkipped,
    variant: _macOS,
    (tester) async {
      await pumpInShell(
        tester,
        location: '/calendar',
        screen: (_) => CalendarScreen(initialFocusDate: DateTime(2025, 11, 17)),
        session: adminSession,
        overrides: calendarOverrides(),
      );
      await expectDesktopGolden(tester, 'calendar');
    },
  );

  testWidgets(
    'manage booking (BK-1001)',
    skip: kGoldensSkipped,
    variant: _macOS,
    (tester) async {
      await pumpInShell(
        tester,
        location: '/booking/manage/b1',
        pattern: '/booking/manage/:id',
        screen: (s) => ManageBookingScreen(bookingId: s.pathParameters['id']!),
        session: adminSession,
        overrides: manageBookingOverrides(),
      );
      await expectDesktopGolden(tester, 'manage_booking');
    },
  );

  testWidgets('sales leads', skip: kGoldensSkipped, variant: _macOS, (
    tester,
  ) async {
    await pumpInShell(
      tester,
      location: '/sales/leads',
      screen: (s) =>
          SalesWorkspaceScreen(initialTab: s.uri.queryParameters['tab']),
      session: adminSession,
      overrides: salesLeadsOverrides(),
    );
    // The add-lead form's "Date Enquired For" starts at today: set it to a fixed day through its own date picker.
    await typeDateInPicker(
      tester,
      find.widgetWithText(InputDecorator, 'Date Enquired For'),
      DateTime(2025, 11, 14),
    );
    expect(
      find.descendant(
        of: find.widgetWithText(InputDecorator, 'Date Enquired For'),
        matching: find.text('14-Nov-2025'),
      ),
      findsOneWidget,
    );
    await scrollPageToTop(tester, find.text('Date Enquired For'));
    await expectDesktopGolden(tester, 'sales_leads');
    // Below the form: the figures, the filters and the list.
    await tester.ensureVisible(find.text('Aisha Rahman').first);
    await settle(tester);
    await expectDesktopGolden(tester, 'sales_leads_list');
  });

  testWidgets('booking requests', skip: kGoldensSkipped, variant: _macOS, (
    tester,
  ) async {
    await pumpInShell(
      tester,
      location: '/booking/requests',
      screen: (_) => const BookingRequestsScreen(),
      session: adminSession,
      overrides: bookingRequestsOverrides(),
    );
    await expectDesktopGolden(tester, 'booking_requests');
  });

  testWidgets(
    'add booking (booked on 12 November 2025)',
    skip: kGoldensSkipped,
    variant: _macOS,
    (tester) async {
      await pumpInShell(
        tester,
        location: '/booking/add',
        screen: (_) => const AddBookingScreen(),
        session: adminSession,
        overrides: addBookingOverrides(),
      );
      // "Booked on" starts at today: set it to a fixed day through the screen's own date picker.
      await typeDateInPicker(
        tester,
        find.textContaining('Booked on'),
        DateTime(2025, 11, 12),
      );
      expect(find.text('Booked on Wed, 12 Nov 2025'), findsOneWidget);
      await scrollPageToTop(tester, find.text('Booked on Wed, 12 Nov 2025'));
      await expectDesktopGolden(tester, 'add_booking');
      // Further down: the programme (with the booked-on day), the price and the save bar.
      await tester.ensureVisible(find.text('Booked on Wed, 12 Nov 2025'));
      await settle(tester);
      await expectDesktopGolden(tester, 'add_booking_programme');
    },
  );

  testWidgets(
    'accounts collections (November 2025)',
    skip: kGoldensSkipped,
    variant: _macOS,
    (tester) async {
      await pumpInShell(
        tester,
        location: '/accounts/artist-collections',
        screen: (_) => const AccountsCollectionsScreen(),
        session: accountsSession,
        overrides: accountsCollectionsOverrides(),
      );
      // The screen opens on the real month; step back to November 2025.
      final now = DateTime.now();
      final steps = (now.year * 12 + now.month) - (2025 * 12 + 11);
      for (var i = 0; i < steps; i++) {
        await tester.tap(find.byKey(const Key('periodPrev')));
        await tester.pump();
      }
      await settle(tester);
      expect(find.text('November 2025'), findsOneWidget);
      await expectDesktopGolden(tester, 'accounts_collections');
    },
  );

  testWidgets(
    'accounts collections, scrolled to the pager',
    skip: kGoldensSkipped,
    variant: _macOS,
    (tester) async {
      await pumpInShell(
        tester,
        location: '/accounts/artist-collections',
        screen: (_) => const AccountsCollectionsScreen(),
        session: accountsSession,
        overrides: accountsCollectionsOverrides(),
      );
      final now = DateTime.now();
      final steps = (now.year * 12 + now.month) - (2025 * 12 + 11);
      for (var i = 0; i < steps; i++) {
        await tester.tap(find.byKey(const Key('periodPrev')));
        await tester.pump();
      }
      await settle(tester);
      await tester.dragFrom(const Offset(640, 760), const Offset(0, -2000));
      await settle(tester);
      await expectDesktopGolden(tester, 'accounts_collections_pager');
    },
  );

  testWidgets(
    'accounts collections: invoice balances tab',
    skip: kGoldensSkipped,
    variant: _macOS,
    (tester) async {
      await pumpInShell(
        tester,
        location: '/accounts/artist-collections',
        screen: (_) => const AccountsCollectionsScreen(),
        session: accountsSession,
        overrides: accountsCollectionsOverrides(),
      );
      await tester.tap(find.text('Invoice Balances'));
      await settle(tester);
      // scroll the tab so its table is in the picture
      await tester.dragFrom(const Offset(840, 700), const Offset(0, -560));
      await settle(tester);
      await expectDesktopGolden(tester, 'accounts_invoice_balances');
    },
  );

  testWidgets(
    'artist works (server day 17 November 2025)',
    skip: kGoldensSkipped,
    variant: _macOS,
    (tester) async {
      await pumpInShell(
        tester,
        location: '/works',
        screen: (_) => const ArtistWorksScreen(),
        session: artistSession,
        overrides: [...portfolioOverrides(), ...artistWorksOverrides()],
      );
      await expectDesktopGolden(tester, 'artist_works');
    },
  );

  // Phase 2 (row 1): locked from the code before the phone header fix.
  testWidgets('artist head dashboard', skip: kGoldensSkipped, variant: _macOS, (
    tester,
  ) async {
    await pumpInShell(
      tester,
      location: '/artist-head',
      screen: (_) => const ArtistHeadDashboardScreen(),
      session: adminSession,
      overrides: artistHeadOverrides(),
    );
    await expectDesktopGolden(tester, 'artist_head');
  });

  testWidgets('accounts invoices', skip: kGoldensSkipped, variant: _macOS, (
    tester,
  ) async {
    // Desktop Invoices draws its ListTiles on a coloured box without a Material of their own, which Flutter's debug check
    // reports (their ripple and selected colour are hidden). That is the screen as it is today, and the phone work leaves
    // desktop as it is, so this golden lets that one report through; any other error still fails it.
    final original = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.toString().contains(
        'ListTile background color or ink splashes may be invisible',
      )) {
        return;
      }
      original?.call(details);
    };
    addTearDown(() => FlutterError.onError = original);
    await pumpInShell(
      tester,
      location: '/accounts/invoices',
      screen: (_) => const AccountsInvoicesScreen(),
      session: accountsSession,
      overrides: accountsInvoicesOverrides(),
    );
    await expectDesktopGolden(tester, 'accounts_invoices');
  });

  // Clients shows this month and the days to each event from the real clock, so it can't keep a stored golden: it is compared
  // before and after a phone change on the same day (see expectSameDayDesktopGolden).
  testWidgets(
    'clients directory (same day)',
    skip: kGoldensSkipped || kSameDayGoldens.isEmpty,
    variant: _macOS,
    (tester) async {
      await pumpInShell(
        tester,
        location: '/clients',
        screen: (_) => const ClientsDirectoryScreen(),
        session: adminSession,
        overrides: clientsOverrides(),
      );
      await expectSameDayDesktopGolden(tester, 'clients_directory');
    },
  );

  // The driver's Home and Works show today's jobs from the real clock: compared before and after a phone change on the same day.
  const driverSession = AuthSession(
    token: 't',
    userId: 'u7',
    name: 'Ravi Kumar',
    email: 'driver@example.com',
    role: 'driver',
    employeeId: 'd1',
  );
  for (final (name, location, screen) in [
    ('driver_jobs', '/driver/jobs', const DriverDashboard()),
    ('driver_works', '/driver/works', const DriverWorksScreen()),
  ]) {
    testWidgets(
      '$name (same day)',
      skip: kGoldensSkipped || kSameDayGoldens.isEmpty,
      variant: _macOS,
      (tester) async {
        await pumpInShell(
          tester,
          location: location,
          screen: (_) => screen,
          session: driverSession,
          overrides: [
            driverJobsProvider.overrideWith((ref) async => const <FleetJob>[]),
          ],
        );
        await expectSameDayDesktopGolden(tester, name);
      },
    );
  }

  // Profile shows how long she has been with Team N from the real clock: compared before and after a phone change on the
  // same day. Her specialty is the phone fixtures' long one.
  testWidgets(
    'profile (same day)',
    skip: kGoldensSkipped || kSameDayGoldens.isEmpty,
    variant: _macOS,
    (tester) async {
      await pumpInShell(
        tester,
        location: '/profile',
        screen: (_) => const ProfileScreen(),
        session: const AuthSession(
          token: 't',
          userId: 'u1',
          name: 'Sreelakshmi Unnikrishnan Nair',
          email: 'artist1.longaddress@teamnmakeovers.com',
          role: 'artist',
          employeeId: 'e1',
        ),
        overrides: [
          currentEmployeeProvider.overrideWith(
            (ref) async => Employee.fromJson(employee(1)),
          ),
        ],
      );
      await expectSameDayDesktopGolden(tester, 'profile');
    },
  );

  // The admin Dashboard shows this month from the real clock (its month picker, the header): compared before and after a
  // phone change on the same day. Every number is the empty answer.
  testWidgets(
    'admin dashboard (same day)',
    skip: kGoldensSkipped || kSameDayGoldens.isEmpty,
    variant: _macOS,
    (tester) async {
      // its map keeps tiles in the app's cache folder: a temporary one here (no tiles load in tests)
      final cache = Directory.systemTemp.createTempSync('golden_cache');
      addTearDown(() => cache.deleteSync(recursive: true));
      const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        pathProvider,
        (_) async => cache.path,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          pathProvider,
          null,
        ),
      );
      await pumpInShell(
        tester,
        location: '/',
        screen: (_) => const DashboardScreen(),
        session: const AuthSession(
          token: 't',
          userId: 'u1',
          name: 'Admin',
          email: 'admin@example.com',
          role: 'admin',
          employeeId: 'a1',
        ),
      );
      await expectSameDayDesktopGolden(tester, 'admin_dashboard');
    },
  );

  // The salesperson's Home greets by the time of day and shows today: compared before and after a phone change on the same
  // day. Every number is the empty answer.
  testWidgets(
    'sales home (same day)',
    skip: kGoldensSkipped || kSameDayGoldens.isEmpty,
    variant: _macOS,
    (tester) async {
      await pumpInShell(
        tester,
        location: '/sales/home',
        screen: (_) => const SalesPersonDashboardScreen(),
        session: const AuthSession(
          token: 't',
          userId: 'u3',
          name: 'Anjali Menon',
          email: 'sales@example.com',
          role: 'sales',
          employeeId: 's1',
        ),
      );
      await expectSameDayDesktopGolden(tester, 'sales_home');
    },
  );

  // The sales Bookings list picks this financial year from the real clock: compared before and after a phone change on the
  // same day. Its filter row (FY, date basis, months, district, package) is what changes on phones.
  testWidgets(
    'sales bookings (same day)',
    skip: kGoldensSkipped || kSameDayGoldens.isEmpty,
    variant: _macOS,
    (tester) async {
      await pumpInShell(
        tester,
        location: '/sales',
        screen: (_) => const SalesBookingsScreen(),
        session: const AuthSession(
          token: 't',
          userId: 'u3',
          name: 'Anjali Menon',
          email: 'sales@example.com',
          role: 'sales',
          employeeId: 's1',
        ),
      );
      await expectSameDayDesktopGolden(tester, 'sales_bookings');
    },
  );

  // The same Works list with jobs on it (their cards, the POC row): the phone fixtures' 3 jobs of today.
  testWidgets(
    'driver works with jobs (same day)',
    skip: kGoldensSkipped || kSameDayGoldens.isEmpty,
    variant: _macOS,
    (tester) async {
      await pumpInShell(
        tester,
        location: '/driver/works',
        screen: (_) => const DriverWorksScreen(),
        session: driverSession,
        overrides: [
          driverJobsProvider.overrideWith(
            (ref) async => [for (final j in driverJobs()) FleetJob.fromJson(j)],
          ),
        ],
      );
      await expectSameDayDesktopGolden(tester, 'driver_works_jobs');
    },
  );

  // The Notifications inbox with unread items, so its header shows "Mark all read" and "Clear all" (row 32): the phone
  // fixtures' 8 notifications, dated from now.
  testWidgets(
    'notifications (same day)',
    skip: kGoldensSkipped || kSameDayGoldens.isEmpty,
    variant: _macOS,
    (tester) async {
      await pumpInShell(
        tester,
        location: '/notifications',
        screen: (_) => const NotificationsScreen(),
        session: adminSession,
        overrides: [
          notificationsProvider.overrideWith(
            (ref) async => NotificationPage.fromJson(notifications()),
          ),
        ],
      );
      await expectSameDayDesktopGolden(tester, 'notifications');
    },
  );

  // The stylist's dashboard header (row 31: greeting, Report, Schedule call). It shows today and a time-of-day greeting, so
  // run the before and after the same day and within the same part of the day.
  testWidgets(
    'stylist dashboard (same day)',
    skip: kGoldensSkipped || kSameDayGoldens.isEmpty,
    variant: _macOS,
    (tester) async {
      await pumpInShell(
        tester,
        location: '/consultations/dashboard',
        screen: (_) => const ConsultationsDashboardScreen(),
        session: const AuthSession(
          token: 't',
          userId: 'u1',
          name: 'Ameena Fathima',
          email: 'stylist@example.com',
          role: 'stylist',
          employeeId: 'e1',
        ),
        overrides: [
          consultationSummaryProvider.overrideWith(
            (ref, q) async => ConsultationSummary.fromJson(consultationSummary()),
          ),
        ],
      );
      await expectSameDayDesktopGolden(tester, 'stylist_dashboard');
    },
  );

  // The employee's page (audit row 65): an office employee (5-Pillar Scorecard, Salary History, linked to Timebox) and an artist
  // not linked to Timebox (the amber notice).
  for (final (name, json) in [
    (
      'staff_details_office',
      {
        ...employee(2),
        'type': 'staff',
        'category': 'administrative',
        'artistRole': '',
        'role': 'Senior Customer Relationship Executive & Trainer',
        'email': 'sreelakshmi.unnikrishnan.office@teamnmakeovers.com',
        'emergencyContactName': 'Unnikrishnan Nair Parameswaran',
        'emergencyContactRelation': 'Father',
        'emergencyContactPhone': '+91 98470 55555',
        'dateOfBirth': '1996-02-11T00:00:00.000Z',
        'timeboxEmployeeId': 1042,
        'timeboxName': 'SREELAKSHMI UNNIKRISHNAN NAIR (OFFICE)',
        'baseSalary': 24000,
      },
    ),
    ('staff_details_artist', {...employee(1), 'timeboxEmployeeId': null}),
  ]) {
    testWidgets('staff details ($name)', skip: kGoldensSkipped, variant: _macOS, (tester) async {
      await pumpInShell(
        tester,
        location: '/staff/${json['_id']}',
        pattern: '/staff/:id',
        screen: (_) => StaffDetailsScreen(employee: Employee.fromJson(json)),
        session: adminSession,
        overrides: [
          employeeEvaluationsProvider.overrideWith(
            (ref, id) async => [
              EmployeeEvaluation.fromJson({
                '_id': 'ev1',
                'employeeId': id,
                'month': 11,
                'year': 2026,
                'learnability': 4.5,
                'responsibility': 4,
                'punctuality': 3.5,
                'commitment': 5,
                'leadership': 3,
                'composite': 4.1,
                'punctualitySource': 'timebox',
                'notes': 'Steady month; leads the new joiners well.',
                'evaluatorName': 'Hana Fathima',
                'updatedAt': '2026-11-30T10:00:00.000Z',
              }),
            ],
          ),
          staffIncrementsProvider.overrideWith(
            (ref, id) async => [
              SalaryIncrement.fromJson({
                '_id': 'i1',
                'employeeId': id,
                'previousSalary': 21000,
                'newSalary': 24000,
                'reason': 'Annual review — took over the bridal trainee batch',
                'effectiveDate': '2026-04-01T00:00:00.000Z',
                'appliedBy': {'name': 'Hana Fathima'},
              }),
            ],
          ),
        ],
      );
      await expectDesktopGolden(tester, name);
      // the rest of the page, a screen at a time (the rows that overflow on phones are further down)
      final page = tester.state<ScrollableState>(
        find.descendant(of: find.byType(StaffDetailsScreen), matching: find.byType(Scrollable)).first,
      );
      final end = page.position.maxScrollExtent;
      for (var i = 1; (i - 1) * 760 < end; i++) {
        page.position.jumpTo((i * 760.0).clamp(0, end));
        await settle(tester);
        await expectDesktopGolden(tester, '${name}_$i');
      }
    });
  }

  // Cash In / Out (audit row 58): no entries, and a page of entries.
  for (final (name, rows) in [('cash_in_out_empty', 0), ('cash_in_out', 6)]) {
    testWidgets('cash in / out ($name)', skip: kGoldensSkipped, variant: _macOS, (tester) async {
      await pumpInShell(
        tester,
        location: '/accounts/transactions',
        screen: (_) => const CashTransactionsScreen(),
        session: adminSession,
        overrides: [
          cashTransactionsProvider.overrideWith(
            (ref, f) async => CashTxnPage(
              rows: [
                for (var i = 0; i < rows; i++)
                  CashTransaction.fromJson({
                    '_id': 't$i',
                    'type': ['in', 'out', 'transfer'][i % 3],
                    'date': '2025-11-${(i + 3).toString().padLeft(2, '0')}T10:00:00.000Z',
                    'amount': 1500 + i * 2750,
                    'paymentMode': i.isEven ? 'cash' : 'upi',
                    'party': 'Sreelakshmi Bridal Studio $i',
                    'notes': 'Advance for trial $i',
                  }),
              ],
              totals: rows == 0
                  ? const CashTxnTotals()
                  : const CashTxnTotals(moneyIn: 26000, moneyOut: 9750, net: 16250, transfer: 7000, count: 6),
            ),
          ),
        ],
      );
      await expectDesktopGolden(tester, name);
    });
  }
}
