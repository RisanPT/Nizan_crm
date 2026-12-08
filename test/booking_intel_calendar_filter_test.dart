// Booking Intelligence → Calendar filters, the rules (lib/features/booking_intel/data/intel_calendar_filter.dart): the dates and their
// arrows, the level of one team's day (the server's rule), which bookings a filter keeps, and how bookings are counted.
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/features/booking_intel/data/booking_intel_models.dart';
import 'package:nizan_crm/features/booking_intel/data/intel_calendar_filter.dart';

IntelWork _w(String id, {String booking = '', String day = '2026-12-14', String status = 'confirmed', Map<String, dynamic> more = const {}}) =>
    IntelWork.fromJson({'id': id, 'bookingId': booking.isEmpty ? id : booking, 'day': day, 'status': status, ...more});

void main() {
  group('the dates', () {
    final today = DateTime(2026, 12, 14);

    test('the choices count from today; a whole month stays a month on the arrows, anything else moves by its length', () {
      expect(IntelRange.next30.spanFrom(today), IntelSpan(today, DateTime(2027, 1, 12)));
      expect(IntelRange.thisMonth.spanFrom(today), IntelSpan(DateTime(2026, 12, 1), DateTime(2026, 12, 31)));
      expect(IntelRange.nextMonth.spanFrom(today), IntelSpan(DateTime(2027, 1, 1), DateTime(2027, 1, 31)));
      expect(IntelRange.custom.spanFrom(today), isNull);
      final jan = IntelSpan(DateTime(2027, 1, 1), DateTime(2027, 1, 31));
      expect(jan.shifted(1), IntelSpan(DateTime(2027, 2, 1), DateTime(2027, 2, 28)), reason: 'February is a whole month too');
      expect(jan.shifted(-1), IntelSpan(DateTime(2026, 12, 1), DateTime(2026, 12, 31)));
      final next30 = IntelRange.next30.spanFrom(today)!;
      expect(next30.shifted(1), IntelSpan(DateTime(2027, 1, 13), DateTime(2027, 2, 11)));
      expect(next30.previous, IntelSpan(DateTime(2026, 11, 14), DateTime(2026, 12, 13)));
      expect(next30.days, 30);
    });

    test('which choice the dates are; picked dates are capped at 120 days; a day in the span by its ISO date', () {
      expect(rangeOfSpan(IntelRange.next60.spanFrom(today)!, today), IntelRange.next60);
      expect(rangeOfSpan(IntelRange.next30.spanFrom(today)!.shifted(1), today), IntelRange.custom);
      expect(IntelSpan(today, DateTime(2027, 12, 31)).capped.days, kIntelMaxDays);
      final s = IntelSpan(today, DateTime(2026, 12, 20));
      expect([s.contains('2026-12-13'), s.contains('2026-12-14'), s.contains('2026-12-20'), s.contains('2026-12-21')], [false, true, true, false]);
    });
  });

  test('a day\'s level: the same rule as the server, and the saved thresholds', () {
    const r = IntelLevelRule();
    expect(r.levelOf(9, 2), DayLevel.quiet);
    expect(r.levelOf(10, 5), DayLevel.open);
    expect(r.levelOf(10, 6), DayLevel.filling);
    expect(r.levelOf(9, 8), DayLevel.lastSlots);
    expect(r.levelOf(6, 4), DayLevel.lastSlots);
    expect(r.levelOf(3, 3), DayLevel.full);
    expect(r.levelOf(3, 4), DayLevel.overflow);
    expect(r.levelOf(0, 0), DayLevel.closed);
    expect(r.levelOf(3, 0), DayLevel.quiet);
    final strict = IntelLevelRule.of(const IntelSettings(values: {'quietShare': 0.9, 'lastSlotsMax': 1}));
    expect(strict.levelOf(10, 2), DayLevel.open, reason: '80% free is not quiet at 90%');
    expect(strict.quietShare, 0.9);
  });

  group('availability under the filters', () {
    final day = IntelDay.fromJson({
      'day': '2026-12-14',
      'all': {'total': {'planned': 9, 'booked': 6, 'free': 3}, 'level': 'filling'},
      'regions': [
        {'regionId': 'r1', 'regionName': 'Kerala North', 'total': {'planned': 6, 'booked': 5, 'free': 1}, 'level': 'last_slots'},
      ],
      'teams': [
        {'id': 't1', 'name': 'Team Irfana', 'morning': {'of': 2, 'used': 1, 'free': 1}, 'evening': {'of': 1, 'used': 0, 'free': 1}},
      ],
    });
    final works = IntelWorks.fromJson({
      'teams': [
        {'id': 't1', 'name': 'Team Irfana', 'people': [{'id': 'a1', 'name': 'Irfana'}, {'id': 'a3', 'name': 'Asha'}]},
      ],
      'districts': [{'id': 'd1', 'name': 'Kozhikode', 'regionId': 'r1'}],
    });

    test('all regions, one region, a district\'s region, a team, a person\'s team; a team not on the grid is closed', () {
      expect(intelAvailability(day, const IntelCalendarFilter(), works).total.free, 3);
      expect(intelAvailability(day, const IntelCalendarFilter(region: 'r1'), works).level, DayLevel.lastSlots);
      expect(intelAvailability(day, const IntelCalendarFilter(districtId: 'd1'), works).regionName, 'Kerala North');
      final team = intelAvailability(day, const IntelCalendarFilter(teamId: 't1'), works);
      expect([team.total.planned, team.total.free, team.level], [3, 2, DayLevel.quiet]);
      expect(intelAvailability(day, const IntelCalendarFilter(personId: 'a3'), works).regionName, 'Team Irfana');
      expect(intelAvailability(day, const IntelCalendarFilter(teamId: 'gone'), works).level, DayLevel.closed);
    });

    test('day filters: the level and auspicious days', () {
      final row = intelAvailability(day, const IntelCalendarFilter(), works);
      expect(intelDayMatches(day, row, const IntelCalendarFilter(levels: {DayLevel.filling})), isTrue);
      expect(intelDayMatches(day, row, const IntelCalendarFilter(levels: {DayLevel.quiet})), isFalse);
      expect(intelDayMatches(day, row, const IntelCalendarFilter(auspiciousOnly: true)), isFalse);
    });
  });

  test('which bookings a filter keeps', () {
    final meera = _w('w1', more: {'client': 'Meera', 'bookingNumber': 'BK-7', 'eventType': 'Bridal Makeup', 'half': 'morning', 'regionId': 'r1', 'districtId': 'd1', 'teamId': 't1', 'artistIds': ['a1'], 'artists': ['Irfana'], 'amount': 50000, 'advance': 10000, 'advanceVerified': true, 'owed': 40000, 'salesPersonId': 's1', 'culture': 'Muslim'});
    final ayesha = _w('w2', status: 'pending', more: {'client': 'Ayesha', 'eventType': 'Party', 'half': 'evening', 'unassigned': true, 'influencer': true, 'website': true, 'amount': 8000, 'advance': 1000});
    final kala = _w('w3', status: 'cancelled', more: {'client': 'Kala', 'eventType': 'bridal  makeup', 'regionId': 'r1', 'repeat': true, 'amount': 30000});
    List<String> keep(IntelCalendarFilter f) => [for (final w in [meera, ayesha, kala]) if (intelWorkMatches(w, f)) w.id];

    expect(keep(const IntelCalendarFilter()), ['w1', 'w2', 'w3']);
    expect(keep(const IntelCalendarFilter(search: 'irfana bridal')), ['w1'], reason: 'every word: the artist and the event type');
    expect(keep(const IntelCalendarFilter(search: 'bk-7')), ['w1']);
    expect(keep(const IntelCalendarFilter(region: 'r1')), ['w1', 'w3']);
    expect(keep(const IntelCalendarFilter(region: kUnknownRegion)), ['w2'], reason: 'no region');
    expect(keep(const IntelCalendarFilter(districtId: 'd1')), ['w1']);
    expect(keep(const IntelCalendarFilter(teamId: 't1')), ['w1']);
    expect(keep(const IntelCalendarFilter(personId: 'a1')), ['w1']);
    expect(keep(const IntelCalendarFilter(eventTypes: {'bridal makeup'})), ['w1', 'w3'], reason: 'the same event type however it was typed');
    expect(keep(const IntelCalendarFilter(statuses: {'pending', 'cancelled'})), ['w2', 'w3']);
    expect(keep(const IntelCalendarFilter(clientTypes: {IntelClientType.regular})), ['w1']);
    expect(keep(const IntelCalendarFilter(clientTypes: {IntelClientType.repeat, IntelClientType.website})), ['w2', 'w3']);
    expect(keep(const IntelCalendarFilter(halves: {'evening'})), ['w2']);
    expect(keep(const IntelCalendarFilter(staffing: IntelStaffing.noArtist)), ['w2']);
    expect(keep(const IntelCalendarFilter(staffing: IntelStaffing.assigned)), ['w1', 'w3']);
    expect(keep(const IntelCalendarFilter(payment: IntelPayment.advanceNotVerified)), ['w2']);
    expect(keep(const IntelCalendarFilter(payment: IntelPayment.balanceDue)), ['w1']);
    expect(keep(const IntelCalendarFilter(payment: IntelPayment.paidInFull)), ['w2', 'w3']);
    expect(keep(const IntelCalendarFilter(salesPersonId: 's1')), ['w1']);
    expect(keep(const IntelCalendarFilter(cultures: {'muslim'})), ['w1']);
    expect(keep(const IntelCalendarFilter(amountMin: 10000, amountMax: 40000)), ['w3']);
  });

  test('counting: a booking once (mixed packages → confirmed first); the menus list what was booked, most first', () {
    final works = [
      _w('a', booking: 'b1', status: 'pending', more: {'eventType': 'Reception', 'culture': 'Hindu'}),
      _w('b', booking: 'b1', status: 'confirmed', more: {'eventType': 'Bridal', 'culture': 'Hindu'}),
      _w('c', booking: 'b2', status: 'cancelled', more: {'eventType': 'bridal'}),
      _w('d', booking: 'b3', status: 'postponed', more: {'eventType': 'Bridal '}),
    ];
    final c = intelCount(works);
    expect([c.total, c.of('confirmed'), c.of('pending'), c.of('cancelled'), c.of('postponed')], [3, 1, 0, 1, 1]);
    expect(intelEventTypeOptions(works), [('bridal', 'Bridal', 3), ('reception', 'Reception', 1)]);
    expect(intelCultureOptions(works), [('hindu', 'Hindu', 1)], reason: 'a booking\'s culture counts once');
  });

  test('copyWith clears what it is given null for; the advanced count; Reset-able', () {
    const f = IntelCalendarFilter(amountMin: 5, halves: {'morning'}, auspiciousOnly: true);
    expect(f.copyWith(amountMin: null).amountMin, isNull);
    expect(f.copyWith(search: 'x').amountMin, 5);
    expect(f.advancedCount, 3);
    expect(f.isClear, isFalse);
    expect(const IntelCalendarFilter().isClear, isTrue);
    expect(const IntelCalendarFilter(personId: 'a1').artistOn, isTrue);
  });
}
