import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:nizan_crm/features/hr/letters/utils/nizan_hr_document_pdf.dart'
    show kPdfNavy, kPdfMaroon, kPdfGoldDark, kPdfSand, kPdfInk, kPdfMuted, kPdfBorder, previewOrDownloadNizanHrDocument;
import 'package:nizan_crm/features/mail/data/mail_delta.dart';
import 'package:nizan_crm/features/mail/data/mail_models.dart';

// Internal mail, Phase 2: a mail (or a whole conversation) as a PDF on the
// company letterhead — the same header / footer images and colours as the HR
// letters (features/hr/letters/utils/nizan_hr_document_pdf.dart).

pw.MemoryImage? _header;
pw.MemoryImage? _footer;
bool _loaded = false;

Future<void> _loadLetterhead() async {
  if (_loaded) return;
  _loaded = true;
  try {
    _header = pw.MemoryImage((await rootBundle.load('assets/images/nizan_letterhead_header.png')).buffer.asUint8List());
  } catch (_) {
    _header = null;
  }
  try {
    _footer = pw.MemoryImage((await rootBundle.load('assets/images/nizan_letterhead_footer.jpeg')).buffer.asUint8List());
  } catch (_) {
    _footer = null;
  }
}

/// The standard PDF fonts only carry Latin-1: swap the usual typographic
/// characters for plain ones (same rule as the HR letters).
String pdfSafe(String text) => text
    .replaceAll('–', '-')
    .replaceAll('—', '-')
    .replaceAll('•', '*')
    .replaceAll('‘', "'")
    .replaceAll('’', "'")
    .replaceAll('“', '"')
    .replaceAll('”', '"')
    .replaceAll('…', '...')
    .replaceAll('₹', 'INR ')
    .replaceAll('·', '-')
    .replaceAll(' ', ' ')
    .replaceAll('​', '');

/// One line of the body: its pieces of text and the line's block style.
class MailPdfLine {
  final List<({String text, Map<String, dynamic> attrs})> spans;
  final Map<String, dynamic> block;
  const MailPdfLine(this.spans, this.block);
  String get plain => spans.map((s) => s.text).join();
}

/// Splits Delta ops into lines (block attributes live on the "\n").
List<MailPdfLine> mailPdfLines(List<Map<String, dynamic>> ops) {
  const blockKeys = {'list', 'header', 'blockquote', 'align', 'indent'};
  final lines = <MailPdfLine>[];
  var current = <({String text, Map<String, dynamic> attrs})>[];
  for (final op in ops) {
    final insert = op['insert'];
    if (insert is! String) continue; // images / embeds are not printed
    final attrs = (op['attributes'] is Map) ? Map<String, dynamic>.from(op['attributes'] as Map) : <String, dynamic>{};
    final parts = insert.split('\n');
    for (var i = 0; i < parts.length; i++) {
      if (parts[i].isNotEmpty) current.add((text: parts[i], attrs: attrs));
      if (i < parts.length - 1) {
        lines.add(MailPdfLine(current, {
          for (final e in attrs.entries)
            if (blockKeys.contains(e.key)) e.key: e.value,
        }));
        current = [];
      }
    }
  }
  if (current.isNotEmpty) lines.add(MailPdfLine(current, const {}));
  // drop trailing empty lines
  while (lines.isNotEmpty && lines.last.plain.trim().isEmpty && lines.last.block.isEmpty) {
    lines.removeLast();
  }
  return lines;
}

pw.TextStyle _inline(Map<String, dynamic> a, {double size = 10.5}) {
  final link = a['link'] is String;
  return pw.TextStyle(
    fontSize: size,
    color: link ? PdfColors.blue800 : kPdfInk,
    fontWeight: a['bold'] == true ? pw.FontWeight.bold : pw.FontWeight.normal,
    fontStyle: a['italic'] == true ? pw.FontStyle.italic : pw.FontStyle.normal,
    decoration: (a['underline'] == true || link)
        ? pw.TextDecoration.underline
        : (a['strike'] == true ? pw.TextDecoration.lineThrough : pw.TextDecoration.none),
    lineSpacing: 2,
  );
}

List<pw.Widget> _bodyWidgets(List<MailPdfLine> lines) {
  final out = <pw.Widget>[];
  var number = 0;
  for (final line in lines) {
    final b = line.block;
    final list = b['list'];
    number = list == 'ordered' ? number + 1 : 0;
    final header = b['header'];
    final size = switch (header) { 1 => 16.0, 2 => 14.0, 3 => 12.0, _ => 10.5 };
    final align = switch (b['align']) {
      'center' => pw.TextAlign.center,
      'right' => pw.TextAlign.right,
      'justify' => pw.TextAlign.justify,
      _ => pw.TextAlign.left,
    };
    if (line.spans.isEmpty) {
      out.add(pw.SizedBox(height: 8));
      continue;
    }
    pw.Widget text = pw.RichText(
      textAlign: align,
      text: pw.TextSpan(children: [
        for (final s in line.spans)
          pw.TextSpan(
            text: pdfSafe(s.text),
            style: _inline({...s.attrs, if (header != null) 'bold': true}, size: size),
          ),
      ]),
    );
    if (list == 'bullet' || list == 'ordered') {
      text = pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 18,
            child: list == 'bullet'
                ? pw.Container(
                    width: 4.5,
                    height: 4.5,
                    margin: const pw.EdgeInsets.only(top: 4.5, left: 4),
                    decoration: const pw.BoxDecoration(color: kPdfGoldDark, shape: pw.BoxShape.circle),
                  )
                : pw.Text('$number.', style: const pw.TextStyle(fontSize: 10.5, color: kPdfInk)),
          ),
          pw.Expanded(child: text),
        ],
      );
    }
    if (b['blockquote'] == true) {
      text = pw.Container(
        padding: const pw.EdgeInsets.only(left: 10),
        decoration: const pw.BoxDecoration(border: pw.Border(left: pw.BorderSide(color: kPdfBorder, width: 2.5))),
        child: text,
      );
    }
    final indent = (b['indent'] is num) ? (b['indent'] as num).toDouble() : 0.0;
    out.add(pw.Padding(
      padding: pw.EdgeInsets.only(left: 14 * indent, bottom: header != null ? 6 : 3, top: header != null ? 6 : 0),
      child: text,
    ));
  }
  return out;
}

pw.Widget _row(String label, String value) => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 3),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 58,
            child: pw.Text(label, style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: kPdfMaroon)),
          ),
          pw.Expanded(child: pw.Text(pdfSafe(value), style: const pw.TextStyle(fontSize: 9.5, color: kPdfInk))),
        ],
      ),
    );

String _people(List<MailPerson> p) => p.map((x) => x.email.isEmpty ? x.name : '${x.name} <${x.email}>').join(', ');

/// The PDF of [messages] (one mail, or a whole conversation in order).
/// BCC is printed only on the sender's own copy (the server only sends it to them).
Future<Uint8List> buildMailPdf({required String subject, required List<MailMessage> messages}) async {
  await _loadLetterhead();
  final doc = pw.Document(title: pdfSafe(subject), creator: 'Team N ERP');
  final when = DateFormat('d MMMM yyyy, h:mm a');
  const a4Width = 595.28;

  doc.addPage(
    pw.MultiPage(
      pageTheme: pw.PageTheme(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(44, 178, 44, 115),
        buildBackground: (ctx) => pw.FullPage(
          ignoreMargins: true,
          child: pw.Stack(children: [
            if (ctx.pageNumber == 1)
              _header != null
                  ? pw.Positioned(top: 54, left: 0, right: 0, child: pw.Image(_header!, width: a4Width, height: 99, fit: pw.BoxFit.fill))
                  : pw.Positioned(
                      top: 54,
                      left: 0,
                      right: 0,
                      child: pw.Container(
                        height: 99,
                        color: kPdfNavy,
                        alignment: pw.Alignment.centerLeft,
                        padding: const pw.EdgeInsets.symmetric(horizontal: 40),
                        child: pw.Text('TEAM N MAKEOVERS',
                            style: pw.TextStyle(color: PdfColors.white, fontSize: 15, fontWeight: pw.FontWeight.bold)),
                      ),
                    ),
            if (_footer != null)
              pw.Positioned(bottom: 35, left: 0, right: 0, child: pw.Image(_footer!, width: a4Width, height: 57, fit: pw.BoxFit.fill)),
          ]),
        ),
      ),
      footer: (ctx) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text('Internal mail - page ${ctx.pageNumber} of ${ctx.pagesCount}',
            style: const pw.TextStyle(fontSize: 8, color: kPdfMuted)),
      ),
      build: (ctx) => [
        pw.Text('INTERNAL MAIL',
            style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: kPdfGoldDark, letterSpacing: 1)),
        pw.SizedBox(height: 4),
        pw.Text(pdfSafe(subject.isEmpty ? '(no subject)' : subject),
            style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold, color: kPdfNavy)),
        pw.SizedBox(height: 12),
        for (var i = 0; i < messages.length; i++) ...[
          if (i > 0) pw.Divider(color: kPdfBorder, height: 22),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: kPdfSand,
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
              border: pw.Border.all(color: kPdfBorder, width: 0.6),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _row('From', _people([messages[i].from])),
                if (messages[i].to.isNotEmpty) _row('To', _people(messages[i].to)),
                if (messages[i].cc.isNotEmpty) _row('Cc', _people(messages[i].cc)),
                if (messages[i].bcc.isNotEmpty) _row('Bcc', _people(messages[i].bcc)),
                _row('Date', messages[i].sentAt == null ? 'Draft (not sent)' : when.format(messages[i].sentAt!)),
                if (messages.length > 1 || messages[i].subject != subject) _row('Subject', messages[i].subject),
                if (messages[i].links.isNotEmpty) _row('About', messages[i].links.map((l) => l.label).join(', ')),
              ],
            ),
          ),
          pw.SizedBox(height: 10),
          ..._bodyWidgets(mailPdfLines(deltaOps(messages[i].bodyDelta, messages[i].bodyText))),
          if (messages[i].attachments.isNotEmpty) ...[
            pw.SizedBox(height: 8),
            pw.Text(
              'Attachments: ${messages[i].attachments.map((a) => a.sizeLabel.isEmpty ? a.name : '${a.name} (${a.sizeLabel})').join(', ')}',
              style: pw.TextStyle(fontSize: 9, color: kPdfMuted, fontStyle: pw.FontStyle.italic),
            ),
          ],
        ],
      ],
    ),
  );
  return doc.save();
}

/// Print preview (with "Save as PDF") or a direct download.
Future<void> printMail({required String subject, required List<MailMessage> messages, bool download = false}) {
  final safe = subject.trim().isEmpty ? 'mail' : subject.trim().replaceAll(RegExp(r'[^\w\- ]+'), '').replaceAll(' ', '_');
  return previewOrDownloadNizanHrDocument(
    filename: '${safe.length > 60 ? safe.substring(0, 60) : safe}.pdf',
    documentBuilder: () => buildMailPdf(subject: subject, messages: messages),
    directDownload: download,
  );
}
