import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nizan_crm/core/utils/report_range.dart';
import 'package:nizan_crm/features/fleet/data/km_report.dart';
import 'package:nizan_crm/features/fleet/presentation/widgets/fleet_report_widgets.dart';
import 'package:nizan_crm/presentation/common_widgets/export_report_dialog.dart';

// The Km Report's two downloads — the trips, and the expenses by vehicle & driver. Shared by the fleet's Km Report screen and the
// CRM Head's "Fleet & Inventory" downloads (2026-12-14), so both hand out the same files.

/// Every completed trip in [r] (odometer start / end, km driven) — PDF or CSV, filtered by vehicle / driver in the dialog.
Future<void> showKmTripsExport(BuildContext context, KmReport r, {required DateTime from, required DateTime to, ReportRange? range}) =>
    showDialog(
      context: context,
      builder: (_) => ExportReportDialog<KmTrip>(
        title: 'Km Report ${fleetDay(from)} - ${fleetDay(to)}',
        items: r.tripList,
        range: range,
        getVehicleName: (t) => t.vehicleName.isEmpty ? null : t.vehicleName,
        getDriverName: (t) => t.driverName.isEmpty ? null : t.driverName,
        headers: const ['Completed', 'Booking', 'Customer', 'Driver', 'Vehicle', 'Start km', 'End km', 'Km driven'],
        buildRow: (t) => [
          t.completedAt == null ? '' : DateFormat('yyyy-MM-dd HH:mm').format(t.completedAt!),
          t.bookingNumber,
          t.customerName,
          t.driverName,
          [t.vehicleName, t.registrationNumber].where((s) => s.isNotEmpty).join(' '),
          t.startKm.toString(),
          t.endKm.toString(),
          t.km.toStringAsFixed(1),
        ],
      ),
    );

/// The vehicles and drivers with their km and approved bills, and a total line (bills still waiting for approval said apart).
Future<void> showKmExpensesExport(BuildContext context, KmReport r, {required DateTime from, required DateTime to, ReportRange? range}) {
  final rows = <KmExpenseLine>[
    for (final v in r.vehicles)
      KmExpenseLine('Vehicle', [v.name, v.registrationNumber].where((s) => s.isNotEmpty).join(' '), v.trips, v.km, v.fuelSpend, v.expenses),
    for (final d in r.drivers) KmExpenseLine('Driver', d.name.isEmpty ? 'Unknown driver' : d.name, d.trips, d.km, null, d.expenses),
    KmExpenseLine('Total', 'All approved bills', r.trips, r.totalKm, null, r.expenses.total),
    if (r.expenses.pendingCount > 0)
      KmExpenseLine(
        'Waiting',
        '${r.expenses.pendingCount} bill${r.expenses.pendingCount == 1 ? '' : 's'} waiting for approval (not in the total)',
        0,
        0,
        null,
        r.expenses.pendingAmount,
      ),
  ];
  return showDialog(
    context: context,
    builder: (_) => ExportReportDialog<KmExpenseLine>(
      title: 'Fleet Expenses ${fleetDay(from)} - ${fleetDay(to)}',
      items: rows,
      range: range,
      getVehicleName: (l) => l.type == 'Vehicle' ? l.name : null,
      getDriverName: (l) => l.type == 'Driver' ? l.name : null,
      headers: const ['Type', 'Name', 'Trips', 'Km', 'Fuel (₹)', 'All bills (₹)', '₹ per km'],
      buildRow: (l) => [
        l.type,
        l.name,
        l.type == 'Waiting' ? '' : '${l.trips}',
        l.type == 'Waiting' ? '' : l.km.toStringAsFixed(1),
        l.fuel == null ? '' : l.fuel!.round().toString(),
        l.expenses.round().toString(),
        l.km > 0 && l.expenses > 0 ? (l.expenses / l.km).toStringAsFixed(1) : '',
      ],
    ),
  );
}

/// One line of the Expenses download.
class KmExpenseLine {
  final String type;
  final String name;
  final int trips;
  final double km;
  final double? fuel;
  final double expenses;
  const KmExpenseLine(this.type, this.name, this.trips, this.km, this.fuel, this.expenses);
}
