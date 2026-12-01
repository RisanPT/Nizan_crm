import 'package:nizan_crm/features/accounts/data/artist_collection.dart';
import 'package:nizan_crm/features/sales/data/lead.dart';
import 'package:nizan_crm/features/bookings/data/booking.dart';
import '../models/employee.dart';
import '../models/service_package.dart';
import '../models/district.dart';
import '../models/crm_user.dart';
import 'dashboard_report_service_stub.dart'
    if (dart.library.io) 'dashboard_report_service_mobile.dart'
    if (dart.library.html) 'dashboard_report_service_web.dart' as impl;

Future<void> downloadDashboardReport({
  required DateTime month,
  required List<Booking> bookings,
  required List<ServicePackage> packages,
  required List<Employee> employees,
  String reportType = 'executive',
  List<Lead> leads = const [],
  List<ArtistCollection> collections = const [],
  bool useEventDate = false,
  DateTime? startDate,
  DateTime? endDate,
  List<District> districts = const [],
  String? activeFilters,
}) {
  return impl.downloadDashboardReport(
    month: month,
    bookings: bookings,
    packages: packages,
    employees: employees,
    reportType: reportType,
    leads: leads,
    collections: collections,
    useEventDate: useEventDate,
    startDate: startDate,
    endDate: endDate,
    districts: districts,
    activeFilters: activeFilters,
  );
}

/// The same report as [downloadDashboardReport], as a CSV file (same
/// sections, columns and totals).
Future<void> downloadDashboardReportCsv({
  required DateTime month,
  required List<Booking> bookings,
  required List<ServicePackage> packages,
  required List<Employee> employees,
  String reportType = 'executive',
  List<Lead> leads = const [],
  List<ArtistCollection> collections = const [],
  bool useEventDate = false,
  DateTime? startDate,
  DateTime? endDate,
  List<District> districts = const [],
  String? activeFilters,
}) {
  return impl.downloadDashboardReportCsv(
    month: month,
    bookings: bookings,
    packages: packages,
    employees: employees,
    reportType: reportType,
    leads: leads,
    collections: collections,
    useEventDate: useEventDate,
    startDate: startDate,
    endDate: endDate,
    districts: districts,
    activeFilters: activeFilters,
  );
}

Future<void> downloadLeadsReport({
  required List<Lead> leads,
  String statusFilter = 'All',
  String sourceFilter = 'All',
  String searchQuery = '',
  List<CrmUser> users = const [],

  /// The dates [leads] were cut to, in words (said in the header) and as a file-name tag; null = not cut by date.
  String? periodLabel,
  String? fileTag,

  /// The Advanced filters on, in words ("Hot · Not booked · Event: 1 Dec 2026 – 31 Dec 2026"), said in the header; null = none.
  String? filtersNote,
}) {
  return impl.downloadLeadsReport(
    leads: leads,
    statusFilter: statusFilter,
    sourceFilter: sourceFilter,
    searchQuery: searchQuery,
    users: users,
    periodLabel: periodLabel,
    fileTag: fileTag,
    filtersNote: filtersNote,
  );
}
