// The CEO's sales dashboard → "Download Excel": what the three tabs show, with the filters and the dates they were for, as one
// workbook (Overview, Lead Analytics, Revenue Analytics, Filters). Built here, in the app, from the figures the screen already has —
// the server sends nothing new.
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

/// What the Overview's columns are: day, week or month.
String _bucketName(List<SummaryBucket> b) {
  if (b.isEmpty) return 'week';
  if (b.first.from.isNotEmpty && b.first.from == b.first.to) return 'day';
  return b.first.key.length == 7 ? 'month' : 'week';
}

String _day(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// The file name: "ceo-sales-2026-12-04.xlsx".
String ceoSalesFileName(DateTime at) => 'ceo-sales-${_day(at)}.xlsx';

/// The workbook: an "Overview" sheet ([s], the mockup's figures), a "Lead Analytics" sheet ([o] and [r]'s sources and lead times), a
/// "Revenue Analytics" sheet ([o]'s sales, [r]'s regions, event days and team), and a "Filters" sheet saying what narrowed them
/// ([filter]) and when it was taken ([at]). → the .xlsx bytes.
List<int> ceoSalesXlsx({
  required CeoSalesSummary s,
  required CeoSalesOverview o,
  required CeoSalesReports r,
  required SalesFilter filter,
  required DateTime at,
}) {
  final book = Excel.createExcel();
  final first = book.getDefaultSheet() ?? 'Sheet1';
  book.rename(first, 'Overview');
  book.setDefaultSheet('Overview');

  // ── Overview (the mockup) ──
  final sm = book['Overview'];
  final summaryPeriod = '${s.periodFrom} to ${s.periodTo}';
  _title(sm, 'Overview · $summaryPeriod, against ${s.prevLabel} (${s.prevFrom} to ${s.prevTo})');
  _head(sm, ['Figure', 'Value', 'Before', 'Change %']);
  void figure(String label, num now, num before) {
    final c = changePct(now, before);
    sm.appendRow([_t(label), _n(now), _n(before), c == null ? _t('—') : _n(c)]);
  }

  figure('Leads today (against yesterday)', s.leadsToday, s.leadsYesterday);
  figure('Leads', s.leads, s.leadsPrev);
  figure('Conversions (leads of these dates booked)', s.conversions, s.conversionsPrev);
  figure('Conversion rate %', s.conversionPct, s.conversionPctPrev);
  figure('Revenue (₹, bookings made)', s.revenue, s.revenuePrev);
  figure('Revenue today (₹, against yesterday)', s.revToday, s.revYesterday);
  figure('Revenue this week (₹, against the same days last week)', s.revWeek, s.revWeekBefore);
  figure('Revenue this month (₹, against the same days last month)', s.revMonth, s.revMonthBefore);
  final t = s.target;
  if (t != null) {
    sm.appendRow([_t('${t.monthLabel} target (₹)'), _n(t.amount), _t('${t.achievedPct}% sold'), _t('${t.expectedPct}% of the month gone')]);
  }

  _title(sm, 'By ${_bucketName(s.buckets)}');
  _head(sm, ['', 'From', 'To', 'Leads', 'Conversions', 'Conversion %', 'Revenue (₹)']);
  for (final b in s.buckets.where((b) => !b.future)) {
    sm.appendRow([_t(b.label), _t(b.from), _t(b.to), _n(b.leads), _n(b.conversions), _n(b.conversionPct), _n(b.revenue)]);
  }

  _title(sm, 'Lead sources');
  _head(sm, ['Source', 'Leads', '%']);
  for (final x in s.sources) {
    sm.appendRow([_t(x.label), _n(x.count), _n(x.pct)]);
  }

  _title(sm, 'Insights');
  for (final i in s.insights) {
    sm.appendRow([_t(i.text)]);
  }
  sm.setColumnWidth(0, 56);
  for (var c = 1; c < 7; c++) {
    sm.setColumnWidth(c, 16);
  }

  // ── Lead Analytics ──
  final ov = book['Lead Analytics'];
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
  _title(ov, 'Leads by place · $period');
  _head(ov, ['Place', 'Leads']);
  for (final p in o.byPlace) {
    ov.appendRow([_t(p.name), _n(p.count)]);
  }

  _title(ov, 'Funnel · $period');
  _head(ov, ['Stage', 'Leads']);
  for (final st in o.funnel.stages) {
    ov.appendRow([_t(st.label), _n(st.count)]);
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

  _title(ov, 'Leads by source');
  _head(ov, ['Source', 'Leads']);
  for (final x in r.bySource) {
    ov.appendRow([_t(x.name), _n(x.count)]);
  }

  _title(ov, 'Days from lead to event');
  _head(ov, ['Days', 'Leads']);
  for (final b in r.leadTime) {
    ov.appendRow([_t(b.name), _n(b.count)]);
  }
  if (r.undated > 0) ov.appendRow([_t('No event date given'), _n(r.undated)]);

  ov.setColumnWidth(0, 44);
  for (var c = 1; c < 8; c++) {
    ov.setColumnWidth(c, 18);
  }

  // ── Revenue Analytics ──
  final rp = book['Revenue Analytics'];
  _title(rp, 'Sales · $period, against ${o.prevLabel} (${o.prevFrom} to ${o.prevTo})');
  _head(rp, ['', 'Period', 'Before']);
  rp.appendRow([_t('Bookings made'), _n(o.week.bookings), _n(o.lastWeek.bookings)]);
  rp.appendRow([_t('Order value (₹)'), _n(o.week.value), _n(o.lastWeek.value)]);
  rp.appendRow([_t('Advance taken (₹)'), _n(o.week.advance), _n(o.lastWeek.advance)]);

  _title(rp, 'Leads and sales · ${r.from} to ${r.to}');
  _head(rp, ['Leads', 'Booked', 'Lost', 'Sales', 'Order value (₹)', 'Advance (₹)']);
  rp.appendRow([_n(r.leads), _n(r.booked), _n(r.lost), _n(r.sales.bookings), _n(r.sales.value), _n(r.sales.advance)]);

  _title(rp, 'Event days booked by month (this month and the next six)');
  _head(rp, ['Month', 'Event days']);
  for (final m in r.eventDays) {
    rp.appendRow([_t('${m.label} ${m.year}'), _n(m.count)]);
  }

  _title(rp, 'Sales team (leads assigned in the period)');
  _head(rp, ['Salesperson', 'Leads', 'Contacted', 'Qualified', 'Booked', 'Conversion %', 'Median first reply (working min)']);
  for (final m in r.team) {
    rp.appendRow([
      _t(m.name),
      _n(m.leads),
      _n(m.contacted),
      _n(m.qualified),
      _n(m.booked),
      _n(m.conversionPct),
      m.medianReplyMinutes == null ? _t('—') : _n(m.medianReplyMinutes!),
    ]);
  }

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
  f.appendRow([_t('Period'), _t(period)]);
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
