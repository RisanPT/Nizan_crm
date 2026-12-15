import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

/// One Facebook Page and whether its new leads reach the CRM (backend GET /api/meta/pages — the app subscribed to the Page's leads).
class MetaPageLink {
  const MetaPageLink({required this.id, this.name = '', this.connected = false, this.connectedNow = false, this.problem = ''});
  final String id, name, problem;
  final bool connected;

  /// connected by the press just made
  final bool connectedNow;
  factory MetaPageLink.fromJson(Map<String, dynamic> j) => MetaPageLink(
        id: (j['id'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        connected: j['connected'] == true,
        connectedNow: j['connectedNow'] == true,
        problem: (j['problem'] ?? '').toString(),
      );
}

class MetaPagesState {
  const MetaPagesState({this.appName = '', this.pages = const []});
  final String appName;
  final List<MetaPageLink> pages;
  bool get allConnected => pages.isNotEmpty && pages.every((p) => p.connected);
  factory MetaPagesState.fromJson(Map<String, dynamic> j) => MetaPagesState(
        appName: (j['appName'] ?? '').toString(),
        pages: [for (final p in ((j['pages'] as List?) ?? const []).whereType<Map>()) MetaPageLink.fromJson(Map<String, dynamic>.from(p))],
      );
}

class MetaPagesService {
  MetaPagesService(this._dio);
  final Dio _dio;

  Future<MetaPagesState> pages() async {
    try {
      return MetaPagesState.fromJson(Map<String, dynamic>.from((await _dio.get('/meta/pages')).data as Map));
    } catch (e) {
      throw AppException(e, action: 'read your Facebook Pages from Meta');
    }
  }

  /// Subscribe the app to the Pages' leads (the step Meta's webhook needs). Marketing Manager / admin only.
  Future<MetaPagesState> connect() async {
    try {
      return MetaPagesState.fromJson(Map<String, dynamic>.from((await _dio.post('/meta/pages/connect')).data as Map));
    } catch (e) {
      throw AppException(e, action: 'connect the Pages\' leads');
    }
  }
}

final metaPagesServiceProvider = Provider<MetaPagesService>((ref) => MetaPagesService(ref.watch(dioProvider)));
final metaPagesProvider = FutureProvider.autoDispose<MetaPagesState>((ref) => ref.watch(metaPagesServiceProvider).pages(), retry: (_, _) => null);

/// What the last "Connect leads" answered (with each Page's reason when one failed) — shown over the plain read until the screen is
/// refreshed. Shared by the Pages card and the Connection card's "Receiving leads" mark.
final metaPagesAfterConnectProvider = StateProvider.autoDispose<MetaPagesState?>((ref) => null);

/// Do the Pages send their leads here? true / false, or null while not known (not read yet, or the read failed).
final metaPagesConnectedProvider = Provider.autoDispose<bool?>((ref) {
  final s = ref.watch(metaPagesAfterConnectProvider) ?? ref.watch(metaPagesProvider).value;
  return s?.pages.any((p) => p.connected);
});
