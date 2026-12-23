// HR recruitment & retention metrics → Excel / PDF, for the monthly report to management (guide §5).
// Built in the app from the figures the screen already has; the server sends nothing new.
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:nizan_crm/features/hr/analytics/service/hr_analytics_service.dart';

String metricValueText(HrMetric m) {
  final v = m.value;
  if (v == null) return '-';
  final t = v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
  return m.unit == '%' ? '$t%' : '$t ${m.unit}';
}

String metricTargetText(HrMetric m) {
  final t = m.target;
  if (t == null) return '-';
  final n = t == t.roundToDouble() ? t.toStringAsFixed(0) : t.toStringAsFixed(1);
  final u = m.unit == '%' ? '%' : ' ${m.unit}';
  return '${m.better == 'higher' ? '>=' : '<='} $n$u';
}

String metricStatusText(HrMetric m) => switch (m.status) {
      'met' => 'On target',
      'missed' => 'Off target',
      'info' => 'For information',
      _ => 'No data',
    };

String hrMetricsFileName(String periodLabel, String ext) {
  final safe = periodLabel.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');
  return 'hr-metrics-$safe.$ext';
}

/// The workbook: one sheet of metrics (value, target, status, records behind it) and one of the notes.
List<int> hrMetricsXlsx({required List<HrMetric> metrics, required String periodLabel, required String scopeLabel, required DateTime at}) {
  final book = Excel.createExcel();
  final first = book.getDefaultSheet() ?? 'Sheet1';
  book.rename(first, 'Metrics');
  book.setDefaultSheet('Metrics');
  final bold = CellStyle(bold: true);
  final s = book['Metrics'];
  s.appendRow([TextCellValue('HR recruitment & retention metrics - $periodLabel ($scopeLabel)')]);
  s.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0)).cellStyle = bold;
  s.appendRow([TextCellValue('Taken ${at.toIso8601String().substring(0, 10)}')]);
  s.appendRow(const []);
  s.appendRow([for (final h in ['Metric', 'Value', 'Target', 'Status', 'Based on']) TextCellValue(h)]);
  for (var c = 0; c < 5; c++) {
    s.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 3)).cellStyle = bold;
  }
  for (final m in metrics) {
    s.appendRow([
      TextCellValue(m.label),
      TextCellValue(metricValueText(m)),
      TextCellValue(metricTargetText(m)),
      TextCellValue(metricStatusText(m)),
      IntCellValue(m.sample),
    ]);
  }
  final n = book['Notes'];
  n.appendRow([TextCellValue('Metric'), TextCellValue('How it is worked out')]);
  for (final m in metrics) {
    n.appendRow([TextCellValue(m.label), TextCellValue(m.note)]);
  }
  return book.encode() ?? const <int>[];
}

/// A one-page-ish management report: the metrics table with off-target rows marked, and the notes below it.
Future<Uint8List> hrMetricsPdf({required List<HrMetric> metrics, required String periodLabel, required String scopeLabel, required DateTime at}) async {
  final doc = pw.Document();
  const maroon = PdfColor.fromInt(0xFF601A29);
  const red = PdfColor.fromInt(0xFFB91C1C);
  const green = PdfColor.fromInt(0xFF15803D);
  pw.Widget cell(String t, {bool head = false, PdfColor? color, bool bold = false}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: pw.Text(t, style: pw.TextStyle(fontSize: 9, fontWeight: head || bold ? pw.FontWeight.bold : pw.FontWeight.normal, color: color)),
      );
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      build: (_) => [
        pw.Text('Nizan HRMS - Recruitment & Retention Metrics', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: maroon)),
        pw.SizedBox(height: 4),
        pw.Text('$periodLabel - $scopeLabel - taken ${at.toIso8601String().substring(0, 10)}', style: const pw.TextStyle(fontSize: 9)),
        pw.SizedBox(height: 12),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
          columnWidths: {0: const pw.FlexColumnWidth(3.2), 1: const pw.FlexColumnWidth(1.4), 2: const pw.FlexColumnWidth(1.4), 3: const pw.FlexColumnWidth(1.4), 4: const pw.FlexColumnWidth(1)},
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.grey200),
              children: [for (final h in ['Metric', 'Value', 'Target', 'Status', 'Based on']) cell(h, head: true)],
            ),
            for (final m in metrics)
              pw.TableRow(children: [
                cell(m.label),
                cell(metricValueText(m), bold: true),
                cell(metricTargetText(m)),
                cell(metricStatusText(m), color: m.status == 'missed' ? red : (m.status == 'met' ? green : null), bold: m.status == 'missed'),
                cell('${m.sample}'),
              ]),
          ],
        ),
        pw.SizedBox(height: 14),
        pw.Text('How each is worked out', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 4),
        for (final m in metrics) pw.Padding(padding: const pw.EdgeInsets.only(bottom: 3), child: pw.Text('${m.label}: ${m.note}', style: const pw.TextStyle(fontSize: 8.5))),
      ],
    ),
  );
  return doc.save();
}
