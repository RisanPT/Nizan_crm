// Audit row 44 (decided 18 Dec 2026): on phones these pages repeated the app bar's title under it ("Fleet Assignments" /
// "Assignments", "Add Expense" in two bars, "Fleet Expenses" wrapping to two lines). On phones the page title goes; the
// app bar names the page. Desktop: goldens 'fleet assignments' and 'inventory stock'; the rest change only on phones.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/features/accounts/presentation/screens/cash_transactions_screen.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/driver/driver_add_expense_screen.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/fleet_assignments_screen.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/fleet_drivers_screen.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/fleet_vehicles_screen.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/fuel_expenses_screen.dart';
import 'package:nizan_crm/features/inventory/presentation/screens/inventory_stock_screen.dart';

import '../layout_overflow/fixtures.dart' show fakeApi;
import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart' show session;

/// (app bar title, the page's own title that repeated it, route, role, screen)
final _pages = <(String, String, String, String, Widget)>[
  (
    'Fleet Assignments',
    'Assignments',
    '/fleet/assignments',
    'fleet_manager',
    const FleetAssignmentsScreen(),
  ),
  (
    'Fleet Vehicles',
    'Fleet Vehicles',
    '/fleet/vehicles',
    'fleet_manager',
    const FleetVehiclesScreen(),
  ),
  (
    'Fleet Drivers',
    'Fleet Drivers',
    '/fleet/drivers',
    'fleet_manager',
    const FleetDriversScreen(),
  ),
  (
    'Fleet Expenses',
    'Fleet Expenses',
    '/fleet/fuel',
    'fleet_manager',
    const FuelExpensesScreen(),
  ),
  (
    'Cash In / Out',
    'Cash In / Out',
    '/accounts/cash',
    'accounts',
    const CashTransactionsScreen(),
  ),
  (
    'Add Expense',
    'Add Expense',
    '/driver/expenses',
    'driver',
    const DriverAddExpenseScreen(),
  ),
  (
    'Stock List',
    'Stock List',
    '/inventory/stock',
    'inventory_manager',
    const InventoryStockScreen(),
  ),
];

void main() {
  setUpAll(loadRealFonts);

  for (final (bar, own, route, role, page) in _pages) {
    testWidgets('360x800 $route: "$bar" only in the app bar', (t) async {
      final run = await pumpPhoneScreen(
        t,
        PhoneScreen(
          name: route,
          file: '',
          route: route,
          title: bar,
          session: session(role),
          api: fakeApi,
          build: (_) => page,
        ),
        phone360,
        inspect: (t) {
          final inBar = find.descendant(
            of: find.byType(AppBar),
            matching: find.text(bar),
          );
          expect(inBar, findsOneWidget, reason: 'one app bar says "$bar"');
          expect(find.byType(AppBar), findsOneWidget, reason: 'one bar');
          expect(
            find.text(own).evaluate().length,
            own == bar ? 1 : 0,
            reason: 'no "$own" title on the page',
          );
        },
      );
      expect(run.summaries, isEmpty, reason: 'no overflow');
    });
  }
}
