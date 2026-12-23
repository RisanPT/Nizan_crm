import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/features/community/data/community_models.dart';
import 'package:nizan_crm/features/mail/data/mail_models.dart' show MailAttachment;
import 'package:nizan_crm/providers/dio_provider.dart';

/// Community groups API (`/api/community`, behind `protect`). The server only
/// ever answers about groups the signed-in person is in.
class CommunityApiService {
  final Dio _dio;
  CommunityApiService(this._dio);

  Future<T> _run<T>(String action, Future<T> Function() call) async {
    try {
      return await call();
    } catch (e) {
      throw AppException(e, action: action);
    }
  }

  static Map<String, dynamic> _map(Response<dynamic> r) => r.data as Map<String, dynamic>;

  Future<CommunityMe> getMe() =>
      _run('load your team', () async => CommunityMe.fromJson(_map(await _dio.get('/community/me'))));

  Future<List<CommunityPerson>> getPeople() => _run('load the staff list', () async {
        final res = await _dio.get('/community/people');
        return (res.data as List).cast<Map<String, dynamic>>().map(CommunityPerson.fromJson).toList();
      });

  /// A badge that can't load just shows nothing.
  Future<int> getUnreadCount() async {
    try {
      final res = await _dio.get('/community/unread-count');
      return (res.data?['count'] as num?)?.toInt() ?? 0;
    } on DioException {
      return 0;
    }
  }

  Future<List<CommunityGroupItem>> getGroups() => _run('load your groups', () async {
        final res = await _dio.get('/community/groups');
        return (res.data as List).cast<Map<String, dynamic>>().map(CommunityGroupItem.fromJson).toList();
      });

  Future<CommunityGroup> getGroup(String id) =>
      _run('open this group', () async => CommunityGroup.fromJson(_map(await _dio.get('/community/groups/$id'))));

  /// Returns the new group's id.
  Future<String> createGroup({
    required String name,
    String description = '',
    String? departmentId,
    List<String> memberIds = const [],
    bool onlyAdminsPost = false,
  }) =>
      _run('make the group', () async {
        final res = await _dio.post('/community/groups', data: {
          'name': name,
          'description': description,
          'departmentId': ?departmentId,
          'memberIds': memberIds,
          'onlyAdminsPost': onlyAdminsPost,
        });
        return _map(res)['id'].toString();
      });

  Future<void> updateGroup(String id, {String? name, String? description, bool? onlyAdminsPost}) =>
      _run('save the group', () => _dio.patch('/community/groups/$id', data: {
            'name': ?name,
            'description': ?description,
            'onlyAdminsPost': ?onlyAdminsPost,
          }));

  Future<void> deleteGroup(String id) => _run('delete the group', () => _dio.delete('/community/groups/$id'));

  Future<void> addMembers(String id, List<String> userIds) =>
      _run('add people', () => _dio.post('/community/groups/$id/members', data: {'userIds': userIds}));

  Future<void> removeMember(String id, String userId) =>
      _run('remove this person', () => _dio.delete('/community/groups/$id/members/$userId'));

  Future<void> setAdmin(String id, String userId, bool admin) =>
      _run('change the group admin', () => _dio.put('/community/groups/$id/members/$userId/admin', data: {'admin': admin}));

  Future<void> leave(String id) => _run('leave the group', () => _dio.post('/community/groups/$id/leave'));

  Future<void> mute(String id, bool muted) =>
      _run('change the alerts', () => _dio.put('/community/groups/$id/mute', data: {'muted': muted}));

  Future<CommunityMessagePage> getMessages(String id, {String? before, String? since, String? q, bool pinned = false}) =>
      _run('load the messages', () async {
        final res = await _dio.get('/community/groups/$id/messages', queryParameters: {
          'before': ?before,
          'since': ?since,
          'q': ?q,
          if (pinned) 'pinned': 1,
        });
        return CommunityMessagePage.fromJson(_map(res));
      });

  Future<CommunityMessage> send(
    String id, {
    required String text,
    required String clientId,
    List<MailAttachment> attachments = const [],
    String? replyTo,
  }) =>
      _run('send your message', () async {
        final res = await _dio.post('/community/groups/$id/messages', data: {
          'text': text,
          'clientId': clientId,
          'attachments': attachments.map((a) => a.toJson()).toList(),
          'replyTo': ?replyTo,
        });
        return CommunityMessage.fromJson(_map(res));
      });

  Future<CommunityMessage> edit(String id, String messageId, String text) => _run('edit the message', () async {
        final res = await _dio.patch('/community/groups/$id/messages/$messageId', data: {'text': text});
        return CommunityMessage.fromJson(_map(res));
      });

  Future<CommunityMessage> deleteForEveryone(String id, String messageId) => _run('delete the message', () async {
        final res = await _dio.delete('/community/groups/$id/messages/$messageId', queryParameters: {'for': 'everyone'});
        return CommunityMessage.fromJson(_map(res));
      });

  Future<void> deleteForMe(String id, String messageId) => _run('delete the message',
      () => _dio.delete('/community/groups/$id/messages/$messageId', queryParameters: {'for': 'me'}));

  Future<CommunityMessage> pin(String id, String messageId, bool pinned) => _run('pin the message', () async {
        final res = await _dio.put('/community/groups/$id/messages/$messageId/pin', data: {'pinned': pinned});
        return CommunityMessage.fromJson(_map(res));
      });

  Future<CommunitySeen> getSeen(String id, String messageId) => _run('load who has seen this', () async {
        final m = _map(await _dio.get('/community/groups/$id/messages/$messageId/seen'));
        List<String> names(Object? v) => (v as List).map((p) => (p as Map)['name'].toString()).toList();
        return (seen: names(m['seen']), notYet: names(m['notYet']));
      });

  Future<void> markRead(String id, String messageId) =>
      _run('mark as read', () => _dio.post('/community/groups/$id/read', data: {'messageId': messageId}));

  Future<MailAttachment> upload(String id, {required String name, required Uint8List bytes, String? mime}) =>
      _run('attach $name', () async {
        final form = FormData.fromMap({
          'file': MultipartFile.fromBytes(bytes,
              filename: name, contentType: mime == null ? null : DioMediaType.parse(mime)),
        });
        return MailAttachment.fromJson(_map(await _dio.post('/community/groups/$id/attachments', data: form)));
      });
}

final communityApiServiceProvider =
    Provider<CommunityApiService>((ref) => CommunityApiService(ref.watch(dioProvider)));

/// Bumped after any change so the group list and the badges reload.
final communityRefreshProvider = NotifierProvider<CommunityRefresh, int>(CommunityRefresh.new);

class CommunityRefresh extends Notifier<int> {
  @override
  int build() => 0;
  void bump() => state++;
}

final communityMeProvider = FutureProvider.autoDispose<CommunityMe>((ref) {
  ref.watch(authSessionProvider.select((s) => s?.userId));
  ref.watch(communityRefreshProvider);
  return ref.watch(communityApiServiceProvider).getMe();
});

final communityPeopleProvider =
    FutureProvider.autoDispose<List<CommunityPerson>>((ref) => ref.watch(communityApiServiceProvider).getPeople());

final communityGroupProvider = FutureProvider.autoDispose.family<CommunityGroup, String>((ref, id) {
  ref.watch(communityRefreshProvider);
  return ref.watch(communityApiServiceProvider).getGroup(id);
});

/// Runs [load] now and every [every], until the provider is disposed.
/// Only the first failure is shown: a later one keeps the last good answer.
Stream<T> _poll<T>(Ref ref, Duration every, Future<T> Function() load) {
  final out = StreamController<T>();
  var closed = false;
  var any = false;
  Future<void> tick() async {
    try {
      final v = await load();
      any = true;
      if (!closed) out.add(v);
    } catch (e, st) {
      if (!closed && !any) out.addError(e, st);
    }
  }

  tick();
  final timer = Timer.periodic(every, (_) => tick());
  ref.onDispose(() {
    closed = true;
    timer.cancel();
    out.close();
  });
  return out.stream;
}

/// My groups, refreshed while the Community screen is open.
final communityGroupsProvider = StreamProvider.autoDispose<List<CommunityGroupItem>>((ref) {
  ref.watch(authSessionProvider.select((s) => s?.userId));
  ref.watch(communityRefreshProvider);
  final api = ref.watch(communityApiServiceProvider);
  return _poll(ref, const Duration(seconds: 15), api.getGroups);
});

/// Unread messages for the menu badge, polled like the N Mail badge.
final communityUnreadProvider = StreamProvider.autoDispose<int>((ref) {
  ref.watch(communityRefreshProvider);
  final api = ref.watch(communityApiServiceProvider);
  return _poll(ref, const Duration(seconds: 30), api.getUnreadCount);
});
