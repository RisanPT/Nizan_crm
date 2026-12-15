// An artist's "My works" list (GET /api/bookings/my-works, 2026-12-07): one row per DAY the artist works, so a three-day wedding is
// three rows ("Day 2 of 3"). Upcoming = today (IST) on, soonest first by start time; Completed = the month's days that are over or
// marked completed, newest first. A day that is over but never marked completed is in Completed with [MyWorkRow.autoDone] — the
// booking itself is not changed.
import 'package:nizan_crm/features/bookings/data/booking.dart';

int _int(Object? v) => (v as num?)?.toInt() ?? 0;
String _str(Object? v) => v == null ? '' : '$v';

/// 'HH:MM' (24 h) → '6:00 AM'; '' stays ''.
String hhmmLabel(String hhmm) {
  final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(hhmm.trim());
  if (m == null) return '';
  final h = int.parse(m.group(1)!);
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '$h12:${m.group(2)} ${h >= 12 ? 'PM' : 'AM'}';
}

/// 'YYYY-MM-DD' → that calendar day (no time zone games: the server already gave the IST day).
DateTime? workDayOf(String day) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(day);
  if (m == null) return null;
  return DateTime(int.parse(m.group(1)!), int.parse(m.group(2)!), int.parse(m.group(3)!));
}

/// Today's calendar day as 'YYYY-MM-DD' on this device (the fallback when the server did not say).
String dayKeyOf(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// The clock "Next work" is read against (tests set it).
DateTime Function() myWorksClock = DateTime.now;

/// The first of [rows] (Upcoming, in order) not yet started at [now]: a later day, or [today] with no time or a start still ahead.
/// Today's works that have begun stay in the list but are no longer "next" (Home and My Works agree).
MyWorkRow? nextNotStarted(List<MyWorkRow> rows, String today, DateTime now) {
  final hm = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
  for (final r in rows) {
    final c = r.day.compareTo(today);
    if (c > 0 || (c == 0 && (r.start.isEmpty || r.start.compareTo(hm) >= 0))) return r;
  }
  return null;
}

/// One day of one work.
class MyWorkRow {
  final Booking booking;

  /// The IST day, 'YYYY-MM-DD'.
  final String day;

  /// Which of the artist's days of this work it is ("Day [dayIndex] of [dayCount]").
  final int dayIndex;
  final int dayCount;

  /// That day's hours, 'HH:MM' ('' = not set / not fixed yet).
  final String start;
  final String end;

  /// The day is over but the work was never marked completed (the timer was not finished).
  final bool autoDone;

  const MyWorkRow({
    required this.booking,
    required this.day,
    this.dayIndex = 1,
    this.dayCount = 1,
    this.start = '',
    this.end = '',
    this.autoDone = false,
  });

  bool get isMultiDay => dayCount > 1;

  /// A key unique to this row (a booking has one row per day).
  String get key => '${booking.id}|$day';

  /// '6:00 AM – 10:00 AM', '6:00 AM', or '' when no time is set.
  String get timeRange {
    final s = hhmmLabel(start);
    final e = hhmmLabel(end);
    if (s.isEmpty) return '';
    return e.isEmpty || e == s ? s : '$s – $e';
  }

  factory MyWorkRow.fromJson(Map<String, dynamic> j) => MyWorkRow(
        booking: Booking.fromJson((j['booking'] as Map?)?.cast<String, dynamic>() ?? const {}),
        day: _str(j['day']),
        dayIndex: _int(j['dayIndex']) < 1 ? 1 : _int(j['dayIndex']),
        dayCount: _int(j['dayCount']) < 1 ? 1 : _int(j['dayCount']),
        start: _str(j['start']),
        end: _str(j['end']),
        autoDone: j['autoDone'] == true,
      );
}

/// The figures above the list.
class MyWorksSummary {
  /// Upcoming: the first work's day + start ('' when there is none).
  final String nextDay;
  final String nextStart;
  final int today;
  final int tomorrow;
  final int thisWeek;
  final int thisMonth;
  final int total;

  /// Completed: days done (of them, [autoDone] were never marked completed).
  final int done;
  final int autoDone;

  /// What the clients pay for these works (each booking once) — not the artist's pay.
  final double bookingValue;

  const MyWorksSummary({
    this.nextDay = '',
    this.nextStart = '',
    this.today = 0,
    this.tomorrow = 0,
    this.thisWeek = 0,
    this.thisMonth = 0,
    this.total = 0,
    this.done = 0,
    this.autoDone = 0,
    this.bookingValue = 0,
  });

  factory MyWorksSummary.fromJson(Map<String, dynamic> j) {
    final next = (j['next'] as Map?)?.cast<String, dynamic>();
    return MyWorksSummary(
      nextDay: _str(next?['day']),
      nextStart: _str(next?['start']),
      today: _int(j['today']),
      tomorrow: _int(j['tomorrow']),
      thisWeek: _int(j['thisWeek']),
      thisMonth: _int(j['thisMonth']),
      total: _int(j['total']),
      done: _int(j['done']),
      autoDone: _int(j['autoDone']),
      bookingValue: (j['bookingValue'] as num?)?.toDouble() ?? 0,
    );
  }
}

/// One page of the list.
class MyWorksPage {
  final List<MyWorkRow> items;
  final int page;
  final int limit;
  final int totalItems;
  final int totalPages;

  /// The server's IST day, 'YYYY-MM-DD' — "Today" / "Tomorrow" are counted from it, not from the phone's clock.
  final String today;
  final MyWorksSummary summary;

  const MyWorksPage({
    this.items = const [],
    this.page = 1,
    this.limit = 30,
    this.totalItems = 0,
    this.totalPages = 1,
    this.today = '',
    this.summary = const MyWorksSummary(),
  });

  bool get hasMore => items.length < totalItems;

  factory MyWorksPage.fromJson(Map<String, dynamic> j) => MyWorksPage(
        items: ((j['items'] as List?) ?? const []).whereType<Map>().map((e) => MyWorkRow.fromJson(e.cast<String, dynamic>())).toList(),
        page: _int(j['page']) < 1 ? 1 : _int(j['page']),
        limit: _int(j['limit']) < 1 ? 30 : _int(j['limit']),
        totalItems: _int(j['totalItems']),
        totalPages: _int(j['totalPages']) < 1 ? 1 : _int(j['totalPages']),
        today: _str(j['today']),
        summary: MyWorksSummary.fromJson((j['summary'] as Map?)?.cast<String, dynamic>() ?? const {}),
      );
}

/// What to ask for. [view] is 'upcoming' or 'completed'; [month] ('YYYY-MM') scopes Completed.
class MyWorksQuery {
  final String view;
  final String month;
  final int limit;

  const MyWorksQuery({this.view = 'upcoming', this.month = '', this.limit = 30});

  bool get isCompleted => view == 'completed';

  @override
  bool operator ==(Object other) => other is MyWorksQuery && other.view == view && other.month == month && other.limit == limit;

  @override
  int get hashCode => Object.hash(view, month, limit);
}
