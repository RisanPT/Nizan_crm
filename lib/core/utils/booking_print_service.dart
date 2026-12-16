import 'package:nizan_crm/features/bookings/data/booking.dart';
import 'booking_print_service_stub.dart'
    if (dart.library.io) 'booking_print_service_mobile.dart'
    if (dart.library.html) 'booking_print_service_web.dart'
    as impl;

/// Turns a print page (e.g. "Client PDF") into the PDF the server renders —
/// the very same file WhatsApp sends. Set once at app start (main.dart) with
/// the logged-in connection; used by Print/Share in the Windows / mobile app.
typedef PrintPdfRenderer = Future<List<int>> Function(String html);
PrintPdfRenderer? printPdfRenderer;

enum BookingPrintVariant { clientInvoice, clientConfirmation, clientAdvanceReceipt, artist, trialInvoice }

Future<void> printBookingDetails(
  Booking booking, {
  required BookingPrintVariant variant,
  List<Booking> relatedArtistBookings = const [],
  List<BookingDisplayEntry> relatedArtistEntries = const [],
  BookingDisplayEntry? selectedArtistEntry,
  String artistName = '',
}) {
  return impl.printBookingDetails(
    booking,
    variant: variant,
    relatedArtistBookings: relatedArtistBookings,
    relatedArtistEntries: relatedArtistEntries,
    selectedArtistEntry: selectedArtistEntry,
    artistName: artistName,
  );
}

Future<void> printMultipleBookingDetails(
  List<Booking> selectedBookings, {
  required BookingPrintVariant variant,
}) {
  return impl.printMultipleBookingDetails(
    selectedBookings,
    variant: variant,
  );
}

/// The exact HTML document that "Print" opens for [booking] — sent to the
/// server, which renders it with headless Chrome so WhatsApp gets the very
/// same PDF. Null where printing isn't HTML-based (mobile / desktop builds).
String? bookingPrintHtml(Booking booking, {required BookingPrintVariant variant}) =>
    impl.bookingPrintHtml(booking, variant: variant);
