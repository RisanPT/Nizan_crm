// Artist Finance → Month check → "Excel": the works on screen (after the chips, the artist and the search), the period's figures, and
// the per-artist table, as one workbook (Works, Totals, By artist). Built here from what the screen already has.
import 'package:excel/excel.dart';

import 'package:nizan_crm/features/accounts/data/collection_check.dart';

CellValue _t(String s) => TextCellValue(s);
CellValue _n(num v) => v == v.roundToDouble()
    ? IntCellValue(v.toInt())
    : DoubleCellValue(v.toDouble());

final _bold = CellStyle(bold: true);

void _head(Sheet s, List<String> titles) {
  s.appendRow([for (final t in titles) _t(t)]);
  final row = s.maxRows - 1;
  for (var c = 0; c < titles.length; c++) {
    s
            .cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: row))
            .cellStyle =
        _bold;
  }
}

String _modeLabel(String m) => switch (m) {
  'cash' => 'Cash',
  'upi' => 'UPI',
  'bank_transfer' => 'Bank transfer',
  _ => 'Other',
};

/// "month-check-2026-12-01-to-2026-12-31.xlsx".
String monthCheckFileName(String from, String to) =>
    'month-check-$from-to-$to.xlsx';

/// The workbook for [rows] (what is on screen) with [totals] and [byArtist]; [filterText] says what narrowed it ('' = nothing).
List<int> monthCheckXlsx({
  required String from,
  required String to,
  required List<CheckRow> rows,
  required CheckTotals totals,
  required List<CheckArtist> byArtist,
  String filterText = '',
}) {
  final book = Excel.createExcel();
  final first = book.getDefaultSheet() ?? 'Sheet1';
  book.rename(first, 'Works');
  book.setDefaultSheet('Works');

  final w = book['Works'];
  _head(w, [
    'Due day',
    'Work days',
    'Booking no.',
    'Client',
    'Should log',
    'Price (₹)',
    'Discount (₹)',
    'Advance (₹)',
    'Expected (₹)',
    'Verified (₹)',
    'Waiting check (₹)',
    'Rejected (₹)',
    'Still to collect (₹)',
    'State',
    'Days late',
    'Logged by',
    'Reminded',
  ]);
  for (final r in rows) {
    final by = r.collections
        .where((c) => c.status != 'rejected')
        .map(
          (c) =>
              '${c.by.isEmpty ? '—' : c.by} (${_modeLabel(c.mode)}, ${c.status})',
        )
        .join('; ');
    final reminded = r.remindedAt;
    w.appendRow([
      _t(r.dueDay),
      _t(r.days.join(', ')),
      _t(r.bookingNumber),
      _t(r.customerName),
      _t(r.responsibleNames.isEmpty ? 'Nobody assigned' : r.responsibleNames),
      _n(r.price),
      _n(r.discount),
      _n(r.advance),
      _n(r.expected),
      _n(r.verified),
      _n(r.pending),
      _n(r.rejected),
      _n(r.remaining),
      _t(r.state.label),
      r.state == CheckState.notLogged || r.state == CheckState.short
          ? _n(r.daysLate)
          : _t(''),
      _t(by),
      _t(
        reminded == null
            ? ''
            : '${reminded.year}-${reminded.month.toString().padLeft(2, '0')}-${reminded.day.toString().padLeft(2, '0')}',
      ),
    ]);
  }
  w.setColumnWidth(0, 12);
  w.setColumnWidth(1, 24);
  w.setColumnWidth(2, 14);
  w.setColumnWidth(3, 26);
  w.setColumnWidth(4, 22);
  for (var c = 5; c < 13; c++) {
    w.setColumnWidth(c, 14);
  }
  w.setColumnWidth(13, 16);
  w.setColumnWidth(15, 40);

  final t = book['Totals'];
  t.appendRow([_t('Period'), _t('$from to $to')]);
  t.appendRow([
    _t('Narrowed to'),
    _t(filterText.isEmpty ? 'Every work' : filterText),
  ]);
  t.appendRow(const []);
  _head(t, ['Figure', 'Amount (₹)', 'Works']);
  t.appendRow([_t('Expected'), _n(totals.expected), _n(totals.works)]);
  t.appendRow([
    _t('Verified'),
    _n(totals.verified),
    _t(totals.verifiedPct == null ? '' : '${totals.verifiedPct}% of expected'),
  ]);
  t.appendRow([
    _t('Waiting check'),
    _n(totals.pending),
    _n(totals.count(CheckState.waiting)),
  ]);
  t.appendRow([
    _t('Not logged'),
    _n(totals.notLogged),
    _n(totals.count(CheckState.notLogged)),
  ]);
  t.appendRow([
    _t('Short'),
    _n(totals.short),
    _n(totals.count(CheckState.short)),
  ]);
  t.appendRow([
    _t('Still to come (forecast)'),
    _n(totals.upcoming),
    _n(totals.count(CheckState.upcoming)),
  ]);
  t.appendRow([_t('Settled'), _t(''), _n(totals.count(CheckState.settled))]);
  t.appendRow([
    _t('Nothing to collect'),
    _t(''),
    _n(totals.count(CheckState.nothingDue)),
  ]);
  if (totals.over > 0) {
    t.appendRow([_t('Logged over the balance'), _n(totals.over), _t('')]);
  }
  t.setColumnWidth(0, 28);
  t.setColumnWidth(1, 18);
  t.setColumnWidth(2, 22);

  final a = book['By artist'];
  _head(a, [
    'Artist',
    'Works',
    'Expected (₹)',
    'Verified (₹)',
    'Waiting check (₹)',
    'Not logged (works)',
    'Not logged (₹)',
    'Short (works)',
  ]);
  for (final x in byArtist) {
    a.appendRow([
      _t(x.name),
      _n(x.works),
      _n(x.expected),
      _n(x.verified),
      _n(x.pending),
      _n(x.notLoggedCount),
      _n(x.notLogged),
      _n(x.shortCount),
    ]);
  }
  a.setColumnWidth(0, 26);
  for (var c = 1; c < 8; c++) {
    a.setColumnWidth(c, 16);
  }

  return book.encode() ?? const [];
}
