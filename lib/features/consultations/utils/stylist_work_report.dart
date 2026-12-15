// STYLIST WORK REPORT — what each stylist did over a day, a week or a month.
//
// Built in the app from the calls list (GET /api/consultations?from=&to=), so a
// stylist only ever gets their own calls and a stylist lead gets the team (the
// server scopes the list). Two parts, in both files:
//   1. Summary per stylist — completed, no-shows, cancelled, not recorded,
//      upcoming, clients, hours on completed calls, rescheduled calls.
//   2. Every call — date, time, stylist, client, company, call no., status.
// No after-call notes go in (the list endpoint does not send them anyway).
// The header is neutral (no Team N logo), like the client report, because the
// stylist desk serves both Team N and Nizan clients.

import 'package:excel/excel.dart' as xl;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:nizan_crm/core/utils/branded_pdf.dart' show kPdfBrand, kPdfBrandLt, pdfSafe;
import 'package:nizan_crm/core/utils/report_range.dart';

import '../data/consultation.dart';

/// The most calls the server returns in one list (consultationController.js).
const int kStylistReportMaxCalls = 500;

enum StylistReportPeriod {
  daily('Daily'),
  weekly('Weekly'),
  monthly('Monthly');

  const StylistReportPeriod(this.label);
  final String label;
}

/// The days a report covers: the [day] itself, its Monday–Sunday week, or its
/// whole calendar month.
ReportRange stylistReportRange(StylistReportPeriod period, DateTime day) {
  final d = dayOf(day);
  switch (period) {
    case StylistReportPeriod.daily:
      return ReportRange(from: d, to: d);
    case StylistReportPeriod.weekly:
      final start = DateTime(d.year, d.month, d.day - (d.weekday - 1));
      return ReportRange(from: start, to: DateTime(start.year, start.month, start.day + 6));
    case StylistReportPeriod.monthly:
      return monthRange(d);
  }
}

/// How a call reads in the report. A call still "Scheduled" after it ended had
/// no outcome recorded.
String stylistReportStatus(Consultation c, DateTime now) {
  if (c.status == 'Scheduled') return c.endsAt.isBefore(now) ? 'Not recorded' : 'Upcoming';
  return c.status;
}

/// One stylist's numbers for the period.
class StylistWorkSummary {
  StylistWorkSummary(this.stylistName);

  final String stylistName;
  int total = 0;
  int completed = 0;
  int noShow = 0;
  int cancelled = 0;
  int notRecorded = 0;
  int upcoming = 0;
  int rescheduled = 0;
  int completedMinutes = 0;
  final Set<String> _clients = {};

  /// Different clients with a call that was not cancelled.
  int get clients => _clients.length;

  double get completedHours => completedMinutes / 60;

  void _add(Consultation c, DateTime now) {
    total++;
    if (c.rescheduleCount > 0) rescheduled++;
    switch (stylistReportStatus(c, now)) {
      case 'Completed':
        completed++;
        completedMinutes += c.durationMins;
      case 'No-show':
        noShow++;
      case 'Cancelled':
        cancelled++;
      case 'Not recorded':
        notRecorded++;
      default:
        upcoming++;
    }
    if (c.status != 'Cancelled') {
      final key = c.client.id.isNotEmpty ? c.client.id : (c.lead.id.isNotEmpty ? c.lead.id : c.clientName);
      if (key.isNotEmpty) _clients.add(key);
    }
  }
}

/// Everything the two files print, worked out once.
class StylistWorkReport {
  StylistWorkReport._(this.range, this.period, this.scopeLabel, this.calls, this.perStylist,
      this.totals, this.generatedAt);

  final ReportRange range;
  final StylistReportPeriod period;

  /// "All stylists", one stylist's name, or "Your calls".
  final String scopeLabel;
  final List<Consultation> calls;
  final List<StylistWorkSummary> perStylist;
  final StylistWorkSummary totals;
  final DateTime generatedAt;

  String get title => '${period.label} Stylist Work Report';

  /// e.g. `stylist_report_weekly_2026-12-07_to_2026-12-13`
  String get fileBase => 'stylist_report_${period.name}_${range.fileTag}';

  factory StylistWorkReport.build({
    required List<Consultation> calls,
    required ReportRange range,
    required StylistReportPeriod period,
    required String scopeLabel,
    DateTime? now,
  }) {
    final at = now ?? DateTime.now();
    final inRange = calls.where((c) => range.contains(c.scheduledAt)).toList()
      ..sort((a, b) {
        final t = a.scheduledAt.compareTo(b.scheduledAt);
        return t != 0 ? t : _name(a).compareTo(_name(b));
      });
    final byStylist = <String, StylistWorkSummary>{};
    final totals = StylistWorkSummary('Total');
    for (final c in inRange) {
      byStylist.putIfAbsent(_name(c), () => StylistWorkSummary(_name(c)))._add(c, at);
      totals._add(c, at);
    }
    final rows = byStylist.values.toList()
      ..sort((a, b) => b.completed != a.completed
          ? b.completed.compareTo(a.completed)
          : a.stylistName.compareTo(b.stylistName));
    return StylistWorkReport._(range, period, scopeLabel, inRange, rows, totals, at);
  }

  static String _name(Consultation c) =>
      c.stylistName.trim().isEmpty ? 'Unassigned' : c.stylistName.trim();

  static const summaryHeaders = [
    'Stylist', 'Total calls', 'Completed', 'No-show', 'Cancelled', 'Not recorded',
    'Upcoming', 'Clients', 'Hours (completed)', 'Rescheduled',
  ];

  static const callHeaders = [
    '#', 'Date', 'Time', 'Stylist', 'Client', 'Company', 'Call', 'Mode', 'Minutes', 'Status',
  ];

  List<Object> summaryRow(StylistWorkSummary s) => [
        s.stylistName, s.total, s.completed, s.noShow, s.cancelled, s.notRecorded,
        s.upcoming, s.clients, double.parse(s.completedHours.toStringAsFixed(2)), s.rescheduled,
      ];

  List<Object> callRow(int i, Consultation c) => [
        i + 1,
        DateFormat('dd MMM yyyy, EEE').format(c.scheduledAt),
        '${_time.format(c.scheduledAt)} - ${_time.format(c.endsAt)}',
        _name(c),
        c.clientName.trim().isEmpty ? '-' : c.clientName.trim(),
        c.client.company.trim().isEmpty ? (c.lead.id.isNotEmpty ? 'Team N' : '-') : c.client.company.trim(),
        c.callLabel.isEmpty ? '-' : c.callLabel,
        c.mode,
        c.durationMins,
        stylistReportStatus(c, generatedAt),
      ];

  static final _time = DateFormat('h:mm a');
}

// ── Excel ──────────────────────────────────────────────────────────────────

/// Two sheets: "Summary" (header lines + one row per stylist + total) and
/// "Calls" (one row per call).
List<int> buildStylistReportExcel(StylistWorkReport r) {
  final book = xl.Excel.createExcel();
  final defaultName = book.getDefaultSheet() ?? 'Sheet1';
  book.rename(defaultName, 'Summary');
  final summary = book['Summary'];
  final calls = book['Calls'];
  book.setDefaultSheet('Summary');

  xl.CellValue cell(Object v) => switch (v) {
        int() => xl.IntCellValue(v),
        double() => xl.DoubleCellValue(v),
        _ => xl.TextCellValue('$v'),
      };
  final bold = xl.CellStyle(bold: true);
  final head = xl.CellStyle(
    bold: true,
    fontColorHex: xl.ExcelColor.white,
    backgroundColorHex: xl.ExcelColor.fromHexString('#601A29'),
  );
  void styleRow(xl.Sheet s, int row, int cols, xl.CellStyle style) {
    for (var c = 0; c < cols; c++) {
      s.cell(xl.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: row)).cellStyle = style;
    }
  }

  // Summary sheet.
  summary.appendRow([xl.TextCellValue(r.title)]);
  styleRow(summary, 0, 1, xl.CellStyle(bold: true, fontSize: 14));
  summary.appendRow([xl.TextCellValue('Period'), xl.TextCellValue(r.range.label)]);
  summary.appendRow([xl.TextCellValue('Stylists'), xl.TextCellValue(r.scopeLabel)]);
  summary.appendRow([
    xl.TextCellValue('Generated'),
    xl.TextCellValue(DateFormat('d MMM yyyy, h:mm a').format(r.generatedAt)),
  ]);
  for (var i = 1; i <= 3; i++) {
    styleRow(summary, i, 1, bold);
  }
  summary.appendRow([]);
  final headRow = summary.maxRows;
  summary.appendRow([for (final h in StylistWorkReport.summaryHeaders) xl.TextCellValue(h)]);
  styleRow(summary, headRow, StylistWorkReport.summaryHeaders.length, head);
  for (final s in r.perStylist) {
    summary.appendRow([for (final v in r.summaryRow(s)) cell(v)]);
  }
  if (r.perStylist.isEmpty) {
    summary.appendRow([xl.TextCellValue('No calls in this period.')]);
  } else {
    final totalRow = summary.maxRows;
    summary.appendRow([for (final v in r.summaryRow(r.totals)) cell(v)]);
    styleRow(summary, totalRow, StylistWorkReport.summaryHeaders.length, bold);
  }
  summary.setColumnWidth(0, 24);
  for (var c = 1; c < StylistWorkReport.summaryHeaders.length; c++) {
    summary.setColumnWidth(c, 14);
  }

  // Calls sheet.
  calls.appendRow([for (final h in StylistWorkReport.callHeaders) xl.TextCellValue(h)]);
  styleRow(calls, 0, StylistWorkReport.callHeaders.length, head);
  for (var i = 0; i < r.calls.length; i++) {
    calls.appendRow([for (final v in r.callRow(i, r.calls[i])) cell(v)]);
  }
  const widths = [6.0, 20.0, 20.0, 20.0, 26.0, 12.0, 14.0, 10.0, 9.0, 14.0];
  for (var c = 0; c < widths.length; c++) {
    calls.setColumnWidth(c, widths[c]);
  }

  final bytes = book.encode();
  if (bytes == null) throw StateError('Could not build the Excel file');
  return bytes;
}

// ── PDF ────────────────────────────────────────────────────────────────────

const _ink = PdfColor.fromInt(0xFF1F2937);
const _muted = PdfColor.fromInt(0xFF6B7280);
const _line = PdfColor.fromInt(0xFFE5E7EB);
const _zebra = PdfColor.fromInt(0xFFFAF7F8);

/// A4 landscape: title, totals tiles, the per-stylist table, then every call.
Future<List<int>> buildStylistReportPdf(StylistWorkReport r) async {
  final doc = pw.Document(title: '${r.title} - ${pdfSafe(r.range.label)}');
  final generated = DateFormat('d MMM yyyy, h:mm a').format(r.generatedAt);

  pw.Widget txt(String s, {double size = 8.5, bool bold = false, PdfColor color = _ink}) => pw.Text(
        pdfSafe(s),
        style: pw.TextStyle(
          fontSize: size,
          color: color,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      );

  pw.Widget stat(String k, String v) => pw.Expanded(
        child: pw.Container(
          margin: const pw.EdgeInsets.only(right: 8),
          padding: const pw.EdgeInsets.fromLTRB(12, 9, 12, 9),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: _line),
            borderRadius: pw.BorderRadius.circular(8),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              txt(k.toUpperCase(), size: 7, color: _muted),
              pw.SizedBox(height: 3),
              txt(v, size: 15, bold: true, color: kPdfBrand),
            ],
          ),
        ),
      );

  pw.Widget pad(pw.Widget child) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
        child: child,
      );

  pw.Widget table(List<String> headers, List<List<Object>> rows, Map<int, pw.TableColumnWidth> widths,
          {bool boldLast = false}) =>
      pw.Table(
        columnWidths: widths,
        border: const pw.TableBorder(
          horizontalInside: pw.BorderSide(color: _line, width: 0.5),
          bottom: pw.BorderSide(color: _line, width: 0.5),
        ),
        children: [
          pw.TableRow(
            repeat: true,
            decoration: const pw.BoxDecoration(color: kPdfBrand),
            children: [for (final h in headers) pad(txt(h.toUpperCase(), size: 7, bold: true, color: PdfColors.white))],
          ),
          for (var i = 0; i < rows.length; i++)
            pw.TableRow(
              decoration: boldLast && i == rows.length - 1
                  ? const pw.BoxDecoration(color: kPdfBrandLt)
                  : (i.isOdd ? const pw.BoxDecoration(color: _zebra) : null),
              children: [
                for (final v in rows[i])
                  pad(txt(v is double ? v.toStringAsFixed(1) : '$v', bold: boldLast && i == rows.length - 1)),
              ],
            ),
        ],
      );

  final t = r.totals;
  doc.addPage(
    pw.MultiPage(
      pageTheme: pw.PageTheme(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.fromLTRB(28, 26, 28, 26),
        theme: pw.ThemeData.withFont(base: pw.Font.helvetica(), bold: pw.Font.helveticaBold()),
      ),
      header: (ctx) => ctx.pageNumber == 1
          ? pw.SizedBox()
          : pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 4),
              child: txt('${r.title} - ${r.range.label}', size: 8.5, bold: true, color: kPdfBrand),
            ),
      footer: (ctx) => pw.Container(
        margin: const pw.EdgeInsets.only(top: 8),
        padding: const pw.EdgeInsets.only(top: 5),
        decoration: const pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: _line, width: 0.6))),
        child: pw.Row(children: [
          txt('Generated $generated - internal use only', size: 7.5, color: _muted),
          pw.Spacer(),
          txt('Page ${ctx.pageNumber} of ${ctx.pagesCount}', size: 7.5, color: _muted),
        ]),
      ),
      build: (ctx) => [
        txt(r.title, size: 20, bold: true, color: kPdfBrand),
        txt(r.range.label, size: 12),
        txt('Stylists: ${r.scopeLabel}', size: 8.5, color: _muted),
        pw.SizedBox(height: 8),
        pw.Container(height: 2.5, color: kPdfBrand),
        pw.SizedBox(height: 12),
        if (r.calls.isEmpty)
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 40),
            child: pw.Center(child: txt('No calls in this period.', size: 12, color: _muted)),
          )
        else ...[
          pw.Row(children: [
            stat('Total calls', '${t.total}'),
            stat('Completed', '${t.completed}'),
            stat('No-show', '${t.noShow}'),
            stat('Cancelled', '${t.cancelled}'),
            stat('Clients', '${t.clients}'),
            stat('Hours', t.completedHours.toStringAsFixed(1)),
          ]),
          pw.SizedBox(height: 14),
          txt('Summary per stylist', size: 10.5, bold: true, color: kPdfBrand),
          pw.SizedBox(height: 6),
          table(
            StylistWorkReport.summaryHeaders,
            [for (final s in r.perStylist) r.summaryRow(s), r.summaryRow(t)],
            const {0: pw.FlexColumnWidth(2.4)},
            boldLast: true,
          ),
          pw.SizedBox(height: 16),
          txt('Every call', size: 10.5, bold: true, color: kPdfBrand),
          pw.SizedBox(height: 6),
          table(
            StylistWorkReport.callHeaders,
            [for (var i = 0; i < r.calls.length; i++) r.callRow(i, r.calls[i])],
            const {
              0: pw.FixedColumnWidth(22),
              1: pw.FlexColumnWidth(1.6),
              2: pw.FlexColumnWidth(1.6),
              3: pw.FlexColumnWidth(1.5),
              4: pw.FlexColumnWidth(1.9),
              5: pw.FlexColumnWidth(0.9),
              6: pw.FlexColumnWidth(1.0),
              7: pw.FlexColumnWidth(0.8),
              8: pw.FlexColumnWidth(0.7),
              9: pw.FlexColumnWidth(1.0),
            },
          ),
        ],
      ],
    ),
  );
  return doc.save();
}
