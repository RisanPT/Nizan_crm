// Marketing → Clients → "Download Excel": the clients the filters show, with their review answers, as an .xlsx. Built here from the rows the
// server sends (phone and email already masked unless the client agreed to be contacted) — `excel` writes it, as the Leads download does.
import 'package:excel/excel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/features/marketing/data/marketing_clients_models.dart';
import 'package:nizan_crm/features/sales/utils/lead_excel_export.dart' show saveXlsx;

const kClientExcelColumns = [
  'Booking',
  'Client',
  'Phone',
  'Email',
  'Contact shown',
  'Event date',
  'Days',
  'Booked on',
  'Area',
  'District',
  'Pincode',
  'Brand',
  'Culture',
  'Culture from',
  'Package',
  'Value (ex-GST)',
  'Artists',
  'Lead source',
  'Campaign',
  'Review',
  'Overall',
  'Makeup',
  'Hair',
  'Saree',
  'Score',
  'NPS',
  'Look as expected',
  'Comfortable',
  'Would recommend',
  'Would book again',
  'Liked most',
  'Could be better',
  'Testimonial',
  'May use review',
  'May tag',
  'May contact',
  'Instagram',
];

final _bold = CellStyle(bold: true);

CellValue? _t(String s) => s.trim().isEmpty ? null : TextCellValue(s.trim());
CellValue? _n(num? v) => v == null ? null : (v is int ? IntCellValue(v) : DoubleCellValue(v.toDouble()));
CellValue? _r(int v) => v > 0 ? IntCellValue(v) : null;
CellValue _yes(bool v) => TextCellValue(v ? 'Yes' : 'No');

/// One row of the sheet, in [kClientExcelColumns] order.
List<CellValue?> clientExcelRow(ClientRow c) {
  final r = c.review;
  final done = r.submitted;
  return [
    _t(c.bookingNumber),
    _t(c.name),
    _t(c.phone),
    _t(c.email),
    _yes(c.contactShown),
    _t(c.eventDate),
    IntCellValue(c.days),
    _t(c.bookedOn),
    _t(c.area),
    _t(c.district),
    _t(c.pincode),
    _t(c.brand == 'kerala' ? 'Kerala' : 'Main'),
    _t(c.culture.isEmpty ? 'Not known' : c.culture),
    _t(c.culture.isEmpty ? '' : (c.cultureSet ? 'Set on the booking' : 'Read from the package')),
    _t(c.packageName),
    _n(c.value),
    _t(c.artists.join(', ')),
    _t(c.source),
    _t(c.campaign),
    _t(r.stateLabel),
    done ? _r(r.overall) : null,
    done ? _r(r.makeup) : null,
    done ? _r(r.hair) : null,
    done ? _r(r.saree) : null,
    done && r.score > 0 ? _n(r.score) : null,
    done ? _n(r.nps) : null,
    done ? _t(r.lookMatch.isEmpty ? '' : clientAnswer(r.lookMatch)) : null,
    done ? _t(r.comfortable.isEmpty ? '' : clientAnswer(r.comfortable)) : null,
    done ? _t(r.recommend.isEmpty ? '' : clientAnswer(r.recommend)) : null,
    done ? _t(r.bookAgain.isEmpty ? '' : clientAnswer(r.bookAgain)) : null,
    done ? _t(r.likedMost) : null,
    done ? _t(r.couldBeBetter) : null,
    done ? _t(r.testimonial) : null,
    done ? _yes(r.mayUse) : null,
    done ? _yes(r.mayTag) : null,
    done ? _yes(r.mayContact) : null,
    done ? _t(r.instagram) : null,
  ];
}

/// The workbook: a "Clients" sheet (one row per booking) and an "About" sheet saying the dates, the filters and the masking rule.
List<int> clientsXlsx(List<ClientRow> rows, {required String from, required String to, String brand = 'all', List<String> filters = const [], bool capped = false}) {
  final book = Excel.createExcel();
  final first = book.getDefaultSheet() ?? 'Sheet1';
  book.rename(first, 'Clients');
  book.setDefaultSheet('Clients');
  final sheet = book['Clients'];
  sheet.appendRow([for (final t in kClientExcelColumns) TextCellValue(t)]);
  for (var c = 0; c < kClientExcelColumns.length; c++) {
    sheet.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 0)).cellStyle = _bold;
  }
  for (final r in rows) {
    sheet.appendRow(clientExcelRow(r));
  }
  final about = book['About'];
  for (final line in [
    ['Event dates', '$from to $to'],
    ['Brand', brand == 'all' ? 'All' : (brand == 'kerala' ? 'Kerala' : 'Main')],
    ['Filters', filters.isEmpty ? 'None' : filters.join(', ')],
    ['Rows', '${rows.length}${capped ? ' (the first 5,000 only — narrow the filters for the rest)' : ''}'],
    ['Contact', 'Phone, email and Instagram are shown only when the client agreed on her review form; otherwise they are masked.'],
  ]) {
    about.appendRow([TextCellValue(line[0]), TextCellValue(line[1])]);
  }
  return book.encode() ?? const [];
}

/// How the workbook is saved; a test overrides it to capture the file.
final clientsXlsxSaverProvider = Provider<Future<void> Function(String fileName, List<int> bytes)>((ref) => saveXlsx);
