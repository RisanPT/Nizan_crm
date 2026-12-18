// Layout checks at phone (390px) and desktop (1440px) widths with long,
// realistic text. A RenderFlex overflow shows up as an exception, so each
// test asserts `tester.takeException()` is null.
//
// "main phone screens" (at the end): every main phone screen at 360x800, and
// again with the system text at 1.3x, must lay out without an overflow or
// layout exception. Screens that overflow today are in _knownPhoneOverflows.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/models/crm_user.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/hr/recruitment/data/recruitment_models.dart';
import 'package:nizan_crm/features/hr/recruitment/presentation/screens/hr_recruitment_screen.dart';
import 'package:nizan_crm/features/hr/recruitment/service/recruitment_service.dart';
import 'package:nizan_crm/presentation/screens/settings_screen.dart';
import 'package:nizan_crm/services/district_service.dart';
import 'package:nizan_crm/services/employee_service.dart';
import 'package:nizan_crm/services/pincode_service.dart';
import 'package:nizan_crm/services/region_service.dart';
import 'package:nizan_crm/services/role_service.dart';
import 'package:nizan_crm/services/state_service.dart';
import 'package:nizan_crm/services/user_service.dart';
import 'package:nizan_crm/services/zone_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'layout_overflow/phone_harness.dart';
import 'layout_overflow/phone_screens.dart';

const _desktop = Size(1440, 1400);
const _phone = Size(390, 1400);

Future<void> _setSize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

// ── Recruitment fixtures ────────────────────────────────────────────────────

List<Candidate> _candidates() => [
      for (final (i, stage, name, source, ref) in [
        (1, 'applied', 'Anjali Krishnakumar Menon', 'meta', 'Meta & LinkedIn Ad Campaign'),
        (2, 'screening', 'Divya Nair', 'referral', 'Risan Abdul Rahman (Studio Ops)'),
        (3, 'interview', 'Meera Das', 'website', ''),
        (4, 'offer', 'Riya Joseph', 'walk-in', 'Front desk – Kochi studio'),
        (5, 'hired', 'FATHIMA LIYA M', 'meta', 'Meta & LinkedIn Ad Campaign'),
        (6, 'hired', 'Yadhu Krishna', 'referral', 'Risan'),
      ])
        Candidate.fromJson({
          '_id': 'c$i',
          'name': name,
          'email': 'candidate$i.long.address@example.com',
          'phone': '98765432$i$i',
          'jobTitle': 'Software Developer Intern – Technology & Systems',
          'source': source,
          'referrer': ref,
          'stage': stage,
          'rating': i % 5,
        }),
    ];

List<HiringPlan> _plans() => [
      HiringPlan.fromJson({
        '_id': 'p1',
        'designation': 'Senior Dev-ops engineer and Cloud Infrastructure Lead',
        'department': 'Technology & Systems (IT)',
        'openings': 2,
        'employmentType': 'Full-time',
        'reportingLine': 'IT Head',
        'status': 'approved',
      }),
      HiringPlan.fromJson({
        '_id': 'p2',
        'designation': 'Bridal Makeup Artist',
        'department': 'Bridal Styling',
        'status': 'raised',
      }),
    ];

List<JobPost> _posts() => [
      JobPost.fromJson({
        '_id': 'j1',
        'title': 'Senior Dev-ops engineer and Cloud Infrastructure Lead',
        'department': 'Technology & Systems (IT)',
        'location': 'Kochi, Kerala',
        'status': 'published',
        'candidateCount': 0,
      }),
    ];

List<Offer> _offers() => [
      Offer.fromJson({
        '_id': 'o1',
        'candidateId': 'c4',
        'candidateName': 'Riya Joseph Kuruvilla Thomas',
        'designation': 'Senior Bridal Makeup Artist & Trainer',
        'department': 'Bridal Styling',
        'salary': 45000,
        'hra': 9000,
        'status': 'sent',
        'joiningDate': '2026-12-01',
      }),
    ];

List<JobRole> _roles() => [
      JobRole.fromJson({
        '_id': 'r1',
        'roleCode': 'TS-IT-01',
        'designation': 'Head of Technology & Systems',
        'dept': 'Technology & Systems (IT)',
        'tier': 2,
        'team': 'IT',
        'purpose': 'Own the CRM, ERP and all internal systems end to end.',
        'skills': [
          {'name': 'Cloud infrastructure', 'score': 4},
          {'name': 'Team leadership', 'score': 3.5},
        ],
      }),
      JobRole.fromJson({
        '_id': 'r2',
        'roleCode': 'TS-IT-02',
        'designation': 'Senior Dev-ops engineer and Cloud Infrastructure Lead',
        'dept': 'Technology & Systems (IT)',
        'tier': 4,
        'parentId': 'r1',
        'reportsTo': 'Head of Technology & Systems',
      }),
    ];

Future<void> _pumpRecruitment(WidgetTester tester, Size size) async {
  await _setSize(tester, size);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        candidatesProvider.overrideWith((ref) async => _candidates()),
        hiringPlansProvider.overrideWith((ref) async => _plans()),
        jobPostsProvider.overrideWith((ref) async => _posts()),
        offersProvider.overrideWith((ref) async => _offers()),
        jobRolesProvider.overrideWith((ref) async => _roles()),
      ],
      child: MaterialApp(theme: AppTheme.lightTheme, home: const HrRecruitmentScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

// ── Settings → Users fixtures ───────────────────────────────────────────────

Future<void> _pumpSettings(WidgetTester tester, Size size) async {
  SharedPreferences.setMockInitialValues({});
  await _setSize(tester, size);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authSessionProvider.overrideWith(
          (ref) => const AuthSession(token: 't', userId: 'u0', name: 'Admin', email: 'admin@example.com', role: 'admin'),
        ),
        crmUsersProvider.overrideWith(
          (ref) async => [
            CrmUser.fromJson(const {
              '_id': 'u1',
              'name': 'Yadhu Krishna',
              'email': 'yadhu.krishna.longaddress@example.com',
              'role': 'employee',
            }),
          ],
        ),
        rolesProvider.overrideWith(
          (ref) async => [
            for (final (key, label, n) in [
              ('admin', 'Administrator', 120),
              ('employee', 'Employee (Self-service)', 21),
              ('manager', 'Sales & Marketing Operations Manager', 64),
            ])
              AppRoleRecord(
                id: key,
                key: key,
                label: label,
                permissions: List.generate(n, (i) => 'f$i'),
                homeRoute: '/',
                isSystem: false,
                active: true,
                userCount: 1,
              ),
          ],
        ),
        employeesProvider.overrideWith((ref) async => []),
        zonesProvider.overrideWith((ref) async => []),
        statesProvider.overrideWith((ref) async => []),
        regionsProvider.overrideWith((ref) async => []),
        districtsProvider.overrideWith((ref) async => []),
        pincodesProvider.overrideWith((ref) async => []),
      ],
      child: MaterialApp(theme: AppTheme.lightTheme, home: const Scaffold(body: SettingsScreen())),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openEditUser(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Actions').first);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Edit user'));
  await tester.pumpAndSettle();
}

// ── Main phone screens at 360x800 (mobile fix-up, Phase 0) ──────────────────
//
// Each screen in layout_overflow/phone_screens.dart is pumped in the phone shell
// with long fake data (no network), scrolled to its end, and every Flutter error
// is collected. Screens that overflow TODAY are listed here and skipped, so any
// NEW overflow on the others fails. When one is fixed, delete its entry. To run
// the listed ones anyway (to see which are fixed):
//   flutter test test/layout_overflow_test.dart --dart-define=LAYOUT_RUN_KNOWN=true

/// 'screen @ size' → what overflows today (first line — the widget's file:line).
const _knownPhoneOverflows = <String, List<String>>{
  'sales home @ 360x800': [
    'A RenderFlex overflowed by 62 pixels on the right. — lib/features/sales/presentation/screens/sales_person_dashboard_screen.dart:827',
  ],
  'bookings list @ 360x800': [
    'A RenderFlex overflowed by 106 pixels on the right. — lib/features/sales/presentation/screens/sales_invoices_screen.dart:1066',
    'A RenderFlex overflowed by 17 pixels on the right. — lib/features/sales/presentation/screens/sales_invoices_screen.dart:1249',
    'A RenderFlex overflowed by 34 pixels on the right. — lib/features/bookings/utils/package_filter.dart:94',
  ],
  'manage booking @ 360x800': [
    'A RenderFlex overflowed by 14 pixels on the right. — lib/features/bookings/presentation/screens/manage_booking_screen.dart:3633',
  ],
  'calendar @ 360x800': [
    'A RenderFlex overflowed by 60 pixels on the right. — lib/features/bookings/presentation/screens/calendar_screen.dart:1564',
  ],
  'admin dashboard @ 360x800': [
    'A RenderFlex overflowed by 22 pixels on the right. — lib/presentation/screens/dashboard_screen.dart:725',
  ],
  'driver works @ 360x800': [
    'A RenderFlex overflowed by 18 pixels on the right. — lib/features/fleet/presentation/screens/driver/driver_works_screen.dart:427 (x2)',
  ],
  'profile @ 360x800': [
    'A RenderFlex overflowed by 33 pixels on the right. — lib/presentation/screens/profile_screen.dart:255',
  ],
  'sales home @ 360x800 @1.3x': [
    'A RenderFlex overflowed by 130 pixels on the right. — lib/features/sales/presentation/screens/sales_person_dashboard_screen.dart:827',
  ],
  'bookings list @ 360x800 @1.3x': [
    'A RenderFlex overflowed by 195 pixels on the right. — lib/features/sales/presentation/screens/sales_invoices_screen.dart:1066',
    'A RenderFlex overflowed by 90 pixels on the right. — lib/features/sales/presentation/screens/sales_invoices_screen.dart:1249',
    'A RenderFlex overflowed by 34 pixels on the right. — lib/features/bookings/utils/package_filter.dart:94',
  ],
  'manage booking @ 360x800 @1.3x': [
    'A RenderFlex overflowed by 12 pixels on the bottom. — lib/features/bookings/presentation/screens/manage_booking_screen.dart:4631',
    'A RenderFlex overflowed by 12 pixels on the bottom. — lib/features/bookings/presentation/screens/manage_booking_screen.dart:4052 (x7)',
    'A RenderFlex overflowed by 71 pixels on the right. — lib/features/bookings/presentation/screens/manage_booking_screen.dart:3633',
    'A RenderFlex overflowed by 92 pixels on the right. — lib/features/bookings/presentation/screens/manage_booking_screen.dart:3633',
  ],
  'calendar @ 360x800 @1.3x': [
    'A RenderFlex overflowed by 115 pixels on the right. — lib/features/bookings/presentation/screens/calendar_screen.dart:1564',
    'A RenderFlex overflowed by 29 pixels on the right. — lib/features/bookings/presentation/screens/calendar_screen.dart:2673',
    'A RenderFlex overflowed by 28 pixels on the right. — lib/features/bookings/presentation/widgets/calendar_extras.dart:506',
    'A RenderFlex overflowed by 33 pixels on the right. — lib/features/bookings/presentation/widgets/calendar_extras.dart:506',
    'A RenderFlex overflowed by 25 pixels on the right. — lib/features/bookings/presentation/widgets/calendar_extras.dart:506',
  ],
  'admin dashboard @ 360x800 @1.3x': [
    'A RenderFlex overflowed by 81 pixels on the right. — lib/presentation/screens/dashboard_screen.dart:725',
  ],
  'clients list @ 360x800 @1.3x': [
    'A RenderFlex overflowed by 8.0 pixels on the bottom. — lib/presentation/screens/clients_directory_screen.dart:908',
    'A RenderFlex overflowed by 7.0 pixels on the bottom. — lib/presentation/screens/clients_directory_screen.dart:908 (x5)',
  ],
  'accounts dashboard @ 360x800 @1.3x': [
    'A RenderFlex overflowed by 4.0 pixels on the bottom. — lib/features/accounts/presentation/screens/combined_accounts_dashboard_screen.dart:677 (x3)',
  ],
  'driver works @ 360x800 @1.3x': [
    'A RenderFlex overflowed by 84 pixels on the right. — lib/features/fleet/presentation/screens/driver/driver_works_screen.dart:427 (x2)',
  ],
  'HR home @ 360x800 @1.3x': [
    'A RenderFlex overflowed by 16 pixels on the bottom. — lib/features/hr/home/presentation/screens/hr_home_screen.dart:149',
  ],
  'inventory stock @ 360x800 @1.3x': [
    'A RenderFlex overflowed by 18 pixels on the bottom. — lib/features/inventory/presentation/screens/inventory_stock_screen.dart:1339 (x6)',
  ],
  'marketing dashboard @ 360x800 @1.3x': [
    'A RenderFlex overflowed by 4.0 pixels on the bottom. — lib/features/marketing/presentation/screens/marketing_dashboard_screen.dart:297 (x16)',
  ],
  'profile @ 360x800 @1.3x': [
    'A RenderFlex overflowed by 118 pixels on the right. — lib/presentation/screens/profile_screen.dart:255',
  ],
};

const _runKnown = bool.fromEnvironment('LAYOUT_RUN_KNOWN');

void _phoneScreens() {
  // Real glyph widths for these tests only: declared last, so the tests above
  // keep the default test font.
  setUpAll(() async => expect(await loadRealFonts(), isTrue, reason: 'Roboto from the Flutter SDK'));

  test('every known-overflow entry names a screen and size', () {
    final keys = {for (final c in [phone360, phone360Large]) for (final s in phoneScreens()) '${s.name} @ ${c.label}'};
    expect(_knownPhoneOverflows.keys.where((k) => !keys.contains(k)), isEmpty);
  });

  for (final config in [phone360, phone360Large]) {
    for (final screen in phoneScreens()) {
      final key = '${screen.name} @ ${config.label}';
      final known = _knownPhoneOverflows.containsKey(key) && !_runKnown;
      group(key, skip: known ? 'known overflow at 360 — see docs/MOBILE_BROKEN_UI_AUDIT.md' : null, () {
        testWidgets('lays out without overflow (${screen.file})', (tester) async {
          final run = await pumpPhoneScreen(tester, screen, config);
          final seen = <String, int>{};
          for (final s in run.summaries) {
            seen[s] = (seen[s] ?? 0) + 1;
          }
          expect(seen.keys, isEmpty, reason: [for (final e in seen.entries) '${e.key}${e.value > 1 ? ' (x${e.value})' : ''}'].join('\n'));
        });
      });
    }
  }
}

void main() {
  for (final (label, size) in [('desktop 1440', _desktop), ('phone 390', _phone)]) {
    group(label, () {
      testWidgets('recruitment: every tab lays out without overflow', (tester) async {
        await _pumpRecruitment(tester, size);
        expect(tester.takeException(), isNull, reason: 'Overview tab');

        // Job Roles' tree / catalogue still overflow on phones (older code, not
        // part of the 2026-12-02 redesign), so it is checked on desktop only.
        final tabs = ['Hiring Plans', if (size == _desktop) 'Job Roles', 'Job Posts', 'Candidates', 'Offers'];
        for (final tab in tabs) {
          await tester.ensureVisible(find.text(tab).first);
          await tester.tap(find.text(tab).first);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$tab tab');
        }

        // Board view of Candidates (the kanban moved here, 2026-12-02).
        await tester.ensureVisible(find.text('Candidates').first);
        await tester.tap(find.text('Candidates').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Board'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.text('FATHIMA LIYA M'), 300,
            scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last);
        expect(tester.takeException(), isNull, reason: 'kanban cards');
      });

      testWidgets('settings: Edit user dialog role field fits', (tester) async {
        await _pumpSettings(tester, size);
        expect(tester.takeException(), isNull, reason: 'users list');
        await _openEditUser(tester);
        // Dialog header was redesigned (24 Nov): title is "Edit User · <name>".
        expect(find.text('Edit User · Yadhu Krishna'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'Edit user dialog');

        // Open the role menu too: items there keep the "N features" hint.
        await tester.tap(find.textContaining('Employee (Self-service)').first);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'role menu');
      });
    });
  }

  testWidgets('desktop kanban shows all five stages without sideways scroll', (tester) async {
    await _pumpRecruitment(tester, const Size(1280, 1400));
    await tester.tap(find.text('Candidates').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Board'));
    await tester.pumpAndSettle();
    for (final stage in ['Applied', 'Screening', 'Interview', 'Offer', 'Hired']) {
      final r = tester.getRect(find.text(stage).last);
      expect(r.left, greaterThanOrEqualTo(0), reason: stage);
      expect(r.right, lessThanOrEqualTo(1280), reason: stage);
    }
  });

  group('main phone screens', _phoneScreens);
}
