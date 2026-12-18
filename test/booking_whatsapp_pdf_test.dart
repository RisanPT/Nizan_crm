import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/services/whatsapp_service.dart';
import 'package:nizan_crm/core/utils/booking_print_service.dart';
import 'package:nizan_crm/core/utils/booking_print_service_mobile.dart' show resolveBookingPdfBytes;
import 'package:nizan_crm/core/utils/booking_whatsapp.dart';
import 'package:nizan_crm/core/widgets/whatsapp_send_buttons.dart';
import 'package:nizan_crm/features/bookings/data/booking.dart';

// "Send to client" on WhatsApp must carry the very same page as
// "Print → Client PDF" on every platform — not the app's older PDF layout.
// (These tests run on the Dart VM, i.e. like the Windows / mobile app.)

Booking _booking() => Booking.fromJson({
      '_id': 'b1',
      'bookingNumber': '2611218286',
      'customerName': 'Sneha Suresh',
      'customerPhone': '+916282459515',
      'status': 'approved',
      'service': 'Airbrush',
      'totalPrice': 45000,
      'advanceAmount': 3000,
      'selectedDates': ['2027-04-11'],
      'bookingDate': '2027-04-11T03:30:00.000Z',
    });

class _FakeWhatsAppService extends WhatsAppService {
  _FakeWhatsAppService(this._responses) : super(Dio());
  final List<WhatsAppSendResult> _responses;
  final List<({String? html, Uint8List? pdf})> calls = [];

  @override
  Future<WhatsAppSendResult> sendDocument({
    required WhatsAppSendMode mode,
    required String kind,
    Uint8List? pdf,
    String? html,
    required String filename,
    String? bookingId,
    String? reference,
    String? customerName,
    String? phone,
  }) async {
    calls.add((html: html, pdf: pdf));
    return _responses.removeAt(0);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() => printPdfRenderer = null);

  test('the Client PDF page is built outside the web app too', () {
    final html = bookingPrintHtml(_booking(), variant: BookingPrintVariant.clientConfirmation);
    expect(html, isNotNull);
    expect(html, contains('Sneha Suresh'));
    expect(html, contains('2611218286'));
  });

  test('Send to client sends that page (rendered on the server), not the app-built PDF', () async {
    final doc = await bookingConfirmationDocument(_booking());
    expect(doc.html, bookingPrintHtml(_booking(), variant: BookingPrintVariant.clientConfirmation));
    expect(doc.pdf, isNull);
    expect(doc.fallbackPdf, isNotNull);
    expect(doc.filename, 'Booking_Confirmation_2611218286.pdf');
  });

  test('mobile print/download falls back to local pure-Dart PDF when server renderer fails or returns non-PDF', () async {
    printPdfRenderer = (_) async => throw Exception('Server 500');
    final confBytes = await resolveBookingPdfBytes(_booking(), variant: BookingPrintVariant.clientConfirmation);
    expect(String.fromCharCodes(confBytes.take(5)), '%PDF-');

    printPdfRenderer = (_) async => const <int>[1, 2, 3];
    final invBytes = await resolveBookingPdfBytes(_booking(), variant: BookingPrintVariant.clientInvoice);
    expect(String.fromCharCodes(invBytes.take(5)), '%PDF-');
  });

  testWidgets('WhatsApp send retries with fallback PDF when server HTML-to-PDF fails', (tester) async {
    final fake = _FakeWhatsAppService([
      const WhatsAppSendResult.failure('Could not create the invoice PDF on the server. Nothing was sent.'),
      const WhatsAppSendResult.success(),
    ]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [whatsAppServiceProvider.overrideWithValue(fake)],
        child: MaterialApp(
          home: Scaffold(
            body: WhatsAppSendButtons(
              customerName: 'Sneha Suresh',
              buildDocument: () => bookingConfirmationDocument(_booking()),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Send to WhatsApp team'));
    await tester.pumpAndSettle();

    expect(fake.calls.length, 2);
    expect(fake.calls[0].html, isNotNull);
    expect(fake.calls[0].pdf, isNull);
    expect(fake.calls[1].html, isNull);
    expect(fake.calls[1].pdf, isNotNull);
    expect(String.fromCharCodes(fake.calls[1].pdf!.take(5)), '%PDF-');
    expect(find.text('Sent to WhatsApp team ✓'), findsOneWidget);
  });
}
