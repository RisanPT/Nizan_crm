// Fixed stand-ins for Sales → Leads and Add Booking. Shapes follow test/lead_advanced_filters_screen_test.dart and
// test/add_booking_pincode_test.dart; every lead is from 2025 and has no follow-up date (nothing is "today" or "overdue").
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import 'package:nizan_crm/core/models/addon_service.dart';
import 'package:nizan_crm/core/models/blocked_date.dart';
import 'package:nizan_crm/core/models/district.dart';
import 'package:nizan_crm/core/models/paginated_response.dart';
import 'package:nizan_crm/core/models/pincode_lookup.dart';
import 'package:nizan_crm/core/models/service_package.dart';
import 'package:nizan_crm/features/marketing/data/campaign.dart';
import 'package:nizan_crm/features/marketing/data/market_models.dart';
import 'package:nizan_crm/features/marketing/services/campaign_service.dart';
import 'package:nizan_crm/features/marketing/services/market_service.dart';
import 'package:nizan_crm/features/sales/controllers/lead_controller.dart';
import 'package:nizan_crm/features/sales/data/lead.dart';
import 'package:nizan_crm/features/sales/services/lead_service.dart';
import 'package:nizan_crm/features/sales/utils/lead_excel_export.dart';
import 'package:nizan_crm/services/addon_service_service.dart';
import 'package:nizan_crm/services/blocked_date_service.dart';
import 'package:nizan_crm/services/district_service.dart';
import 'package:nizan_crm/services/package_service.dart';
import 'package:nizan_crm/services/pincode_service.dart';
import 'package:nizan_crm/services/user_service.dart';

Lead _lead(
  String id,
  String name,
  String status,
  String source,
  String created, {
  String event = '',
  String place = '',
  String priority = 'Warm',
  String type = 'Bridal',
}) => Lead.fromJson({
  '_id': id,
  'name': name,
  'phone': '98950${id.padLeft(5, '0')}',
  'source': source,
  'status': status,
  'priority': priority,
  'eventType': type,
  'eventDate': event.isEmpty ? null : '${event}T00:00:00',
  'location': place,
  'district': place,
  'createdAt': '${created}T10:30:00',
  'updatedAt': '${created}T10:30:00',
  'enquiryDate': '${created}T10:30:00',
});

final _leads = [
  _lead('1', 'Aisha Rahman', 'New', 'Instagram', '2025-11-14', event: '2026-01-18', place: 'Kozhikode', priority: 'Hot'),
  _lead('2', 'Bindu Mohan', 'Contacted', 'WhatsApp', '2025-11-13', event: '2026-02-08', place: 'Thrissur'),
  _lead('3', 'Chitra Varma', 'Follow-up', 'Meta Ad', '2025-11-12', event: '2026-01-25', place: 'Kochi', type: 'Engagement'),
  _lead('4', 'Deepa Suresh', 'Quoted', 'Profile Awareness', '2025-11-10', event: '2026-04-12', place: 'Kannur', priority: 'Hot'),
  _lead('5', 'Elsa George', 'Converted', 'Instagram', '2025-11-08', event: '2025-12-28', place: 'Kottayam'),
  _lead('6', 'Farhana Basheer', 'Lost', 'WhatsApp', '2025-11-05', event: '2026-03-01', place: 'Malappuram', priority: 'Cold'),
  _lead('7', 'Gopika Nair', 'New', 'Meta Ad', '2025-11-03', place: 'Palakkad', type: 'Party'),
  _lead('8', 'Hiba Fathima', 'Contacted', 'Instagram', '2025-11-01', event: '2026-05-17', place: 'Wayanad'),
];

const _stats = {
  'total': 128,
  'New': 31,
  'Contacted': 27,
  'Follow-up': 22,
  'Quoted': 18,
  'Converted': 19,
  'Lost': 11,
  'followUpsToday': 4,
  'followUpsPending': 23,
  'followUpsCompleted': 61,
  'followUpsOverdue': 6,
};

class _Leads extends LeadService {
  _Leads() : super(Dio());
  @override
  Future<PaginatedResponse<Lead>> getLeads(LeadFilter filter) async =>
      PaginatedResponse<Lead>(items: _leads, totalItems: 128, totalPages: 16, page: 1, limit: filter.limit, stats: _stats);
  @override
  Future<LeadDemand> getLeadDemand(LeadFilter base, LeadDemandWindow window) async => const LeadDemand();
}

const _districts = <District>[
  District(id: 'd1', name: 'Kozhikode', regionId: 'r1', regionName: 'Calicut', status: 'active'),
  District(id: 'd2', name: 'Thrissur', regionId: 'r2', regionName: 'Central', status: 'active'),
];

List<Override> salesLeadsOverrides() => [
  leadServiceProvider.overrideWithValue(_Leads()),
  leadXlsxSaverProvider.overrideWithValue((name, bytes) async {}),
  paginatedLeadsProvider.overrideWith(
    (ref, f) async => PaginatedResponse<Lead>(items: _leads, totalItems: 128, totalPages: 16, page: 1, limit: f.limit, stats: _stats),
  ),
  leadClustersProvider.overrideWith((ref) async => []),
  crmUsersProvider.overrideWith((ref) async => []),
  campaignOptionsProvider.overrideWith((ref) async => const <CampaignOption>[CampaignOption(id: 'c1', title: 'Kerala Bridal Nov')]),
  districtsProvider.overrideWith((ref) async => _districts),
  pincodeLookupProvider.overrideWith((ref, code) async => PincodeLookup.fromJson({'code': code, 'found': false, 'source': 'none'})),
  marketsProvider.overrideWith((ref) async => const MarketList(canManage: false, countries: [])),
];

List<Override> addBookingOverrides() => [
  packagesProvider.overrideWith(
    (ref) async => [
      ServicePackage.fromJson({'id': 'pk1', 'name': 'Bridal Makeup — Signature', 'price': 45000, 'advanceAmount': 6750}),
      ServicePackage.fromJson({'id': 'pk2', 'name': 'Reception Look', 'price': 28000, 'advanceAmount': 4200}),
    ],
  ),
  blockedDatesProvider.overrideWith((ref) async => <BlockedDate>[]),
  districtsProvider.overrideWith((ref) async => _districts),
  addonServicesProvider.overrideWith((ref) async => <AddonService>[]),
  pincodeLookupProvider.overrideWith((ref, code) async => PincodeLookup.fromJson({'code': code, 'found': false, 'source': 'none'})),
];
