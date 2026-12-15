import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/utils/branded_pdf.dart';
import 'package:nizan_crm/core/utils/file_saver.dart';
import 'package:nizan_crm/core/utils/report_range.dart';
import 'package:nizan_crm/core/widgets/report_range_dialog.dart';
import 'package:nizan_crm/features/inventory/controllers/inventory_controller.dart';
import 'package:nizan_crm/features/inventory/data/inventory_product.dart';
import 'package:nizan_crm/features/inventory/data/staff_kit.dart';
import 'package:nizan_crm/services/user_service.dart';

/// Kit Assigned Report (PDF, A4 landscape, Team N branding):
///  1. Summary KPIs — assignment records, kits equipped, staff equipped, total
///     units assigned, estimated assigned stock value.
///  2. Kit Assignment Summary — totals grouped by kit / staff member for the
///     chosen period (weekly, monthly, custom, or all time).
///  3. Detailed Kit Assigned Records — chronological assignment log showing
///     what kits & products were assigned, quantities, staff, and who issued it.
Future<void> exportKitAssignedReport(
  BuildContext context,
  WidgetRef ref, {
  ReportRange? initialRange,
  bool askRange = true,
}) async {
  var range = initialRange ?? reportRangeFor(ReportPreset.thisWeek, DateTime.now());
  if (askRange) {
    final picked = await showReportRangeDialog(
      context,
      title: 'Kit Assigned Report',
      subtitle: 'Choose a week, month or custom dates for kit assignments.',
      initial: range,
      presets: inventoryReportPresets(allowAll: true),
      allowAll: true,
    );
    if (picked == null || !context.mounted) return;
    range = picked;
  }

  final messenger = ScaffoldMessenger.of(context);
  messenger.showSnackBar(
    const SnackBar(content: Text('Preparing kit assigned report…')),
  );
  try {
    final service = ref.read(inventoryServiceProvider);
    final results = await Future.wait([
      service.getKitMovements(
        type: 'assign',
        from: range.from,
        to: range.to,
        limit: 2000,
      ),
      ref.read(staffKitsProvider.future),
      ref.read(inventoryProductsProvider.future),
    ]);

    final movements = results[0] as List<KitMovement>;
    final kits = results[1] as List<StaffKit>;
    final products = results[2] as List<InventoryProduct>;
    final users = ref.read(crmUsersProvider).value ?? const [];
    final staffNamesByEmpId = <String, String>{
      for (final u in users)
        if (u.employeeId.isNotEmpty && u.name.isNotEmpty) u.employeeId: u.name,
    };

    final now = DateTime.now();
    final bytes = await buildKitAssignedReportPdf(
      movements: movements,
      kits: kits,
      products: products,
      staffNamesByEmployeeId: staffNamesByEmpId,
      range: range,
      now: now,
    );

    await saveFileBytes(
      'Kit_Assigned_Report_${range.fileTag}.pdf',
      bytes,
      mime: 'application/pdf',
    );

    final filteredCount = filterKitAssignmentsByRange(movements, range).length;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Kit assigned report downloaded · $filteredCount record${filteredCount == 1 ? '' : 's'} (${range.label})',
          ),
        ),
      );
  } catch (e) {
    messenger.hideCurrentSnackBar();
    if (context.mounted) showErrorSnackBar(context, e);
  }
}

/// Keeps only `'assign'` movements inside [range], ordered newest first.
List<KitMovement> filterKitAssignmentsByRange(
  List<KitMovement> movements,
  ReportRange range,
) {
  final list = [
    for (final m in movements)
      if (m.type == 'assign' &&
          (range.isAll || (m.createdAt != null && range.contains(m.createdAt!))))
        m,
  ]..sort((a, b) {
      final ad = a.createdAt;
      final bd = b.createdAt;
      if (ad == null && bd == null) return 0;
      if (ad == null) return 1;
      if (bd == null) return -1;
      return bd.compareTo(ad);
    });
  return list;
}

final _rs = NumberFormat.decimalPattern('en_IN');
String _money(num v) => 'Rs ${_rs.format(v.round())}';

Future<Uint8List> buildKitAssignedReportPdf({
  required List<KitMovement> movements,
  List<StaffKit> kits = const [],
  List<InventoryProduct> products = const [],
  Map<String, String> staffNamesByEmployeeId = const {},
  ReportRange? range,
  DateTime? now,
}) async {
  now ??= DateTime.now();
  final activeRange = range ?? ReportRange.all();
  final assigned = filterKitAssignmentsByRange(movements, activeRange);
  final productById = {for (final p in products) p.id: p};
  final kitById = {for (final k in kits) k.id: k};

  String staffForMovement(KitMovement m) {
    if (m.employeeName.trim().isNotEmpty) return m.employeeName.trim();
    final empId = m.employeeId.isNotEmpty
        ? m.employeeId
        : (kitById[m.kitId]?.employeeId ?? '');
    if (empId.isNotEmpty && (staffNamesByEmployeeId[empId] ?? '').isNotEmpty) {
      return staffNamesByEmployeeId[empId]!;
    }
    return '-';
  }

  double valueForMovement(KitMovement m) {
    final p = productById[m.productId];
    return p == null ? 0 : m.quantity * p.price;
  }

  final totalUnits = assigned.fold<int>(0, (a, m) => a + m.quantity);
  final totalValue = assigned.fold<double>(0, (a, m) => a + valueForMovement(m));
  final distinctKits = <String>{
    for (final m in assigned)
      if (m.kitId.isNotEmpty || m.kitName.isNotEmpty)
        (m.kitId.isNotEmpty ? m.kitId : m.kitName),
  };
  final distinctStaff = <String>{
    for (final m in assigned)
      if (staffForMovement(m) != '—') staffForMovement(m),
  };

  // Summary grouped by kit.
  final grouped = <String, _KitGroupSummary>{};
  for (final m in assigned) {
    final kitLabel = m.kitName.isNotEmpty
        ? m.kitName
        : (kitById[m.kitId]?.name ?? 'Unnamed Kit');
    final key = m.kitId.isNotEmpty ? m.kitId : kitLabel;
    final staff = staffForMovement(m);
    final g = grouped.putIfAbsent(
      key,
      () => _KitGroupSummary(kitName: kitLabel, staffName: staff),
    );
    g.records += 1;
    g.units += m.quantity;
    g.value += valueForMovement(m);
    g.products.add(m.productName);
    if (m.createdAt != null &&
        (g.lastAssigned == null || m.createdAt!.isAfter(g.lastAssigned!))) {
      g.lastAssigned = m.createdAt;
    }
  }
  final groupRows = grouped.values.toList()
    ..sort((a, b) => b.units.compareTo(a.units));

  final dateTimeFmt = DateFormat('d MMM yyyy, h:mm a');
  final dateFmt = DateFormat('d MMM yyyy');
  final logo = await brandedPdfLogo();
  final doc = pw.Document(title: 'Kit Assigned Report');

  pw.Widget statBox(String label, String v, PdfColor color) => pw.Expanded(
        child: pw.Container(
          margin: const pw.EdgeInsets.only(right: 6),
          padding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 10),
          decoration: pw.BoxDecoration(
            color: kPdfBrandLt,
            borderRadius: pw.BorderRadius.circular(6),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                pdfSafe(label),
                style: const pw.TextStyle(
                  fontSize: 8.5,
                  color: PdfColors.grey700,
                ),
              ),
              pw.SizedBox(height: 3),
              pw.Text(
                pdfSafe(v),
                style: pw.TextStyle(
                  fontSize: 15,
                  fontWeight: pw.FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      );

  pw.Widget sectionTitle(String t, String sub) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 16, bottom: 5),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Text(
              pdfSafe(t),
              style: pw.TextStyle(
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
                color: kPdfBrand,
              ),
            ),
            pw.SizedBox(width: 8),
            pw.Text(
              pdfSafe(sub),
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
            ),
          ],
        ),
      );

  pw.Widget cell(
    String text, {
    pw.Alignment align = pw.Alignment.centerLeft,
    bool bold = false,
    PdfColor? color,
    double size = 8,
  }) =>
      pw.Container(
        alignment: align,
        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: pw.Text(
          pdfSafe(text),
          style: pw.TextStyle(
            fontSize: size,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: color ?? PdfColors.grey900,
          ),
        ),
      );

  pw.Widget recordsTable() {
    const headers = [
      '#',
      'Date & Time',
      'Kit',
      'Assigned To',
      'Product',
      'Brand',
      'Shade',
      'Qty Assigned',
      'Est. Value',
      'Studio Left',
      'Assigned By',
    ];
    const right = {0, 7, 8, 9};
    final widths = <int, pw.TableColumnWidth>{
      0: const pw.FixedColumnWidth(22),
      1: const pw.FixedColumnWidth(92),
      2: const pw.FlexColumnWidth(1.5),
      3: const pw.FlexColumnWidth(1.5),
      4: const pw.FlexColumnWidth(2.4),
      5: const pw.FlexColumnWidth(1.3),
      6: const pw.FlexColumnWidth(1.1),
      7: const pw.FixedColumnWidth(52),
      8: const pw.FixedColumnWidth(62),
      9: const pw.FixedColumnWidth(50),
      10: const pw.FlexColumnWidth(1.3),
    };
    if (assigned.isEmpty) {
      return pw.Container(
        padding: const pw.EdgeInsets.all(12),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColors.grey300, width: 0.5),
        ),
        child: pw.Text(
          pdfSafe('No kit assignments recorded for ${activeRange.label}.'),
          style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.grey700),
        ),
      );
    }

    var i = 0;
    return pw.Table(
      columnWidths: widths,
      border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
      children: [
        pw.TableRow(
          repeat: true,
          decoration: const pw.BoxDecoration(color: kPdfBrandLt),
          children: [
            for (var c = 0; c < headers.length; c++)
              cell(
                headers[c],
                bold: true,
                color: kPdfBrand,
                align: right.contains(c)
                    ? pw.Alignment.centerRight
                    : pw.Alignment.centerLeft,
              ),
          ],
        ),
        for (final m in assigned)
          () {
            i++;
            final kitLabel = m.kitName.isNotEmpty
                ? m.kitName
                : (kitById[m.kitId]?.name ?? 'Kit');
            return pw.TableRow(
              decoration: pw.BoxDecoration(
                color: i.isEven ? PdfColors.grey100 : PdfColors.white,
              ),
              children: [
                cell('$i', align: pw.Alignment.centerRight),
                cell(
                  m.createdAt == null ? '-' : dateTimeFmt.format(m.createdAt!),
                  size: 7.5,
                ),
                cell(kitLabel, bold: true),
                cell(staffForMovement(m)),
                cell(m.productName, bold: true),
                cell(m.brand.isEmpty ? '-' : m.brand),
                cell(m.shade.isEmpty ? '-' : m.shade),
                cell('${m.quantity}', align: pw.Alignment.centerRight, bold: true),
                cell(
                  _money(valueForMovement(m)),
                  align: pw.Alignment.centerRight,
                ),
                cell(
                  m.studioQtyAfter == null ? '-' : '${m.studioQtyAfter}',
                  align: pw.Alignment.centerRight,
                ),
                cell(m.byName.isEmpty ? '-' : m.byName),
              ],
            );
          }(),
      ],
    );
  }

  doc.addPage(
    pw.MultiPage(
      maxPages: 500,
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.fromLTRB(26, 26, 26, 30),
      header: (ctx) => ctx.pageNumber == 1
          ? pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    if (logo != null) ...[
                      pw.SizedBox(
                        height: 42,
                        width: 42,
                        child: pw.Image(logo, fit: pw.BoxFit.contain),
                      ),
                      pw.SizedBox(width: 12),
                    ],
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'Kit Assigned Report',
                            style: pw.TextStyle(
                              fontSize: 20,
                              fontWeight: pw.FontWeight.bold,
                              color: kPdfBrand,
                            ),
                          ),
                          pw.Text(
                            pdfSafe(
                              'Period: ${activeRange.label} - generated ${dateTimeFmt.format(now!)}',
                            ),
                            style: const pw.TextStyle(
                              fontSize: 10.5,
                              color: PdfColors.grey700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    pw.Text(
                      'Team N Makeovers',
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: kPdfBrand,
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 8),
                pw.Container(height: 2.5, color: kPdfBrand),
              ],
            )
          : pw.Container(
              padding: const pw.EdgeInsets.only(bottom: 6),
              child: pw.Text(
                pdfSafe('Kit Assigned Report (${activeRange.label}) - continued'),
                style: pw.TextStyle(
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                  color: kPdfBrand,
                ),
              ),
            ),
      footer: (ctx) => pw.Container(
        margin: const pw.EdgeInsets.only(top: 8),
        padding: const pw.EdgeInsets.only(top: 6),
        decoration: const pw.BoxDecoration(
          border: pw.Border(
            top: pw.BorderSide(color: PdfColors.grey300, width: 0.6),
          ),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              pdfSafe(
                'Team N Makeovers · Kit Assigned Report (${activeRange.label})',
              ),
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
            ),
            pw.Text(
              'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
            ),
          ],
        ),
      ),
      build: (ctx) => [
        pw.SizedBox(height: 12),
        pw.Row(
          children: [
            statBox('Assignments', '${assigned.length}', kPdfBrand),
            statBox('Kits Equipped', '${distinctKits.length}', kPdfBrand),
            statBox('Staff Equipped', '${distinctStaff.length}', kPdfBrand),
            statBox('Units Assigned', '$totalUnits', kPdfBrand),
            statBox('Est. Assigned Value', _money(totalValue), kPdfBrand),
          ],
        ),
        if (groupRows.isNotEmpty) ...[
          sectionTitle(
            'Summary by Kit',
            '${groupRows.length} kit${groupRows.length == 1 ? '' : 's'} assigned during ${activeRange.label}',
          ),
          pw.TableHelper.fromTextArray(
            headers: const [
              'Kit',
              'Assigned To',
              'Records',
              'Unique Products',
              'Units Assigned',
              'Est. Value',
              'Last Assigned',
            ],
            data: [
              for (final g in groupRows)
                [
                  g.kitName,
                  g.staffName,
                  '${g.records}',
                  '${g.products.length}',
                  '${g.units}',
                  _money(g.value),
                  g.lastAssigned == null ? '-' : dateFmt.format(g.lastAssigned!),
                ].map(pdfSafe).toList(),
              [
                'TOTAL',
                '${distinctStaff.length} staff',
                '${assigned.length}',
                '',
                '$totalUnits',
                _money(totalValue),
                '',
              ].map(pdfSafe).toList(),
            ],
            border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 9,
              color: kPdfBrand,
            ),
            headerDecoration: const pw.BoxDecoration(color: kPdfBrandLt),
            cellStyle: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey900),
            oddRowDecoration: const pw.BoxDecoration(color: PdfColors.grey100),
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerRight,
              3: pw.Alignment.centerRight,
              4: pw.Alignment.centerRight,
              5: pw.Alignment.centerRight,
              6: pw.Alignment.centerLeft,
            },
          ),
        ],
        sectionTitle(
          'Kit Assigned Records',
          'what kits and products were assigned (${assigned.length} record${assigned.length == 1 ? '' : 's'})',
        ),
        recordsTable(),
      ],
    ),
  );

  return doc.save();
}

class _KitGroupSummary {
  final String kitName;
  final String staffName;
  int records = 0;
  int units = 0;
  double value = 0;
  final Set<String> products = {};
  DateTime? lastAssigned;

  _KitGroupSummary({required this.kitName, required this.staffName});
}
