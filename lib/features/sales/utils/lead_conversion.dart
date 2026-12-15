import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:nizan_crm/features/sales/data/lead.dart';
import 'package:nizan_crm/features/sales/presentation/widgets/convert_to_booking_sheet.dart';

/// True when [lead] is in a stage that can still be converted into a booking.
/// Already-Converted, Lost, or pending-lost leads shouldn't offer conversion.
bool canConvertLead(Lead lead) =>
    lead.status != 'Converted' &&
    lead.status != 'Lost' &&
    lead.status != 'Pending Lost Approval';

/// True once [lead] is Converted — the same customer may book us again for
/// another event (reception, engagement…). One mobile number = one lead, so a
/// new lead can't be added for them; instead the converted lead offers
/// "Add Another Booking". The lead itself stays tied to its first booking
/// (linkLeadsToBooking never re-points a linked lead).
bool canAddAnotherBooking(Lead lead) => lead.status == 'Converted';

/// The `/booking/add` route that converts [lead] into a booking. We forward the
/// customer details we already know (name, phone, email, address, pincode) plus
/// `leadId`, so the Add Booking screen opens pre-filled and the salesperson only
/// has to pick the package and the event date(s). On save, the backend links the
/// new booking to this lead and flips it to Converted (see linkLeadsToBooking).
String leadToBookingRoute(Lead lead, {bool another = false}) {
  final email = lead.email?.trim() ?? '';
  // A not-yet-converted lead usually has no `address` (that's filled from the
  // booking on conversion) — fall back to the town in `location`.
  final address =
      lead.address.trim().isNotEmpty ? lead.address.trim() : lead.location.trim();
  final params = <String, String>{
    'mode': 'single',
    'leadId': lead.id,
    'name': lead.name,
    'phone': lead.phone,
    if (email.isNotEmpty) 'email': email,
    if (address.isNotEmpty) 'address': address,
    if (lead.pincode.trim().isNotEmpty) 'pincode': lead.pincode.trim(),
    if (another) 'another': '1',
  };
  return Uri(path: '/booking/add', queryParameters: params).toString();
}

/// "Convert to booking": a sheet offering to send the client her booking
/// confirmation form (a pending booking is made from what she submits) or to
/// open the pre-filled Add Booking screen and fill it yourself.
void convertLeadToBooking(BuildContext context, Lead lead) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheet) => ConvertToBookingSheet(
      lead: lead,
      onFillMyself: () {
        Navigator.pop(sheet);
        context.push(leadToBookingRoute(lead));
      },
    ),
  );
}

/// Opens the same pre-filled Add Booking screen for an already-converted
/// [lead]'s next event.
void addAnotherBookingForLead(BuildContext context, Lead lead) {
  context.push(leadToBookingRoute(lead, another: true));
}
