// Leads → Advanced filters / Most demanded → "Download": the leads the filters show (or the demand ranking) as an Excel sheet.
// The workbooks are built here, in the app, from what the screen already reads; `excel` writes them (the same package the imports use).
import 'package:excel/excel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/utils/file_saver.dart';
import 'package:nizan_crm/features/sales/data/lead.dart';
import 'package:nizan_crm/features/sales/data/lead_advanced_filter.dart';

const _xlsxMime = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

CellValue? _text(String? s) => (s == null || s.trim().isEmpty) ? null : TextCellValue(s.trim());
CellValue? _date(DateTime? d) {
  if (d == null) return null;
  final l = d.toLocal();
  return DateCellValue(year: l.year, month: l.month, day: l.day);
}

CellValue? _dateTime(DateTime? d) {
  if (d == null) return null;
  final l = d.toLocal();
  return DateTimeCellValue(year: l.year, month: l.month, day: l.day, hour: l.hour, minute: l.minute);
}

String _day(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// The file-name tag of a download made [at]: "2026-11-27".
String leadFileTag(DateTime at) => _day(at);

final _bold = CellStyle(bold: true);

Excel _book(String sheetName) {
  final book = Excel.createExcel();
  final first = book.getDefaultSheet() ?? 'Sheet1';
  book.rename(first, sheetName);
  book.setDefaultSheet(sheetName);
  return book;
}

void _header(Sheet sheet, List<String> titles) {
  sheet.appendRow([for (final t in titles) TextCellValue(t)]);
  final row = sheet.maxRows - 1;
  for (var c = 0; c < titles.length; c++) {
    sheet.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: row)).cellStyle = _bold;
  }
}

const kLeadExcelColumns = [
  'Name',
  'Phone',
  'Alternate number',
  'WhatsApp',
  'Email',
  'Status',
  'Priority',
  'Source',
  'Campaign',
  'Event type',
  'Event date (Date Enquired For)',
  'Probable date',
  'Lead came in',
  'Booked on',
  'Location',
  'District',
  'City',
  'Country',
  'Pincode',
  'Budget',
  'Language',
  'Referred by',
  'Assigned to',
  'Follow-up on',
  'Remarks',
];

/// The leads as a workbook: a "Leads" sheet (one row per lead, every column the form has) and a "Filters" sheet saying which filters
/// made the list and when it was taken. [userNames] / [campaignNames] turn ids into names. → the .xlsx bytes.
List<int> leadsXlsx(
  List<Lead> leads, {
  Map<String, String> userNames = const {},
  Map<String, String> campaignNames = const {},
  List<String> filters = const [],
  DateTime? at,
}) {
  final book = _book('Leads');
  final sheet = book['Leads'];
  _header(sheet, kLeadExcelColumns);
  for (final l in leads) {
    sheet.appendRow([
      _text(l.name),
      _text(l.phone),
      _text(l.alternateNumber),
      _text(l.whatsapp),
      _text(l.email),
      _text(l.status),
      _text(l.priority),
      _text(l.source),
      _text(l.campaignId == null ? null : (campaignNames[l.campaignId] ?? '')),
      _text(l.eventType),
      _date(l.enquiryDate),
      _date(l.probableDate),
      _date(l.leadDate),
      _date(l.bookedDate),
      _text(l.location),
      _text(l.district),
      _text(l.city),
      _text(l.country),
      _text(l.pincode),
      l.budget == null ? null : (l.budget! % 1 == 0 ? IntCellValue(l.budget!.round()) : DoubleCellValue(l.budget!)),
      _text(l.language),
      _text(l.referralPartner),
      _text(l.assignedTo == null ? null : (userNames[l.assignedTo] ?? '')),
      _dateTime(l.followUpDate),
      _text(l.remarks),
    ]);
  }
  for (final (i, w) in [22.0, 16.0, 16.0, 16.0, 24.0, 12.0, 10.0, 22.0, 20.0, 14.0, 16.0, 14.0, 14.0, 14.0, 20.0, 16.0, 14.0, 12.0, 10.0, 12.0, 12.0, 18.0, 18.0, 18.0, 40.0].indexed) {
    sheet.setColumnWidth(i, w);
  }

  final f = book['Filters'];
  _header(f, ['Leads report', '']);
  f.appendRow([TextCellValue('Taken on'), _dateTime(at ?? DateTime.now())]);
  f.appendRow([TextCellValue('Leads'), IntCellValue(leads.length)]);
  f.appendRow([TextCellValue('Filters'), TextCellValue(filters.isEmpty ? 'None — every lead you may see' : filters.first)]);
  for (final x in filters.skip(1)) {
    f.appendRow([null, TextCellValue(x)]);
  }
  f.setColumnWidth(0, 16);
  f.setColumnWidth(1, 60);
  return book.encode() ?? const [];
}

/// The "Most demanded" ranking as a workbook: one row per date / place / month, the filters on a second sheet.
List<int> demandXlsx(LeadDemand d, {List<String> filters = const [], String windowLabel = '', DateTime? at}) {
  final what = d.by == 'place' ? 'Place' : d.by == 'month' ? 'Event month' : 'Event date';
  final book = _book('Most demanded');
  final sheet = book['Most demanded'];
  _header(sheet, ['Rank', what, 'Leads', 'Open', 'Hot', 'Booked', 'Lost', if (d.by != 'place') 'Works booked', if (d.by != 'place') 'Places most asked for']);
  for (final (i, r) in d.rows.indexed) {
    sheet.appendRow([
      IntCellValue(i + 1),
      TextCellValue(r.label),
      IntCellValue(r.leads),
      IntCellValue(r.open),
      IntCellValue(r.hot),
      IntCellValue(r.converted),
      IntCellValue(r.lost),
      if (d.by != 'place') IntCellValue(r.works ?? 0),
      if (d.by != 'place') _text(r.topPlaces.map((p) => '${p.$1} (${p.$2})').join(', ')),
    ]);
  }
  for (final (i, w) in [8.0, 22.0, 10.0, 10.0, 10.0, 10.0, 10.0, 14.0, 40.0].indexed) {
    sheet.setColumnWidth(i, w);
  }
  final f = book['Filters'];
  _header(f, ['Most demanded', '']);
  f.appendRow([TextCellValue('Taken on'), _dateTime(at ?? DateTime.now())]);
  f.appendRow([TextCellValue('Event dates'), TextCellValue(windowLabel.isEmpty ? '${d.from} – ${d.to}' : '$windowLabel (${d.from} – ${d.to})')]);
  f.appendRow([TextCellValue('Filters'), TextCellValue(filters.isEmpty ? 'None' : filters.first)]);
  for (final x in filters.skip(1)) {
    f.appendRow([null, TextCellValue(x)]);
  }
  if (d.undated > 0) f.appendRow([TextCellValue('Left out'), TextCellValue('${d.undated} leads still on the day they came in (no event date chosen)')]);
  f.setColumnWidth(0, 16);
  f.setColumnWidth(1, 70);
  return book.encode() ?? const [];
}

Future<void> saveXlsx(String fileName, List<int> bytes) => saveFileBytes(fileName, bytes, mime: _xlsxMime);

/// Saves a workbook (a test seam: tests read the bytes instead of a file appearing).
final leadXlsxSaverProvider = Provider<Future<void> Function(String fileName, List<int> bytes)>((ref) => saveXlsx);

/// Words the PDF's built-in font can draw (it has no ₹, en dash or middle dot).
String pdfSafe(String s) => s.replaceAll('₹', 'Rs ').replaceAll('–', '-').replaceAll('·', '|');
