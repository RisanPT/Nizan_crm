import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/booking_intel/data/booking_intel_models.dart';
import 'package:nizan_crm/features/booking_intel/data/intel_calendar_filter.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

/// Booking intelligence — backend /api/booking-intel. The server decides who may do what; refusals come back in its own words through
/// [AppException].
class BookingIntelService {
  BookingIntelService(this._dio);
  final Dio _dio;

  Map<String, dynamic> _body(Response<dynamic> res) => res.data is Map ? (res.data as Map).cast<String, dynamic>() : const {};

  Future<T> _call<T>(String action, Future<Response<dynamic>> Function() call, T Function(Map<String, dynamic>) parse) async {
    try {
      return parse(_body(await call()));
    } catch (e) {
      throw AppException(e, action: action);
    }
  }

  Future<IntelGrid> grid({required String from, required String to}) =>
      _call('load the booking calendar', () => _dio.get('/booking-intel/grid', queryParameters: {'from': from, 'to': to}), IntelGrid.fromJson);

  /// Every package on every day of [from]..[to] — the calendar's bookings, for its filters.
  Future<IntelWorks> works({required String from, required String to}) =>
      _call('load the bookings', () => _dio.get('/booking-intel/works', queryParameters: {'from': from, 'to': to}), IntelWorks.fromJson);

  /// The level of many dates at once: [items] keyed by [dayStatusKey].
  Future<Map<String, DayStatus>> dayStatuses(List<DayStatusQuery> items) => _call(
        'check the dates',
        () => _dio.post('/booking-intel/day-status', data: {
          'items': [
            for (final q in items) {'key': dayStatusKey(q), 'day': q.day, if (q.regionId.isNotEmpty) 'regionId': q.regionId, if (q.districtId.isNotEmpty) 'districtId': q.districtId, if (q.pincode.isNotEmpty) 'pincode': q.pincode},
          ],
        }),
        (j) => {for (final e in j.entries) if (e.value is Map) e.key: DayStatus.fromJson((e.value as Map).cast<String, dynamic>())},
      );

  Future<DeadSlotList> deadSlots({String status = 'active', String kind = '', String regionId = ''}) => _call(
        'load the dead slots',
        () => _dio.get('/booking-intel/dead-slots', queryParameters: {'status': status, if (kind.isNotEmpty) 'kind': kind, if (regionId.isNotEmpty) 'regionId': regionId}),
        DeadSlotList.fromJson,
      );

  Future<void> actOnDeadSlot(String id, String action, {String note = ''}) =>
      _call('save it', () => _dio.post('/booking-intel/dead-slots/$id/action', data: {'action': action, 'note': note}), (_) {});

  /// The same action on many dead slots: → (done, the ones skipped with why).
  Future<({int done, List<String> skipped})> actOnDeadSlots(List<String> ids, String action, {String note = ''}) => _call(
        'save it',
        () => _dio.post('/booking-intel/dead-slots/bulk', data: {'ids': ids, 'action': action, 'note': note}),
        (j) => (
          done: (j['done'] as num?)?.toInt() ?? 0,
          skipped: [for (final x in (j['skipped'] as List? ?? const [])) if (x is Map) '${x['reason'] ?? ''}'],
        ),
      );

  Future<TodayBoard> today() => _call('load today\'s list', () => _dio.get('/booking-intel/today'), TodayBoard.fromJson);

  Future<IntelResults> results({int weeks = 8}) =>
      _call('load the results', () => _dio.get('/booking-intel/results', queryParameters: {'weeks': weeks}), IntelResults.fromJson);

  Future<IntelHealth> health() => _call('check the data', () => _dio.get('/booking-intel/health'), IntelHealth.fromJson);

  Future<void> sweep() => _call('check the slots', () => _dio.post('/booking-intel/sweep'), (_) {});

  Future<OpenDateLeads> openDateLeads({String regionId = '', bool includeFull = false, String from = '', String to = ''}) => _call(
        'load the leads for open dates',
        () => _dio.get('/booking-intel/open-date-leads', queryParameters: {if (regionId.isNotEmpty) 'regionId': regionId, if (includeFull) 'includeFull': '1', if (from.isNotEmpty) 'from': from, if (to.isNotEmpty) 'to': to}),
        OpenDateLeads.fromJson,
      );

  Future<void> markOffered(String leadId, {String channel = '', String deadSlotId = ''}) =>
      _call('save the offer', () => _dio.post('/booking-intel/leads/$leadId/offered', data: {'channel': channel, if (deadSlotId.isNotEmpty) 'deadSlotId': deadSlotId}), (_) {});

  Future<List<String>> setWaitlist(String leadId, String day, {bool on = true}) => _call(
        on ? 'add her to the waitlist' : 'take her off the waitlist',
        () => _dio.post('/booking-intel/leads/$leadId/waitlist', data: {'day': day, 'on': on}),
        (j) => [for (final d in (j['waitlist'] as List? ?? const [])) d.toString()],
      );

  Future<IntelSettings> settings() => _call('load the settings', () => _dio.get('/booking-intel/settings'), IntelSettings.fromJson);
  Future<IntelSettings> saveSettings(Map<String, dynamic> body) => _call('save the settings', () => _dio.put('/booking-intel/settings', data: body), IntelSettings.fromJson);

  /// The auspicious (muhurtham) days — the server answers with a plain list.
  Future<List<AuspiciousDayItem>> auspiciousDays({String from = '', String to = ''}) async {
    try {
      final res = await _dio.get('/booking-intel/auspicious', queryParameters: {if (from.isNotEmpty) 'from': from, if (to.isNotEmpty) 'to': to});
      final list = res.data is List ? res.data as List : const [];
      return [for (final a in list) if (a is Map) AuspiciousDayItem(day: '${a['day'] ?? ''}', name: '${a['name'] ?? ''}', note: '${a['note'] ?? ''}')];
    } catch (e) {
      throw AppException(e, action: 'load the auspicious days');
    }
  }
  Future<void> saveAuspicious(String day, String name) => _call('save the day', () => _dio.post('/booking-intel/auspicious', data: {'day': day, 'name': name}), (_) {});
  Future<void> removeAuspicious(String day) => _call('remove the day', () => _dio.delete('/booking-intel/auspicious/$day'), (_) {});

  Future<List<ShadowRow>> shadow({required String from, required String to}) async {
    try {
      final res = await _dio.get('/booking-intel/shadow', queryParameters: {'from': from, 'to': to});
      final j = _body(res);
      return [
        for (final r in (j['rows'] as List? ?? const []))
          if (r is Map)
            ShadowRow(
              day: '${r['day']}',
              oldPlanned: (r['old']?['planned'] as num?)?.toInt() ?? 0,
              oldBooked: (r['old']?['booked'] as num?)?.toInt() ?? 0,
              oldFree: (r['old']?['free'] as num?)?.toInt() ?? 0,
              newPlanned: (r['new']?['planned'] as num?)?.toInt() ?? 0,
              newBooked: (r['new']?['booked'] as num?)?.toInt() ?? 0,
              newFree: (r['new']?['free'] as num?)?.toInt() ?? 0,
              differs: r['differs'] == true,
            ),
      ];
    } catch (e) {
      throw AppException(e, action: 'compare the slot counts');
    }
  }
}

final bookingIntelServiceProvider = Provider<BookingIntelService>((ref) => BookingIntelService(ref.watch(dioProvider)));

final intelGridProvider = FutureProvider.autoDispose.family<IntelGrid, ({String from, String to})>(
  (ref, r) => ref.watch(bookingIntelServiceProvider).grid(from: r.from, to: r.to),
  retry: (_, _) => null,
);
final intelWorksProvider = FutureProvider.autoDispose.family<IntelWorks, ({String from, String to})>(
  (ref, r) => ref.watch(bookingIntelServiceProvider).works(from: r.from, to: r.to),
  retry: (_, _) => null,
);

final intelTodayProvider = FutureProvider.autoDispose<TodayBoard>((ref) => ref.watch(bookingIntelServiceProvider).today(), retry: (_, _) => null);
final intelResultsProvider = FutureProvider.autoDispose.family<IntelResults, int>((ref, weeks) => ref.watch(bookingIntelServiceProvider).results(weeks: weeks), retry: (_, _) => null);
final intelHealthProvider = FutureProvider.autoDispose<IntelHealth>((ref) => ref.watch(bookingIntelServiceProvider).health(), retry: (_, _) => null);

final deadSlotsProvider = FutureProvider.autoDispose.family<DeadSlotList, ({String status, String kind})>(
  (ref, k) => ref.watch(bookingIntelServiceProvider).deadSlots(status: k.status, kind: k.kind),
  retry: (_, _) => null,
);
final openDateLeadsProvider = FutureProvider.autoDispose.family<OpenDateLeads, ({String regionId, bool includeFull})>(
  (ref, k) => ref.watch(bookingIntelServiceProvider).openDateLeads(regionId: k.regionId, includeFull: k.includeFull),
  retry: (_, _) => null,
);
final intelSettingsProvider = FutureProvider.autoDispose<IntelSettings>((ref) => ref.watch(bookingIntelServiceProvider).settings(), retry: (_, _) => null);
final auspiciousDaysProvider = FutureProvider.autoDispose<List<AuspiciousDayItem>>((ref) => ref.watch(bookingIntelServiceProvider).auspiciousDays(), retry: (_, _) => null);

/// Collects the date chips a screen asks for within a moment and asks the server once (a page of lead cards = one call).
class DayStatusBatcher {
  DayStatusBatcher(this._service);
  final BookingIntelService _service;
  final Map<String, Completer<DayStatus?>> _waiting = {};
  final Map<String, DayStatusQuery> _queries = {};
  final Map<String, ({DateTime at, DayStatus? value})> _cache = {};
  Timer? _timer;

  Future<DayStatus?> get(DayStatusQuery q) {
    final key = dayStatusKey(q);
    final hit = _cache[key];
    if (hit != null && DateTime.now().difference(hit.at).inSeconds < 60) return Future.value(hit.value);
    final c = _waiting.putIfAbsent(key, () {
      _queries[key] = q;
      return Completer<DayStatus?>();
    });
    _timer ??= Timer(const Duration(milliseconds: 40), _flush);
    return c.future;
  }

  void clear() => _cache.clear();

  Future<void> _flush() async {
    _timer = null;
    final waiting = Map.of(_waiting);
    final queries = Map.of(_queries);
    _waiting.clear();
    _queries.clear();
    try {
      final result = await _service.dayStatuses(queries.values.toList());
      for (final e in waiting.entries) {
        final v = result[e.key];
        _cache[e.key] = (at: DateTime.now(), value: v);
        e.value.complete(v);
      }
    } catch (_) {
      // the chip is a hint: no chip rather than an error on every card
      for (final c in waiting.values) {
        c.complete(null);
      }
    }
  }
}

final dayStatusBatcherProvider = Provider<DayStatusBatcher>((ref) => DayStatusBatcher(ref.watch(bookingIntelServiceProvider)));
final dayStatusProvider = FutureProvider.autoDispose.family<DayStatus?, DayStatusQuery>((ref, q) => ref.watch(dayStatusBatcherProvider).get(q));

/// After a change: the calendar, the dead slots, the worklist and the chips read again.
void refreshBookingIntel(WidgetRef ref) {
  ref.read(dayStatusBatcherProvider).clear();
  ref.invalidate(intelGridProvider);
  ref.invalidate(intelWorksProvider);
  ref.invalidate(intelTodayProvider);
  ref.invalidate(intelResultsProvider);
  ref.invalidate(intelHealthProvider);
  ref.invalidate(deadSlotsProvider);
  ref.invalidate(openDateLeadsProvider);
  ref.invalidate(dayStatusProvider);
}
