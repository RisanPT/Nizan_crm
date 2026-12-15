import 'package:nizan_crm/features/accounts/data/artist_collection.dart';
import 'package:nizan_crm/features/sales/data/lead.dart';
import 'package:nizan_crm/features/bookings/data/booking.dart';
import '../models/employee.dart';
import '../models/service_package.dart';
import '../models/district.dart';
import '../models/crm_user.dart';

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
}) async {
  throw UnsupportedError('Dashboard PDF export is only available on web.');
}

Future<void> downloadLeadsReport({
  required List<Lead> leads,
  String statusFilter = 'All',
  String sourceFilter = 'All',
  String searchQuery = '',
  List<CrmUser> users = const [],
  String? periodLabel,
  String? fileTag,

  /// The Advanced filters on, in words ("Hot · Not booked · Event: 1 Dec 2026 – 31 Dec 2026"), said in the header; null = none.
  String? filtersNote,
}) async {
  throw UnsupportedError('Leads PDF export is only available on web.');
}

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
}) async {
  throw UnsupportedError('Dashboard CSV export is not available on this platform.');
}
