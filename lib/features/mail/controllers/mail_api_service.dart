import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/providers/dio_provider.dart';
import 'package:nizan_crm/features/mail/data/mail_models.dart';

/// Internal staff mail API (`/api/mail`, behind `protect`). The server limits
/// every call to the signed-in user's own mailbox.
class MailApiService {
  final Dio _dio;
  MailApiService(this._dio);

  Future<MailFolderPage> getFolder(MailFolder folder, {int page = 1, int limit = 30, String q = ''}) async {
    try {
      final res = await _dio.get('/mail/folders/${folder.key}', queryParameters: {
        'page': page,
        'limit': limit,
        if (q.trim().isNotEmpty) 'q': q.trim(),
      });
      return MailFolderPage.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      throw AppException(e, action: 'load your mail');
    }
  }

  Future<MailThread> getThread(String threadId) async {
    try {
      final res = await _dio.get('/mail/threads/$threadId');
      return MailThread.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      throw AppException(e, action: 'open this mail');
    }
  }

  Future<void> updateThread(String threadId, {bool? read, bool? starred, bool? trashed}) async {
    try {
      await _dio.patch('/mail/threads/$threadId', data: {
        'read': ?read,
        'starred': ?starred,
        'trashed': ?trashed,
      });
    } catch (e) {
      throw AppException(e, action: 'update this mail');
    }
  }

  Future<void> deleteForever(String threadId) async {
    try {
      await _dio.delete('/mail/threads/$threadId');
    } catch (e) {
      throw AppException(e, action: 'delete this mail');
    }
  }

  Future<List<MailRecipient>> getRecipients() async {
    try {
      final res = await _dio.get('/mail/recipients');
      return ((res.data as List?) ?? const [])
          .map((e) => MailRecipient.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw AppException(e, action: 'load the staff list');
    }
  }

  /// Unread mails in the Inbox, for the menu badge. A badge that can't load
  /// just shows nothing.
  Future<int> getUnreadCount() async {
    try {
      final res = await _dio.get('/mail/unread-count');
      return (res.data?['count'] as num?)?.toInt() ?? 0;
    } on DioException {
      return 0;
    }
  }

  Future<MailMessage> createDraft(MailDraftInput input) async {
    try {
      final res = await _dio.post('/mail/drafts', data: input.toJson());
      return MailMessage.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      throw AppException(e, action: 'save your draft');
    }
  }

  Future<MailMessage> updateDraft(String id, MailDraftInput input) async {
    try {
      final res = await _dio.put('/mail/drafts/$id', data: input.toJson());
      return MailMessage.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      throw AppException(e, action: 'save your draft');
    }
  }

  Future<void> deleteDraft(String id) async {
    try {
      await _dio.delete('/mail/drafts/$id');
    } catch (e) {
      throw AppException(e, action: 'discard this draft');
    }
  }

  Future<MailMessage> send(MailDraftInput input, {String? draftId}) async {
    try {
      final res = await _dio.post('/mail/send', data: {
        ...input.toJson(),
        'draftId': ?draftId,
      });
      return MailMessage.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      throw AppException(e, action: 'send your mail');
    }
  }

  // ── Phase 2 ──

  Future<MailSettingsData> getSettings() async {
    try {
      final res = await _dio.get('/mail/settings');
      return MailSettingsData.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      throw AppException(e, action: 'load your signature');
    }
  }

  Future<MailSettingsData> updateSettings(MailSettingsData s) async {
    try {
      final res = await _dio.put('/mail/settings', data: {
        'signatureDelta': s.signatureDelta,
        'signatureText': s.signatureText,
        'autoSignature': s.autoSignature,
      });
      return MailSettingsData.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      throw AppException(e, action: 'save your signature');
    }
  }

  Future<MailTemplateList> getTemplates() async {
    try {
      final res = await _dio.get('/mail/templates');
      return MailTemplateList.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      throw AppException(e, action: 'load the templates');
    }
  }

  Future<MailTemplate> saveTemplate({
    String? id,
    required String name,
    required String subject,
    required String bodyDelta,
    required String bodyText,
    bool shared = false,
  }) async {
    try {
      final data = {
        'name': name,
        'subject': subject,
        'bodyDelta': bodyDelta,
        'bodyText': bodyText,
        'shared': shared,
      };
      final res = id == null ? await _dio.post('/mail/templates', data: data) : await _dio.put('/mail/templates/$id', data: data);
      return MailTemplate.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      throw AppException(e, action: 'save the template');
    }
  }

  Future<void> deleteTemplate(String id) async {
    try {
      await _dio.delete('/mail/templates/$id');
    } catch (e) {
      throw AppException(e, action: 'delete the template');
    }
  }

  /// My conversations about a CRM record.
  Future<List<MailListItem>> getLinked(String type, String id) async {
    try {
      final res = await _dio.get('/mail/linked', queryParameters: {'type': type, 'id': id});
      return (((res.data as Map<String, dynamic>)['items'] as List?) ?? const [])
          .map((e) => MailListItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw AppException(e, action: 'load the mails about this record');
    }
  }

  Future<MailAttachment> uploadAttachment({required String name, required Uint8List bytes, String? mime}) async {
    try {
      final form = FormData();
      form.files.add(MapEntry(
        'file',
        MultipartFile.fromBytes(bytes,
            filename: name, contentType: mime == null ? null : DioMediaType.parse(mime)),
      ));
      final res = await _dio.post('/mail/attachments', data: form);
      return MailAttachment.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      throw AppException(e, action: 'attach $name');
    }
  }
}

final mailApiServiceProvider = Provider<MailApiService>((ref) => MailApiService(ref.watch(dioProvider)));

/// Bumped after any change (send, trash, star, read) so open lists reload.
final mailRefreshProvider = NotifierProvider<MailRefresh, int>(MailRefresh.new);

class MailRefresh extends Notifier<int> {
  @override
  int build() => 0;
  void bump() => state++;
}

typedef MailFolderQuery = ({MailFolder folder, String q, int limit});

final mailFolderProvider =
    FutureProvider.autoDispose.family<MailFolderPage, MailFolderQuery>((ref, query) async {
  ref.watch(mailRefreshProvider);
  return ref.watch(mailApiServiceProvider).getFolder(query.folder, q: query.q, limit: query.limit);
});

final mailThreadProvider = FutureProvider.autoDispose.family<MailThread, String>((ref, threadId) async {
  ref.watch(mailRefreshProvider);
  return ref.watch(mailApiServiceProvider).getThread(threadId);
});

final mailRecipientsProvider = FutureProvider.autoDispose<List<MailRecipient>>((ref) async {
  ref.watch(authSessionProvider.select((s) => s?.userId));
  final link = ref.keepAlive();
  // The staff list rarely changes: keep it for 10 minutes.
  final timer = Timer(const Duration(minutes: 10), link.close);
  ref.onDispose(timer.cancel);
  return ref.watch(mailApiServiceProvider).getRecipients();
});

final mailSettingsProvider = FutureProvider.autoDispose<MailSettingsData>((ref) async {
  // Kept while signed in; another login on the same device gets their own.
  ref.watch(authSessionProvider.select((s) => s?.userId));
  ref.keepAlive();
  return ref.watch(mailApiServiceProvider).getSettings();
});

final mailTemplatesProvider = FutureProvider.autoDispose<MailTemplateList>((ref) async {
  return ref.watch(mailApiServiceProvider).getTemplates();
});

typedef MailRecordRef = ({String type, String id});

final mailLinkedProvider = FutureProvider.autoDispose.family<List<MailListItem>, MailRecordRef>((ref, r) async {
  ref.watch(mailRefreshProvider);
  return ref.watch(mailApiServiceProvider).getLinked(r.type, r.id);
});

const _pollInterval = Duration(seconds: 30);

/// Live unread-mail count for the menu badge, polled like the chat badge.
final mailUnreadProvider = StreamProvider.autoDispose<int>((ref) {
  ref.watch(mailRefreshProvider);
  final api = ref.watch(mailApiServiceProvider);
  final controller = StreamController<int>();
  var closed = false;

  Future<void> tick() async {
    if (closed) return;
    final count = await api.getUnreadCount();
    if (!closed) controller.add(count);
  }

  tick();
  final timer = Timer.periodic(_pollInterval, (_) => tick());
  ref.onDispose(() {
    closed = true;
    timer.cancel();
    controller.close();
  });
  return controller.stream;
});
