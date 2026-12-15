import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/marketing/data/contacts_models.dart';
import 'package:nizan_crm/features/marketing/data/team_models.dart' show TeamRefusal;
import 'package:nizan_crm/features/marketing/services/portfolio_service.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

/// Portfolio Management → Celebrities and Vendors (backend /api/marketing/portfolio/celebrities|vendors). A refusal the server
/// explains (a name already in the list, a field to fix, only a manager may delete) comes back as a [TeamRefusal] with its words.
class MarketingContactsService {
  MarketingContactsService(this._dio);
  final Dio _dio;
  static const _base = '/marketing/portfolio';

  Future<T> _get<T>(String action, String path, T Function(Map<String, dynamic>) parse, {Map<String, dynamic>? query}) async {
    try {
      final res = await _dio.get('$_base$path', queryParameters: query);
      return parse(Map<String, dynamic>.from(res.data as Map));
    } catch (e) {
      throw AppException(e, action: action);
    }
  }

  Future<T> _write<T>(String action, Future<Response<dynamic>> Function() call, T Function(Map<String, dynamic>) parse) async {
    try {
      final res = await call();
      return parse(res.data is Map ? Map<String, dynamic>.from(res.data as Map) : <String, dynamic>{});
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      final data = e.response?.data;
      if (status != null && [400, 403, 404, 409].contains(status) && data is Map && data['message'] != null) throw TeamRefusal(data['message'].toString(), field: data['field']?.toString(), status: status);
      throw AppException(e, action: action);
    } catch (e) {
      throw AppException(e, action: action);
    }
  }

  static Map<String, dynamic> _query(ContactsQuery q, String filterName) => {
        if (q.q.trim().isNotEmpty) 'q': q.q.trim(),
        if (q.filter != 'all') filterName: q.filter,
        if (q.archived) 'archived': 1,
      };

  static ContactList<T> _list<T>(Map<String, dynamic> j, T Function(Map<String, dynamic>) row) => ContactList<T>(
        counts: (j['counts'] is Map ? Map<String, dynamic>.from(j['counts'] as Map) : const <String, dynamic>{}).map((k, v) => MapEntry(k, (v as num?)?.toInt() ?? 0)),
        items: ((j['items'] as List?) ?? const []).map((e) => row(Map<String, dynamic>.from(e as Map))).toList(),
      );

  // ── celebrities
  Future<ContactList<CelebrityRow>> celebrities(ContactsQuery q) => _get('load the celebrities', '/celebrities', (j) => _list(j, CelebrityRow.fromJson), query: _query(q, 'status'));
  Future<CelebrityDetail> celebrity(String id) => _get('open the celebrity', '/celebrities/$id', CelebrityDetail.fromJson);
  Future<CelebrityRow> saveCelebrity(Map<String, dynamic> body, {String? id}) =>
      _write('save the celebrity', () => id == null ? _dio.post('$_base/celebrities', data: body) : _dio.put('$_base/celebrities/$id', data: body), CelebrityRow.fromJson);
  Future<void> deleteCelebrity(String id) => _write('delete the celebrity', () => _dio.delete('$_base/celebrities/$id'), (_) {});

  /// A contact with them: {date 'YYYY-MM-DD', kind, note}.
  Future<void> addInteraction(String celebrityId, Map<String, dynamic> body) => _write('save the contact', () => _dio.post('$_base/celebrities/$celebrityId/interactions', data: body), (_) {});
  Future<void> removeInteraction(String celebrityId, String key) =>
      _write('remove the contact', () => _dio.delete('$_base/celebrities/$celebrityId/interactions/${Uri.encodeComponent(key)}'), (_) {});

  // ── vendors
  Future<ContactList<VendorRow>> vendors(ContactsQuery q) => _get('load the vendors', '/vendors', (j) => _list(j, VendorRow.fromJson), query: _query(q, 'type'));
  Future<VendorDetail> vendor(String id) => _get('open the vendor', '/vendors/$id', VendorDetail.fromJson);
  Future<VendorRow> saveVendor(Map<String, dynamic> body, {String? id}) =>
      _write('save the vendor', () => id == null ? _dio.post('$_base/vendors', data: body) : _dio.put('$_base/vendors/$id', data: body), VendorRow.fromJson);
  Future<void> deleteVendor(String id) => _write('delete the vendor', () => _dio.delete('$_base/vendors/$id'), (_) {});
}

final marketingContactsServiceProvider = Provider<MarketingContactsService>((ref) => MarketingContactsService(ref.watch(dioProvider)));

/// Each list's own cut (search, chip, archived) and which one is open on the right.
final celebrityQueryProvider = StateProvider<ContactsQuery>((ref) => const ContactsQuery());
final vendorQueryProvider = StateProvider<ContactsQuery>((ref) => const ContactsQuery());
final selectedCelebrityProvider = StateProvider<String?>((ref) => null);
final selectedVendorProvider = StateProvider<String?>((ref) => null);

final celebritiesProvider = FutureProvider.autoDispose<ContactList<CelebrityRow>>((ref) => ref.watch(marketingContactsServiceProvider).celebrities(ref.watch(celebrityQueryProvider)), retry: (_, _) => null);
final celebrityDetailProvider = FutureProvider.autoDispose.family<CelebrityDetail, String>((ref, id) => ref.watch(marketingContactsServiceProvider).celebrity(id), retry: (_, _) => null);
final vendorsProvider = FutureProvider.autoDispose<ContactList<VendorRow>>((ref) => ref.watch(marketingContactsServiceProvider).vendors(ref.watch(vendorQueryProvider)), retry: (_, _) => null);
final vendorDetailProvider = FutureProvider.autoDispose.family<VendorDetail, String>((ref, id) => ref.watch(marketingContactsServiceProvider).vendor(id), retry: (_, _) => null);

/// After a celebrity or a vendor changes: both lists, their pages, and the shoot screens that show them (the form's pickers, the planner).
void refreshContacts(WidgetRef ref) {
  ref.invalidate(celebritiesProvider);
  ref.invalidate(celebrityDetailProvider);
  ref.invalidate(vendorsProvider);
  ref.invalidate(vendorDetailProvider);
  ref.invalidate(shootSetupProvider);
  ref.invalidate(plannerProvider);
  ref.invalidate(shootDetailProvider);
}
