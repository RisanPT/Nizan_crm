import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'package:nizan_crm/core/utils/file_saver.dart';
import 'package:nizan_crm/features/hr/letters/data/letter_models.dart';
import 'package:nizan_crm/features/hr/recruitment/data/recruitment_models.dart';
import 'package:nizan_crm/features/hr/letters/data/offer_letter_layout.dart';

/// Official Nizan Brand Palette for PDF Documents
const PdfColor kPdfNavy = PdfColor.fromInt(0xFF0D1333); // Nizan deep navy
const PdfColor kPdfMaroon = PdfColor.fromInt(0xFF601A29); // Team N maroon
const PdfColor kPdfGold = PdfColor.fromInt(0xFFC9A66B); // Nizan luxury gold
const PdfColor kPdfGoldDark = PdfColor.fromInt(0xFFB0873F);
const PdfColor kPdfSand = PdfColor.fromInt(0xFFEFE8E1); // Warm sand background
const PdfColor kPdfInk = PdfColor.fromInt(0xFF1C1A19); // Crisp body ink
const PdfColor kPdfMuted = PdfColor.fromInt(0xFF5A5550);
const PdfColor kPdfBorder = PdfColor.fromInt(0xFFD6CEC5);

// Cache loaded letterhead images in memory for instant reuse
pw.MemoryImage? _headerBannerCache;
pw.MemoryImage? _footerBannerCache;
pw.MemoryImage? _nizanLogoCache;
pw.MemoryImage? _nizanMonogramCache;
bool _assetsLoaded = false;

Future<void> _ensureAssetsLoaded() async {
  if (_assetsLoaded) return;
  _assetsLoaded = true;

  try {
    final headerData = await rootBundle.load('assets/images/nizan_letterhead_header.png');
    _headerBannerCache = pw.MemoryImage(headerData.buffer.asUint8List());
  } catch (_) {
    _headerBannerCache = null;
  }

  try {
    final footerData = await rootBundle.load('assets/images/nizan_letterhead_footer.jpeg');
    _footerBannerCache = pw.MemoryImage(footerData.buffer.asUint8List());
  } catch (_) {
    _footerBannerCache = null;
  }

  try {
    final logoData = await rootBundle.load('assets/images/nizan_logo.png');
    _nizanLogoCache = pw.MemoryImage(logoData.buffer.asUint8List());
  } catch (_) {
    _nizanLogoCache = null;
  }

  try {
    final monoData = await rootBundle.load('assets/images/nizan_monogram.png');
    _nizanMonogramCache = pw.MemoryImage(monoData.buffer.asUint8List());
  } catch (_) {
    _nizanMonogramCache = null;
  }
}


/// Normalise Unicode characters to ASCII equivalents supported by standard PDF fonts
String _pdfSafe(String? text) {
  if (text == null) return '';
  return text
      .replaceAll('–', '-')
      .replaceAll('—', '-')
      .replaceAll('•', '*')
      .replaceAll('‘', "'")
      .replaceAll('’', "'")
      .replaceAll('“', '"')
      .replaceAll('”', '"')
      .replaceAll('…', '...')
      .replaceAll('₹', 'INR ')
      .replaceAll(' ', ' ')
      .replaceAll(' ', ' ')
      .replaceAll(' ', ' ');
}

/// Structure for compensation table items in offer / salary letters
class SalaryComponentItem {
  final String label;
  final double monthly;
  final double annual;
  final bool isDeduction;
  final bool isHeaderOrTotal;

  const SalaryComponentItem({
    required this.label,
    required this.monthly,
    double? annual,
    this.isDeduction = false,
    this.isHeaderOrTotal = false,
  }) : annual = annual ?? (monthly * 12);
}

/// Core Document Builder implementing the exact Nizan Letterhead Template
class NizanHrDocumentBuilder {
  /// Generates raw PDF bytes for ANY HR document or letter
  static Future<Uint8List> build({
    required String title,
    String? refNumber,
    DateTime? date,
    required String recipientName,
    String? recipientDesignation,
    String? recipientDepartment,
    String? recipientAddress,
    String? recipientEmail,
    String? recipientPhone,
    String? subject,
    required String body,
    List<SalaryComponentItem>? salaryComponents,
    DateTime? joiningDate,
    String? signatoryName,
    String? signatoryTitle,
    bool includeCandidateAcceptance = false,
  }) async {
    await _ensureAssetsLoaded();

    final doc = pw.Document();
    final issueDate = date ?? DateTime.now();
    final formattedDate = DateFormat('d MMMM yyyy').format(issueDate);
    final ref = refNumber ??
        'NZ/HR/${title.replaceAll(RegExp(r'[^A-Z]'), '')}/${issueDate.year}/${issueDate.millisecondsSinceEpoch.toString().substring(8)}';

    // A4 dimensions in PDF points
    const a4Width = 595.28;

    // Header & Footer Banner Dimensions with printable white space
    const headerHeight = 99.0;
    const headerTop = 54.0;
    const footerHeight = 57.0;
    const footerBottom = 35.0;

    doc.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.fromLTRB(44, 178, 44, 115),
          buildBackground: (pw.Context ctx) {
            final isFirst = ctx.pageNumber == 1;
            return pw.FullPage(
              ignoreMargins: true,
              child: pw.Stack(
                children: [
                  // Top Header Banner with white space only on page 1
                  if (isFirst) ...[
                    if (_headerBannerCache != null)
                      pw.Positioned(
                        top: headerTop,
                        left: 0,
                        right: 0,
                        child: pw.Image(
                          _headerBannerCache!,
                          width: a4Width,
                          height: headerHeight,
                          fit: pw.BoxFit.fill,
                        ),
                      )
                    else
                      pw.Positioned(
                        top: headerTop,
                        left: 0,
                        right: 0,
                        child: pw.Container(
                          height: headerHeight,
                          color: kPdfNavy,
                          padding: const pw.EdgeInsets.symmetric(horizontal: 40, vertical: 16),
                          child: pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                            children: [
                              if (_nizanLogoCache != null)
                                pw.Image(_nizanLogoCache!, height: 46)
                              else
                                pw.Text('NIZAN BEAUTY VENTURES',
                                    style: pw.TextStyle(color: PdfColors.white, fontSize: 15, fontWeight: pw.FontWeight.bold)),
                              pw.Text('+91 9645424283  |  www.teamnmakeovers.com',
                                  style: const pw.TextStyle(color: PdfColors.white, fontSize: 9.5)),
                            ],
                          ),
                        ),
                      ),
                  ],

                  // Bottom Footer Banner with white space on all pages
                  if (_footerBannerCache != null)
                    pw.Positioned(
                      bottom: footerBottom,
                      left: 0,
                      right: 0,
                      child: pw.Image(
                        _footerBannerCache!,
                        width: a4Width,
                        height: footerHeight,
                        fit: pw.BoxFit.fill,
                      ),
                    )
                  else
                    pw.Positioned(
                      bottom: footerBottom,
                      left: 0,
                      right: 0,
                      child: pw.Container(
                        height: footerHeight,
                        color: kPdfNavy,
                        padding: const pw.EdgeInsets.symmetric(horizontal: 40, vertical: 10),
                        child: pw.Text(
                          'Nizan Beauty Ventures Private Limited | Hilite Business Park, Kozhikode, Kerala',
                          style: const pw.TextStyle(color: PdfColors.white, fontSize: 8.5),
                        ),
                      ),
                    ),

                  // Elegant Subtle Center Monogram Watermark
                  if (_nizanMonogramCache != null)
                    pw.Positioned.fill(
                      child: pw.Center(
                        child: pw.Opacity(
                          opacity: 0.045,
                          child: pw.Image(
                            _nizanMonogramCache!,
                            width: 320,
                            fit: pw.BoxFit.contain,
                          ),
                        ),
                      ),
                    )
                  else if (_nizanLogoCache != null)
                    pw.Positioned.fill(
                      child: pw.Center(
                        child: pw.Opacity(
                          opacity: 0.045,
                          child: pw.Image(
                            _nizanLogoCache!,
                            width: 280,
                            fit: pw.BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
        build: (pw.Context ctx) {
          final contentParagraphs = body.split('\n');

          return [
            // Top Date and Ref Header
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('REF: ${_pdfSafe(ref)}',
                        style: pw.TextStyle(
                          fontSize: 9.5,
                          fontWeight: pw.FontWeight.bold,
                          color: kPdfMuted,
                        )),
                    pw.Text('CONFIDENTIAL & PRIVILEGED',
                        style: pw.TextStyle(
                          fontSize: 7.5,
                          fontWeight: pw.FontWeight.bold,
                          color: kPdfGoldDark,
                          letterSpacing: 0.8,
                        )),
                  ],
                ),
                pw.Text('Date: $formattedDate',
                    style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                      color: kPdfInk,
                    )),
              ],
            ),
            pw.SizedBox(height: 16),

            // Recipient Block
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                color: kPdfSand,
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                border: pw.Border.all(color: kPdfBorder, width: 0.6),
              ),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('TO:',
                            style: pw.TextStyle(
                              fontSize: 9,
                              fontWeight: pw.FontWeight.bold,
                              color: kPdfMaroon,
                              letterSpacing: 0.8,
                            )),
                        pw.SizedBox(height: 2),
                        pw.Text(_pdfSafe(recipientName),
                            style: pw.TextStyle(
                              fontSize: 13,
                              fontWeight: pw.FontWeight.bold,
                              color: kPdfNavy,
                            )),
                        if (recipientDesignation != null && recipientDesignation.trim().isNotEmpty) ...[
                          pw.SizedBox(height: 2),
                          pw.Text(_pdfSafe(recipientDesignation),
                              style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold, color: kPdfInk)),
                        ],
                        if (recipientDepartment != null && recipientDepartment.trim().isNotEmpty)
                          pw.Text('Department: ${_pdfSafe(recipientDepartment)}',
                              style: pw.TextStyle(fontSize: 9.5, color: kPdfMuted)),
                        if (recipientAddress != null && recipientAddress.trim().isNotEmpty)
                          pw.Text(_pdfSafe(recipientAddress), style: pw.TextStyle(fontSize: 9.5, color: kPdfMuted)),
                        if (recipientPhone != null && recipientPhone.trim().isNotEmpty)
                          pw.Text('Contact: ${_pdfSafe(recipientPhone)}',
                              style: pw.TextStyle(fontSize: 9.5, color: kPdfMuted)),
                        if (recipientEmail != null && recipientEmail.trim().isNotEmpty)
                          pw.Text('Email: ${_pdfSafe(recipientEmail)}',
                              style: pw.TextStyle(fontSize: 9.5, color: kPdfMuted)),
                      ],
                    ),
                  ),
                  if (_nizanLogoCache != null)
                    pw.SizedBox(
                      height: 48,
                      width: 48,
                      child: pw.Image(_nizanLogoCache!, fit: pw.BoxFit.contain),
                    ),
                ],
              ),
            ),
            pw.SizedBox(height: 14),

            // Subject Header
            if (subject != null && subject.trim().isNotEmpty) ...[
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 10),
                decoration: const pw.BoxDecoration(
                  border: pw.Border(
                    left: pw.BorderSide(color: kPdfMaroon, width: 3.5),
                  ),
                ),
                child: pw.Text(
                  'SUBJECT: ${_pdfSafe(subject).toUpperCase()}',
                  style: pw.TextStyle(
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                    color: kPdfNavy,
                  ),
                ),
              ),
              pw.SizedBox(height: 14),
            ],

            // Formal Salutation
            pw.Text('Dear ${_pdfSafe(recipientName)},',
                style: pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                  color: kPdfInk,
                )),
            pw.SizedBox(height: 10),

            // Body Paragraphs
            ...contentParagraphs.map((para) {
              final trimmed = para.trim();
              if (trimmed.isEmpty) return pw.SizedBox(height: 8);

              // Bullet points
              if (trimmed.startsWith('* ') || trimmed.startsWith('- ') || trimmed.startsWith('• ')) {
                final bulletText = trimmed.substring(2);
                return pw.Padding(
                  padding: const pw.EdgeInsets.only(left: 12, bottom: 4),
                  child: pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Container(
                        width: 5,
                        height: 5,
                        margin: const pw.EdgeInsets.only(top: 4, right: 8),
                        decoration: const pw.BoxDecoration(color: kPdfGoldDark, shape: pw.BoxShape.circle),
                      ),
                      pw.Expanded(
                        child: pw.Text(
                          _pdfSafe(bulletText),
                          style: const pw.TextStyle(fontSize: 10, color: kPdfInk, lineSpacing: 1.6),
                        ),
                      ),
                    ],
                  ),
                );
              }

              // Bold Headings inside body (e.g. "Terms & Conditions:", "Annexure:")
              if (trimmed.endsWith(':') && trimmed.length < 50) {
                return pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 8, bottom: 4),
                  child: pw.Text(
                    _pdfSafe(trimmed),
                    style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold, color: kPdfNavy),
                  ),
                );
              }

              return pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 8),
                child: pw.Text(
                  _pdfSafe(trimmed),
                  textAlign: pw.TextAlign.justify,
                  style: const pw.TextStyle(fontSize: 10, color: kPdfInk, lineSpacing: 1.8),
                ),
              );
            }),

            // Compensation / CTC Table Annexure if applicable
            if (salaryComponents != null && salaryComponents.isNotEmpty) ...[
              pw.SizedBox(height: 12),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Container(
                    padding: const pw.EdgeInsets.all(8),
                    decoration: const pw.BoxDecoration(
                      color: kPdfNavy,
                      borderRadius: pw.BorderRadius.all(pw.Radius.circular(4)),
                    ),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('ANNEXURE A: COMPENSATION BREAKDOWN',
                            style: pw.TextStyle(color: PdfColors.white, fontSize: 10, fontWeight: pw.FontWeight.bold)),
                        pw.Text('CURRENCY: INR',
                            style: pw.TextStyle(color: kPdfGold, fontSize: 9, fontWeight: pw.FontWeight.bold)),
                      ],
                    ),
                  ),
                  pw.Table(
                    border: pw.TableBorder.all(color: kPdfBorder, width: 0.5),
                    columnWidths: {
                      0: const pw.FlexColumnWidth(3),
                      1: const pw.FlexColumnWidth(1.5),
                      2: const pw.FlexColumnWidth(1.5),
                    },
                    children: [
                      pw.TableRow(
                        decoration: const pw.BoxDecoration(color: kPdfSand),
                        children: [
                          _th('Salary Component'),
                          _th('Monthly (INR)', alignRight: true),
                          _th('Annualized (INR)', alignRight: true),
                        ],
                      ),
                      ...salaryComponents.map((item) {
                        final isTotal = item.isHeaderOrTotal;
                        final bg = isTotal ? kPdfSand : PdfColors.white;
                        final weight = isTotal ? pw.FontWeight.bold : pw.FontWeight.normal;
                        final color = item.isDeduction ? PdfColors.red800 : kPdfInk;

                        return pw.TableRow(
                          decoration: pw.BoxDecoration(color: bg),
                          children: [
                            _td(_pdfSafe(item.label), weight: weight, color: color),
                            _td(NumberFormat('#,##,###').format(item.monthly),
                                alignRight: true, weight: weight, color: color),
                            _td(NumberFormat('#,##,###').format(item.annual),
                                alignRight: true, weight: weight, color: color),
                          ],
                        );
                      }),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 12),
            ],

            // Proposed Joining Date Callout
            if (joiningDate != null) ...[
              pw.Container(
                margin: const pw.EdgeInsets.symmetric(vertical: 8),
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  color: PdfColors.amber50,
                  border: pw.Border.all(color: kPdfGoldDark, width: 0.8),
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                ),
                child: pw.Row(
                  children: [
                    pw.Text('PROPOSED JOINING DATE: ',
                        style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: kPdfNavy)),
                    pw.Text(DateFormat('EEEE, d MMMM yyyy').format(joiningDate),
                        style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: kPdfMaroon)),
                  ],
                ),
              ),
            ],

            pw.SizedBox(height: 20),

            // Dual Signature Blocks
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                // Left: Candidate Acceptance (if offer)
                if (includeCandidateAcceptance)
                  pw.Container(
                    width: 220,
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: kPdfBorder, width: 0.6),
                      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('CANDIDATE ACCEPTANCE',
                            style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: kPdfNavy)),
                        pw.SizedBox(height: 3),
                        pw.Text(
                          'I accept the offer and confirm joining on the stated date.',
                          style: const pw.TextStyle(fontSize: 7.5, color: kPdfMuted),
                        ),
                        pw.SizedBox(height: 28),
                        pw.Container(height: 0.8, color: kPdfBorder),
                        pw.SizedBox(height: 4),
                        pw.Text('Signature: ${_pdfSafe(recipientName)}',
                            style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: kPdfInk)),
                        pw.Text('Date: _________________________',
                            style: const pw.TextStyle(fontSize: 8, color: kPdfMuted)),
                      ],
                    ),
                  )
                else
                  pw.SizedBox(width: 1),

                // Right: Authorized Signatory with Nizan stamp placeholder
                pw.Container(
                  width: 220,
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('For Nizan Beauty Ventures Pvt. Ltd.',
                          style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: kPdfNavy)),
                      pw.SizedBox(height: 36), // Seal / Signature Space
                      pw.Container(height: 0.8, color: kPdfInk),
                      pw.SizedBox(height: 4),
                      pw.Text(_pdfSafe(signatoryName ?? 'Authorized Signatory'),
                          style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: kPdfInk)),
                      pw.Text(_pdfSafe(signatoryTitle ?? 'Human Resources Department'),
                          style: const pw.TextStyle(fontSize: 8.5, color: kPdfMuted)),
                      pw.Text('Kozhikode, Kerala', style: const pw.TextStyle(fontSize: 8, color: kPdfMuted)),
                    ],
                  ),
                ),
              ],
            ),
          ];
        },
      ),
    );

    return doc.save();
  }

  static pw.Widget _th(String text, {bool alignRight = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      child: pw.Text(
        text,
        textAlign: alignRight ? pw.TextAlign.right : pw.TextAlign.left,
        style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: kPdfNavy),
      ),
    );
  }

  static pw.Widget _td(String text,
      {bool alignRight = false, pw.FontWeight weight = pw.FontWeight.normal, PdfColor? color}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
      child: pw.Text(
        text,
        textAlign: alignRight ? pw.TextAlign.right : pw.TextAlign.left,
        style: pw.TextStyle(fontSize: 8.5, fontWeight: weight, color: color ?? kPdfInk),
      ),
    );
  }
}

/// The official 15 operational responsibilities for Marketing Manager roles
const List<String> kDefaultMarketingResponsibilities = [
  'Marketing Strategy - Develop and execute monthly and quarterly marketing strategies aligned with company sales and revenue targets.',
  'Digital Marketing Management - Manage and optimize Meta Ads, Google Ads, SEO, SEM, social media, and other digital marketing channels.',
  'Lead Generation - Generate high-quality leads and continuously improve lead volume, quality, and cost per lead.',
  'Campaign Planning - Plan, execute, and monitor promotional campaigns, offers, seasonal campaigns, and brand campaigns.',
  'Social Media Management - Oversee content calendars, social media activities, creatives, reels, campaigns, and audience engagement.',
  'Performance Analysis - Track marketing KPIs such as leads, CPL, conversions, bookings, ROAS, revenue generated, and campaign performance.',
  'Sales & CRM Coordination - Work closely with Sales and CRM teams to improve lead follow-up, conversion rates, and booking performance.',
  'Budget Management - Prepare and manage marketing budgets and ensure efficient utilization of advertising and promotional expenses.',
  'Team Management - Lead, monitor, and evaluate the marketing team, assign tasks, set targets, and ensure timely completion.',
  'Content & Branding - Maintain consistent brand identity across social media, advertisements, websites, promotional materials, and campaigns.',
  'Market Research - Analyze competitors, customer behavior, market trends, and new opportunities to improve marketing strategies.',
  'Reporting to Management - Submit weekly and monthly marketing reports covering performance, spending, leads, conversions, ROI, and future action plans.',
  'Website & SEO Coordination - Coordinate website updates, landing pages, SEO improvements, Google Business activities, and conversion optimization.',
  'Creative Coordination - Work with designers, video editors, photographers, and content teams to ensure timely delivery of marketing creatives.',
  'Revenue Contribution - Take responsibility for converting marketing efforts into measurable business growth, bookings, and revenue.',
];

// ── Offer letter (HR's reference letter, 2026-12-23) ────────────────────────
// The letter is a list of sections HR can edit (offer_letter_layout.dart).
const double _kOfferBody = 10.8;
const double _kOfferHeading = 12;

pw.TextStyle _offerStyle({bool bold = false, double size = _kOfferBody, double line = 2.2}) => pw.TextStyle(
      fontSize: size,
      color: PdfColors.black,
      lineSpacing: line,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
    );

/// Bold underlined section heading.
pw.Widget _offerHeading(String text) => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 10),
      child: pw.Text(
        letterPdfText(text),
        style: _offerStyle(bold: true, size: _kOfferHeading).copyWith(decoration: pw.TextDecoration.underline),
      ),
    );

/// A ● (or "1.") point with [spans] beside it.
pw.Widget _offerPoint(List<pw.InlineSpan> spans, LetterSpacing spacing, {String? number, double indent = 0}) => pw.Padding(
      padding: pw.EdgeInsets.only(left: 4 + indent, bottom: spacing.paragraph),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          if (number == null)
            pw.Container(
              width: 4,
              height: 4,
              margin: const pw.EdgeInsets.only(top: 4.5, right: 12),
              decoration: const pw.BoxDecoration(color: PdfColors.black, shape: pw.BoxShape.circle),
            )
          else
            pw.SizedBox(width: 20, child: pw.Text(number, style: _offerStyle())),
          pw.Expanded(
            child: pw.RichText(text: pw.TextSpan(style: _offerStyle(line: spacing.line), children: spans)),
          ),
        ],
      ),
    );

/// [heading] stays on the same page as the first of [items].
List<pw.Widget> _offerKeepWithNext(pw.Widget? heading, List<pw.Widget> items) => heading == null
    ? items
    : [
        pw.Inseparable(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [heading, if (items.isNotEmpty) items.first],
          ),
        ),
        ...items.skip(1),
      ];

/// The offer's responsibilities as numbered headings with ● bullets under
/// them, like the office letters: "1.Campaign Management" then its points. A
/// list without any bullet lines prints one numbered line each ("Title - text"
/// with the title in bold).
List<pw.Widget> _buildResponsibilityWidgets(List<String> lines, LetterSpacing spacing) {
  final sections = responsibilitySections(lines);
  if (!sections.any((s) => s.bullets.isNotEmpty)) {
    return [
      for (int i = 0; i < sections.length; i++)
        pw.Padding(
          padding: pw.EdgeInsets.only(bottom: spacing.paragraph + 4.5),
          child: _buildNumberedResponsibility(number: i + 1, itemText: sections[i].title, line: spacing.line),
        ),
    ];
  }
  final out = <pw.Widget>[];
  var n = 0;
  for (final s in sections) {
    final bullets = [for (final b in s.bullets) _offerPoint([pw.TextSpan(text: letterPdfText(b).trim())], spacing)];
    if (s.title.isEmpty) {
      out.addAll(bullets);
      continue;
    }
    n++;
    out.addAll(_offerKeepWithNext(
      pw.Padding(
        padding: pw.EdgeInsets.only(top: n == 1 ? 0 : 10, bottom: 8),
        child: pw.Text('$n.${letterPdfText(s.title)}', style: _offerStyle(bold: true, size: 11)),
      ),
      bullets,
    ));
  }
  return out;
}

double? _runSize(Object? v) => switch (v) {
      'small' => 9,
      'large' => 13,
      'huge' => 17,
      num n when n > 0 => n.toDouble().clamp(6, 40),
      String s => double.tryParse(s)?.clamp(6, 40).toDouble(),
      _ => null,
    };

/// A text section's formatted lines.
List<pw.Widget> _buildLetterText(LetterSection s, Map<String, String> values) {
  final out = <pw.Widget>[];
  var number = 0;
  final lines = letterLines(s.body);
  // The editor always ends with an empty line; it is not extra space.
  while (lines.isNotEmpty && lines.last.text.trim().isEmpty) {
    lines.removeLast();
  }
  for (final l in lines) {
    if (skipLetterLine(l, values)) continue;
    final list = l.attrs['list'];
    number = list == 'ordered' ? number + 1 : 0;
    if (l.text.trim().isEmpty) {
      out.add(pw.SizedBox(height: 15));
      continue;
    }
    final headerSize = switch (l.attrs['header']) { 1 => 17.0, 2 => 13.5, 3 => 12.0, _ => null };
    final spans = <pw.InlineSpan>[
      for (final r in l.runs)
        pw.TextSpan(
          text: letterPdfText(fillLetterDetails(r.text, values)),
          style: pw.TextStyle(
            fontSize: _runSize(r.attrs['size']) ?? headerSize,
            fontWeight: r.attrs['bold'] == true || headerSize != null ? pw.FontWeight.bold : null,
            fontStyle: r.attrs['italic'] == true ? pw.FontStyle.italic : null,
            decoration: pw.TextDecoration.combine([
              if (r.attrs['underline'] == true) pw.TextDecoration.underline,
              if (r.attrs['strike'] == true) pw.TextDecoration.lineThrough,
            ]),
          ),
        ),
    ];
    final indent = ((l.attrs['indent'] as num?)?.toDouble() ?? 0) * 16;
    if (list == 'bullet' || list == 'ordered') {
      out.add(_offerPoint(spans, s.spacing, number: list == 'ordered' ? '$number.' : null, indent: indent));
      continue;
    }
    out.add(pw.Padding(
      padding: pw.EdgeInsets.only(left: indent, bottom: s.spacing.paragraph),
      child: pw.SizedBox(
        width: double.infinity,
        child: pw.RichText(
          // A paragraph longer than the page continues on the next one.
          overflow: pw.TextOverflow.span,
          textAlign: switch (l.attrs['align']) {
            'center' => pw.TextAlign.center,
            'right' => pw.TextAlign.right,
            'justify' => pw.TextAlign.justify,
            _ => pw.TextAlign.left,
          },
          text: pw.TextSpan(style: _offerStyle(line: s.spacing.line), children: spans),
        ),
      ),
    ));
  }
  return out;
}

List<pw.Widget> _buildSalary(Offer offer) {
  pw.Widget cell(String text, {bool bold = true}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
        child: pw.Center(child: pw.Text(text, style: _offerStyle(bold: bold))),
      );
  pw.TableRow row(String label, double amount, {bool boldLabel = false}) =>
      pw.TableRow(children: [cell(label, bold: boldLabel), cell(letterAmount(amount))]);
  pw.Widget note(List<pw.InlineSpan> spans) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 12),
        child: pw.RichText(
          text: pw.TextSpan(
            style: _offerStyle(),
            children: [pw.TextSpan(text: 'NOTE: ', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)), ...spans],
          ),
        ),
      );

  final incentive = offer.incentiveNote.isNotEmpty
      ? offer.incentiveNote
      : offer.incentive > 0
          ? 'Rs. ${letterAmount(offer.incentive)} incentive will be applicable based on the company\'s predefined Performance criteria'
          : '';
  return [
    pw.Padding(
      padding: const pw.EdgeInsets.only(top: 4),
      child: pw.Table(
        border: pw.TableBorder.all(color: PdfColors.black, width: 0.8),
        columnWidths: {0: const pw.FlexColumnWidth(8), 1: const pw.FlexColumnWidth(7)},
        children: [
          pw.TableRow(children: [cell('COMPONENT'), cell('AMOUNT')]),
          row('BASIC SALARY', offer.effectiveBasicSalary),
          if (offer.hra > 0) row('HRA', offer.hra),
          row('NET SALARY', offer.salary, boldLabel: true),
        ],
      ),
    ),
    if (incentive.isNotEmpty) note([pw.TextSpan(text: letterPdfText(incentive))]),
    // Salary after probation (2026-12-16), as on the office letters.
    if (offer.probationMonths > 0 && offer.salaryAfterProbation > 0)
      note([
        const pw.TextSpan(text: 'After successful completion of the probation period, your salary will be revised to '),
        pw.TextSpan(text: letterAmount(offer.salaryAfterProbation), style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
        const pw.TextSpan(text: ' per month.'),
      ]),
  ];
}

/// Left and right are laid out line by line so they stay level.
pw.Widget _buildSignatures(List<SignatureRow> rows, Map<String, String> values) => pw.Inseparable(
      child: pw.Column(
        children: [
          for (final r in rows)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 24),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: pw.Text(letterPdfText(fillLetterDetails(r.left, values)), style: _offerStyle(bold: r.boldLeft)),
                  ),
                  pw.SizedBox(width: 20),
                  pw.Expanded(
                    child: pw.Text(letterPdfText(fillLetterDetails(r.right, values)),
                        textAlign: pw.TextAlign.right, style: _offerStyle(bold: r.boldRight)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );

/// Helper to render numbered responsibility items
pw.Widget _buildNumberedResponsibility({required int number, required String itemText, required double line}) {
  var clean = letterPdfText(itemText).trim();
  final leadingNumRegex = RegExp(r'^\d+[\.\)]\s*');
  if (leadingNumRegex.hasMatch(clean)) {
    clean = clean.replaceFirst(leadingNumRegex, '');
  }

  final dashIdx = clean.indexOf(' - ');
  if (dashIdx != -1) {
    final title = clean.substring(0, dashIdx + 3);
    final rest = clean.substring(dashIdx + 3);
    return pw.RichText(
      text: pw.TextSpan(
        style: _offerStyle(line: line),
        children: [
          pw.TextSpan(text: '$number.$title', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          pw.TextSpan(text: rest),
        ],
      ),
    );
  }
  return pw.RichText(
    text: pw.TextSpan(
      style: _offerStyle(line: line),
      children: [
        pw.TextSpan(text: '$number. ', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
        pw.TextSpan(text: clean),
      ],
    ),
  );
}

/// Helper to build page background: Header ONLY on page 1, Footer & Watermark on all pages
pw.Widget _buildOfferPageBackground({required bool isFirstPage, required double a4Width}) {
  const headerHeight = 99.0;
  const headerTop = 54.0; // Top white space matching original template (54 pt)
  const footerHeight = 57.0;
  const footerBottom = 35.0; // Bottom white space matching original template (35 pt)

  return pw.FullPage(
    ignoreMargins: true,
    child: pw.Stack(
      children: [
        // Top Header Banner with top white space ONLY on page 1
        if (isFirstPage) ...[
          if (_headerBannerCache != null)
            pw.Positioned(
              top: headerTop,
              left: 0,
              right: 0,
              child: pw.Image(
                _headerBannerCache!,
                width: a4Width,
                height: headerHeight,
                fit: pw.BoxFit.fill,
              ),
            )
          else
            pw.Positioned(
              top: headerTop,
              left: 0,
              right: 0,
              child: pw.Container(
                height: headerHeight,
                color: kPdfNavy,
                padding: const pw.EdgeInsets.symmetric(horizontal: 40, vertical: 16),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    if (_nizanLogoCache != null)
                      pw.Image(_nizanLogoCache!, height: 46)
                    else
                      pw.Text('NIZAN BEAUTY VENTURES',
                          style: pw.TextStyle(color: PdfColors.white, fontSize: 15, fontWeight: pw.FontWeight.bold)),
                    pw.Text('+91 9645424283  |  www.teamnmakeovers.com',
                        style: const pw.TextStyle(color: PdfColors.white, fontSize: 9.5)),
                  ],
                ),
              ),
            ),
        ],

        // Bottom Footer Banner with bottom white space on all pages
        if (_footerBannerCache != null)
          pw.Positioned(
            bottom: footerBottom,
            left: 0,
            right: 0,
            child: pw.Image(
              _footerBannerCache!,
              width: a4Width,
              height: footerHeight,
              fit: pw.BoxFit.fill,
            ),
          )
        else
          pw.Positioned(
            bottom: footerBottom,
            left: 0,
            right: 0,
            child: pw.Container(
              height: footerHeight,
              color: kPdfNavy,
              padding: const pw.EdgeInsets.symmetric(horizontal: 40, vertical: 10),
              child: pw.Text(
                'Nizan Beauty Ventures Private Limited | Hilite Business Park, Kozhikode, Kerala',
                style: const pw.TextStyle(color: PdfColors.white, fontSize: 8.5),
              ),
            ),
          ),

        // Elegant Subtle Center Monogram Watermark on all pages
        if (_nizanMonogramCache != null)
          pw.Positioned.fill(
            child: pw.Center(
              child: pw.Opacity(
                opacity: 1, // the image itself is already pale grey
                child: pw.Image(
                  _nizanMonogramCache!,
                  width: 450,
                  fit: pw.BoxFit.contain,
                ),
              ),
            ),
          )
        else if (_nizanLogoCache != null)
          pw.Positioned.fill(
            child: pw.Center(
              child: pw.Opacity(
                opacity: 0.045,
                child: pw.Image(
                  _nizanLogoCache!,
                  width: 280,
                  fit: pw.BoxFit.contain,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Specialized Generator for Candidate Offer Letters in the layout of HR's reference letter (JUMANA SHERIN OFFER LETTER)
Future<Uint8List> generateOfferLetterPdf({
  required Offer offer,
  List<LetterSection>? sections, // null or empty = standard layout
  DateTime? issueDate,
  String? candidateEmail,
  String? candidatePhone,
  String? candidateAddress,
  String? signatoryName,
  String? customBody,
}) async {
  await _ensureAssetsLoaded();

  final doc = pw.Document();
  const a4Width = 595.28;

  final dateOfIssue = issueDate ?? DateTime.now();
  // Resolve responsibilities list: use offer's custom list, or marketing template, or general role template
  List<String> responsibilities = offer.responsibilities;
  if (responsibilities.isEmpty) {
    // Whole words only (2026-12-03): "ad" used to match Head / Lead / Admin, so
    // e.g. a Finance Head's letter got the Marketing Manager's duties.
    if (RegExp(r'\b(marketing|market|growth|brand|digital|ads?|seo)\b', caseSensitive: false).hasMatch(offer.designation)) {
      responsibilities = kDefaultMarketingResponsibilities;
    } else {
      // General comprehensive role responsibilities
      responsibilities = [
        'Strategic Planning - Develop and execute operational goals aligned with studio performance and company targets.',
        'Core Role Execution - Deliver high-quality work, ensuring exceptional standards and client satisfaction.',
        'Process & Pipeline Management - Oversee workflow processes, timelines, and quality checkpoints within the department.',
        'Client Coordination - Maintain professional communication, managing requirements and expectations seamlessly.',
        'Team Collaboration - Work closely with cross-functional teams to drive efficiency and team harmony.',
        'Quality & Standards - Uphold Nizan luxury brand guidelines and rigorous service delivery protocols.',
        'Performance Analysis - Track operational metrics, deliverables, turnaround times, and departmental benchmarks.',
        'Resource Optimization - Efficiently utilize company assets, tools, and budgets allocated to the department.',
        'Team Mentorship - Guide team members, assign tasks, review progress, and ensure timely project completion.',
        'Continuous Improvement - Proactively identify bottlenecks and suggest improvements to enhance business outcomes.',
        'Reporting & Documentation - Submit regular progress and performance reports to management as scheduled.',
        'Brand Ambassador - Represent Nizan Beauty Ventures with integrity, professionalism, and creative excellence.',
      ];
    }
  }

  final values = letterDetailValues(offer, dateOfIssue);
  final content = <pw.Widget>[];
  var breakPending = false;
  for (final s in sections == null || sections.isEmpty ? standardOfferLetterSections() : sections) {
    breakPending = breakPending || s.pageBreakBefore;
    if (s.onlyWithProbation && offer.probationMonths <= 0) continue;
    if (breakPending && content.isNotEmpty) content.add(pw.NewPage());
    breakPending = false;
    if (s.spaceBefore > 0) content.add(pw.SizedBox(height: s.spaceBefore.toDouble()));

    final heading = s.title.trim().isEmpty ? null : _offerHeading(fillLetterDetails(s.title, values));
    final items = switch (s.kind) {
      LetterSectionKind.text => _buildLetterText(s, values),
      LetterSectionKind.responsibilities => _buildResponsibilityWidgets(responsibilities, s.spacing),
      LetterSectionKind.salary => _buildSalary(offer),
      LetterSectionKind.signatures => [_buildSignatures(s.rows, values)],
    };
    // A very long first paragraph must be free to run over the page end.
    final firstLine = s.kind == LetterSectionKind.text ? letterLines(s.body).firstOrNull?.text.length ?? 0 : 0;
    if (heading != null && firstLine > 1500) {
      content.addAll([heading, ...items]);
    } else {
      content.addAll(_offerKeepWithNext(heading, items));
    }
  }

  // Page 1 has the tall header banner, so its content starts lower.
  doc.addPage(
    pw.MultiPage(
      maxPages: 60,
      pageTheme: pw.PageTheme(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(68, 90, 56, 106),
        buildBackground: (ctx) => _buildOfferPageBackground(isFirstPage: ctx.pageNumber == 1, a4Width: a4Width),
      ),
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      header: (ctx) => ctx.pageNumber == 1 ? pw.SizedBox(height: 104) : pw.SizedBox(),
      build: (ctx) => content,
    ),
  );

  return doc.save();
}

/// Specialized Generator for GeneratedLetter entities from the HR Letters vault
Future<Uint8List> generateHrLetterPdf({
  required GeneratedLetter letter,
  String? employeeDesignation,
  String? employeeDepartment,
  String? employeeEmail,
  String? employeePhone,
  double? baseSalary,
  double? basicSalary,
  double? hra,
  double? allowances,
}) async {
  final title = letterTypeLabel(letter.type).toUpperCase();
  final isOffer = letter.type == 'offer';

  // Salary table (2026-11-24): only the components actually on record. The old
  // code invented a 50% Basic / 25% HRA / 25% Special split of the gross.
  List<SalaryComponentItem>? salaryComponents;
  if (baseSalary != null && baseSalary > 0 && (isOffer || letter.type == 'salary_certificate')) {
    salaryComponents = [
      if ((basicSalary ?? 0) > 0) SalaryComponentItem(label: 'Basic Salary', monthly: basicSalary!),
      if ((hra ?? 0) > 0) SalaryComponentItem(label: 'House Rent Allowance (HRA)', monthly: hra!),
      if ((allowances ?? 0) > 0) SalaryComponentItem(label: 'Allowances', monthly: allowances!),
      SalaryComponentItem(label: 'TOTAL GROSS SALARY', monthly: baseSalary, isHeaderOrTotal: true),
    ];
  }

  return NizanHrDocumentBuilder.build(
    title: title,
    date: letter.createdAt,
    recipientName: letter.employeeName,
    recipientDesignation: employeeDesignation,
    recipientDepartment: employeeDepartment,
    recipientEmail: employeeEmail,
    recipientPhone: employeePhone,
    subject: letter.subject.isNotEmpty ? letter.subject : '$title - ${letter.employeeName}',
    body: letter.body,
    salaryComponents: salaryComponents,
    signatoryName: letter.issuedByName.isNotEmpty ? letter.issuedByName : 'Authorized HR Signatory',
    signatoryTitle: 'Human Resources & Operations',
    includeCandidateAcceptance: isOffer,
  );
}

/// Triggers interactive print preview or direct PDF file download
Future<void> previewOrDownloadNizanHrDocument({
  required String filename,
  required Future<Uint8List> Function() documentBuilder,
  bool directDownload = false,
}) async {
  final bytes = await documentBuilder();

  if (directDownload) {
    await saveFileBytes(
      filename.endsWith('.pdf') ? filename : '$filename.pdf',
      bytes,
      mime: 'application/pdf',
    );
  } else {
    await Printing.layoutPdf(
      name: filename,
      onLayout: (format) async => bytes,
    );
  }
}

/// Body text of the Experience & Relieving Certificate (same wording as the
/// seeded "Experience & Relieving Certificate" letter template).
String experienceLetterBody({
  required String employeeName,
  String? designation,
  String? department,
  DateTime? joiningDate,
  required DateTime lastWorkingDay,
}) {
  final f = DateFormat('d MMMM yyyy');
  final role = (designation ?? '').trim().isNotEmpty ? designation!.trim() : 'a team member';
  final dept = (department ?? '').trim().isNotEmpty ? ' in the ${department!.trim()} Department' : '';
  final from = joiningDate != null ? ' from ${f.format(joiningDate)}' : '';
  final to = f.format(lastWorkingDay);
  return 'TO WHOMSOEVER IT MAY CONCERN\n\n'
      'This is to certify that $employeeName was employed with Nizan Beauty Ventures Private Limited as '
      '$role$dept$from to $to.\n\n'
      'During their tenure with us, $employeeName demonstrated professionalism, creative expertise, and dedication '
      'to our studio standards. They were relieved of their duties at the close of business hours on $to '
      'following completion of the exit handover procedures.\n\n'
      'We appreciate their contributions to our organization and wish them all the best in their future endeavors.';
}

/// Experience & Relieving Certificate on the Nizan letterhead (house style).
Future<Uint8List> generateExperienceLetterPdf({
  required String employeeName,
  String? designation,
  String? department,
  String? email,
  String? phone,
  DateTime? joiningDate,
  required DateTime lastWorkingDay,
  DateTime? issueDate,
  String? body,
  String? signatoryName,
}) {
  return NizanHrDocumentBuilder.build(
    title: 'EXPERIENCE & RELIEVING CERTIFICATE',
    date: issueDate ?? DateTime.now(),
    recipientName: employeeName,
    recipientDesignation: designation,
    recipientDepartment: department,
    recipientEmail: email,
    recipientPhone: phone,
    subject: 'Experience & Relieving Certificate - $employeeName',
    body: body ??
        experienceLetterBody(
          employeeName: employeeName,
          designation: designation,
          department: department,
          joiningDate: joiningDate,
          lastWorkingDay: lastWorkingDay,
        ),
    signatoryName: (signatoryName ?? '').trim().isNotEmpty ? signatoryName : 'Authorized HR Signatory',
    signatoryTitle: 'Human Resources & Operations',
  );
}

// ── Exit documents (2026-12-03) ─────────────────────────────────────────────

String _inr(double v) => '₹${NumberFormat('#,##,##0').format(v.round())}';

/// Body of the Salary Certificate issued at exit: tenure and the last drawn
/// monthly salary (the table under it lists the components).
String salaryCertificateBody({
  required String employeeName,
  String? designation,
  String? department,
  DateTime? joiningDate,
  DateTime? lastWorkingDay,
  required double monthlyGross,
}) {
  final f = DateFormat('d MMMM yyyy');
  final role = (designation ?? '').trim().isNotEmpty ? designation!.trim() : 'a team member';
  final dept = (department ?? '').trim().isNotEmpty ? ' in the ${department!.trim()} Department' : '';
  final from = joiningDate != null ? ' from ${f.format(joiningDate)}' : '';
  final period = lastWorkingDay != null
      ? 'was employed with Nizan Beauty Ventures Private Limited as $role$dept$from to ${f.format(lastWorkingDay)}'
      : 'is employed with Nizan Beauty Ventures Private Limited as $role$dept$from';
  final drawn = lastWorkingDay != null ? 'last drawn' : 'current';
  return 'TO WHOMSOEVER IT MAY CONCERN\n\n'
      'This is to certify that $employeeName $period.\n\n'
      'Their $drawn gross monthly salary was ${_inr(monthlyGross)}, made up as shown below.\n\n'
      'This certificate is issued at the request of the employee for whatever purpose it may serve.';
}

/// Salary Certificate on the Nizan letterhead, with the salary components table.
Future<Uint8List> generateSalaryCertificatePdf({
  required String employeeName,
  String? designation,
  String? department,
  String? email,
  String? phone,
  DateTime? joiningDate,
  DateTime? lastWorkingDay,
  required double baseSalary,
  double allowances = 0,
  String? body,
}) {
  final gross = baseSalary + allowances;
  return NizanHrDocumentBuilder.build(
    title: 'SALARY CERTIFICATE',
    recipientName: employeeName,
    recipientDesignation: designation,
    recipientDepartment: department,
    recipientEmail: email,
    recipientPhone: phone,
    subject: 'Salary Certificate - $employeeName',
    body: body ??
        salaryCertificateBody(
          employeeName: employeeName,
          designation: designation,
          department: department,
          joiningDate: joiningDate,
          lastWorkingDay: lastWorkingDay,
          monthlyGross: gross,
        ),
    salaryComponents: [
      SalaryComponentItem(label: 'Base Salary', monthly: baseSalary),
      if (allowances > 0) SalaryComponentItem(label: 'Allowances', monthly: allowances),
      SalaryComponentItem(label: 'TOTAL GROSS SALARY', monthly: gross, isHeaderOrTotal: true),
    ],
    signatoryName: 'Authorized HR Signatory',
    signatoryTitle: 'Human Resources & Operations',
  );
}

/// Body of the Full & Final Settlement statement. Company rule: the settlement
/// is only the unpaid salary for the exit month up to the last working day.
String settlementStatementBody({
  required String employeeName,
  required DateTime lastWorkingDay,
  required int daysWorked,
  required int daysInMonth,
  required double proratedBase,
  required double proratedAllowances,
  required double amount,
  required bool paid,
}) {
  final f = DateFormat('d MMMM yyyy');
  final month = DateFormat('MMMM yyyy').format(lastWorkingDay);
  return 'FULL & FINAL SETTLEMENT STATEMENT\n\n'
      'Employee: $employeeName\n'
      'Last working day: ${f.format(lastWorkingDay)}\n'
      'Settlement period: $month — $daysWorked of $daysInMonth days\n\n'
      'Salary for the period: ${_inr(proratedBase)}\n'
      'Allowances for the period: ${_inr(proratedAllowances)}\n'
      'Deductions / recoveries: ${_inr(0)}\n'
      'Net amount payable: ${_inr(amount)}\n\n'
      'Status: ${paid ? 'Paid in full' : 'Payable'}\n\n'
      'This statement covers all dues between $employeeName and Nizan Beauty Ventures Private Limited '
      'up to the last working day. With this settlement no further claims remain on either side.';
}

Future<Uint8List> generateSettlementStatementPdf({
  required String employeeName,
  String? designation,
  String? department,
  required String body,
}) {
  return NizanHrDocumentBuilder.build(
    title: 'FULL & FINAL SETTLEMENT',
    recipientName: employeeName,
    recipientDesignation: designation,
    recipientDepartment: department,
    subject: 'Full & Final Settlement - $employeeName',
    body: body,
    signatoryName: 'Authorized HR Signatory',
    signatoryTitle: 'Human Resources & Operations',
  );
}
