// Reviews → Not submitted → Resend goes through the server (TeamN Chat API),
// not the phone's WhatsApp app. Offline: Dio answers from a fake adapter.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/reviews/data/review.dart';
import 'package:nizan_crm/features/reviews/presentation/screens/reviews_screen.dart';
import 'package:nizan_crm/features/reviews/services/review_service.dart';

class _Adapter implements HttpClientAdapter {
  final int status;
  final Object body;
  final List<RequestOptions> calls = [];
  _Adapter(this.status, this.body);

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    calls.add(options);
    return ResponseBody.fromString(jsonEncode(body), status, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

(ReviewService, _Adapter) _service(int status, Object body) {
  final adapter = _Adapter(status, body);
  final dio = Dio(BaseOptions(baseUrl: 'http://test/api'))..httpClientAdapter = adapter;
  return (ReviewService(dio), adapter);
}

final _review = Review.fromJson({
  '_id': 'r1',
  'token': 'tok',
  'bookingNumber': 'NB-1',
  'brideName': 'Asha',
  'status': 'pending',
  'customerPhone': '9847012345',
  'booking': 'b1',
  'autoSendStatus': 'sent',
  'autoSentAt': '2026-11-21T04:30:00.000Z',
  'manualSendCount': 0,
});

Widget _card(ReviewService service) => ProviderScope(
      overrides: [reviewServiceProvider.overrideWithValue(service)],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(body: SingleChildScrollView(child: NotSubmittedReviewCard(review: _review))),
      ),
    );

void main() {
  group('ReviewService.resend', () {
    test('posts to /reviews/:id/resend and reports success', () async {
      final (s, a) = _service(200, {'ok': true, 'manualSendCount': 1});
      final r = await s.resend('r1');
      expect(r.ok, isTrue);
      expect(r.duplicate, isFalse);
      expect(a.calls.single.method, 'POST');
      expect(a.calls.single.path, '/reviews/r1/resend');
    });

    test('duplicate from TeamN Chat is still a success', () async {
      final (s, _) = _service(200, {'ok': true, 'duplicate': true});
      final r = await s.resend('r1');
      expect(r.ok, isTrue);
      expect(r.duplicate, isTrue);
    });

    test("an error status carries the server's message (no throw)", () async {
      final (s, _) = _service(429, {'ok': false, 'error': 'wait 7 min before resending.'});
      final r = await s.resend('r1');
      expect(r.ok, isFalse);
      expect(r.error, 'wait 7 min before resending.');
    });

    test('an error without a message falls back to the HTTP status', () async {
      final (s, _) = _service(502, {'ok': false});
      final r = await s.resend('r1');
      expect(r.ok, isFalse);
      expect(r.error, contains('HTTP 502'));
    });
  });

  group('Not submitted card — Resend', () {
    testWidgets('sends through the API and shows success', (tester) async {
      final (s, a) = _service(200, {'ok': true});
      await tester.pumpWidget(_card(s));
      await tester.tap(find.text('Resend'));
      await tester.pumpAndSettle();
      expect(a.calls.single.path, '/reviews/r1/resend');
      expect(find.text('Review request sent to Asha on WhatsApp'), findsOneWidget);
    });

    testWidgets("shows the API's error", (tester) async {
      final (s, _) = _service(400, {'ok': false, 'error': 'The client has already submitted this review.'});
      await tester.pumpWidget(_card(s));
      await tester.tap(find.text('Resend'));
      await tester.pumpAndSettle();
      expect(find.textContaining('already submitted this review'), findsOneWidget);
    });
  });
}
