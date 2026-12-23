// Community groups (backend /api/community). Plain data classes, parsed by hand
// like the rest of the app's feature models.

import 'package:nizan_crm/features/mail/data/mail_models.dart' show MailAttachment;

DateTime? _date(Object? v) => v is String && v.isNotEmpty ? DateTime.tryParse(v)?.toLocal() : null;
String _s(Object? v) => v?.toString() ?? '';
int _i(Object? v) => (v as num?)?.toInt() ?? 0;
List<Map<String, dynamic>> _list(Object? v) => ((v as List?) ?? const []).cast<Map<String, dynamic>>();

/// The server's limits (utils/communityAccess.js); it checks them again.
const communityEditWindow = Duration(minutes: 15);
const communityDeleteWindow = Duration(hours: 48);

class CommunityTeam {
  final String id;
  final String name;
  final bool hasGroup;
  const CommunityTeam({required this.id, required this.name, this.hasGroup = false});
  factory CommunityTeam.fromJson(Map<String, dynamic> j) =>
      CommunityTeam(id: _s(j['id']), name: _s(j['name']), hasGroup: j['hasGroup'] == true);
}

/// Me: my team ('' = no department set), and the team groups I may make.
class CommunityMe {
  final String team;
  final bool canCreate;
  final List<CommunityTeam> teams;
  const CommunityMe({this.team = '', this.canCreate = false, this.teams = const []});
  factory CommunityMe.fromJson(Map<String, dynamic> j) => CommunityMe(
        team: _s(j['team']),
        canCreate: j['canCreate'] == true,
        teams: _list(j['teams']).map(CommunityTeam.fromJson).toList(),
      );
}

/// Someone who can be added to a group.
class CommunityPerson {
  final String userId;
  final String name;
  final String team;
  final List<String> teamIds;
  const CommunityPerson({required this.userId, required this.name, this.team = '', this.teamIds = const []});
  factory CommunityPerson.fromJson(Map<String, dynamic> j) => CommunityPerson(
        userId: _s(j['userId']),
        name: _s(j['name']),
        team: _s(j['team']),
        teamIds: ((j['teamIds'] as List?) ?? const []).map(_s).toList(),
      );
}

/// A row of my group list.
class CommunityGroupItem {
  final String id;
  final String name;
  final bool isTeam;
  final bool muted;
  final int unread;
  final String lastText;
  final String lastSender;
  final DateTime? lastAt;
  const CommunityGroupItem({
    required this.id,
    required this.name,
    this.isTeam = false,
    this.muted = false,
    this.unread = 0,
    this.lastText = '',
    this.lastSender = '',
    this.lastAt,
  });
  factory CommunityGroupItem.fromJson(Map<String, dynamic> j) => CommunityGroupItem(
        id: _s(j['id']),
        name: _s(j['name']),
        isTeam: j['isTeam'] == true,
        muted: j['muted'] == true,
        unread: _i(j['unread']),
        lastText: _s(j['lastText']),
        lastSender: _s(j['lastSender']),
        lastAt: _date(j['lastAt']),
      );
}

class CommunityMember {
  final String userId;
  final String name;
  final String team;
  final bool admin;

  /// In the group because of their team (can't be removed by hand).
  final bool auto;
  const CommunityMember({required this.userId, required this.name, this.team = '', this.admin = false, this.auto = false});
  factory CommunityMember.fromJson(Map<String, dynamic> j) => CommunityMember(
        userId: _s(j['userId']),
        name: _s(j['name']),
        team: _s(j['team']),
        admin: j['admin'] == true,
        auto: j['auto'] == true,
      );
}

class CommunityGroup {
  final String id;
  final String name;
  final String description;

  /// The team this group belongs to, or '' for a hand-picked group.
  final String team;
  final bool onlyAdminsPost;
  final String createdByName;
  final DateTime? createdAt;
  final bool isAdmin;
  final bool canPost;
  final bool canLeave;
  final bool muted;
  final List<CommunityMember> members;
  const CommunityGroup({
    required this.id,
    required this.name,
    this.description = '',
    this.team = '',
    this.onlyAdminsPost = false,
    this.createdByName = '',
    this.createdAt,
    this.isAdmin = false,
    this.canPost = true,
    this.canLeave = false,
    this.muted = false,
    this.members = const [],
  });
  factory CommunityGroup.fromJson(Map<String, dynamic> j) => CommunityGroup(
        id: _s(j['id']),
        name: _s(j['name']),
        description: _s(j['description']),
        team: _s(j['team']),
        onlyAdminsPost: j['onlyAdminsPost'] == true,
        createdByName: _s(j['createdByName']),
        createdAt: _date(j['createdAt']),
        isAdmin: j['isAdmin'] == true,
        canPost: j['canPost'] == true,
        canLeave: j['canLeave'] == true,
        muted: j['muted'] == true,
        members: _list(j['members']).map(CommunityMember.fromJson).toList(),
      );
}

class CommunityQuote {
  final String id;
  final String senderName;
  final String text;
  const CommunityQuote({required this.id, required this.senderName, required this.text});
  factory CommunityQuote.fromJson(Map<String, dynamic> j) =>
      CommunityQuote(id: _s(j['id']), senderName: _s(j['senderName']), text: _s(j['text']));
}

class CommunityMessage {
  final String id;
  final bool isSystem;
  final String senderId;
  final String senderName;
  final bool isMine;
  final String text;

  /// Names and sizes only: a file opens through the server, members only.
  final List<MailAttachment> attachments;
  final CommunityQuote? replyTo;
  final bool edited;
  final bool deleted;
  final bool deletedByAdmin;
  final bool pinned;
  final DateTime at;
  const CommunityMessage({
    required this.id,
    this.isSystem = false,
    this.senderId = '',
    this.senderName = '',
    this.isMine = false,
    this.text = '',
    this.attachments = const [],
    this.replyTo,
    this.edited = false,
    this.deleted = false,
    this.deletedByAdmin = false,
    this.pinned = false,
    required this.at,
  });
  factory CommunityMessage.fromJson(Map<String, dynamic> j) => CommunityMessage(
        id: _s(j['id']),
        isSystem: j['kind'] == 'system',
        senderId: _s(j['senderId']),
        senderName: _s(j['senderName']),
        isMine: j['isMine'] == true,
        text: _s(j['text']),
        attachments: _list(j['attachments']).map(MailAttachment.fromJson).toList(),
        replyTo: j['replyTo'] == null ? null : CommunityQuote.fromJson(j['replyTo'] as Map<String, dynamic>),
        edited: j['edited'] == true,
        deleted: j['deleted'] == true,
        deletedByAdmin: j['deletedByAdmin'] == true,
        pinned: j['pinned'] == true,
        at: _date(j['at']) ?? DateTime.now(),
      );

  bool canEdit(DateTime now) => isMine && !deleted && now.difference(at) < communityEditWindow;
  bool canDeleteForAll(DateTime now, {required bool groupAdmin}) =>
      !isSystem && !deleted && (groupAdmin || (isMine && now.difference(at) < communityDeleteWindow));

  /// The one-line version (reply bar, pinned bar).
  String get summary => deleted
      ? 'This message was deleted'
      : text.isNotEmpty
          ? text
          : attachments.isEmpty
              ? ''
              : attachments.first.name;
}

class CommunityMessagePage {
  final List<CommunityMessage> messages; // oldest first
  final bool hasMore;

  /// The server's clock, sent back as `since` on the next check.
  final String now;
  const CommunityMessagePage({this.messages = const [], this.hasMore = false, this.now = ''});
  factory CommunityMessagePage.fromJson(Map<String, dynamic> j) => CommunityMessagePage(
        messages: _list(j['messages']).map(CommunityMessage.fromJson).toList(),
        hasMore: j['hasMore'] == true,
        now: _s(j['now']),
      );
}

typedef CommunitySeen = ({List<String> seen, List<String> notYet});
