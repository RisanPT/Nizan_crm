import 'package:nizan_crm/core/config/sales_rules.dart' as rules;
import 'package:nizan_crm/features/bookings/data/driver_day.dart';
import 'package:nizan_crm/core/config/work_type.dart';

class BookingAssignment {
  final String employeeId;
  final String artistName;
  final String role;
  final String specialization;
  final List<String> works;
  final String phone;
  final String type;
  final String roleType;

  const BookingAssignment({
    required this.employeeId,
    required this.artistName,
    required this.role,
    this.specialization = '',
    this.works = const [],
    this.phone = '',
    required this.type,
    required this.roleType,
  });

  factory BookingAssignment.fromJson(Map<String, dynamic> json) {
    final normalizedWorks = ((json['works'] as List?) ?? const [])
        .map((item) => item?.toString().trim() ?? '')
        .where((item) => item.isNotEmpty)
        .toList();
    final specialization = json['specialization'] as String? ?? '';
    final role = json['role'] as String? ?? '';
    return BookingAssignment(
      employeeId: json['employeeId'] as String? ?? '',
      artistName: json['artistName'] as String? ?? '',
      role: role,
      specialization: specialization,
      works: normalizedWorks.isNotEmpty
          ? normalizedWorks
          : [
              if (specialization.trim().isNotEmpty)
                specialization.trim()
              else if (role.trim().isNotEmpty)
                role.trim(),
            ],
      phone: json['phone'] as String? ?? '',
      type: json['type'] as String? ?? '',
      roleType: json['roleType'] as String? ?? 'assistant',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'employeeId': employeeId,
      'artistName': artistName,
      'role': role,
      'specialization': specialization,
      'works': works,
      'phone': phone,
      'type': type,
      'roleType': roleType,
    };
  }

  BookingAssignment copyWith({
    String? employeeId,
    String? artistName,
    String? role,
    String? specialization,
    List<String>? works,
    String? phone,
    String? type,
    String? roleType,
  }) {
    return BookingAssignment(
      employeeId: employeeId ?? this.employeeId,
      artistName: artistName ?? this.artistName,
      role: role ?? this.role,
      specialization: specialization ?? this.specialization,
      works: works ?? this.works,
      phone: phone ?? this.phone,
      type: type ?? this.type,
      roleType: roleType ?? this.roleType,
    );
  }
}

class BookingAddon {
  final String addonServiceId;
  final String service;
  final double amount;
  final int persons;
  final String description;

  const BookingAddon({
    this.addonServiceId = '',
    required this.service,
    required this.amount,
    required this.persons,
    this.description = '',
  });

  factory BookingAddon.fromJson(Map<String, dynamic> json) {
    return BookingAddon(
      addonServiceId: json['addonServiceId'] as String? ?? '',
      service: json['service'] as String? ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      persons: (json['persons'] as num?)?.toInt() ?? 1,
      description: json['description'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'addonServiceId': addonServiceId,
      'service': service,
      'amount': amount,
      'persons': persons,
      'description': description,
    };
  }

  BookingAddon copyWith({
    String? addonServiceId,
    String? service,
    double? amount,
    int? persons,
    String? description,
  }) {
    return BookingAddon(
      addonServiceId: addonServiceId ?? this.addonServiceId,
      service: service ?? this.service,
      amount: amount ?? this.amount,
      persons: persons ?? this.persons,
      description: description ?? this.description,
    );
  }
}

// ── Outfit Look ──────────────────────────────────────────────────────────────
/// Represents one outfit look for a booking.
/// A booking may have 1-N looks, each at a potentially different location
/// represented by a Google Maps URL.
class OutfitLook {
  final String lookLabel;     // e.g. "Bridal Look 1", "Reception"
  final String outfitDetails; // Free-text description of the outfit
  final String mapUrl;        // Google Maps URL for this look's location

  const OutfitLook({
    this.lookLabel = '',
    this.outfitDetails = '',
    this.mapUrl = '',
  });

  factory OutfitLook.fromJson(Map<String, dynamic> json) => OutfitLook(
        lookLabel: json['lookLabel'] as String? ?? '',
        outfitDetails: json['outfitDetails'] as String? ?? '',
        mapUrl: json['mapUrl'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {
        'lookLabel': lookLabel,
        'outfitDetails': outfitDetails,
        'mapUrl': mapUrl,
      };

  OutfitLook copyWith({
    String? lookLabel,
    String? outfitDetails,
    String? mapUrl,
  }) {
    return OutfitLook(
      lookLabel: lookLabel ?? this.lookLabel,
      outfitDetails: outfitDetails ?? this.outfitDetails,
      mapUrl: mapUrl ?? this.mapUrl,
    );
  }
}

class BookingItem {
  final String packageId;
  final String service;
  final String eventSlot;
  final List<DateTime> selectedDates;
  final double totalPrice;
  final double advanceAmount;
  final List<BookingAssignment> assignedStaff;
  // Per-item overrides. When non-empty, these take priority over the
  // booking-level outfit / venue / time so each package on a different date
  // can have its own independent details.
  final String outfitDetails;
  final String mapUrl;
  /// "HH:mm" 24-h string (e.g. "09:30"). Empty = inherit booking-level time.
  final String startTime;
  final String endTime;
  /// Add Booking: the time of this package was marked "not fixed yet" — it has none (and does not take the booking's); the artist
  /// allocation treats it as time not set. A time entered later wins over it.
  final bool timeNotFixed;
  // Per-item travel. Empty/0 = inherit the booking-level travel fields.
  final String travelMode;
  final String travelTime;
  final double travelDistanceKm;
  // Per-item work details (multi-package). Empty = inherit booking-level.
  final String requiredRoomDetail;
  final String staffInstructions;
  final String internalRemarks;
  final String status; // '' = inherit the booking-level status
  // Per-item district (multi-district bookings): each package/date can sit in
  // its own district, which drives that package's district-based price. Empty =
  // inherit the booking-level district.
  final String districtId;
  final String regionId;
  // Per-package add-ons (multi-package bookings): each package/date carries its
  // own add-ons. Booking-level `addons` stays for single bookings.
  final List<BookingAddon> addons;

  const BookingItem({
    this.packageId = '',
    required this.service,
    this.eventSlot = '',
    this.selectedDates = const [],
    this.totalPrice = 0,
    this.advanceAmount = 0,
    this.assignedStaff = const [],
    this.outfitDetails = '',
    this.mapUrl = '',
    this.startTime = '',
    this.endTime = '',
    this.timeNotFixed = false,
    this.travelMode = '',
    this.travelTime = '',
    this.travelDistanceKm = 0,
    this.requiredRoomDetail = '',
    this.staffInstructions = '',
    this.internalRemarks = '',
    this.status = '',
    this.districtId = '',
    this.regionId = '',
    this.addons = const [],
  });

  factory BookingItem.fromJson(Map<String, dynamic> json) {
    return BookingItem(
      packageId: json['packageId'] as String? ?? '',
      service: json['service'] as String? ?? '',
      eventSlot: json['eventSlot'] as String? ?? '',
      selectedDates: ((json['selectedDates'] as List?) ?? const [])
          .map(_parseDateOnlyValue)
          .toList(),
      totalPrice: (json['totalPrice'] as num?)?.toDouble() ?? 0.0,
      advanceAmount: (json['advanceAmount'] as num?)?.toDouble() ?? 0.0,
      assignedStaff: ((json['assignedStaff'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(BookingAssignment.fromJson)
          .toList(),
      outfitDetails: json['outfitDetails'] as String? ?? '',
      mapUrl: json['mapUrl'] as String? ?? '',
      startTime: json['startTime'] as String? ?? '',
      endTime: json['endTime'] as String? ?? '',
      timeNotFixed: json['timeNotFixed'] == true,
      travelMode: json['travelMode'] as String? ?? '',
      travelTime: json['travelTime'] as String? ?? '',
      travelDistanceKm: (json['travelDistanceKm'] as num?)?.toDouble() ?? 0,
      requiredRoomDetail: json['requiredRoomDetail'] as String? ?? '',
      staffInstructions: json['staffInstructions'] as String? ?? '',
      internalRemarks: json['internalRemarks'] as String? ?? '',
      status: json['status'] as String? ?? '',
      districtId: json['districtId'] as String? ?? '',
      regionId: json['regionId'] as String? ?? '',
      addons: ((json['addons'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(BookingAddon.fromJson)
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'packageId': packageId,
      'service': service,
      'eventSlot': eventSlot,
      'selectedDates': selectedDates.map(_formatDateOnly).toList(),
      'totalPrice': totalPrice,
      'advanceAmount': advanceAmount,
      'assignedStaff': assignedStaff.map((item) => item.toJson()).toList(),
      'outfitDetails': outfitDetails,
      'mapUrl': mapUrl,
      'startTime': startTime,
      'endTime': endTime,
      'timeNotFixed': timeNotFixed,
      'travelMode': travelMode,
      'travelTime': travelTime,
      'travelDistanceKm': travelDistanceKm,
      'requiredRoomDetail': requiredRoomDetail,
      'staffInstructions': staffInstructions,
      'internalRemarks': internalRemarks,
      'status': status,
      'districtId': districtId,
      'regionId': regionId,
      'addons': addons.map((a) => a.toJson()).toList(),
    };
  }

  BookingItem copyWith({
    String? packageId,
    String? service,
    String? eventSlot,
    List<DateTime>? selectedDates,
    double? totalPrice,
    double? advanceAmount,
    List<BookingAssignment>? assignedStaff,
    String? outfitDetails,
    String? mapUrl,
    String? startTime,
    String? endTime,
    bool? timeNotFixed,
    String? travelMode,
    String? travelTime,
    double? travelDistanceKm,
    String? requiredRoomDetail,
    String? staffInstructions,
    String? internalRemarks,
    String? status,
    String? districtId,
    String? regionId,
    List<BookingAddon>? addons,
  }) {
    return BookingItem(
      packageId: packageId ?? this.packageId,
      service: service ?? this.service,
      eventSlot: eventSlot ?? this.eventSlot,
      selectedDates: selectedDates ?? this.selectedDates,
      totalPrice: totalPrice ?? this.totalPrice,
      advanceAmount: advanceAmount ?? this.advanceAmount,
      assignedStaff: assignedStaff ?? this.assignedStaff,
      outfitDetails: outfitDetails ?? this.outfitDetails,
      mapUrl: mapUrl ?? this.mapUrl,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      timeNotFixed: timeNotFixed ?? this.timeNotFixed,
      travelMode: travelMode ?? this.travelMode,
      travelTime: travelTime ?? this.travelTime,
      travelDistanceKm: travelDistanceKm ?? this.travelDistanceKm,
      requiredRoomDetail: requiredRoomDetail ?? this.requiredRoomDetail,
      staffInstructions: staffInstructions ?? this.staffInstructions,
      internalRemarks: internalRemarks ?? this.internalRemarks,
      status: status ?? this.status,
      districtId: districtId ?? this.districtId,
      regionId: regionId ?? this.regionId,
      addons: addons ?? this.addons,
    );
  }
}

class BookingDisplayEntry {
  final String id;
  final Booking booking;
  final int bookingItemIndex;
  final String service;
  final String eventSlot;
  final DateTime calendarDate;
  final List<DateTime> selectedDates;
  final List<DateTime> allSelectedDates;
  final double totalPrice;
  final double advanceAmount;
  final DateTime serviceStart;
  final DateTime serviceEnd;
  final List<BookingAssignment> assignedStaff;

  const BookingDisplayEntry({
    required this.id,
    required this.booking,
    this.bookingItemIndex = -1,
    required this.service,
    required this.eventSlot,
    required this.calendarDate,
    required this.selectedDates,
    this.allSelectedDates = const [],
    required this.totalPrice,
    required this.advanceAmount,
    required this.serviceStart,
    required this.serviceEnd,
    required this.assignedStaff,
  });

  bool isOnDate(DateTime date) {
    final normalizedDay = DateTime(date.year, date.month, date.day);
    if (selectedDates.isNotEmpty) {
      return selectedDates.any(
        (selectedDate) =>
            selectedDate.year == normalizedDay.year &&
            selectedDate.month == normalizedDay.month &&
            selectedDate.day == normalizedDay.day,
      );
    }

    return serviceStart.year == normalizedDay.year &&
        serviceStart.month == normalizedDay.month &&
        serviceStart.day == normalizedDay.day;
  }

  String get summaryLabel {
    final normalizedSlot = eventSlot.trim();
    if (normalizedSlot.isNotEmpty) {
      return '$service • $normalizedSlot';
    }
    return service;
  }

  /// Per-package status for this entry: the item's own status when set, else the
  /// booking-level status. Lets each package show its own status on the calendar.
  String get status {
    final s = _ownLine?.status.trim() ?? '';
    return s.isNotEmpty ? s : booking.status;
  }

  /// This work's own package line when the booking has SEVERAL lines; null for a booking with one line (or none). A booking of
  /// one line keeps that line and the booking in step (every editor writes both), and some changes are written only to the
  /// booking (accepting a request, the artist's timer, older calendar edits), so the booking's own fields are its newest.
  BookingItem? get _ownLine => booking.bookingItems.length > 1 ? item : null;

  /// The BookingItem this entry belongs to, or null for a non-item (single-date /
  /// legacy) booking.
  BookingItem? get item =>
      (bookingItemIndex >= 0 && bookingItemIndex < booking.bookingItems.length)
          ? booking.bookingItems[bookingItemIndex]
          : null;

  // Per-package detail fields for THIS entry. For a package entry these return
  // the package's own value (empty when unset — never another package's), so the
  // calendar popup shows/saves per-package. Non-item entries use booking-level.
  // (A booking of one line reads the booking's own fields: see [_ownLine].)
  String get travelMode => _ownLine?.travelMode ?? booking.travelMode;
  String get travelTime => _ownLine?.travelTime ?? booking.travelTime;
  double get travelDistanceKm => _ownLine?.travelDistanceKm ?? booking.travelDistanceKm;
  String get requiredRoomDetail => _ownLine?.requiredRoomDetail ?? booking.requiredRoomDetail;
  String get staffInstructions => _ownLine?.staffInstructions ?? booking.staffInstructions;
  String get internalRemarks => _ownLine?.internalRemarks ?? booking.internalRemarks;
  String get mapUrl => _ownLine?.mapUrl ?? booking.mapUrl;
  String get outfitDetails => _ownLine?.outfitDetails ?? _bookingOutfit;
  String get _bookingOutfit => booking.outfitDetails.trim().isNotEmpty
      ? booking.outfitDetails
      : booking.outfitLooks.map((l) => l.outfitDetails.trim()).where((o) => o.isNotEmpty).join(' | ');
}

class BookingPageSummary {
  final double totalSales;
  final double totalAdvance;
  final int completedCount;
  final int cancelledCount;

  /// How many times the filtered package was taken across all matching
  /// bookings (every page). Null when no package filter is on.
  final int? packageCount;

  const BookingPageSummary({
    this.totalSales = 0,
    this.totalAdvance = 0,
    this.completedCount = 0,
    this.cancelledCount = 0,
    this.packageCount,
  });

  factory BookingPageSummary.fromJson(Map<String, dynamic> json) {
    return BookingPageSummary(
      totalSales: (json['totalSales'] as num?)?.toDouble() ?? 0,
      totalAdvance: (json['totalAdvance'] as num?)?.toDouble() ?? 0,
      completedCount: (json['completedCount'] as num?)?.toInt() ?? 0,
      cancelledCount: (json['cancelledCount'] as num?)?.toInt() ?? 0,
      packageCount: (json['packageCount'] as num?)?.toInt(),
    );
  }
}

class PaginatedBookingsResponse {
  final List<Booking> items;
  final int page;
  final int limit;
  final int totalItems;
  final int totalPages;
  final int duplicateItems;
  final int duplicateGroups;
  final BookingPageSummary summary;

  const PaginatedBookingsResponse({
    required this.items,
    required this.page,
    required this.limit,
    required this.totalItems,
    required this.totalPages,
    this.duplicateItems = 0,
    this.duplicateGroups = 0,
    required this.summary,
  });

  factory PaginatedBookingsResponse.fromJson(Map<String, dynamic> json) {
    return PaginatedBookingsResponse(
      items: ((json['items'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(Booking.fromJson)
          .toList(),
      page: (json['page'] as num?)?.toInt() ?? 1,
      limit: (json['limit'] as num?)?.toInt() ?? 20,
      totalItems: (json['totalItems'] as num?)?.toInt() ?? 0,
      totalPages: (json['totalPages'] as num?)?.toInt() ?? 1,
      duplicateItems: (json['duplicateItems'] as num?)?.toInt() ?? 0,
      duplicateGroups: (json['duplicateGroups'] as num?)?.toInt() ?? 0,
      summary: BookingPageSummary.fromJson(
        (json['summary'] as Map<String, dynamic>?) ?? const {},
      ),
    );
  }
}

/// A model class representing a single booking in the system.
class Booking {
  final String id;
  final String bookingNumber;

  /// Tax invoice number (e.g. "TN/26-27/0001"), issued by the server once the
  /// booking is fully paid. Empty until then. Server-owned — never sent back.
  final String invoiceNumber;
  final DateTime? invoiceDate;
  final String packageId;
  final String regionId;
  final String districtId;
  final String driverId;
  final String vehicleId;
  final String customerName;
  final String phone;
  final String address;
  final String pincode;
  final String email;
  final bool legacyBooking;
  final String service;
  final String region;
  final String district;
  /// Optional community/culture of the event (Hindu / Muslim / Christian / …).
  /// Captured on the Manage Booking screen; powers Marketing "Culture" segments.
  final String culture;
  final String driverName;
  final String status;
  final String mapUrl;
  /// Per-date map/venue overrides for a multi-date booking, keyed by
  /// 'YYYY-MM-DD'. A date not present here falls back to [mapUrl].
  final Map<String, String> dateMaps;
  final String travelMode;
  final String travelTime;
  final double travelDistanceKm;
  // Fleet trip state, set by the driver app. Read-only here: never sent back
  // in toJson, so saving a booking can't overwrite what the driver recorded.
  final String tripStatus;
  final double? startKm;
  final double? endKm;
  final String eventSlot;
  final String requiredRoomDetail;
  final String secondaryContact;
  final String outfitDetails;
  /// Bride / client reference looks uploaded by CRM, shown to the artist.
  final List<String> referenceImages;
  final String captureStaffDetails;
  final String temporaryStaffDetails;
  final String staffInstructions;
  final String internalRemarks;
  final bool contentCreationRequired;

  /// Ticked on the booking: an influencer collaboration (its own colour on the calendar). See [isInfluencerWork].
  final bool influencerWork;

  /// client = a sale; influencer / marketing_shoot / complimentary bring no income (core/config/work_type.dart): charged nothing,
  /// left out of sales, [valueGiven] = what a client would have paid.
  final String workType;
  final double valueGiven;

  /// An influencer collaboration: the influencer's Instagram handle (no @).
  final String influencerHandle;

  /// A marketing shoot booked as a work: its shoot plan in Marketing's Shoot Planner (data/shoot_link.dart). Sent back as the plan
  /// picked: '' / 'new' = the server makes one; null on any other work.
  final String? shootId;
  final DateTime bookingDate; // The "record" / calendar date
  final List<DateTime> selectedDates;
  final DateTime serviceStart; // Start of service period
  final DateTime serviceEnd; // End of service period
  final double totalPrice;
  final double advanceAmount;
  final double discountAmount;
  final String discountType;
  final double discountValue;
  final String discountReason;
  final int duplicateCount;
  final String? leadId;
  // The salesperson credited with this booking (User id). Drives the
  // salesperson filter & reports in Sales & Invoices.
  final String? salesPersonId;
  final List<BookingAssignment> assignedStaff;
  final List<BookingAddon> addons;
  final List<BookingItem> bookingItems;
  final DateTime? createdAt;
  final String pocId; // Selected Point of Contact (employeeId from assignedStaff)
  final String pocName; // POC display name (denormalized for PDF)
  final String pocPhone; // POC phone number (denormalized for PDF)
  // Payment tracking
  /// Sum of all *verified* artist collection amounts for this booking.
  /// Synced by the backend whenever a Collection is verified/rejected/deleted.
  /// Use [balanceDue] for the true outstanding amount.
  final double collectedAmount;
  // GST invoice fields
  final String paymentMode; // e.g. 'UPI', 'Cash', 'Card'
  final String advanceScreenshotUrl;
  final String hsnCode; // HSN/SAC code, default 998361 for beauty services
  // Multiple outfit looks (replaces / supersedes outfitDetails)
  final List<OutfitLook> outfitLooks;
  /// Denormalized name of the user who created this booking (from the backend).
  final String createdByName;
  /// The User id who created/entered this booking. Drives the "Added By" filter.
  final String createdBy;
  /// Transient: the public review-form URL returned by the backend when a
  /// booking is saved as completed. Not persisted; used to append the link to
  /// the completion WhatsApp message.
  final String reviewUrl;
  /// Transient: what the server did to the artist's other works that day when
  /// this save assigned / changed / removed the driver (one driver per artist
  /// per day). Only on the booking a save returns; not persisted, not sent.
  final DriverDayResult? driverDay;
  /// Transient: what Add Booking's "Artist" step choice came to on save (backend `artistPick`: per package assigned / waiting for
  /// the Artist Head / failed — choose again / left for CRM). Only on the booking a create returns; not persisted, not sent.
  final Map<String, dynamic>? artistPick;
  /// 4-digit verification OTP generated for artists/assistants to share with the driver.
  final String? artistTripOtp;
  /// Timestamp when the driver successfully verified the OTP and started the trip.
  final DateTime? artistOtpVerifiedAt;
  /// Set by the server: whether this booking counts toward sales totals.
  /// Null when the server predates this field (falls back to the local rule).
  final bool? serverCountsTowardSales;
  /// Accounts' check on the advance: '' (not tracked), pending, verified, rejected.
  final String advanceStatus;
  /// Edits made through "Edit advance", oldest first. Read-only (never sent).
  final List<AdvanceChange> advanceHistory;

  const Booking({
    required this.id,
    this.bookingNumber = '',
    this.invoiceNumber = '',
    this.invoiceDate,
    this.packageId = '',
    this.regionId = '',
    this.districtId = '',
    this.driverId = '',
    this.vehicleId = '',
    required this.customerName,
    required this.phone,
    this.address = '',
    this.pincode = '',
    this.email = '',
    this.legacyBooking = false,
    required this.service,
    this.region = '',
    this.district = '',
    this.culture = '',
    this.driverName = '',
    this.status = 'pending',
    this.mapUrl = '',
    this.dateMaps = const {},
    this.travelMode = '',
    this.travelTime = '',
    this.travelDistanceKm = 0,
    this.tripStatus = 'unassigned',
    this.startKm,
    this.endKm,
    this.eventSlot = '',
    this.requiredRoomDetail = '',
    this.secondaryContact = '',
    this.outfitDetails = '',
    this.referenceImages = const [],
    this.captureStaffDetails = '',
    this.temporaryStaffDetails = '',
    this.staffInstructions = '',
    this.internalRemarks = '',
    this.contentCreationRequired = false,
    this.influencerWork = false,
    this.workType = 'client',
    this.valueGiven = 0,
    this.influencerHandle = '',
    this.shootId,
    required this.bookingDate,
    this.selectedDates = const [],
    required this.serviceStart,
    required this.serviceEnd,
    required this.totalPrice,
    required this.advanceAmount,
    this.leadId,
    this.salesPersonId,
    this.discountAmount = 0,
    this.discountType = 'inr',
    this.discountValue = 0,
    this.discountReason = '',
    this.duplicateCount = 0,
    this.assignedStaff = const [],
    this.addons = const [],
    this.bookingItems = const [],
    this.createdAt,
    this.pocId = '',
    this.pocName = '',
    this.pocPhone = '',
    this.collectedAmount = 0,
    this.paymentMode = '',
    this.advanceScreenshotUrl = '',
    this.hsnCode = '998361',
    this.outfitLooks = const [],
    this.createdByName = '',
    this.reviewUrl = '',
    this.driverDay,
    this.artistPick,
    this.serverCountsTowardSales,
    this.createdBy = '',
    this.artistTripOtp,
    this.artistOtpVerifiedAt,
    this.advanceStatus = '',
    this.advanceHistory = const [],
  });

  /// Returns true if this booking falls on the given calendar date.
  bool isOnDate(DateTime date) {
    final d = DateTime(date.year, date.month, date.day);
    if (selectedDates.isNotEmpty) {
      return selectedDates.any(
        (selectedDate) =>
            selectedDate.year == d.year &&
            selectedDate.month == d.month &&
            selectedDate.day == d.day,
      );
    }
    final start = DateTime(
      serviceStart.year,
      serviceStart.month,
      serviceStart.day,
    );
    final end = DateTime(serviceEnd.year, serviceEnd.month, serviceEnd.day);
    return !d.isBefore(start) && !d.isAfter(end);
  }

  /// An influencer work: ticked on the booking, or — for works entered before the tick existed — "influencer" written in the client
  /// name, the service or the remarks (the old calendar titled them "INFLUENCER WORK").
  /// A work that brings no income (influencer collaboration, marketing shoot, complimentary).
  bool get isNonPaying => isNonPayingWorkType(workType);

  bool get isInfluencerWork {
    if (influencerWork || workType == 'influencer') return true;
    bool says(String s) => s.toLowerCase().contains('influencer');
    return says(customerName) || says(service) || says(internalRemarks) || says(staffInstructions) ||
        bookingItems.any((i) => says(i.service) || says(i.internalRemarks));
  }

  String get initials =>
      customerName.isNotEmpty ? customerName[0].toUpperCase() : '?';

  /// Every date this booking is worked on, across all packages, sorted.
  List<DateTime> get workDates {
    final seen = <String>{};
    final all = <DateTime>[];
    void add(DateTime d) {
      final key = '${d.year}-${d.month}-${d.day}';
      if (seen.add(key)) all.add(DateTime(d.year, d.month, d.day));
    }

    for (final item in bookingItems) {
      for (final d in item.selectedDates) {
        add(d);
      }
    }
    if (all.isEmpty) {
      for (final d in selectedDates) {
        add(d);
      }
    }
    if (all.isEmpty) add(bookingDate);
    all.sort((a, b) => a.compareTo(b));
    return all;
  }

  /// True when this booking covers more than one working day.
  bool get isMultiWork => workDates.length > 1;

  /// The date the client is expected to settle. Payment is only collected once
  /// EVERY work is finished, so this is the LAST work date — which may fall in
  /// a future month even though earlier works are already done.
  DateTime get paymentDueDate {
    final dates = workDates;
    final last = dates.isNotEmpty ? dates.last : bookingDate;
    return DateTime(last.year, last.month, last.day);
  }

  /// True while some work is still outstanding, i.e. the final work date has
  /// not passed yet. The balance stays receivable until then.
  bool get hasPendingWork {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    return !paymentDueDate.isBefore(todayStart);
  }

  /// The true outstanding balance for this booking.
  /// Formula: totalPrice − discountAmount − advanceAmount − collectedAmount.
  /// The balance is only treated as collected once ALL works are complete —
  /// keyed off the LAST work date, not the first, so a booking that is part
  /// done this month and part due next month stays outstanding.
  double get balanceDue {
    if (!hasPendingWork) {
      return 0.0;
    }
    return (totalPrice - discountAmount - advanceAmount - collectedAmount)
        .clamp(0.0, double.infinity)
        .toDouble();
  }

  /// True when the balance has been fully settled.
  bool get isFullyPaid => balanceDue <= 0;

  /// False for bookings entered by the users listed in
  /// core/config/sales_rules.dart — those stay out of every sales total.
  // Prefer the server's per-booking verdict; fall back to the local list.
  bool get countsTowardSales =>
      serverCountsTowardSales ?? rules.countsTowardSales(createdBy: createdBy);

  bool get hasInvoiceNumber => invoiceNumber.trim().isNotEmpty;

  String get displayBookingNumber {
    final explicitNumber = bookingNumber.trim();
    if (explicitNumber.isNotEmpty) return explicitNumber;
    return _numericBookingId(id);
  }

  /// All unique assigned team members across the booking and its sub-items,
  /// with merged works and fallback driver inclusion if assigned.
  List<BookingAssignment> get allAssignedStaff {
    final merged = <BookingAssignment>[];
    final seen = <String>{};

    void addAssignment(BookingAssignment a) {
      final name = a.artistName.trim();
      if (name.isEmpty) return;
      final key = a.employeeId.trim().isNotEmpty
          ? a.employeeId.trim()
          : '${name.toLowerCase()}::${a.roleType.trim().toLowerCase()}';
      if (key.isEmpty) return;

      if (seen.contains(key)) {
        // Merge works if already in list
        final idx = merged.indexWhere((e) =>
            (e.employeeId.isNotEmpty && e.employeeId == a.employeeId) ||
            (e.artistName.trim().toLowerCase() == name.toLowerCase()));
        if (idx != -1 && a.works.isNotEmpty) {
          final existing = merged[idx];
          final combinedWorks = {...existing.works, ...a.works}.toList();
          merged[idx] = BookingAssignment(
            employeeId: existing.employeeId,
            artistName: existing.artistName,
            role: existing.role.isNotEmpty ? existing.role : a.role,
            specialization: existing.specialization.isNotEmpty
                ? existing.specialization
                : a.specialization,
            works: combinedWorks,
            phone: existing.phone.isNotEmpty ? existing.phone : a.phone,
            type: existing.type.isNotEmpty ? existing.type : a.type,
            roleType: existing.roleType.isNotEmpty ? existing.roleType : a.roleType,
          );
        }
        return;
      }

      seen.add(key);
      merged.add(a);
    }

    for (final a in assignedStaff) {
      addAssignment(a);
    }
    for (final item in bookingItems) {
      for (final a in item.assignedStaff) {
        addAssignment(a);
      }
    }

    // Include driver if assigned and not already in list
    if (driverName.trim().isNotEmpty) {
      final driverNameClean = driverName.trim();
      final hasDriver = merged.any((a) =>
          a.roleType.toLowerCase() == 'driver' ||
          a.artistName.trim().toLowerCase() == driverNameClean.toLowerCase() ||
          (driverId.isNotEmpty && a.employeeId == driverId));
      if (!hasDriver) {
        merged.add(
          BookingAssignment(
            employeeId: driverId,
            artistName: driverNameClean,
            role: 'Driver',
            specialization: 'Fleet',
            works: const ['Fleet & Transport'],
            phone: '',
            type: 'fleet',
            roleType: 'driver',
          ),
        );
      }
    }

    return merged;
  }

  List<BookingDisplayEntry> get displayEntries {
    final fallbackDates = selectedDates.isNotEmpty
        ? selectedDates
        : <DateTime>[bookingDate];

    if (bookingItems.isEmpty) {
      final double primaryDateTotal =
          fallbackDates.length <= 1
              ? totalPrice
              : (totalPrice - ((fallbackDates.length - 1) * 3000)).clamp(
                  0,
                  double.infinity,
                ).toDouble();
      return [
        BookingDisplayEntry(
          id: '$id::0',
          booking: this,
          bookingItemIndex: -1,
          service: service,
          eventSlot: eventSlot,
          calendarDate: fallbackDates.first,
          selectedDates: [fallbackDates.first],
          allSelectedDates: fallbackDates,
          totalPrice: primaryDateTotal,
          advanceAmount: fallbackDates.length <= 1
              ? advanceAmount
              : advanceAmount / fallbackDates.length,
          serviceStart: DateTime(
            fallbackDates.first.year,
            fallbackDates.first.month,
            fallbackDates.first.day,
            serviceStart.hour,
            serviceStart.minute,
          ),
          serviceEnd: DateTime(
            fallbackDates.first.year,
            fallbackDates.first.month,
            fallbackDates.first.day,
            serviceEnd.hour,
            serviceEnd.minute,
          ),
          assignedStaff: assignedStaff,
        ),
        for (var dateIndex = 1; dateIndex < fallbackDates.length; dateIndex++)
          BookingDisplayEntry(
            id: '$id::0::$dateIndex',
            booking: this,
            bookingItemIndex: -1,
            service: service,
            eventSlot: eventSlot,
            calendarDate: fallbackDates[dateIndex],
            selectedDates: [fallbackDates[dateIndex]],
            allSelectedDates: fallbackDates,
            totalPrice: primaryDateTotal,
            advanceAmount: advanceAmount / fallbackDates.length,
            serviceStart: DateTime(
              fallbackDates[dateIndex].year,
              fallbackDates[dateIndex].month,
              fallbackDates[dateIndex].day,
              serviceStart.hour,
              serviceStart.minute,
            ),
            serviceEnd: DateTime(
              fallbackDates[dateIndex].year,
              fallbackDates[dateIndex].month,
              fallbackDates[dateIndex].day,
              serviceEnd.hour,
              serviceEnd.minute,
            ),
            assignedStaff: assignedStaff,
          ),
      ];
    }

    return bookingItems.asMap().entries.map((entry) {
      final index = entry.key;
      final item = entry.value;
      final itemDates = item.selectedDates.isNotEmpty
          ? item.selectedDates
          : fallbackDates;
      final anchorDate = itemDates.isNotEmpty ? itemDates.first : bookingDate;
      // Use the per-item startTime/endTime if set; otherwise inherit from the
      // booking-level serviceStart / serviceEnd. This prevents one item's time
      // from bleeding into all other items.
      final parsedItemStart = _parseHhmm(item.startTime);
      final parsedItemEnd = _parseHhmm(item.endTime);
      final effectiveStartH = parsedItemStart?.hour ?? serviceStart.hour;
      final effectiveStartM = parsedItemStart?.minute ?? serviceStart.minute;
      final effectiveEndH = parsedItemEnd?.hour ?? serviceEnd.hour;
      final effectiveEndM = parsedItemEnd?.minute ?? serviceEnd.minute;
      return [
        BookingDisplayEntry(
          id: '$id::$index::0',
          booking: this,
          bookingItemIndex: index,
          service: item.service,
          eventSlot: item.eventSlot,
          calendarDate: anchorDate,
          selectedDates: [anchorDate],
          allSelectedDates: itemDates,
          totalPrice: item.totalPrice,
          advanceAmount: item.advanceAmount,
          serviceStart: DateTime(
            anchorDate.year,
            anchorDate.month,
            anchorDate.day,
            effectiveStartH,
            effectiveStartM,
          ),
          serviceEnd: DateTime(
            anchorDate.year,
            anchorDate.month,
            anchorDate.day,
            effectiveEndH,
            effectiveEndM,
          ),
          assignedStaff: item.assignedStaff,
        ),
        for (var dateIndex = 1; dateIndex < itemDates.length; dateIndex++)
          BookingDisplayEntry(
            id: '$id::$index::$dateIndex',
            booking: this,
            bookingItemIndex: index,
            service: item.service,
            eventSlot: item.eventSlot,
            calendarDate: itemDates[dateIndex],
            selectedDates: [itemDates[dateIndex]],
            allSelectedDates: itemDates,
            totalPrice: item.totalPrice,
            advanceAmount: item.advanceAmount,
            serviceStart: DateTime(
              itemDates[dateIndex].year,
              itemDates[dateIndex].month,
              itemDates[dateIndex].day,
              effectiveStartH,
              effectiveStartM,
            ),
            serviceEnd: DateTime(
              itemDates[dateIndex].year,
              itemDates[dateIndex].month,
              itemDates[dateIndex].day,
              effectiveEndH,
              effectiveEndM,
            ),
            assignedStaff: item.assignedStaff,
          ),
      ];
    }).expand((entries) => entries).toList();
  }

  // ── One work per package line ───────────────────────────────────────────────
  // A booking without package lines on several dates (the old Add Booking, the client booking form), or one package line on
  // several dates, keeps ONE time, team, status, outfit, map and notes for all those dates, so typing one date's details
  // changed the other dates (2026-12-22: a bride with works on 26 and 27 Dec). The editors (Manage Booking, the calendar's
  // work popup) first give each such date its own package line (withOneWorkPerItem), so what is typed for a date stays on it.

  /// The dates of each work group of [displayEntries], in order: one list per package line, or one for a booking without any.
  List<List<DateTime>> get _workDateGroups {
    final fallback = selectedDates.isNotEmpty ? selectedDates : <DateTime>[bookingDate];
    if (bookingItems.isEmpty) return [fallback];
    return [for (final it in bookingItems) it.selectedDates.isNotEmpty ? it.selectedDates : fallback];
  }

  /// Whether some date shares its details with another date of this booking (see above).
  bool get datesShareOneRecord => _workDateGroups.any((dates) => dates.length > 1);

  /// This booking with each date of a shared record as its own package line; the same booking when no date shares.
  ///
  /// Every line keeps the details the shared record had (a date's own map from [dateMaps]). The bill stays the same: the
  /// first date keeps the package, its price, the advance and the add-ons (the booking's own add-ons move onto it, as a
  /// booking of several lines bills add-ons per line); each further date is a custom line of the same service (no package, so
  /// the server keeps its price) at the ₹3,000 extra-date charge a booking without lines was billed, or ₹0 for a further date
  /// of a package line (billed once).
  Booking withOneWorkPerItem() {
    if (!datesShareOneRecord) return this;
    String two(int v) => v.toString().padLeft(2, '0');
    String hhmm(DateTime t) => '${two(t.hour)}:${two(t.minute)}';
    final items = <BookingItem>[];
    if (bookingItems.isEmpty) {
      final dates = _workDateGroups.first;
      final addonsTotal = addons.fold<double>(0, (sum, a) => sum + a.amount * a.persons);
      final packageTotal = totalPrice > addonsTotal ? totalPrice - addonsTotal : 0.0;
      final extras = dates.length - 1;
      final extraEach = packageTotal >= _extraDateCharge * extras ? _extraDateCharge : 0.0;
      final outfit = outfitDetails.trim().isNotEmpty
          ? outfitDetails
          : outfitLooks.map((l) => l.outfitDetails.trim()).where((o) => o.isNotEmpty).join(' | ');
      for (var i = 0; i < dates.length; i++) {
        final d = dates[i];
        final dayMap = (dateMaps['${d.year}-${two(d.month)}-${two(d.day)}'] ?? '').trim();
        items.add(
          BookingItem(
            packageId: i == 0 ? packageId : '',
            service: service,
            eventSlot: eventSlot,
            selectedDates: [d],
            totalPrice: i == 0 ? packageTotal - extraEach * extras : extraEach,
            advanceAmount: i == 0 ? advanceAmount : 0,
            assignedStaff: assignedStaff,
            outfitDetails: outfit,
            mapUrl: dayMap.isNotEmpty ? dayMap : mapUrl,
            startTime: hhmm(serviceStart),
            endTime: hhmm(serviceEnd),
            travelMode: travelMode,
            travelTime: travelTime,
            travelDistanceKm: travelDistanceKm,
            requiredRoomDetail: requiredRoomDetail,
            staffInstructions: staffInstructions,
            internalRemarks: internalRemarks,
            districtId: districtId,
            regionId: regionId,
          ),
        );
      }
    } else {
      final groups = _workDateGroups;
      for (var k = 0; k < bookingItems.length; k++) {
        final it = bookingItems[k];
        final dates = groups[k];
        for (var j = 0; j < dates.length; j++) {
          items.add(
            j == 0
                ? it.copyWith(selectedDates: [dates[j]])
                : it.copyWith(
                    packageId: '',
                    selectedDates: [dates[j]],
                    totalPrice: 0,
                    advanceAmount: 0,
                    addons: const <BookingAddon>[],
                  ),
          );
        }
      }
    }
    if (addons.isNotEmpty) {
      items[0] = items[0].copyWith(addons: [...items[0].addons, ...addons]);
    }
    return copyWith(bookingItems: items, addons: const <BookingAddon>[]);
  }

  /// The package line of [withOneWorkPerItem] that holds the work of [entryId] (an id of [displayEntries]); −1 when no date
  /// shares its record or the id is not one of this booking's works.
  int oneWorkPerItemIndex(String? entryId) {
    if (entryId == null || !datesShareOneRecord || !entryId.startsWith('$id::')) return -1;
    final parts = entryId.substring(id.length + 2).split('::');
    final group = int.tryParse(parts[0]);
    final day = parts.length > 1 ? int.tryParse(parts[1]) : 0;
    final groups = _workDateGroups;
    if (group == null || day == null || group < 0 || group >= groups.length || day < 0 || day >= groups[group].length) {
      return -1;
    }
    var index = day;
    for (var g = 0; g < group; g++) {
      index += groups[g].length;
    }
    return index;
  }

  /// [entryId] as the id of the same work in [withOneWorkPerItem]'s [displayEntries] (unchanged when no date shares).
  String? oneWorkPerItemEntryId(String? entryId) {
    final index = oneWorkPerItemIndex(entryId);
    return index < 0 ? entryId : '$id::$index::0';
  }

  /// The id of [displayEntries] whose work is package line [line] of [withOneWorkPerItem] (the reverse of
  /// [oneWorkPerItemIndex]), so a link to a line of the split booking opens that work.
  String workLineEntryId(int line) {
    if (!datesShareOneRecord) return '$id::$line::0';
    final groups = _workDateGroups;
    var rest = line;
    for (var g = 0; g < groups.length; g++) {
      if (rest < groups[g].length) {
        if (bookingItems.isEmpty) return rest == 0 ? '$id::0' : '$id::0::$rest';
        return '$id::$g::$rest';
      }
      rest -= groups[g].length;
    }
    return '$id::$line::0';
  }

  static String _dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// The indexes of the package lines on [day] ('YYYY-MM-DD') that [employeeId] is on, else all of the day's lines.
  List<int> _artistDayLines(Booking b, String day, String employeeId) {
    final fallback = b.selectedDates.isNotEmpty ? b.selectedDates : <DateTime>[b.bookingDate];
    final onDay = [
      for (var i = 0; i < b.bookingItems.length; i++)
        if ((b.bookingItems[i].selectedDates.isNotEmpty ? b.bookingItems[i].selectedDates : fallback)
            .any((d) => _dayKey(d) == day))
          i,
    ];
    final mine = [
      for (final i in onDay)
        if (employeeId.isNotEmpty && b.bookingItems[i].assignedStaff.any((s) => s.employeeId == employeeId)) i,
    ];
    return mine.isNotEmpty ? mine : onDay;
  }

  /// This booking as [employeeId] sees her work on [day] ('YYYY-MM-DD') in My Works: with several package lines, the day's line
  /// she is on (else the day's first line) gives the work's own service, slot, status, map, outfit, notes, room and travel; a
  /// booking without lines shows that day's own map. For SHOWING only: never save it (save the booking itself).
  Booking forArtistDay(String day, String employeeId) {
    if (bookingItems.length <= 1) {
      final dayMap = (dateMaps[day] ?? '').trim();
      return bookingItems.isEmpty && dayMap.isNotEmpty ? copyWith(mapUrl: dayMap) : this;
    }
    final lines = _artistDayLines(this, day, employeeId);
    if (lines.isEmpty) return this;
    final line = bookingItems[lines.first];
    final dayMap = (dateMaps[day] ?? '').trim();
    final map = line.mapUrl.trim().isNotEmpty ? line.mapUrl : (dayMap.isNotEmpty ? dayMap : mapUrl);
    // Lines made before work details were kept per line carry none: those read the booking's (as Manage Booking does).
    final ownDetail = bookingItems.any((it) =>
        it.travelMode.trim().isNotEmpty ||
        it.travelTime.trim().isNotEmpty ||
        it.requiredRoomDetail.trim().isNotEmpty ||
        it.staffInstructions.trim().isNotEmpty ||
        it.internalRemarks.trim().isNotEmpty ||
        it.outfitDetails.trim().isNotEmpty ||
        it.mapUrl.trim().isNotEmpty);
    final outfit = line.outfitDetails.trim();
    return copyWith(
      // the booking's add-ons and this work's own (a booking of several lines keeps add-ons on its lines)
      addons: [...addons, ...line.addons],
      service: line.service.trim().isNotEmpty ? line.service : service,
      eventSlot: line.eventSlot.trim().isNotEmpty ? line.eventSlot : eventSlot,
      status: line.status.trim().isNotEmpty ? line.status : status,
      mapUrl: map,
      outfitDetails: ownDetail ? outfit : outfitDetails,
      outfitLooks: !ownDetail
          ? outfitLooks
          : outfit.isEmpty
          ? const <OutfitLook>[]
          : [OutfitLook(outfitDetails: outfit, mapUrl: line.mapUrl)],
      requiredRoomDetail: ownDetail ? line.requiredRoomDetail : requiredRoomDetail,
      staffInstructions: ownDetail ? line.staffInstructions : staffInstructions,
      internalRemarks: ownDetail ? line.internalRemarks : internalRemarks,
      travelMode: ownDetail ? line.travelMode : travelMode,
      travelTime: ownDetail ? line.travelTime : travelTime,
      travelDistanceKm: ownDetail ? line.travelDistanceKm : travelDistanceKm,
    );
  }

  /// The package line of [employeeId]'s work on [day] ('YYYY-MM-DD') in a booking of several lines (as [forArtistDay] shows
  /// it); −1 for a booking of one line or none.
  int artistDayLine(String day, String employeeId) {
    if (bookingItems.length <= 1) return -1;
    final lines = _artistDayLines(this, day, employeeId);
    return lines.isEmpty ? -1 : lines.first;
  }

  /// This booking with an add-on taken off ([remove]) and/or put on ([add]) where it belongs: an add-on is changed where it
  /// is kept (the booking's own list, else package line [line]'s); a new one goes on [line] when given (a booking of several
  /// lines bills add-ons per line), else on the booking. The total moves by the difference (the server recounts it anyway).
  Booking withAddonChange({BookingAddon? remove, BookingAddon? add, int line = -1}) {
    double worth(BookingAddon? a) => a == null ? 0 : a.amount * a.persons;
    int find(List<BookingAddon> list) => remove == null ? -1 : list.indexWhere((a) => identical(a, remove));
    final onLine = line >= 0 && line < bookingItems.length;
    final inBooking = find(addons);
    final inLine = onLine ? find(bookingItems[line].addons) : -1;
    List<BookingAddon> changed(List<BookingAddon> list, int at) {
      final next = [...list];
      if (at >= 0) {
        if (add != null) {
          next[at] = add;
        } else {
          next.removeAt(at);
        }
      } else if (add != null) {
        next.add(add);
      }
      return next;
    }

    final delta = worth(add) - ((inBooking >= 0 || inLine >= 0) ? worth(remove) : 0);
    if (inBooking < 0 && (inLine >= 0 || (remove == null && onLine))) {
      final items = [...bookingItems];
      items[line] = items[line].copyWith(addons: changed(items[line].addons, inLine));
      return copyWith(bookingItems: items, totalPrice: totalPrice + delta);
    }
    if (inBooking < 0 && remove != null && add == null) return this; // not on this booking any more
    return copyWith(addons: changed(addons, inBooking), totalPrice: totalPrice + delta);
  }

  /// This booking with [status] for the booking AND each of its works (package lines): a decision on the whole booking (accepting
  /// or turning down a request). A line keeping the status it had would still show it on the calendar, which reads the line's.
  Booking withStatusForAllWorks(String status) => copyWith(
    status: status,
    bookingItems: [for (final it in bookingItems) it.status.trim().isEmpty ? it : it.copyWith(status: status)],
  );

  /// What the artist's timer saves when [employeeId] finishes her work on [day] ('YYYY-MM-DD'). With several works (package
  /// lines, or dates sharing one record, which first get their own lines as in [withOneWorkPerItem]) only that day's lines she
  /// is on (all of the day's lines when she is on none) are completed, and the booking itself once every line is done; the
  /// other days stay on her list. A booking of one work is completed as before.
  Booking completeArtistDay(String day, String employeeId) {
    final b = withOneWorkPerItem();
    final lines = b.bookingItems.length > 1 ? _artistDayLines(b, day, employeeId) : const <int>[];
    if (lines.isEmpty) {
      return b.copyWith(
        status: 'completed',
        bookingItems: [for (final it in b.bookingItems) it.copyWith(status: 'completed')],
      );
    }
    final items = [
      for (var i = 0; i < b.bookingItems.length; i++)
        lines.contains(i) ? b.bookingItems[i].copyWith(status: 'completed') : b.bookingItems[i],
    ];
    const over = {'completed', 'cancelled', 'canceled', 'rejected', 'lost'};
    final allDone = items.every(
      (it) => over.contains((it.status.trim().isEmpty ? b.status : it.status).trim().toLowerCase()),
    );
    return b.copyWith(bookingItems: items, status: allDone ? 'completed' : b.status);
  }

  /// What the visit card saves when leads of [day] ('YYYY-MM-DD') have closed their work ([closedLeads]: their employee ids).
  /// With several works, only that day's lines whose lead has closed are completed; the other days stay to be done, and the
  /// booking itself is completed once every line is over or [bookingDone] (the server: last day, every lead closed). Null:
  /// nothing to save.
  Booking? completeVisitDay(String day, Set<String> closedLeads, {required bool bookingDone}) {
    if (status.trim().toLowerCase() == 'completed') return null;
    final b = withOneWorkPerItem();
    if (b.bookingItems.length <= 1 && !bookingDone) return null;
    const over = {'completed', 'cancelled', 'canceled', 'rejected', 'lost'};
    String stateOf(BookingItem it) => (it.status.trim().isEmpty ? b.status : it.status).trim().toLowerCase();
    // the line's lead, as the server picks it: the staff marked 'lead', else its first artist
    String leadOf(BookingItem it) {
      final staff = it.assignedStaff.isNotEmpty ? it.assignedStaff : b.assignedStaff;
      final artists = staff.where((s) => s.roleType != 'driver' && s.employeeId.isNotEmpty);
      return (artists.where((s) => s.roleType == 'lead').firstOrNull ?? artists.firstOrNull)?.employeeId ?? '';
    }

    final onDay = _artistDayLines(b, day, '');
    var changed = false;
    final items = [
      for (var i = 0; i < b.bookingItems.length; i++)
        if (onDay.contains(i) &&
            !over.contains(stateOf(b.bookingItems[i])) &&
            stateOf(b.bookingItems[i]) != 'postponed' &&
            (bookingDone || closedLeads.contains(leadOf(b.bookingItems[i]))))
          () {
            changed = true;
            return b.bookingItems[i].copyWith(status: 'completed');
          }()
        else
          b.bookingItems[i],
    ];
    if (!changed && !bookingDone) return null;
    final allDone = bookingDone || items.every((it) => over.contains(stateOf(it)));
    return b.copyWith(bookingItems: items, status: allDone ? 'completed' : b.status);
  }

  factory Booking.fromJson(Map<String, dynamic> json) {
    final parsedSelectedDates = ((json['selectedDates'] as List?) ?? const [])
        .map(_parseDateOnlyValue)
        .toList();
    final parsedBookingDate = json['bookingDate'] != null
        ? _parseDateOnlyValue(json['bookingDate'])
        : DateTime.now();

    return Booking(
      id: json['_id'] as String? ?? json['id'] as String? ?? '',
      bookingNumber: json['bookingNumber'] as String? ?? '',
      invoiceNumber: json['invoiceNumber'] as String? ?? '',
      invoiceDate: json['invoiceDate'] != null
          ? DateTime.tryParse(json['invoiceDate'] as String)?.toLocal()
          : null,
      packageId: json['packageId'] as String? ?? '',
      regionId: json['regionId'] as String? ?? '',
      districtId: json['districtId'] as String? ?? '',
      driverId: json['driverId'] as String? ?? '',
      vehicleId: json['vehicleId'] as String? ?? '',
      customerName: json['customerName'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      address: json['address'] as String? ?? '',
      pincode: json['pincode'] as String? ?? '',
      email: json['email'] as String? ?? '',
      legacyBooking: json['legacyBooking'] as bool? ?? false,
      service: json['service'] as String? ?? '',
      region: json['region'] as String? ?? '',
      district: json['district'] as String? ?? '',
      culture: json['culture'] as String? ?? '',
      driverName: json['driverName'] as String? ?? '',
      status: json['status'] as String? ?? 'pending',
      mapUrl: json['mapUrl'] as String? ?? '',
      dateMaps: (json['dateMaps'] as Map?)
              ?.map((k, v) => MapEntry(k.toString(), (v ?? '').toString())) ??
          const {},
      travelMode: json['travelMode'] as String? ?? '',
      travelTime: json['travelTime'] as String? ?? '',
      travelDistanceKm: (json['travelDistanceKm'] as num?)?.toDouble() ?? 0,
      tripStatus: json['tripStatus'] as String? ?? 'unassigned',
      startKm: (json['startKm'] as num?)?.toDouble(),
      endKm: (json['endKm'] as num?)?.toDouble(),
      eventSlot: json['eventSlot'] as String? ?? '',
      requiredRoomDetail: json['requiredRoomDetail'] as String? ?? '',
      secondaryContact: json['secondaryContact'] as String? ?? '',
      outfitDetails: json['outfitDetails'] as String? ?? '',
      referenceImages: ((json['referenceImages'] as List?) ?? const [])
          .map((e) => e.toString())
          .where((e) => e.trim().isNotEmpty)
          .toList(),
      captureStaffDetails: json['captureStaffDetails'] as String? ?? '',
      temporaryStaffDetails: json['temporaryStaffDetails'] as String? ?? '',
      staffInstructions: json['staffInstructions'] as String? ?? '',
      internalRemarks: json['internalRemarks'] as String? ?? '',
      contentCreationRequired:
          json['contentCreationRequired'] as bool? ?? false,
      influencerWork: json['influencerWork'] == true,
      workType: workTypeOf(json['workType'] as String?),
      valueGiven: (json['valueGiven'] as num?)?.toDouble() ?? 0,
      influencerHandle: json['influencerHandle'] as String? ?? '',
      shootId: json['shootId'] == null ? null : (json['shootId'] is Map ? (json['shootId'] as Map)['_id'] : json['shootId']).toString(),
      bookingDate: parsedSelectedDates.isNotEmpty
          ? parsedSelectedDates.first
          : parsedBookingDate,
      selectedDates: parsedSelectedDates,
      serviceStart: _parseLocalTime(json['serviceStart'] as String?),
      serviceEnd: _parseLocalTime(json['serviceEnd'] as String?),
      totalPrice: (json['totalPrice'] as num?)?.toDouble() ?? 0.0,
      advanceAmount: (json['advanceAmount'] as num?)?.toDouble() ?? 0.0,
      discountAmount: (json['discountAmount'] as num?)?.toDouble() ?? 0.0,
      discountType: json['discountType'] as String? ?? 'inr',
      discountValue: (json['discountValue'] as num?)?.toDouble() ?? 0.0,
      discountReason: (json['discountReason'] ?? json['discountNote'] ?? '').toString(),
      collectedAmount: (json['collectedAmount'] as num?)?.toDouble() ?? 0.0,
      duplicateCount: (json['duplicateCount'] as num?)?.toInt() ?? 0,
      leadId: json['leadId'] as String?,
      salesPersonId: json['salesPersonId'] is Map
          ? (json['salesPersonId']['_id'] as String? ?? '')
          : json['salesPersonId'] as String?,
      assignedStaff: ((json['assignedStaff'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(BookingAssignment.fromJson)
          .toList(),
      addons: ((json['addons'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(BookingAddon.fromJson)
          .toList(),
      bookingItems: ((json['bookingItems'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(BookingItem.fromJson)
          .toList(),
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String).toLocal()
          : null,
      pocId: json['pocId'] as String? ?? '',
      pocName: json['pocName'] as String? ?? '',
      pocPhone: json['pocPhone'] as String? ?? '',
      paymentMode: json['paymentMode'] as String? ?? '',
      advanceScreenshotUrl: json['advanceScreenshotUrl'] as String? ?? '',
      hsnCode: json['hsnCode'] as String? ?? '998361',
      outfitLooks: _parseOutfitLooks(json),
      createdByName: json['createdByName'] as String? ?? '',
      reviewUrl: json['reviewUrl'] as String? ?? '',
      driverDay: DriverDayResult.fromJson(json['driverDay']),
      artistPick: json['artistPick'] is Map ? (json['artistPick'] as Map).cast<String, dynamic>() : null,
      serverCountsTowardSales: json['countsTowardSales'] as bool?,
      createdBy: json['createdBy'] is Map
          ? (json['createdBy']['_id'] as String? ?? '')
          : (json['createdBy'] as String? ?? ''),
      artistTripOtp: json['artistTripOtp'] as String?,
      artistOtpVerifiedAt: json['artistOtpVerifiedAt'] != null
          ? DateTime.tryParse(json['artistOtpVerifiedAt'] as String)?.toLocal()
          : null,
      advanceStatus: json['advanceStatus'] as String? ?? '',
      advanceHistory: ((json['advanceHistory'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(AdvanceChange.fromJson)
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'bookingNumber': bookingNumber,
      'customerName': customerName,
      'packageId': packageId,
      'regionId': regionId,
      'districtId': districtId,
      'driverId': driverId,
      'vehicleId': vehicleId,
      'phone': phone,
      'address': address,
      'pincode': pincode,
      'email': email,
      'legacyBooking': legacyBooking,
      'service': service,
      'region': region,
      'district': district,
      'culture': culture,
      'driverName': driverName,
      'status': status,
      'mapUrl': mapUrl,
      'dateMaps': dateMaps,
      'travelMode': travelMode,
      'travelTime': travelTime,
      'travelDistanceKm': travelDistanceKm,
      'eventSlot': eventSlot,
      'requiredRoomDetail': requiredRoomDetail,
      'secondaryContact': secondaryContact,
      'captureStaffDetails': captureStaffDetails,
      'temporaryStaffDetails': temporaryStaffDetails,
      'staffInstructions': staffInstructions,
      'internalRemarks': internalRemarks,
      'contentCreationRequired': contentCreationRequired,
      'influencerWork': influencerWork,
      'workType': workType,
      'influencerHandle': influencerHandle,
      if ((workType == 'marketing_shoot' || workType == 'influencer') && shootId != null) 'shootId': shootId,
      'bookingDate': _formatDateOnly(bookingDate),
      'selectedDates': selectedDates.map(_formatDateOnly).toList(),
      'serviceStart': serviceStart.toUtc().toIso8601String(),
      'serviceEnd': serviceEnd.toUtc().toIso8601String(),
      'totalPrice': totalPrice,
      'advanceAmount': advanceAmount,
      'discountAmount': discountAmount,
      'discountType': discountType,
      'discountValue': discountValue,
      'discountReason': discountReason,
      'duplicateCount': duplicateCount,
      if (leadId != null) 'leadId': leadId,
      if (salesPersonId != null) 'salesPersonId': salesPersonId,
      'assignedStaff': assignedStaff.map((item) => item.toJson()).toList(),
      'addons': addons.map((item) => item.toJson()).toList(),
      'bookingItems': bookingItems.map((item) => item.toJson()).toList(),
      'createdAt': createdAt?.toIso8601String(),
      'pocId': pocId,
      'pocName': pocName,
      'pocPhone': pocPhone,
      'paymentMode': paymentMode,
      'advanceScreenshotUrl': advanceScreenshotUrl,
      'hsnCode': hsnCode,
      'outfitLooks': outfitLooks.map((l) => l.toJson()).toList(),
      // Keep legacy field in sync so old PDF/print code still works
      'outfitDetails': outfitLooks.isEmpty
          ? outfitDetails
          : outfitLooks.map((l) => l.outfitDetails).where((s) => s.isNotEmpty).join(' | '),
      'referenceImages': referenceImages,
      if (artistTripOtp != null && artistTripOtp!.isNotEmpty)
        'artistTripOtp': artistTripOtp,
      if (artistOtpVerifiedAt != null)
        'artistOtpVerifiedAt': artistOtpVerifiedAt!.toIso8601String(),
    };
  }

  Booking copyWith({
    String? id,
    String? bookingNumber,
    String? packageId,
    String? regionId,
    String? districtId,
    String? driverId,
    String? vehicleId,
    String? customerName,
    String? phone,
    String? address,
    String? pincode,
    String? email,
    bool? legacyBooking,
    String? service,
    String? region,
    String? district,
    String? culture,
    String? driverName,
    String? status,
    String? mapUrl,
    Map<String, String>? dateMaps,
    String? travelMode,
    String? travelTime,
    double? travelDistanceKm,
    String? eventSlot,
    String? requiredRoomDetail,
    String? secondaryContact,
    String? outfitDetails,
    List<String>? referenceImages,
    String? captureStaffDetails,
    String? temporaryStaffDetails,
    String? staffInstructions,
    String? internalRemarks,
    bool? contentCreationRequired,
    bool? influencerWork,
    String? workType,
    double? valueGiven,
    String? influencerHandle,
    String? shootId,
    DateTime? bookingDate,
    List<DateTime>? selectedDates,
    DateTime? serviceStart,
    DateTime? serviceEnd,
    double? totalPrice,
    double? advanceAmount,
    double? discountAmount,
    String? discountType,
    double? discountValue,
    String? discountReason,
    int? duplicateCount,
    String? leadId,
    String? salesPersonId,
    List<BookingAssignment>? assignedStaff,
    List<BookingAddon>? addons,
    List<BookingItem>? bookingItems,
    DateTime? createdAt,
    String? pocId,
    String? pocName,
    String? pocPhone,
    double? collectedAmount,
    String? paymentMode,
    String? advanceScreenshotUrl,
    String? hsnCode,
    List<OutfitLook>? outfitLooks,
    String? createdByName,
    String? createdBy,
    String? reviewUrl,
    DriverDayResult? driverDay,
    String? artistTripOtp,
    DateTime? artistOtpVerifiedAt,
    String? advanceStatus,
    List<AdvanceChange>? advanceHistory,
  }) {
    return Booking(
      id: id ?? this.id,
      bookingNumber: bookingNumber ?? this.bookingNumber,
      invoiceNumber: invoiceNumber,
      invoiceDate: invoiceDate,
      packageId: packageId ?? this.packageId,
      regionId: regionId ?? this.regionId,
      districtId: districtId ?? this.districtId,
      driverId: driverId ?? this.driverId,
      vehicleId: vehicleId ?? this.vehicleId,
      customerName: customerName ?? this.customerName,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      pincode: pincode ?? this.pincode,
      email: email ?? this.email,
      legacyBooking: legacyBooking ?? this.legacyBooking,
      service: service ?? this.service,
      region: region ?? this.region,
      district: district ?? this.district,
      culture: culture ?? this.culture,
      driverName: driverName ?? this.driverName,
      status: status ?? this.status,
      mapUrl: mapUrl ?? this.mapUrl,
      dateMaps: dateMaps ?? this.dateMaps,
      travelMode: travelMode ?? this.travelMode,
      travelTime: travelTime ?? this.travelTime,
      travelDistanceKm: travelDistanceKm ?? this.travelDistanceKm,
      tripStatus: tripStatus,
      startKm: startKm,
      endKm: endKm,
      eventSlot: eventSlot ?? this.eventSlot,
      requiredRoomDetail: requiredRoomDetail ?? this.requiredRoomDetail,
      secondaryContact: secondaryContact ?? this.secondaryContact,
      outfitDetails: outfitDetails ?? this.outfitDetails,
      referenceImages: referenceImages ?? this.referenceImages,
      captureStaffDetails: captureStaffDetails ?? this.captureStaffDetails,
      temporaryStaffDetails:
          temporaryStaffDetails ?? this.temporaryStaffDetails,
      staffInstructions: staffInstructions ?? this.staffInstructions,
      internalRemarks: internalRemarks ?? this.internalRemarks,
      contentCreationRequired:
          contentCreationRequired ?? this.contentCreationRequired,
      influencerWork: influencerWork ?? this.influencerWork,
      workType: workType ?? this.workType,
      valueGiven: valueGiven ?? this.valueGiven,
      influencerHandle: influencerHandle ?? this.influencerHandle,
      shootId: shootId ?? this.shootId,
      bookingDate: bookingDate ?? this.bookingDate,
      selectedDates: selectedDates ?? this.selectedDates,
      serviceStart: serviceStart ?? this.serviceStart,
      serviceEnd: serviceEnd ?? this.serviceEnd,
      totalPrice: totalPrice ?? this.totalPrice,
      advanceAmount: advanceAmount ?? this.advanceAmount,
      discountAmount: discountAmount ?? this.discountAmount,
      discountType: discountType ?? this.discountType,
      discountValue: discountValue ?? this.discountValue,
      discountReason: discountReason ?? this.discountReason,
      duplicateCount: duplicateCount ?? this.duplicateCount,
      leadId: leadId ?? this.leadId,
      salesPersonId: salesPersonId ?? this.salesPersonId,
      assignedStaff: assignedStaff ?? this.assignedStaff,
      addons: addons ?? this.addons,
      bookingItems: bookingItems ?? this.bookingItems,
      createdAt: createdAt ?? this.createdAt,
      pocId: pocId ?? this.pocId,
      pocName: pocName ?? this.pocName,
      pocPhone: pocPhone ?? this.pocPhone,
      collectedAmount: collectedAmount ?? this.collectedAmount,
      paymentMode: paymentMode ?? this.paymentMode,
      advanceScreenshotUrl: advanceScreenshotUrl ?? this.advanceScreenshotUrl,
      hsnCode: hsnCode ?? this.hsnCode,
      outfitLooks: outfitLooks ?? this.outfitLooks,
      createdByName: createdByName ?? this.createdByName,
      createdBy: createdBy ?? this.createdBy,
      reviewUrl: reviewUrl ?? this.reviewUrl,
      // Transient: only the copy a save returns carries it (never an old result).
      driverDay: driverDay,
      serverCountsTowardSales: serverCountsTowardSales,
      artistTripOtp: artistTripOtp ?? this.artistTripOtp,
      artistOtpVerifiedAt: artistOtpVerifiedAt ?? this.artistOtpVerifiedAt,
      advanceStatus: advanceStatus ?? this.advanceStatus,
      advanceHistory: advanceHistory ?? this.advanceHistory,
    );
  }
}

/// One correction made through "Edit advance" (server: Booking.advanceHistory).
class AdvanceChange {
  const AdvanceChange({
    required this.from,
    required this.to,
    this.reason = '',
    this.changedByName = '',
    this.changedAt,
  });

  final double from;
  final double to;
  final String reason;
  final String changedByName;
  final DateTime? changedAt;

  factory AdvanceChange.fromJson(Map<String, dynamic> json) => AdvanceChange(
        from: (json['from'] as num?)?.toDouble() ?? 0,
        to: (json['to'] as num?)?.toDouble() ?? 0,
        reason: json['reason'] as String? ?? '',
        changedByName: json['changedByName'] as String? ?? '',
        changedAt: json['changedAt'] is String
            ? DateTime.tryParse(json['changedAt'] as String)?.toLocal()
            : null,
      );
}

/// Parses `outfitLooks` from JSON, falling back to migrating the legacy
/// `outfitDetails` plain-text string into a single look entry.
List<OutfitLook> _parseOutfitLooks(Map<String, dynamic> json) {
  final raw = json['outfitLooks'];
  if (raw is List && raw.isNotEmpty) {
    return raw
        .whereType<Map<String, dynamic>>()
        .map(OutfitLook.fromJson)
        .toList();
  }
  // Legacy migration: turn old outfitDetails string into one look
  final legacy = json['outfitDetails'] as String? ?? '';
  if (legacy.isNotEmpty) {
    return [OutfitLook(outfitDetails: legacy)];
  }
  return const [];
}

String _numericBookingId(String value) {
  final normalizedValue = value.trim();
  if (normalizedValue.isEmpty) return '0000000000';
  if (RegExp(r'^\d+$').hasMatch(normalizedValue)) return normalizedValue;

  if (RegExp(r'^[a-fA-F0-9]+$').hasMatch(normalizedValue)) {
    try {
      final numericValue = BigInt.parse(normalizedValue, radix: 16).toString();
      return numericValue.length > 10
          ? numericValue.substring(numericValue.length - 10)
          : numericValue;
    } catch (_) {
      // Fall through to the generic digit-only cleanup.
    }
  }

  final digitsOnly = normalizedValue.replaceAll(RegExp(r'\D'), '');
  return digitsOnly.isNotEmpty ? digitsOnly : '0000000000';
}

DateTime _parseDateOnlyValue(dynamic raw) {
  final value = raw?.toString() ?? '';
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(value);
  if (match != null) {
    return DateTime(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
    );
  }

  final parsed = DateTime.tryParse(value)?.toLocal();
  if (parsed != null) {
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  return DateTime.now();
}

DateTime _parseLocalTime(String? raw) {
  if (raw == null || raw.isEmpty) return DateTime.now();
  // Always parse as UTC then convert to local so the IST (+5:30) offset is
  // correctly applied regardless of whether the server appends a 'Z' or not.
  final normalized = raw.endsWith('Z') ? raw : '${raw}Z';
  return DateTime.tryParse(normalized)?.toLocal() ?? DateTime.now();
}

String _formatDateOnly(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

/// What the server adds to a booking without package lines for each date after its first (bookingController EXTRA_DATE_AMOUNT).
const double _extraDateCharge = 3000;

/// Parses a "HH:mm" 24-h time string into hour and minute values.
/// Returns null if the string is empty or malformed.
({int hour, int minute})? _parseHhmm(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;
  final parts = raw.trim().split(':');
  if (parts.length < 2) return null;
  final h = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  if (h == null || m == null) return null;
  return (hour: h.clamp(0, 23), minute: m.clamp(0, 59));
}
