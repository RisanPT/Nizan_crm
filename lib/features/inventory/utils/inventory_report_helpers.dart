import 'package:intl/intl.dart';
import 'package:nizan_crm/core/utils/report_range.dart';
import 'package:nizan_crm/features/inventory/data/inventory_product.dart';
import 'package:nizan_crm/features/inventory/data/purchase.dart';

/// One emergency-purchased item line inside a selected reporting period.
class EmergencyPurchaseEntry {
  final String purchaseId;
  final DateTime date;
  final String supplier;
  final String invoiceNo;
  final PurchaseItem item;
  final double expense;

  const EmergencyPurchaseEntry({
    required this.purchaseId,
    required this.date,
    required this.supplier,
    required this.invoiceNo,
    required this.item,
    required this.expense,
  });

  String get itemDisplayName => item.shade.isNotEmpty && item.shade != '—'
      ? '${item.name} · ${item.shade}'
      : item.name;
}

/// Aggregated emergency out-of-stock purchase summary for a single period
/// (weekly, monthly, custom range, or all time).
class EmergencyPurchaseSummary {
  final ReportRange range;
  final List<EmergencyPurchaseEntry> entries;
  final double totalExpense;
  final int totalUnits;
  final int totalBills;

  const EmergencyPurchaseSummary({
    required this.range,
    required this.entries,
    required this.totalExpense,
    required this.totalUnits,
    required this.totalBills,
  });

  bool matchesProduct(EmergencyPurchaseEntry e, InventoryProduct p) {
    if (e.item.productId.isNotEmpty && p.id.isNotEmpty) {
      return e.item.productId == p.id;
    }
    if (e.item.barcode.isNotEmpty && p.barcode.isNotEmpty) {
      return e.item.barcode.trim().toLowerCase() ==
          p.barcode.trim().toLowerCase();
    }
    return e.item.name.trim().toLowerCase() == p.name.trim().toLowerCase() &&
        e.item.brand.trim().toLowerCase() == p.brand.trim().toLowerCase() &&
        e.item.shade.trim().toLowerCase() == p.shade.trim().toLowerCase();
  }

  List<EmergencyPurchaseEntry> forProduct(InventoryProduct p) => [
    for (final e in entries)
      if (matchesProduct(e, p)) e,
  ];

  List<EmergencyPurchaseEntry> forCategory(String category) {
    final key = category.trim().toLowerCase();
    return [
      for (final e in entries)
        if ((e.item.category.trim().isEmpty ? 'other' : e.item.category.trim().toLowerCase()) ==
            key)
          e,
    ];
  }

  double expenseForProduct(InventoryProduct p) =>
      forProduct(p).fold<double>(0, (a, e) => a + e.expense);

  double expenseForCategory(String category) =>
      forCategory(category).fold<double>(0, (a, e) => a + e.expense);
}

/// Filters [purchases] strictly to [range] and collects only items flagged as
/// emergency purchases (along with their proportional GST-inclusive expense).
EmergencyPurchaseSummary summarizeEmergencyPurchases(
  List<Purchase> purchases,
  ReportRange range,
) {
  final entries = <EmergencyPurchaseEntry>[];
  final billIds = <String>{};
  var totalExpense = 0.0;
  var totalUnits = 0;

  for (final p in purchases) {
    if (!range.contains(p.date)) continue;
    final emergencyLines = p.emergencyItems;
    if (emergencyLines.isEmpty) continue;
    billIds.add(p.id.isNotEmpty ? p.id : '${p.date.toIso8601String()}-${p.invoiceNo}');
    for (final item in emergencyLines) {
      final exp = p.expenseForItem(item);
      entries.add(
        EmergencyPurchaseEntry(
          purchaseId: p.id,
          date: p.date,
          supplier: p.supplier,
          invoiceNo: p.invoiceNo,
          item: item,
          expense: exp,
        ),
      );
      totalExpense += exp;
      totalUnits += item.quantity;
    }
  }

  entries.sort((a, b) => b.date.compareTo(a.date));

  return EmergencyPurchaseSummary(
    range: range,
    entries: entries,
    totalExpense: totalExpense,
    totalUnits: totalUnits,
    totalBills: billIds.length,
  );
}

final _inrFmt = NumberFormat('#,##0', 'en_IN');

/// Concise cell text for emergency purchases on a product row inside a report.
String formatEmergencyProductCell(
  List<EmergencyPurchaseEntry> items, {
  String currencyPrefix = 'Rs ',
}) {
  if (items.isEmpty) return '—';
  final dFmt = DateFormat('d MMM');
  return items
      .map(
        (e) =>
            '${e.item.quantity} × $currencyPrefix${_inrFmt.format(e.expense.round())} (${dFmt.format(e.date)})',
      )
      .join('\n');
}

/// Concise cell text for emergency purchases inside a category summary row.
String formatEmergencyCategoryCell(
  List<EmergencyPurchaseEntry> items, {
  String currencyPrefix = 'Rs ',
}) {
  if (items.isEmpty) return '—';
  return items
      .map(
        (e) =>
            '${e.itemDisplayName} (${e.item.quantity}x, $currencyPrefix${_inrFmt.format(e.expense.round())})',
      )
      .join(', ');
}
