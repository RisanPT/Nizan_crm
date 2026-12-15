import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/utils/booking_print_service.dart';
import 'package:nizan_crm/core/utils/booking_whatsapp.dart';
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

void main() {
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
    expect(doc.filename, 'Booking_Confirmation_2611218286.pdf');
  });
}
