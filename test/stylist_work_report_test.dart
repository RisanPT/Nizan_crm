import 'package:excel/excel.dart' as xl;
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/features/consultations/data/consultation.dart';
import 'package:nizan_crm/features/consultations/utils/stylist_work_report.dart';

Consultation call(String stylist, DateTime at, String status,
        {String client = 'c1', int mins = 45, int reschedules = 0}) =>
    Consultation(
      id: '$stylist-$at',
      stylistName: stylist,
      scheduledAt: at,
      endsAt: at.add(Duration(minutes: mins)),
      durationMins: mins,
      status: status,
      rescheduleCount: reschedules,
      client: ConsultationClientRef(id: client, name: 'Client $client', company: 'Team N'),
      callNumber: 1,
    );

void main() {
  group('stylistReportRange', () {
    final wed = DateTime(2026, 12, 9, 15);
    test('daily is the day itself', () {
      final r = stylistReportRange(StylistReportPeriod.daily, wed);
      expect(r.fromIso, '2026-12-09');
      expect(r.toIso, '2026-12-09');
    });
    test('weekly is Monday to Sunday', () {
      final r = stylistReportRange(StylistReportPeriod.weekly, wed);
      expect(r.fromIso, '2026-12-07');
      expect(r.toIso, '2026-12-13');
    });
    test('monthly is the whole month', () {
      final r = stylistReportRange(StylistReportPeriod.monthly, wed);
      expect(r.fromIso, '2026-12-01');
      expect(r.toIso, '2026-12-31');
    });
  });

  group('StylistWorkReport', () {
    final now = DateTime(2026, 12, 10, 12);
    final range = stylistReportRange(StylistReportPeriod.weekly, now);
    final calls = [
      call('Anu', DateTime(2026, 12, 8, 10), 'Completed', client: 'a', mins: 60, reschedules: 1),
      call('Anu', DateTime(2026, 12, 8, 14), 'No-show', client: 'b'),
      call('Anu', DateTime(2026, 12, 9, 10), 'Scheduled', client: 'a'), // ended, no outcome
      call('Anu', DateTime(2026, 12, 12, 10), 'Scheduled', client: 'c'), // upcoming
      call('Bina', DateTime(2026, 12, 9, 11), 'Completed', client: 'd', mins: 30),
      call('Bina', DateTime(2026, 12, 9, 12), 'Cancelled', client: 'e'),
      call('Bina', DateTime(2026, 11, 30, 12), 'Completed', client: 'f'), // outside the week
    ];
    final r = StylistWorkReport.build(
        calls: calls, range: range, period: StylistReportPeriod.weekly, scopeLabel: 'All stylists', now: now);

    test('keeps only calls in the period, by time', () {
      expect(r.calls.length, 6);
      expect(r.calls.first.scheduledAt, DateTime(2026, 12, 8, 10));
    });

    test('counts per stylist', () {
      final anu = r.perStylist.firstWhere((s) => s.stylistName == 'Anu');
      expect(anu.total, 4);
      expect(anu.completed, 1);
      expect(anu.noShow, 1);
      expect(anu.notRecorded, 1);
      expect(anu.upcoming, 1);
      expect(anu.clients, 3); // a, b, c
      expect(anu.completedHours, 1.0);
      expect(anu.rescheduled, 1);

      final bina = r.perStylist.firstWhere((s) => s.stylistName == 'Bina');
      expect(bina.cancelled, 1);
      expect(bina.clients, 1); // the cancelled client does not count
      expect(r.totals.total, 6);
      expect(r.totals.completed, 2);
    });

    test('call rows say the status in words', () {
      final statuses = [for (var i = 0; i < r.calls.length; i++) r.callRow(i, r.calls[i]).last];
      expect(statuses, containsAll(['Completed', 'No-show', 'Not recorded', 'Upcoming', 'Cancelled']));
    });

    test('Excel has a Summary and a Calls sheet', () {
      final book = xl.Excel.decodeBytes(buildStylistReportExcel(r));
      expect(book.tables.keys, containsAll(['Summary', 'Calls']));
      expect(book.tables['Calls']!.maxRows, 7); // header + 6 calls
    });

    test('PDF builds', () async {
      final bytes = await buildStylistReportPdf(r);
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });

    test('an empty period still builds both files', () async {
      final empty = StylistWorkReport.build(
          calls: const [], range: range, period: StylistReportPeriod.weekly, scopeLabel: 'Your calls', now: now);
      expect(buildStylistReportExcel(empty), isNotEmpty);
      expect(await buildStylistReportPdf(empty), isNotEmpty);
    });
  });
}
