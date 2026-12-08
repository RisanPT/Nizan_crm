// The CEO's sales dashboard → "Download Excel": what both tabs show, with the filters and the dates they were for, as one workbook
// (Overview, Reports, Filters). Built here, in the app, from the figures the screen already has — the server sends nothing new.
// No client's name or phone is in it: the waiting list is place, event, source and who has it, as on the screen.
import 'package:excel/excel.dart';

import 'package:nizan_crm/features/ceo/data/ceo_sales_models.dart';

CellValue _t(String s) => TextCellValue(s);
CellValue _n(num v) => v == v.roundToDouble() ? IntCellValue(v.toInt()) : DoubleCellValue(v.toDouble());

final _bold = CellStyle(bold: true);

void _title(Sheet s, String text) {
  if (s.maxRows > 0) s.appendRow(const []);
  s.appendRow([_t(text)]);
  s.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: s.maxRows - 1)).cellStyle = _bold;
}

void _head(Sheet s, List<String> titles) {
  s.appendRow([for (final t in titles) _t(t)]);
  final row = s.maxRows - 1;
  for (var c = 0; c < titles.length; c++) {
    s.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: row)).cellStyle = _bold;
  }
}

String _day(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// The file name: "ceo-sales-2026-12-04.xlsx".
String ceoSalesFileName(DateTime at) => 'ceo-sales-${_day(at)}.xlsx';

/// The workbook: an "Overview" sheet ([o]), a "Reports" sheet ([r]), and a "Filters" sheet saying what narrowed them ([filter]) and
/// when it was taken ([at]). → the .xlsx bytes.
List<int> ceoSalesXlsx({required CeoSalesOverview o, required CeoSalesReports r, required SalesFilter filter, required DateTime at}) {
  final book = Excel.createExcel();
  final first = book.getDefaultSheet() ?? 'Sheet1';
  book.rename(first, 'Overview');
  book.setDefaultSheet('Overview');

  // ── Overview ──
  final ov = book['Overview'];
  _title(ov, 'Today (${o.today})');
  _head(ov, ['Figure', 'Value', 'Compared with']);
  ov.appendRow([_t('New leads today'), _n(o.newToday), _t('${o.newYesterday} yesterday')]);
  ov.appendRow([
    _t('Median first reply, 7 days (working minutes)'),
    o.replyMedianMinutes == null ? _t('—') : _n(o.replyMedianMinutes!),
    _t('target ${o.targetMinutes} min'),
  ]);
  ov.appendRow([
    _t('Waiting for a first reply'),
    _n(o.waitingCount),
    _t(o.waitingCount == 0 ? '' : 'oldest ${replyTime(o.oldestWaitingMinutes)}'),
  ]);
  ov.appendRow([_t('Open alerts'), _n(o.alertsTotal), _t('${o.overdueFollowUps} follow-ups late · ${o.lostApprovals} lost to approve')]);

  final period = '${o.periodLabel} (${o.periodFrom} to ${o.periodTo})';
  _title(ov, 'Sales · $period, against ${o.prevLabel} (${o.prevFrom} to ${o.prevTo})');
  _head(ov, ['', 'Period', 'Before']);
  ov.appendRow([_t('Bookings made'), _n(o.week.bookings), _n(o.lastWeek.bookings)]);
  ov.appendRow([_t('Order value (₹)'), _n(o.week.value), _n(o.lastWeek.value)]);
  ov.appendRow([_t('Advance taken (₹)'), _n(o.week.advance), _n(o.lastWeek.advance)]);

  _title(ov, 'Leads by place · $period');
  _head(ov, ['Place', 'Leads']);
  for (final p in o.byPlace) {
    ov.appendRow([_t(p.name), _n(p.count)]);
  }

  _title(ov, 'Funnel · $period');
  _head(ov, ['Stage', 'Leads']);
  for (final s in o.funnel.stages) {
    ov.appendRow([_t(s.label), _n(s.count)]);
  }
  ov.appendRow([_t('Lost'), _n(o.funnel.lost)]);

  _title(ov, 'Needs a person now (${o.waitingCount})');
  _head(ov, ['Place', 'Event', 'Event in (days)', 'Priority', 'Source', 'Assigned to', 'Waiting (working min)', 'Late']);
  for (final w in o.waiting) {
    ov.appendRow([
      _t(w.place.isEmpty ? 'Place not given' : w.place),
      _t(w.eventType),
      w.eventInDays == null ? _t('no date') : _n(w.eventInDays!),
      _t(w.priority),
      _t(w.source),
      _t(w.assignee.isEmpty ? 'Nobody assigned' : w.assignee),
      _n(w.waitingMinutes),
      _t(w.late ? 'Yes' : ''),
    ]);
  }
  ov.setColumnWidth(0, 44);
  for (var c = 1; c < 8; c++) {
    ov.setColumnWidth(c, 18);
  }

  // ── Reports ──
  final rp = book['Reports'];
  _title(rp, 'Reports · ${r.from} to ${r.to}');
  _head(rp, ['Leads', 'Booked', 'Lost', 'Sales', 'Order value (₹)', 'Advance (₹)']);
  rp.appendRow([_n(r.leads), _n(r.booked), _n(r.lost), _n(r.sales.bookings), _n(r.sales.value), _n(r.sales.advance)]);

  _title(rp, 'Event days booked by month (this month and the next six)');
  _head(rp, ['Month', 'Event days']);
  for (final m in r.eventDays) {
    rp.appendRow([_t('${m.label} ${m.year}'), _n(m.count)]);
  }

  _title(rp, 'Sales team (leads assigned in these dates)');
  _head(rp, ['Salesperson', 'Leads', 'Contacted', 'Qualified', 'Booked', 'Conversion %', 'Median first reply (working min)']);
  for (final t in r.team) {
    rp.appendRow([
      _t(t.name),
      _n(t.leads),
      _n(t.contacted),
      _n(t.qualified),
      _n(t.booked),
      _n(t.conversionPct),
      t.medianReplyMinutes == null ? _t('—') : _n(t.medianReplyMinutes!),
    ]);
  }

  _title(rp, 'Leads by source');
  _head(rp, ['Source', 'Leads']);
  for (final s in r.bySource) {
    rp.appendRow([_t(s.name), _n(s.count)]);
  }

  _title(rp, 'Days from lead to event');
  _head(rp, ['Days', 'Leads']);
  for (final b in r.leadTime) {
    rp.appendRow([_t(b.name), _n(b.count)]);
  }
  if (r.undated > 0) rp.appendRow([_t('No event date given'), _n(r.undated)]);

  _title(rp, 'Sales by region');
  _head(rp, ['Region', 'Sales', 'Order value (₹)']);
  for (final g in r.byRegion) {
    rp.appendRow([_t(g.name), _n(g.count), _n(g.value ?? 0)]);
  }
  rp.setColumnWidth(0, 40);
  for (var c = 1; c < 7; c++) {
    rp.setColumnWidth(c, 18);
  }

  // ── Filters ──
  final f = book['Filters'];
  final words = filter.inWords();
  f.appendRow([_t('Taken'), _t('${_day(at)} ${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}')]);
  f.appendRow([_t('Overview'), _t(period)]);
  f.appendRow([_t('Reports'), _t('${r.from} to ${r.to}')]);
  f.appendRow([_t('Filters'), _t(words.isEmpty ? 'None — company-wide' : words.first)]);
  for (final x in words.skip(1)) {
    f.appendRow([_t(''), _t(x)]);
  }
  if (filter.usesLeadOnly) {
    f.appendRow([_t('Note'), _t('Source, event type and priority are a lead\'s: bookings made without a lead are left out of the sales.')]);
  }
  f.setColumnWidth(0, 14);
  f.setColumnWidth(1, 90);

  return book.encode() ?? const [];
}
