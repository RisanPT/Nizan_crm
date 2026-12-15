import 'package:nizan_crm/features/bookings/data/booking.dart';
import 'booking_print_html.dart';
import 'booking_print_service.dart';

Future<void> printBookingDetails(
  Booking booking, {
  required BookingPrintVariant variant,
  List<Booking> relatedArtistBookings = const [],
  List<BookingDisplayEntry> relatedArtistEntries = const [],
  BookingDisplayEntry? selectedArtistEntry,
  String artistName = '',
}) async {}

Future<void> printMultipleBookingDetails(
  List<Booking> selectedBookings, {
  required BookingPrintVariant variant,
}) async {}

// The same page the web app prints, so WhatsApp gets the exact Client PDF.
String? bookingPrintHtml(Booking booking, {required BookingPrintVariant variant}) =>
    buildPrintableHtml(booking, variant: variant);
