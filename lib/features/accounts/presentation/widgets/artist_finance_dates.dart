import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/features/accounts/data/artist_collection.dart';
import 'package:nizan_crm/features/accounts/data/artist_expense.dart';
import 'package:nizan_crm/features/accounts/presentation/widgets/artist_finance_list_kit.dart';

// THE TWO DATES OF AN ARTIST FINANCE ENTRY (the Collections and Expenses tables, first two columns):
//   Work date   the day(s) of the work the money is for: the booking's event, the trial's day, a model shoot's day, or the work a
//               meal was placed under by its time. "—" when it is under no work. When the day the artist gave (the day she was paid,
//               or spent it) is not one of the work's days, that day is said under it.
//   Entry date  when the artist entered it in the app, with the time.

/// The work's first day, and its last for a work of several days (null for one day).
typedef AfWorkDays = ({DateTime start, DateTime? end});

DateTime _day(DateTime d) {
  final l = d.toLocal();
  return DateTime(l.year, l.month, l.day);
}

AfWorkDays? _days(DateTime? start, DateTime? end) {
  if (start == null) return null;
  final s = _day(start);
  final e = end == null ? null : _day(end);
  return (start: s, end: e == null || !e.isAfter(s) ? null : e);
}

/// The work a collection is for: its booking's event days, else its trial's day; null for a direct client.
AfWorkDays? collectionWorkDays(ArtistCollection c) =>
    _days(c.booking?.serviceStart, c.booking?.serviceEnd) ??
    _days(c.trial?.trialDate, null);

/// The work a bill is for: its booking's event days (or a model shoot's day), else the work it was placed
/// under by the time of the meal; null when it is under no work.
AfWorkDays? expenseWorkDays(ArtistExpense e) {
  final own = _days(e.eventStart, e.eventEnd);
  if (own != null) return own;
  final shares = e.allocation?.shares ?? const <AllocationShare>[];
  return shares.isEmpty
      ? null
      : _days(shares.first.serviceStart, shares.first.serviceEnd);
}

/// "20 Dec 2026", or for several days "18–20 Dec 2026", "30 Nov – 2 Dec 2026", "30 Dec 26 – 2 Jan 27".
String afWorkDaysText(AfWorkDays w) {
  final s = w.start;
  final e = w.end;
  if (e == null) return afDay(s);
  if (s.year == e.year && s.month == e.month) {
    return '${s.day}–${DateFormat('d MMM yyyy').format(e)}';
  }
  if (s.year == e.year) {
    return '${DateFormat('d MMM').format(s)} – ${DateFormat('d MMM yyyy').format(e)}';
  }
  return '${DateFormat('d MMM yy').format(s)} – ${DateFormat('d MMM yy').format(e)}';
}

bool _within(AfWorkDays w, DateTime d) {
  final x = _day(d);
  return !x.isBefore(w.start) && !x.isAfter(w.end ?? w.start);
}

/// The Work date cell: the work's day(s); under it the day the artist gave ([ownLabel] "Paid" / "Spent")
/// when that is not one of them — or, with no work, instead of it.
class AfWorkDateCell extends StatelessWidget {
  final AfWorkDays? work;
  final DateTime own;
  final String ownLabel;
  const AfWorkDateCell({
    super.key,
    required this.work,
    required this.own,
    required this.ownLabel,
  });

  @override
  Widget build(BuildContext context) {
    final w = work;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AfCellText(w == null ? '—' : afWorkDaysText(w), muted: w == null),
        if (w == null || !_within(w, own))
          AfCellText('$ownLabel ${afDay(own.toLocal())}', muted: true),
      ],
    );
  }
}

/// The Entry date cell: the day it was entered, and the time under it.
class AfEntryDateCell extends StatelessWidget {
  final DateTime at;
  const AfEntryDateCell({super.key, required this.at});

  @override
  Widget build(BuildContext context) {
    final l = at.toLocal();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AfCellText(afDay(l)),
        AfCellText(DateFormat('h:mm a').format(l), muted: true),
      ],
    );
  }
}

/// The two dates in one line, for the narrow (card) layout: "Work 20 Dec 2026 · Entered 21 Dec 2026, 4:12 PM".
String afDatesLine(
  AfWorkDays? work,
  DateTime own,
  String ownLabel,
  DateTime enteredAt,
) {
  final l = enteredAt.toLocal();
  final first = work == null
      ? '$ownLabel ${afDay(own.toLocal())}'
      : 'Work ${afWorkDaysText(work)}';
  return '$first · Entered ${afDay(l)}, ${DateFormat('h:mm a').format(l)}';
}
