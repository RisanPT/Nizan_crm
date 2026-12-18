import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/utils/report_range.dart';
import 'package:nizan_crm/core/widgets/report_range_dialog.dart';
import 'package:nizan_crm/features/crm_report/presentation/crm_report_style.dart';
import 'package:nizan_crm/features/fleet/controllers/fleet_controller.dart';
import 'package:nizan_crm/features/fleet/presentation/widgets/km_report_exports.dart';
import 'package:nizan_crm/features/inventory/utils/inventory_kit_report.dart';
import 'package:nizan_crm/features/inventory/utils/inventory_stock_report.dart';

/// The CRM Head's "Fleet & Inventory" downloads on the CRM Dashboard (owner, 2026-12-14): the same files the fleet and the inventory
/// teams download — the Km Report's trips and its expenses by vehicle & driver, the inventory Stock Report and the Kit Assigned
/// report. Pick the dates, get the file. Read only: the server lets the CRM Head read just these (utils/opsReportReaders.js); no fleet
/// or inventory screens. Shown to the CRM Head and admin.
class CrmOpsReportsButton extends ConsumerWidget {
  const CrmOpsReportsButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(effectiveAccessProvider);
    if (!access.isCrmHead && access.roleKey != 'admin') return const SizedBox.shrink();
    return PopupMenuButton<String>(
      key: const Key('crm_ops_reports'),
      tooltip: 'Fleet & Inventory reports',
      position: PopupMenuPosition.under,
      onSelected: (v) => switch (v) {
        'fleet_trips' => _fleet(context, ref, expenses: false),
        'fleet_expenses' => _fleet(context, ref, expenses: true),
        'inv_stock' => exportInventoryStockReport(context, ref),
        _ => exportKitAssignedReport(context, ref),
      },
      itemBuilder: (_) => const [
        PopupMenuItem(
          enabled: false,
          height: 30,
          child: Text('FLEET', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
        ),
        PopupMenuItem(
          key: Key('crm_ops_fleet_trips'),
          value: 'fleet_trips',
          child: ListTile(
            dense: true,
            leading: Icon(Icons.route_outlined),
            title: Text('Trips & km'),
            subtitle: Text('Every trip: driver, vehicle, km driven'),
          ),
        ),
        PopupMenuItem(
          key: Key('crm_ops_fleet_expenses'),
          value: 'fleet_expenses',
          child: ListTile(
            dense: true,
            leading: Icon(Icons.receipt_long_outlined),
            title: Text('Expenses'),
            subtitle: Text('Fuel and bills by vehicle & driver'),
          ),
        ),
        PopupMenuDivider(),
        PopupMenuItem(
          enabled: false,
          height: 30,
          child: Text('INVENTORY', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
        ),
        PopupMenuItem(
          key: Key('crm_ops_inv_stock'),
          value: 'inv_stock',
          child: ListTile(
            dense: true,
            leading: Icon(Icons.inventory_2_outlined),
            title: Text('Stock report'),
            subtitle: Text('In stock, low, out of stock, emergency buys'),
          ),
        ),
        PopupMenuItem(
          key: Key('crm_ops_inv_kits'),
          value: 'inv_kits',
          child: ListTile(
            dense: true,
            leading: Icon(Icons.assignment_turned_in_outlined),
            title: Text('Kit assigned'),
            subtitle: Text('Which kits and products went to whom'),
          ),
        ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.local_shipping_outlined, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Text(
              'Fleet & Inventory',
              style: rcText(13, weight: FontWeight.w700, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  /// The Km Report for the chosen days, then its trips or its expenses download (PDF or CSV, by vehicle / driver if wanted).
  Future<void> _fleet(BuildContext context, WidgetRef ref, {required bool expenses}) async {
    final range = await showReportRangeDialog(
      context,
      title: expenses ? 'Fleet expenses' : 'Fleet trips & km',
      subtitle: expenses ? 'Approved fuel and other bills dated in these days.' : 'Trips completed in these days.',
      confirmLabel: 'Next',
      initial: reportRangeFor(ReportPreset.thisMonth, DateTime.now()),
    );
    if (range == null || range.from == null || range.to == null || !context.mounted) return;
    final from = range.from!, to = range.to!;
    final messenger = ScaffoldMessenger.of(context)..showSnackBar(const SnackBar(content: Text('Preparing the fleet report…')));
    try {
      final r = await ref.read(fleetServiceProvider).getKmReport(from: from, to: to);
      messenger.hideCurrentSnackBar();
      if (!context.mounted) return;
      final empty = expenses
          ? r.vehicles.isEmpty && r.drivers.isEmpty && r.expenses.count == 0 && r.expenses.pendingCount == 0
          : r.tripList.isEmpty;
      if (empty) {
        messenger.showSnackBar(SnackBar(content: Text(expenses ? 'No fleet bills in these days.' : 'No trips completed in these days.')));
        return;
      }
      await (expenses ? showKmExpensesExport : showKmTripsExport)(context, r, from: from, to: to, range: range);
    } catch (e) {
      messenger.hideCurrentSnackBar();
      if (context.mounted) showErrorSnackBar(context, e);
    }
  }
}
