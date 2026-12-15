// Leads → Most demanded → Download → PDF: the ranking on screen as a one-look report (Team N Makeovers heading, the window, the filters,
// the totals, one row per date / place / month). The PDF's built-in font has no ₹, en dash or middle dot: every text goes through pdfSafe.
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:nizan_crm/core/utils/file_saver.dart';
import 'package:nizan_crm/features/sales/data/lead_advanced_filter.dart';
import 'package:nizan_crm/features/sales/utils/lead_excel_export.dart' show pdfSafe;

const _maroon = PdfColor.fromInt(0xFF601A29);
const _pink = PdfColor.fromInt(0xFFF8EDEF);
const _grey = PdfColor.fromInt(0xFF6B6B6B);

String _two(int n) => n.toString().padLeft(2, '0');
String _stamp(DateTime d) => '${d.day} ${const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][d.month - 1]} ${d.year}, ${_two(d.hour)}:${_two(d.minute)}';

/// The ranking as PDF bytes. [logo]: the Team N mark (PNG bytes), left out when null.
Future<Uint8List> demandPdf(LeadDemand d, {List<String> filters = const [], String windowLabel = '', DateTime? at, Uint8List? logo}) async {
  final what = d.by == 'place' ? 'Place' : d.by == 'month' ? 'Event month' : 'Event date';
  final t = d.totals;
  final doc = pw.Document(title: 'Most demanded', author: 'Team N Makeovers');
  pw.Widget box(String label, int value) => pw.Container(
        width: 92,
        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: pw.BoxDecoration(color: _pink, borderRadius: pw.BorderRadius.circular(8)),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text('$value', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: _maroon)),
          pw.Text(label, style: const pw.TextStyle(fontSize: 9, color: _grey)),
        ]),
      );
  doc.addPage(pw.MultiPage(
    pageTheme: pw.PageTheme(
      margin: const pw.EdgeInsets.all(28),
      theme: pw.ThemeData.withFont(base: pw.Font.helvetica(), bold: pw.Font.helveticaBold()),
    ),
    build: (_) => [
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
        if (logo != null) ...[pw.Image(pw.MemoryImage(logo), width: 40, height: 40), pw.SizedBox(width: 12)],
        pw.Expanded(
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text('Most Demanded - ${d.by == 'place' ? 'Places' : d.by == 'month' ? 'Months' : 'Dates'}',
                style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: _maroon)),
            pw.Text('Team N Makeovers', style: const pw.TextStyle(fontSize: 10, color: _grey)),
          ]),
        ),
        pw.Text(_stamp(at ?? DateTime.now()), style: const pw.TextStyle(fontSize: 9, color: _grey)),
      ]),
      pw.SizedBox(height: 10),
      pw.Text(pdfSafe('Event dates: ${windowLabel.isEmpty ? '' : '$windowLabel  '}(${d.from} to ${d.to})'), style: const pw.TextStyle(fontSize: 10)),
      pw.Text(pdfSafe('Filters: ${filters.isEmpty ? 'none' : filters.join(' · ')}'), style: const pw.TextStyle(fontSize: 10)),
      pw.SizedBox(height: 12),
      pw.Wrap(spacing: 8, runSpacing: 8, children: [
        box('Leads', t.leads),
        box('Open', t.open),
        box('Hot', t.hot),
        box('Booked', t.converted),
        box('Works booked', t.works),
      ]),
      pw.SizedBox(height: 14),
      if (d.rows.isEmpty)
        pw.Text('No lead asks for a date in these days yet.', style: const pw.TextStyle(fontSize: 11, color: _grey))
      else
        pw.TableHelper.fromTextArray(
          headers: ['#', what, 'Leads', 'Open', 'Hot', 'Booked', 'Lost', if (d.by != 'place') 'Works', if (d.by != 'place') 'Places most asked for'],
          data: [
            for (final (i, r) in d.rows.indexed)
              [
                '${i + 1}',
                pdfSafe(r.label),
                '${r.leads}',
                '${r.open}',
                '${r.hot}',
                '${r.converted}',
                '${r.lost}',
                if (d.by != 'place') '${r.works ?? 0}',
                if (d.by != 'place') pdfSafe(r.topPlaces.map((p) => '${p.$1} (${p.$2})').join(', ')),
              ],
          ],
          headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
          headerDecoration: const pw.BoxDecoration(color: _maroon),
          cellStyle: const pw.TextStyle(fontSize: 9),
          cellAlignments: {0: pw.Alignment.center, 2: pw.Alignment.center, 3: pw.Alignment.center, 4: pw.Alignment.center, 5: pw.Alignment.center, 6: pw.Alignment.center, 7: pw.Alignment.center},
          oddRowDecoration: const pw.BoxDecoration(color: _pink),
          cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
        ),
      pw.SizedBox(height: 10),
      if (d.undated > 0)
        pw.Text('${d.undated} leads still on the day they came in (no event date chosen) are not counted.', style: const pw.TextStyle(fontSize: 8.5, color: _grey)),
      if (d.by != 'place') pw.Text('Works booked = confirmed works already on that day.', style: const pw.TextStyle(fontSize: 8.5, color: _grey)),
    ],
  ));
  return doc.save();
}

Future<void> savePdf(String fileName, List<int> bytes) => saveFileBytes(fileName, bytes, mime: 'application/pdf');

/// Saves a PDF (a test seam, like [leadXlsxSaverProvider]).
final leadPdfSaverProvider = Provider<Future<void> Function(String fileName, List<int> bytes)>((ref) => savePdf);
