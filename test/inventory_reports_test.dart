import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/core/utils/report_range.dart';
import 'package:nizan_crm/features/inventory/controllers/inventory_controller.dart';
import 'package:nizan_crm/features/inventory/data/inventory_product.dart';
import 'package:nizan_crm/features/inventory/data/purchase.dart';
import 'package:nizan_crm/features/inventory/data/staff_kit.dart';
import 'package:nizan_crm/features/inventory/data/vendor.dart';
import 'package:nizan_crm/features/inventory/presentation/screens/inventory_dashboard_screen.dart';
import 'package:nizan_crm/features/inventory/presentation/screens/inventory_reports_screen.dart';
import 'package:nizan_crm/features/inventory/utils/inventory_kit_report.dart';
import 'package:nizan_crm/features/inventory/utils/inventory_report_helpers.dart';
import 'package:nizan_crm/features/inventory/utils/inventory_stock_report.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final products = [
    InventoryProduct(
      id: 'p1',
      name: 'Matte Foundation',
      brand: 'MAC',
      shade: 'NC35',
      category: 'Base',
      quantity: 0,
      price: 2000,
      lowStockThreshold: 2,
      lastOutOfStockAt: DateTime(2026, 12, 7),
    ),
    InventoryProduct(
      id: 'p2',
      name: 'Setting Spray',
      brand: 'Urban Decay',
      category: 'Setting',
      quantity: 4,
      price: 1500,
      lowStockThreshold: 2,
      lastOutOfStockAt: DateTime(2026, 12, 2),
    ),
    const InventoryProduct(
      id: 'p3',
      name: 'Concealer',
      brand: 'NARS',
      category: 'Base',
      quantity: 8,
      price: 1200,
      lowStockThreshold: 2,
    ),
  ];

  final now = DateTime.now();
  final thisWeek = weekRange(now);
  final prevWeekDate = thisWeek.from!.subtract(const Duration(days: 3));
  final thisMonth = monthRange(now);
  final otherMonthDate = DateTime(now.year, now.month - 2, 10);

  // Pick a date strictly inside thisWeek AND inside thisMonth if possible;
  // for unit filtering tests we also use fixed dates below.
  final purchases = [
    // Emergency item inside thisWeek (day = thisWeek.from!)
    Purchase(
      id: 'pur-this-week',
      supplier: 'Urgent Beauty Supply',
      invoiceNo: 'INV-101',
      date: thisWeek.from!,
      total: 3000,
      gstEnabled: true,
      gstRate: 10,
      gstAmount: 300, // grandTotal = 3300
      isEmergency: true,
      items: const [
        PurchaseItem(
          productId: 'p2',
          name: 'Setting Spray',
          brand: 'Urban Decay',
          category: 'Setting',
          quantity: 2,
          unitCost: 1500,
          isEmergency: true,
          wasOutOfStock: true,
        ),
      ],
    ),
    // Emergency item from the previous week (outside thisWeek)
    Purchase(
      id: 'pur-prev-week',
      supplier: 'Rapid Vendor',
      invoiceNo: 'INV-099',
      date: prevWeekDate,
      total: 2000,
      isEmergency: true,
      items: const [
        PurchaseItem(
          productId: 'p1',
          name: 'Matte Foundation',
          brand: 'MAC',
          shade: 'NC35',
          category: 'Base',
          quantity: 1,
          unitCost: 2000,
          isEmergency: true,
          wasOutOfStock: true,
        ),
      ],
    ),
    // Emergency item from 2 months ago (outside thisWeek and thisMonth)
    Purchase(
      id: 'pur-old-month',
      supplier: 'Old Vendor',
      invoiceNo: 'INV-050',
      date: otherMonthDate,
      total: 5000,
      isEmergency: true,
      items: const [
        PurchaseItem(
          productId: 'p3',
          name: 'Concealer',
          brand: 'NARS',
          category: 'Base',
          quantity: 5,
          unitCost: 1000,
          isEmergency: true,
        ),
      ],
    ),
    // Non-emergency regular purchase in thisWeek (must NEVER show in emergency column)
    Purchase(
      id: 'pur-normal',
      supplier: 'Regular Vendor',
      invoiceNo: 'INV-102',
      date: thisWeek.from!,
      total: 4000,
      isEmergency: false,
      items: const [
        PurchaseItem(
          productId: 'p3',
          name: 'Concealer',
          brand: 'NARS',
          category: 'Base',
          quantity: 4,
          unitCost: 1000,
          isEmergency: false,
        ),
      ],
    ),
  ];

  group('Weekly / Monthly emergency out-of-stock filtering', () {
    test('weekRange and ReportPreset.thisWeek / lastWeek cut Monday to Sunday', () {
      // Monday 7 Dec 2026 .. Sunday 13 Dec 2026 (Wed 9 Dec falls in same week)
      final wed = DateTime(2026, 12, 9);
      final w = reportRangeFor(ReportPreset.thisWeek, wed);
      expect(w.from, DateTime(2026, 12, 7));
      expect(w.to, DateTime(2026, 12, 13));
      expect(w.days, 7);

      final lw = reportRangeFor(ReportPreset.lastWeek, wed);
      expect(lw.from, DateTime(2026, 11, 30));
      expect(lw.to, DateTime(2026, 12, 6));
    });

    test('weekly filter returns only that week emergency items & total expense', () {
      final wRange = ReportRange(
        from: DateTime(2026, 12, 7),
        to: DateTime(2026, 12, 13),
      );
      final mRange = monthRange(DateTime(2026, 12, 1));

      final fixedPurchases = [
        Purchase(
          id: 'w1',
          date: DateTime(2026, 12, 8),
          total: 3000,
          gstEnabled: true,
          gstAmount: 300,
          isEmergency: true,
          items: const [
            PurchaseItem(
              productId: 'p2',
              name: 'Setting Spray',
              category: 'Setting',
              quantity: 2,
              unitCost: 1500,
              isEmergency: true,
              wasOutOfStock: true,
            ),
          ],
        ),
        // Same month (Dec 2), different week:
        Purchase(
          id: 'w0',
          date: DateTime(2026, 12, 2),
          total: 2000,
          isEmergency: true,
          items: const [
            PurchaseItem(
              productId: 'p1',
              name: 'Matte Foundation',
              category: 'Base',
              quantity: 1,
              unitCost: 2000,
              isEmergency: true,
              wasOutOfStock: true,
            ),
          ],
        ),
        // Different month (Nov 25):
        Purchase(
          id: 'nov',
          date: DateTime(2026, 11, 25),
          total: 1500,
          isEmergency: true,
          items: const [
            PurchaseItem(
              productId: 'p3',
              name: 'Concealer',
              category: 'Base',
              quantity: 1,
              unitCost: 1500,
              isEmergency: true,
            ),
          ],
        ),
        // Non-emergency in Dec 8:
        Purchase(
          id: 'reg',
          date: DateTime(2026, 12, 8),
          total: 9999,
          isEmergency: false,
          items: const [
            PurchaseItem(
              productId: 'p3',
              name: 'Concealer',
              category: 'Base',
              quantity: 10,
              unitCost: 999.9,
              isEmergency: false,
            ),
          ],
        ),
      ];

      final weekSummary = summarizeEmergencyPurchases(fixedPurchases, wRange);
      expect(weekSummary.entries.length, 1);
      expect(weekSummary.entries.single.item.name, 'Setting Spray');
      expect(weekSummary.totalExpense, closeTo(3300, 0.01));
      expect(weekSummary.forProduct(products[0]), isEmpty); // p1 was Dec 2, not in week!
      expect(weekSummary.forProduct(products[1]).length, 1); // p2 in week!
      expect(weekSummary.forProduct(products[2]), isEmpty); // p3 non-emergency + Nov

      final monthSummary = summarizeEmergencyPurchases(fixedPurchases, mRange);
      expect(monthSummary.entries.length, 2);
      expect(monthSummary.totalExpense, closeTo(5300, 0.01));
      expect(monthSummary.forProduct(products[0]).length, 1);
      expect(monthSummary.forProduct(products[1]).length, 1);
      expect(monthSummary.forProduct(products[2]), isEmpty); // Nov excluded from Dec
    });

    test('partial emergency bill scales GST proportionally to emergency items only', () {
      final p = Purchase(
        id: 'mix',
        date: DateTime(2026, 12, 8),
        total: 1000,
        gstEnabled: true,
        gstAmount: 180, // grandTotal = 1180
        items: const [
          PurchaseItem(
            name: 'Emergency Item',
            quantity: 1,
            unitCost: 400,
            isEmergency: true,
          ),
          PurchaseItem(
            name: 'Regular Item',
            quantity: 1,
            unitCost: 600,
            isEmergency: false,
          ),
        ],
      );
      expect(p.emergencyItems.length, 1);
      expect(p.emergencyExpense, closeTo(472, 0.01)); // 400 * 1.18
    });
  });

  group('PDF report generation', () {
    test('buildKitAssignedReportPdf filters assign movements and builds valid PDF', () async {
      final movements = [
        KitMovement(
          id: 'm1',
          kitId: 'k1',
          kitName: 'Amina Kit',
          employeeId: 'e1',
          employeeName: 'Amina',
          productId: 'p1',
          productName: 'Matte Foundation',
          brand: 'MAC',
          shade: 'NC35',
          type: 'assign',
          quantity: 2,
          studioQtyAfter: 3,
          byName: 'Inventory Manager',
          createdAt: DateTime(2026, 12, 8, 10, 30),
        ),
        KitMovement(
          id: 'm2',
          kitId: 'k1',
          kitName: 'Amina Kit',
          employeeId: 'e1',
          employeeName: 'Amina',
          productId: 'p2',
          productName: 'Setting Spray',
          type: 'return', // should NOT be in Kit Assigned report
          quantity: 1,
          createdAt: DateTime(2026, 12, 8, 11, 0),
        ),
        KitMovement(
          id: 'm3',
          kitId: 'k2',
          kitName: 'Riya Kit',
          productId: 'p3',
          productName: 'Concealer',
          type: 'assign',
          quantity: 1,
          createdAt: DateTime(2026, 11, 20), // outside Dec week
        ),
      ];

      final week = ReportRange(
        from: DateTime(2026, 12, 7),
        to: DateTime(2026, 12, 13),
      );
      final filtered = filterKitAssignmentsByRange(movements, week);
      expect(filtered.length, 1);
      expect(filtered.single.id, 'm1');

      final bytes = await buildKitAssignedReportPdf(
        movements: movements,
        products: products,
        range: week,
        now: DateTime(2026, 12, 9),
      );
      expect(bytes.length, greaterThan(500));
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });

    test('buildInventoryStockReportPdf includes period emergency purchases cleanly', () async {
      final bytes = await buildInventoryStockReportPdf(
        products,
        purchases: purchases,
        range: thisWeek,
        now: now,
      );
      expect(bytes.length, greaterThan(500));
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });
  });

  group('UI widgets', () {
    testWidgets('InventoryDashboardScreen shows Stock Report and Kit Assigned download options', (t) async {
      await t.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => t.binding.setSurfaceSize(null));

      await t.pumpWidget(
        ProviderScope(
          overrides: [
            inventoryProductsProvider.overrideWith((_) async => products),
            purchasesProvider.overrideWith((_) async => purchases),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(body: InventoryDashboardScreen()),
          ),
        ),
      );
      await t.pumpAndSettle();

      expect(find.byKey(const Key('dashboardDownloadStockReport')), findsOneWidget);
      expect(find.byKey(const Key('dashboardDownloadKitAssignedReport')), findsOneWidget);
      expect(find.byKey(const Key('dashboardReportsMenu')), findsOneWidget);
    });

    testWidgets('InventoryReportsScreen shows Kit Assigned button, Emergency column, and period total expense', (t) async {
      await t.binding.setSurfaceSize(const Size(1280, 1000));
      addTearDown(() => t.binding.setSurfaceSize(null));

      // Fixed test anchor inside thisWeek and thisMonth: use current week / month
      // where thisWeek.from! is the only emergency purchase in thisWeek.
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            inventoryProductsProvider.overrideWith((_) async => products),
            purchasesProvider.overrideWith((_) async => purchases),
            vendorsProvider.overrideWith((_) async => const <Vendor>[]),
            kitAssignmentsProvider.overrideWith((_) async => const <KitMovement>[]),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(body: InventoryReportsScreen()),
          ),
        ),
      );
      await t.pumpAndSettle();

      expect(find.byKey(const Key('reportsDownloadStock')), findsOneWidget);
      expect(find.byKey(const Key('reportsDownloadKitAssigned')), findsOneWidget);
      expect(find.byKey(const Key('emergencyReportTableCard')), findsOneWidget);
      expect(find.text('EMERGENCY PURCHASED'), findsOneWidget);
      expect(find.byKey(const Key('emergencyExpenseSummaryFooter')), findsOneWidget);

      // Weekly view total should match ONLY the 3,300 purchase from thisWeek
      final expectedWeekTotal = summarizeEmergencyPurchases(purchases, thisWeek).totalExpense;
      final expectedMonthTotal = summarizeEmergencyPurchases(purchases, thisMonth).totalExpense;
      final totalFinder = find.byKey(const Key('emergencyExpenseTotalAmount'));
      expect(totalFinder, findsOneWidget);
      final weekWidget = t.widget<Text>(totalFinder);
      expect(weekWidget.data, '₹3,300');
      expect(expectedWeekTotal, closeTo(3300, 0.01));

      // Switch to Monthly view
      await t.tap(find.text('Monthly'));
      await t.pumpAndSettle();
      expect(totalFinder, findsOneWidget);
      expect(expectedMonthTotal, greaterThanOrEqualTo(expectedWeekTotal));
    });
  });
}
