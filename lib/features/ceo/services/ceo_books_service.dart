import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/ceo/data/ceo_books_models.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

/// The CEO dashboard (backend /api/ceo-books).
class CeoBooksService {
  CeoBooksService(this._dio);
  final Dio _dio;

  Map<String, dynamic> _map(Response<dynamic> r) => Map<String, dynamic>.from(r.data as Map);

  /// The dashboard for the fiscal year starting in [fy] (null = this one; a locked dashboard always answers this one).
  Future<CeoBooks> dashboard({int? fy}) async {
    try {
      return CeoBooks.fromJson(_map(await _dio.get('/ceo-books', queryParameters: {'fy': ?fy})));
    } catch (e) {
      throw AppException(e, action: 'load the CEO dashboard');
    }
  }

  Future<CeoBooksSettings> settings() async {
    try {
      return CeoBooksSettings.fromJson(_map(await _dio.get('/ceo-books/settings')));
    } catch (e) {
      throw AppException(e, action: 'load the dashboard setup');
    }
  }

  /// Save the setup; only what is given changes.
  Future<CeoBooksSettings> saveSettings({int? fyStartMonth, bool? lockFy, String? companyName, Map<String, bool>? sections}) async {
    try {
      return CeoBooksSettings.fromJson(_map(await _dio.put('/ceo-books/settings', data: {
        'fyStartMonth': ?fyStartMonth,
        'lockFy': ?lockFy,
        'companyName': ?companyName,
        'sections': ?sections,
      })));
    } catch (e) {
      throw AppException(e, action: 'save the dashboard setup');
    }
  }
}

final ceoBooksServiceProvider = Provider<CeoBooksService>((ref) => CeoBooksService(ref.watch(dioProvider)));

/// The fiscal year picked on the dashboard (null = this one). Ignored by the server while the year is locked.
final ceoBooksFyProvider = StateProvider<int?>((ref) => null);

final ceoBooksProvider = FutureProvider.autoDispose<CeoBooks>(
  (ref) => ref.watch(ceoBooksServiceProvider).dashboard(fy: ref.watch(ceoBooksFyProvider)),
  retry: (_, _) => null,
);

final ceoBooksSettingsProvider = FutureProvider.autoDispose<CeoBooksSettings>((ref) => ref.watch(ceoBooksServiceProvider).settings(), retry: (_, _) => null);
