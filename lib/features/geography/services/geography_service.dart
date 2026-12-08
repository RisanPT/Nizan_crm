import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/state/data_refresh.dart';
import 'package:nizan_crm/features/geography/data/geography_models.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

/// The Geography screen — backend /api/geography (the tree, search, things to fix, a district's pincodes, bulk changes) and the
/// zone / state / region / district / pincode lists for adding, editing and deleting. The server decides who may change what; its
/// refusals (a place still in use, no permission) come back in its own words through [AppException].
class GeographyService {
  GeographyService(this._dio);
  final Dio _dio;

  Map<String, dynamic> _body(Response<dynamic> res) => res.data is Map ? (res.data as Map).cast<String, dynamic>() : const {};

  Future<T> _call<T>(String action, Future<Response<dynamic>> Function() call, T Function(Map<String, dynamic>) parse) async {
    try {
      return parse(_body(await call()));
    } catch (e) {
      throw AppException(e, action: action);
    }
  }

  Future<GeoTree> tree({String period = 'fy'}) => _call('load the geography', () => _dio.get('/geography/tree', queryParameters: {'period': period}), GeoTree.fromJson);

  Future<List<GeoSearchHit>> search(String q) =>
      _call('search the geography', () => _dio.get('/geography/search', queryParameters: {'q': q}), (j) => [for (final h in (j['hits'] as List? ?? const [])) if (h is Map) GeoSearchHit.fromJson(h.cast<String, dynamic>())]);

  Future<GeoProblems> problems() => _call('check the geography', () => _dio.get('/geography/problems'), GeoProblems.fromJson);

  Future<GeoPincodePage> pincodes({required String districtId, String q = '', String status = '', int page = 1, int limit = 50}) => _call(
        'load the pincodes',
        () => _dio.get('/geography/pincodes', queryParameters: {'districtId': districtId, if (q.isNotEmpty) 'q': q, if (status.isNotEmpty) 'status': status, 'page': page, 'limit': limit}),
        GeoPincodePage.fromJson,
      );

  Future<int> movePincodes(List<String> ids, String districtId) =>
      _call('move the pincodes', () => _dio.post('/geography/pincodes/move', data: {'ids': ids, 'districtId': districtId}), (j) => (j['moved'] as num?)?.toInt() ?? 0);

  Future<int> setPincodeStatus(List<String> ids, String status) =>
      _call('change the pincodes', () => _dio.post('/geography/pincodes/status', data: {'ids': ids, 'status': status}), (j) => (j['changed'] as num?)?.toInt() ?? 0);

  /// → (added, skipped) — a pincode already in the list is skipped, never moved.
  Future<(int, int)> addPincodes(List<({String code, String districtId})> items) => _call(
        'add the pincodes',
        () => _dio.post('/geography/pincodes/add', data: {'items': [for (final i in items) {'code': i.code, 'districtId': i.districtId}]}),
        (j) => ((j['added'] as num?)?.toInt() ?? 0, (j['skipped'] as num?)?.toInt() ?? 0),
      );

  /// Add or rename / move / (de)activate a zone, state, region or district. [parentId]: its zone / state / region.
  Future<void> saveLevel(GeoLevel level, {String? id, required String name, required String status, String parentId = ''}) {
    final body = {
      if (id != null && id.isNotEmpty) 'id': id,
      'name': name,
      'status': status,
      if (level.parentKey.isNotEmpty && parentId.isNotEmpty) level.parentKey: parentId,
    };
    return _call(
      'save the ${level.label.toLowerCase()}',
      () => id != null && id.isNotEmpty ? _dio.put('/${level.path}/$id', data: body) : _dio.post('/${level.path}', data: body),
      (_) {},
    );
  }

  /// Refused (409) while anything still uses it — the server says what.
  Future<void> deleteLevel(GeoLevel level, String id) => _call('delete the ${level.label.toLowerCase()}', () => _dio.delete('/${level.path}/$id'), (_) {});

  Future<void> savePincode({String? id, required String code, required String districtId, String status = 'active'}) {
    final body = {if (id != null && id.isNotEmpty) 'id': id, 'code': code, 'districtId': districtId, 'status': status};
    return _call('save the pincode', () => id != null && id.isNotEmpty ? _dio.put('/pincodes/$id', data: body) : _dio.post('/pincodes', data: body), (_) {});
  }

  Future<void> deletePincode(String id) => _call('delete the pincode', () => _dio.delete('/pincodes/$id'), (_) {});
}

final geographyServiceProvider = Provider<GeographyService>((ref) => GeographyService(ref.watch(dioProvider)));

/// The tree for a period: 'fy' (this financial year), '12m', 'all'.
final geoTreeProvider = FutureProvider.autoDispose.family<GeoTree, String>((ref, period) => ref.watch(geographyServiceProvider).tree(period: period), retry: (_, _) => null);
final geoProblemsProvider = FutureProvider.autoDispose<GeoProblems>((ref) => ref.watch(geographyServiceProvider).problems(), retry: (_, _) => null);
final geoSearchProvider = FutureProvider.autoDispose.family<List<GeoSearchHit>, String>((ref, q) => ref.watch(geographyServiceProvider).search(q), retry: (_, _) => null);
final geoPincodesProvider = FutureProvider.autoDispose.family<GeoPincodePage, ({String districtId, String q, String status, int page})>(
  (ref, k) => ref.watch(geographyServiceProvider).pincodes(districtId: k.districtId, q: k.q, status: k.status, page: k.page),
  retry: (_, _) => null,
);

/// After a change: this screen's data and every geography list the rest of the app reads (booking forms, pricing…).
void refreshGeography(WidgetRef ref) {
  ref.invalidate(geoTreeProvider);
  ref.invalidate(geoProblemsProvider);
  ref.invalidate(geoSearchProvider);
  ref.invalidate(geoPincodesProvider);
  ref.refreshData.geography();
}
