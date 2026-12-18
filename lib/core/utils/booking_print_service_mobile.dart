import 'dart:io';
import 'dart:ui';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:nizan_crm/features/bookings/data/booking.dart';
import 'booking_pdf.dart';
import 'booking_print_html.dart';
import 'booking_print_service.dart';
import 'gst_invoice_pdf.dart';

bool _isValidPdfBytes(List<int> bytes) =>
    bytes.length >= 5 &&
    bytes[0] == 0x25 && // %
    bytes[1] == 0x50 && // P
    bytes[2] == 0x44 && // D
    bytes[3] == 0x46 && // F
    bytes[4] == 0x2D;   // -

Future<List<int>> _buildLocalBookingPdfBytes(
  Booking booking, {
  required BookingPrintVariant variant,
  List<Booking> relatedArtistBookings = const [],
  List<BookingDisplayEntry> relatedArtistEntries = const [],
  BookingDisplayEntry? selectedArtistEntry,
  String artistName = '',
}) {
  if (variant == BookingPrintVariant.clientInvoice) {
    return buildGstInvoicePdfBytes(booking);
  }
  return buildBookingPdfBytes(
    booking,
    variant: variant,
    relatedArtistBookings: relatedArtistBookings,
    relatedArtistEntries: relatedArtistEntries,
    selectedArtistEntry: selectedArtistEntry,
    artistName: artistName,
  );
}

/// Resolves PDF bytes for mobile/desktop share: prefers the server HTML renderer
/// for client variants so output matches web print, falling back to local pure-Dart
/// PDF generation when the server renderer is unavailable or fails.
Future<List<int>> resolveBookingPdfBytes(
  Booking booking, {
  required BookingPrintVariant variant,
  List<Booking> relatedArtistBookings = const [],
  List<BookingDisplayEntry> relatedArtistEntries = const [],
  BookingDisplayEntry? selectedArtistEntry,
  String artistName = '',
}) async {
  final renderer = printPdfRenderer;
  if (variant != BookingPrintVariant.artist && renderer != null) {
    try {
      final rendered = await renderer(buildPrintableHtml(booking, variant: variant));
      if (_isValidPdfBytes(rendered)) return rendered;
    } catch (_) {
      // Fall back to the in-app PDF builder below so downloads never block on server Chrome.
    }
  }
  return _buildLocalBookingPdfBytes(
    booking,
    variant: variant,
    relatedArtistBookings: relatedArtistBookings,
    relatedArtistEntries: relatedArtistEntries,
    selectedArtistEntry: selectedArtistEntry,
    artistName: artistName,
  );
}

Future<void> printBookingDetails(
  Booking booking, {
  required BookingPrintVariant variant,
  List<Booking> relatedArtistBookings = const [],
  List<BookingDisplayEntry> relatedArtistEntries = const [],
  BookingDisplayEntry? selectedArtistEntry,
  String artistName = '',
}) async {
  final bytes = await resolveBookingPdfBytes(
    booking,
    variant: variant,
    relatedArtistBookings: relatedArtistBookings,
    relatedArtistEntries: relatedArtistEntries,
    selectedArtistEntry: selectedArtistEntry,
    artistName: artistName,
  );
  final tempDir = await getTemporaryDirectory();
  final fileName = bookingPdfFileName(booking, variant);
  final file = File('${tempDir.path}/$fileName');
  await file.writeAsBytes(bytes);

  await Share.shareXFiles(
    [XFile(file.path)],
    subject: 'Booking Report - ${booking.customerName}',
    text: 'Please find attached the Booking PDF for ${booking.customerName}.',
    sharePositionOrigin: const Rect.fromLTWH(0, 0, 300, 300),
  );
}

Future<void> printMultipleBookingDetails(
  List<Booking> selectedBookings, {
  required BookingPrintVariant variant,
}) async {
  if (selectedBookings.isEmpty) return;
  // For now, we reuse printBookingDetails by just printing the first one,
  // or you can implement the aggregated logic here similar to the single print.
  // Full implementation of data aggregation goes here as planned.
  await printBookingDetails(selectedBookings.first, variant: variant);
}

// The same page the web app prints, so WhatsApp gets the exact Client PDF.
String? bookingPrintHtml(Booking booking, {required BookingPrintVariant variant}) =>
    buildPrintableHtml(booking, variant: variant);
