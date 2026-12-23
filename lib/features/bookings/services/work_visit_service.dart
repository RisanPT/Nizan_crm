import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

/// The day-of work flow (server: /api/work-visits): Start Trip → client's arrival code → timer → Complete (how the balance was
/// paid) → client's instant review → completion code → done. Bypass with a reason at either code (the managers are told).
final workVisitServiceProvider = Provider<WorkVisitService>((ref) => WorkVisitService(ref.watch(dioProvider)));

DateTime? _date(Object? v) => v == null ? null : DateTime.tryParse(v.toString())?.toLocal();
int? _int(Object? v) => v is num ? v.toInt() : null;

class VisitSend {
  final String via; // email | whatsapp
  final bool ok;
  final String error;
  final DateTime? at;
  const VisitSend({required this.via, required this.ok, this.error = '', this.at});
  factory VisitSend.fromJson(Map<String, dynamic> j) =>
      VisitSend(via: '${j['via'] ?? ''}', ok: j['ok'] == true, error: '${j['error'] ?? ''}', at: _date(j['at']));
}

class VisitBypass {
  final String reason;
  final String label;
  final String note;
  const VisitBypass({required this.reason, required this.label, this.note = ''});
  static VisitBypass? fromJson(Object? j) => j is Map<String, dynamic>
      ? VisitBypass(reason: '${j['reason'] ?? ''}', label: '${j['label'] ?? ''}', note: '${j['note'] ?? ''}')
      : null;
}

class VisitReview {
  final int artistRating;
  final int makeupRating;
  final String note;
  const VisitReview({required this.artistRating, required this.makeupRating, this.note = ''});
  static VisitReview? fromJson(Object? j) => j is Map<String, dynamic>
      ? VisitReview(artistRating: _int(j['artistRating']) ?? 0, makeupRating: _int(j['makeupRating']) ?? 0, note: '${j['note'] ?? ''}')
      : null;
}

/// One lead's work day. [stage]: not_started | on_the_way | working | review_pending | done.
class WorkVisit {
  final String id;
  final String stage;
  final String leadId;
  final String leadName;
  final List<String> packages;
  final bool noCodes;
  final DateTime? tripStartedAt;
  final bool startedAtVenue;
  final DateTime? arrivedAt;
  final VisitBypass? arrivalBypass;
  final List<VisitSend> arrivalSent;
  final bool arrivalLocked;
  final DateTime? completeRequestedAt;
  final String paymentLabel;
  final List<VisitSend> reviewSent;
  final VisitReview? review;
  final bool completionLocked;
  final DateTime? closedAt;
  final VisitBypass? completionBypass;
  final int whatsAppWaitSeconds;
  final int? workMs;

  const WorkVisit({
    required this.id,
    required this.stage,
    required this.leadId,
    required this.leadName,
    this.packages = const [],
    this.noCodes = false,
    this.tripStartedAt,
    this.startedAtVenue = false,
    this.arrivedAt,
    this.arrivalBypass,
    this.arrivalSent = const [],
    this.arrivalLocked = false,
    this.completeRequestedAt,
    this.paymentLabel = '',
    this.reviewSent = const [],
    this.review,
    this.completionLocked = false,
    this.closedAt,
    this.completionBypass,
    this.whatsAppWaitSeconds = 0,
    this.workMs,
  });

  factory WorkVisit.fromJson(Map<String, dynamic> j) {
    List<VisitSend> sends(Object? v) =>
        (v is List ? v : const []).whereType<Map<String, dynamic>>().map(VisitSend.fromJson).toList();
    return WorkVisit(
      id: '${j['id'] ?? ''}',
      stage: '${j['stage'] ?? 'not_started'}',
      leadId: '${j['leadId'] ?? ''}',
      leadName: '${j['leadName'] ?? ''}',
      packages: (j['packages'] is List ? j['packages'] as List : const []).map((e) => '$e').toList(),
      noCodes: j['noCodes'] == true,
      tripStartedAt: _date(j['tripStartedAt']),
      startedAtVenue: j['startedAtVenue'] == true,
      arrivedAt: _date(j['arrivedAt']),
      arrivalBypass: VisitBypass.fromJson(j['arrivalBypass']),
      arrivalSent: sends(j['arrivalSent']),
      arrivalLocked: j['arrivalLocked'] == true,
      completeRequestedAt: _date(j['completeRequestedAt']),
      paymentLabel: '${j['paymentLabel'] ?? ''}',
      reviewSent: sends(j['reviewSent']),
      review: VisitReview.fromJson(j['review']),
      completionLocked: j['completionLocked'] == true,
      closedAt: _date(j['closedAt']),
      completionBypass: VisitBypass.fromJson(j['completionBypass']),
      whatsAppWaitSeconds: _int(j['whatsAppWaitSeconds']) ?? 0,
      workMs: _int(j['workMs']),
    );
  }
}

class ChoiceOption {
  final String key;
  final String label;
  const ChoiceOption(this.key, this.label);
}

/// The work day as the server sees it, with every lead's visit.
class WorkDayState {
  final String day;
  final DateTime serverNow;
  final bool noCodes;
  final bool hasEmail;
  final String mine; // my employee id when I'm a lead of this day, else ''
  final List<WorkVisit> leads;
  final bool completeBooking; // the booking's last day and every lead done → mark the booking completed
  final List<ChoiceOption> bypassReasons;
  final List<ChoiceOption> paymentModes;
  final String notice;

  /// Server clock minus this phone's clock, so the timer is right even when the phone's time is off.
  final Duration clockOffset;

  const WorkDayState({
    required this.day,
    required this.serverNow,
    required this.noCodes,
    required this.hasEmail,
    required this.mine,
    required this.leads,
    required this.completeBooking,
    required this.bypassReasons,
    required this.paymentModes,
    required this.notice,
    required this.clockOffset,
  });

  WorkVisit? get myVisit {
    for (final v in leads) {
      if (mine.isNotEmpty && v.leadId == mine) return v;
    }
    return null;
  }

  factory WorkDayState.fromJson(Map<String, dynamic> j) {
    List<ChoiceOption> opts(Object? v) => (v is List ? v : const [])
        .whereType<Map<String, dynamic>>()
        .map((m) => ChoiceOption('${m['key']}', '${m['label']}'))
        .toList();
    final serverNow = _date(j['serverNow']) ?? DateTime.now();
    return WorkDayState(
      day: '${j['day'] ?? ''}',
      serverNow: serverNow,
      noCodes: j['noCodes'] == true,
      hasEmail: j['hasEmail'] == true,
      mine: '${j['mine'] ?? ''}',
      leads: (j['leads'] is List ? j['leads'] as List : const [])
          .whereType<Map<String, dynamic>>()
          .map(WorkVisit.fromJson)
          .toList(),
      completeBooking: j['completeBooking'] == true,
      bypassReasons: opts(j['bypassReasons']),
      paymentModes: opts(j['paymentModes']),
      notice: '${j['notice'] ?? ''}',
      clockOffset: serverNow.difference(DateTime.now()),
    );
  }
}

/// A refused step (wrong code, cooldown …): the server's message, plus the fresh state when it sent one.
class WorkVisitRefused implements Exception {
  final String message;
  final WorkDayState? state;
  const WorkVisitRefused(this.message, [this.state]);
  @override
  String toString() => message;
}

class WorkVisitService {
  final Dio _dio;
  WorkVisitService(this._dio);

  Future<WorkDayState> _call(Future<Response<dynamic>> Function() send, String action) async {
    try {
      final r = await send();
      return WorkDayState.fromJson(r.data as Map<String, dynamic>);
    } on DioException catch (e) {
      final data = e.response?.data;
      final code = e.response?.statusCode ?? 0;
      if (data is Map<String, dynamic> && code >= 400 && code < 500 && data['message'] != null) {
        throw WorkVisitRefused('${data['message']}', data['leads'] is List ? WorkDayState.fromJson(data) : null);
      }
      throw AppException(e, action: action);
    } catch (e) {
      throw AppException(e, action: action);
    }
  }

  Future<WorkDayState> getDay(String bookingId, String day) =>
      _call(() => _dio.get('/work-visits/booking/$bookingId', queryParameters: {'day': day}), 'load the work day');

  Future<WorkDayState> startTrip(String bookingId, String day, {bool atVenue = false}) => _call(
      () => _dio.post('/work-visits/start', data: {'bookingId': bookingId, 'day': day, if (atVenue) 'atVenue': true}),
      'start the trip');

  Future<WorkDayState> sendArrivalWhatsApp(String id) =>
      _call(() => _dio.post('/work-visits/$id/arrival-whatsapp'), 'send the code on WhatsApp');

  Future<WorkDayState> verifyArrival(String id, String otp) =>
      _call(() => _dio.post('/work-visits/$id/arrival', data: {'otp': otp}), 'check the code');

  Future<WorkDayState> bypass(String id, {required String stage, required String reason, String note = ''}) => _call(
      () => _dio.post('/work-visits/$id/bypass', data: {'stage': stage, 'reason': reason, 'note': note}), 'bypass the code');

  Future<WorkDayState> complete(String id, String paymentMode) =>
      _call(() => _dio.post('/work-visits/$id/complete', data: {'paymentMode': paymentMode}), 'complete the work');

  Future<WorkDayState> sendReviewWhatsApp(String id) =>
      _call(() => _dio.post('/work-visits/$id/review-whatsapp'), 'send the review link on WhatsApp');

  Future<WorkDayState> close(String id, String otp) =>
      _call(() => _dio.post('/work-visits/$id/close', data: {'otp': otp}), 'close the work');

  /// The work-time report (GET /work-visits/report). An artist gets her own; admin / manager / Artist Head everyone, or one
  /// artist with [employeeId]. Days are 'YYYY-MM-DD'.
  Future<WorkTimeReport> getReport({required String from, required String to, String employeeId = ''}) async {
    try {
      final r = await _dio.get('/work-visits/report', queryParameters: {
        'from': from,
        'to': to,
        if (employeeId.isNotEmpty) 'employeeId': employeeId,
      });
      return WorkTimeReport.fromJson(r.data as Map<String, dynamic>);
    } catch (e) {
      throw AppException(e, action: 'load the work-time report');
    }
  }
}

String _s(Object? v) => v == null ? '' : '$v';
double? _dbl(Object? v) => v is num ? v.toDouble() : null;
List<Map<String, dynamic>> _maps(Object? v) => (v is List ? v : const []).whereType<Map<String, dynamic>>().toList();

/// Totals of a set of works (one artist, or everyone). Times in ms; null = no data.
class WorkTimeTotals {
  final String employeeId;
  final String name;
  final int works, closed, notClosed, longWorks, arrivalBypasses, completionBypasses, reviews, lowRatings;
  final int? avgWorkMs, avgTravelMs, avgClosingMs, vsTeamPct;
  final double? avgArtistRating, avgMakeupRating;

  const WorkTimeTotals({
    this.employeeId = '',
    this.name = '',
    this.works = 0,
    this.closed = 0,
    this.notClosed = 0,
    this.longWorks = 0,
    this.arrivalBypasses = 0,
    this.completionBypasses = 0,
    this.reviews = 0,
    this.lowRatings = 0,
    this.avgWorkMs,
    this.avgTravelMs,
    this.avgClosingMs,
    this.vsTeamPct,
    this.avgArtistRating,
    this.avgMakeupRating,
  });

  factory WorkTimeTotals.fromJson(Map<String, dynamic> j) => WorkTimeTotals(
        employeeId: _s(j['employeeId']),
        name: _s(j['name']),
        works: _int(j['works']) ?? 0,
        closed: _int(j['closed']) ?? 0,
        notClosed: _int(j['notClosed']) ?? 0,
        longWorks: _int(j['longWorks']) ?? 0,
        arrivalBypasses: _int(j['arrivalBypasses']) ?? 0,
        completionBypasses: _int(j['completionBypasses']) ?? 0,
        reviews: _int(j['reviews']) ?? 0,
        lowRatings: _int(j['lowRatings']) ?? 0,
        avgWorkMs: _int(j['avgWorkMs']),
        avgTravelMs: _int(j['avgTravelMs']),
        avgClosingMs: _int(j['avgClosingMs']),
        vsTeamPct: _int(j['vsTeamPct']),
        avgArtistRating: _dbl(j['avgArtistRating']),
        avgMakeupRating: _dbl(j['avgMakeupRating']),
      );
}

class WorkTimePackage {
  final String label;
  final int works;
  final int? avgWorkMs;
  final bool counted; // enough works (3+) to compare artists against
  const WorkTimePackage(this.label, this.works, this.avgWorkMs, this.counted);
}

/// One work day of one lead in the report.
class WorkTimeRow {
  final String bookingId, bookingNumber, customerName, day, leadName, packages, stage;
  final String arrivalBypass, completionBypass, payment, reviewNote;
  final bool notClosed, long;
  final int? travelMs, workMs, closingMs, artistRating, makeupRating;

  const WorkTimeRow({
    required this.bookingId,
    required this.bookingNumber,
    required this.customerName,
    required this.day,
    required this.leadName,
    required this.packages,
    required this.stage,
    this.arrivalBypass = '',
    this.completionBypass = '',
    this.payment = '',
    this.reviewNote = '',
    this.notClosed = false,
    this.long = false,
    this.travelMs,
    this.workMs,
    this.closingMs,
    this.artistRating,
    this.makeupRating,
  });

  factory WorkTimeRow.fromJson(Map<String, dynamic> j) => WorkTimeRow(
        bookingId: _s(j['bookingId']),
        bookingNumber: _s(j['bookingNumber']),
        customerName: _s(j['customerName']),
        day: _s(j['day']),
        leadName: _s(j['leadName']),
        packages: _s(j['packages']),
        stage: _s(j['stage']),
        arrivalBypass: _s(j['arrivalBypass']),
        completionBypass: _s(j['completionBypass']),
        payment: _s(j['payment']),
        reviewNote: _s(j['reviewNote']),
        notClosed: j['notClosed'] == true,
        long: j['long'] == true,
        travelMs: _int(j['travelMs']),
        workMs: _int(j['workMs']),
        closingMs: _int(j['closingMs']),
        artistRating: _int(j['artistRating']),
        makeupRating: _int(j['makeupRating']),
      );
}

class WorkTimeReport {
  final String from, to;
  final bool everyone; // admin / manager / Artist Head: may pick any artist
  final bool capped;
  final WorkTimeTotals summary;
  final List<WorkTimeTotals> artists;
  final List<WorkTimePackage> packages;
  final List<WorkTimeRow> rows;

  const WorkTimeReport({
    required this.from,
    required this.to,
    required this.everyone,
    required this.capped,
    required this.summary,
    required this.artists,
    required this.packages,
    required this.rows,
  });

  factory WorkTimeReport.fromJson(Map<String, dynamic> j) => WorkTimeReport(
        from: _s(j['from']),
        to: _s(j['to']),
        everyone: j['everyone'] == true,
        capped: j['capped'] == true,
        summary: WorkTimeTotals.fromJson(j['summary'] is Map<String, dynamic> ? j['summary'] as Map<String, dynamic> : const {}),
        artists: _maps(j['artists']).map(WorkTimeTotals.fromJson).toList(),
        packages: _maps(j['packages'])
            .map((m) => WorkTimePackage(_s(m['label']), _int(m['works']) ?? 0, _int(m['avgWorkMs']), m['counted'] == true))
            .toList(),
        rows: _maps(j['rows']).map(WorkTimeRow.fromJson).toList(),
      );
}
