import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/marketing/data/marketing_clients_models.dart';
import 'package:nizan_crm/features/marketing/services/team_service.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

/// Marketing → Clients (backend GET /api/marketing/clients): the live bookings of the shared dates (by event date) and brand, with the
/// client's review answers. Contact is masked by the server unless the client agreed to be contacted.
class MarketingClientsService {
  MarketingClientsService(this._dio);
  final Dio _dio;

  Future<ClientsPage> _get(Map<String, dynamic> query, String action) async {
    try {
      final res = await _dio.get('/marketing/clients', queryParameters: query);
      return ClientsPage.fromJson(Map<String, dynamic>.from(res.data as Map));
    } catch (e) {
      throw AppException(e, action: action);
    }
  }

  static Map<String, dynamic> _range(TeamFilter f) => {'from': f.fromDay, 'to': f.toDay, 'brand': f.brand.wire};

  /// One page of the list with the cards over everything the filters match.
  Future<ClientsPage> clients(TeamFilter f, ClientsQuery q) => _get({..._range(f), ...q.toQuery()}, 'load the clients');

  /// Every row the filters match (up to 5,000) — for the Excel download.
  Future<ClientsPage> all(TeamFilter f, ClientsQuery q) => _get({..._range(f), ...q.toQuery(), 'all': '1'}, 'download the clients');
}

final marketingClientsServiceProvider = Provider<MarketingClientsService>((ref) => MarketingClientsService(ref.watch(dioProvider)));

/// The list's own filters, search and page.
final clientsQueryProvider = StateProvider<ClientsQuery>((ref) => const ClientsQuery());

final marketingClientsProvider = FutureProvider.autoDispose<ClientsPage>(
  (ref) => ref.watch(marketingClientsServiceProvider).clients(ref.watch(teamFilterProvider), ref.watch(clientsQueryProvider)),
  retry: (_, _) => null,
);
