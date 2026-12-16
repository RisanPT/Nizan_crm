import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'package:nizan_crm/features/bookings/data/booking.dart';
import 'booking_print_service.dart';

import 'booking_print_html.dart';

Future<void> printBookingDetails(
  Booking booking, {
  required BookingPrintVariant variant,
  List<Booking> relatedArtistBookings = const [],
  List<BookingDisplayEntry> relatedArtistEntries = const [],
  BookingDisplayEntry? selectedArtistEntry,
  String artistName = '',
}) async {
  final content = buildPrintableHtml(
    booking,
    variant: variant,
    relatedArtistBookings: relatedArtistBookings,
    relatedArtistEntries: relatedArtistEntries,
    selectedArtistEntry: selectedArtistEntry,
    artistName: artistName,
  );
  final blob = web.Blob(
    [content.toJS].toJS,
    web.BlobPropertyBag(type: 'text/html;charset=utf-8'),
  );
  final objectUrl = web.URL.createObjectURL(blob);
  final iframe = web.document.createElement('iframe') as web.HTMLIFrameElement
    ..style.position = 'fixed'
    ..style.right = '0'
    ..style.bottom = '0'
    ..style.width = '0'
    ..style.height = '0'
    ..style.border = '0'
    ..src = objectUrl;

  web.document.body?.append(iframe);

  iframe.onLoad.listen((_) async {
    // Small delay to ensure iframe content is fully rendered
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final frameWindow = iframe.contentWindow;
    if (frameWindow != null) {
      try {
        frameWindow.focus();
        frameWindow.print();
      } catch (_) {
        // Fallback: trigger print from main window
        try {
          web.window.print();
        } catch (_) {
          // Last resort: ignore if printing is not available
        }
      }
    }
    Future<void>.delayed(const Duration(seconds: 2), () {
      web.URL.revokeObjectURL(objectUrl);
      iframe.remove();
    });
  });
}

Future<void> printMultipleBookingDetails(
  List<Booking> selectedBookings, {
  required BookingPrintVariant variant,
}) async {
  if (selectedBookings.isEmpty) return;
  if (selectedBookings.length == 1) {
    await printBookingDetails(selectedBookings.first, variant: variant);
    return;
  }

  // Build a virtual combined Booking from all selectedBookings.
  // Use the first booking as the base for client info (name, phone, address, etc.)
  // then merge all bookingItems (or synthesize one per booking if no items).
  final base = selectedBookings.first;

  // Merge all BookingItems from all selected bookings.
  // For bookings without items, synthesise a single BookingItem from root fields.
  final mergedItems = <BookingItem>[];
  for (final b in selectedBookings) {
    if (b.bookingItems.isNotEmpty) {
      mergedItems.addAll(b.bookingItems);
    } else {
      // Synthesise from root-level fields. totalPrice already excludes the
      // per-package advance, so use it directly as the item base.
      mergedItems.add(BookingItem(
        packageId: b.packageId,
        service: b.service,
        eventSlot: b.eventSlot,
        selectedDates: b.selectedDates.isNotEmpty
            ? b.selectedDates
            : [b.bookingDate],
        totalPrice: b.totalPrice,
        advanceAmount: b.advanceAmount,
        assignedStaff: b.assignedStaff,
      ));
    }
  }

  // Combined total = Σ package base prices. The ₹3000/package is the advance,
  // not part of the bill (mirrors manage_booking_screen + the backend).
  final double combinedTotalPrice =
      mergedItems.fold<double>(0.0, (sum, item) => sum + item.totalPrice);
  final double combinedAdvance =
      mergedItems.fold(0.0, (sum, item) => sum + item.advanceAmount);

  final mergedAddons = selectedBookings.expand((b) => b.addons).toList();

  // Compute earliest booking date as the invoice date.
  final allDates = selectedBookings.map((b) => b.bookingDate).toList()
    ..sort((a, z) => a.compareTo(z));
  final invoiceDate = allDates.first;

  // Build a merged service label.
  final mergedService = <String>{
    for (final item in mergedItems)
      if (item.service.trim().isNotEmpty) item.service.trim(),
  }.join(' + ');

  // Create the virtual booking used only for PDF rendering.
  final virtualBooking = base.copyWith(
    bookingItems: mergedItems,
    addons: mergedAddons,
    totalPrice: combinedTotalPrice,
    advanceAmount: combinedAdvance,
    service: mergedService.isNotEmpty ? mergedService : base.service,
    bookingDate: invoiceDate,
    selectedDates: mergedItems.expand((i) => i.selectedDates).toList(),
    // Booked on = when the earliest of the combined bookings was made.
    createdAt: (selectedBookings.map((b) => b.createdAt).whereType<DateTime>().toList()
          ..sort((a, z) => a.compareTo(z)))
        .firstOrNull ?? base.createdAt,
  );

  await printBookingDetails(virtualBooking, variant: variant);
}

/// The same document printBookingDetails prints (unchanged), for sending the
/// identical invoice on WhatsApp — see booking_print_service.dart.
String? bookingPrintHtml(Booking booking, {required BookingPrintVariant variant}) =>
    buildPrintableHtml(booking, variant: variant);
