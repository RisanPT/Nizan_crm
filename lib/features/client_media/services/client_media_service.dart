import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/utils/whatsapp_service.dart';
import 'package:nizan_crm/features/client_media/data/client_media.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

/// The bride's own photos and videos (backend controllers/clientMediaController.js, under /api/bookings).
class ClientMediaService {
  ClientMediaService(this._dio);
  final Dio _dio;

  Future<T> _call<T>(String action, Future<Response<dynamic>> Function() run, T Function(Map<String, dynamic>) parse) async {
    try {
      final res = await run();
      return parse(Map<String, dynamic>.from(res.data as Map));
    } catch (e) {
      throw AppException(e, action: action);
    }
  }

  /// Her link and files; [fresh] = read her Dropbox folder now ("Check again").
  Future<ClientMedia> get(String bookingId, {bool fresh = false}) => _call(
    'load the client\'s photos',
    () => _dio.get('/bookings/$bookingId/client-media', queryParameters: {if (fresh) 'fresh': '1'}),
    ClientMedia.fromJson,
  );

  /// Her upload link (made once); [sent] = the team is sending it to her now (counted).
  Future<ClientMedia> link(String bookingId, {bool sent = false}) =>
      _call('make the upload link', () => _dio.post('/bookings/$bookingId/client-media', data: {'sent': sent}), ClientMedia.fromJson);

  /// A 4-hour link to open one of her files.
  Future<String> fileUrl(String bookingId, String name) => _call(
    'open the file',
    () => _dio.get('/bookings/$bookingId/client-media/file', queryParameters: {'name': name}),
    (j) => j['url']?.toString() ?? '',
  );

  /// The brides who sent files, newest first.
  Future<ClientMediaPage> recent({int page = 1}) =>
      _call('load the client photos', () => _dio.get('/bookings/client-media', queryParameters: {'page': page}), ClientMediaPage.fromJson);
}

final clientMediaServiceProvider = Provider<ClientMediaService>((ref) => ClientMediaService(ref.watch(dioProvider)));

final clientMediaProvider = FutureProvider.autoDispose.family<ClientMedia, String>(
  (ref, bookingId) => ref.watch(clientMediaServiceProvider).get(bookingId),
  retry: (_, _) => null,
);

final clientMediaListProvider = FutureProvider.autoDispose.family<ClientMediaPage, int>(
  (ref, page) => ref.watch(clientMediaServiceProvider).recent(page: page),
  retry: (_, _) => null,
);

/// Opens WhatsApp to [phone] with [message] (a test puts its own here).
final clientMediaWhatsAppProvider = Provider<Future<void> Function(String phone, String message)>((ref) => WhatsAppService.openChat);

/// Opens a link outside the app (a file to download) — false when it did not open (a test puts its own here).
final clientMediaOpenerProvider = Provider<Future<bool> Function(Uri)>(
  (ref) =>
      (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
);
