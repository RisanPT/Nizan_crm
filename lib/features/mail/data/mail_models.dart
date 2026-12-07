// Internal staff mail (backend /api/mail). Plain data classes, parsed by hand
// like the rest of the app's feature models.

DateTime? _date(Object? v) =>
    v is String && v.isNotEmpty ? DateTime.tryParse(v)?.toLocal() : null;
String _s(Object? v) => v?.toString() ?? '';

/// The five mail folders, in sidebar order.
enum MailFolder {
  inbox('inbox', 'Inbox'),
  starred('starred', 'Starred'),
  sent('sent', 'Sent'),
  drafts('drafts', 'Drafts'),
  trash('trash', 'Trash');

  const MailFolder(this.key, this.label);
  final String key;
  final String label;

  static MailFolder fromKey(String? key) =>
      MailFolder.values.firstWhere((f) => f.key == key, orElse: () => MailFolder.inbox);
}

class MailPerson {
  final String userId;
  final String name;
  final String email;
  const MailPerson({required this.userId, required this.name, this.email = ''});

  factory MailPerson.fromJson(Map<String, dynamic> j) =>
      MailPerson(userId: _s(j['userId']), name: _s(j['name']), email: _s(j['email']));

  @override
  bool operator ==(Object other) => other is MailPerson && other.userId == userId;
  @override
  int get hashCode => userId.hashCode;
}

/// Someone who can be picked as a recipient.
class MailRecipient extends MailPerson {
  final String role;
  final String department;
  const MailRecipient({
    required super.userId,
    required super.name,
    super.email,
    this.role = '',
    this.department = '',
  });

  factory MailRecipient.fromJson(Map<String, dynamic> j) => MailRecipient(
        userId: _s(j['userId']),
        name: _s(j['name']),
        email: _s(j['email']),
        role: _s(j['role']),
        department: _s(j['department']),
      );
}

class MailAttachment {
  final String url;
  final String name;
  final int size;
  final String mime;
  const MailAttachment({required this.url, required this.name, this.size = 0, this.mime = ''});

  factory MailAttachment.fromJson(Map<String, dynamic> j) => MailAttachment(
        url: _s(j['url']),
        name: _s(j['name']),
        size: (j['size'] as num?)?.toInt() ?? 0,
        mime: _s(j['mime']),
      );

  Map<String, dynamic> toJson() => {'url': url, 'name': name, 'size': size, 'mime': mime};

  bool get isImage => mime.startsWith('image/');

  String get sizeLabel {
    if (size <= 0) return '';
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(0)} KB';
    return '${(size / 1024 / 1024).toStringAsFixed(1)} MB';
  }
}

/// A CRM record a mail is about (Phase 2): lead, booking or employee.
class MailLink {
  final String type; // lead | booking | employee
  final String id;
  final String label;
  const MailLink({required this.type, required this.id, this.label = ''});

  factory MailLink.fromJson(Map<String, dynamic> j) =>
      MailLink(type: _s(j['type']), id: _s(j['id']), label: _s(j['label']));

  Map<String, dynamic> toJson() => {'type': type, 'id': id};

  /// The screen that shows the record.
  String get route => switch (type) {
        'lead' => '/sales/leads/$id',
        'booking' => '/booking/manage/$id',
        _ => '/staff/$id',
      };

  @override
  bool operator ==(Object other) => other is MailLink && other.type == type && other.id == id;
  @override
  int get hashCode => Object.hash(type, id);
}

/// The signed-in person's signature.
class MailSettingsData {
  final String signatureDelta;
  final String signatureText;
  final bool autoSignature;
  const MailSettingsData({this.signatureDelta = '', this.signatureText = '', this.autoSignature = true});

  bool get hasSignature => signatureText.trim().isNotEmpty;

  factory MailSettingsData.fromJson(Map<String, dynamic> j) => MailSettingsData(
        signatureDelta: _s(j['signatureDelta']),
        signatureText: _s(j['signatureText']),
        autoSignature: j['autoSignature'] != false,
      );
}

class MailTemplate {
  final String id;
  final String name;
  final String subject;
  final String bodyDelta;
  final String bodyText;
  final bool shared;
  final String ownerName;
  final bool canEdit;
  const MailTemplate({
    required this.id,
    required this.name,
    this.subject = '',
    this.bodyDelta = '',
    this.bodyText = '',
    this.shared = false,
    this.ownerName = '',
    this.canEdit = false,
  });

  factory MailTemplate.fromJson(Map<String, dynamic> j) => MailTemplate(
        id: _s(j['id']),
        name: _s(j['name']),
        subject: _s(j['subject']),
        bodyDelta: _s(j['bodyDelta']),
        bodyText: _s(j['bodyText']),
        shared: j['shared'] == true,
        ownerName: _s(j['ownerName']),
        canEdit: j['canEdit'] == true,
      );
}

class MailTemplateList {
  final bool canManageShared;
  final List<MailTemplate> templates;
  const MailTemplateList({this.canManageShared = false, this.templates = const []});

  factory MailTemplateList.fromJson(Map<String, dynamic> j) => MailTemplateList(
        canManageShared: j['canManageShared'] == true,
        templates: ((j['templates'] as List?) ?? const [])
            .map((e) => MailTemplate.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class MailMessage {
  final String id;
  final String threadId;
  final String? inReplyTo;
  final String kind; // '' | reply | reply_all | forward
  final String status; // draft | sent
  final bool isMine;
  final MailPerson from;
  final List<MailPerson> to;
  final List<MailPerson> cc;
  final List<MailPerson> bcc; // only filled for the sender
  final String subject;
  final String bodyDelta; // Quill Delta JSON
  final String bodyText;
  final List<MailAttachment> attachments;
  final List<MailLink> links;
  final DateTime? sentAt;
  final DateTime? updatedAt;

  const MailMessage({
    required this.id,
    required this.threadId,
    this.inReplyTo,
    this.kind = '',
    this.status = 'sent',
    this.isMine = false,
    required this.from,
    this.to = const [],
    this.cc = const [],
    this.bcc = const [],
    this.subject = '',
    this.bodyDelta = '',
    this.bodyText = '',
    this.attachments = const [],
    this.links = const [],
    this.sentAt,
    this.updatedAt,
  });

  bool get isDraft => status == 'draft';

  static List<MailPerson> _people(Object? v) => ((v as List?) ?? const [])
      .map((e) => MailPerson.fromJson(e as Map<String, dynamic>))
      .toList();

  factory MailMessage.fromJson(Map<String, dynamic> j) => MailMessage(
        id: _s(j['id']),
        threadId: _s(j['threadId']),
        inReplyTo: j['inReplyTo'] == null ? null : _s(j['inReplyTo']),
        kind: _s(j['kind']),
        status: _s(j['status']).isEmpty ? 'sent' : _s(j['status']),
        isMine: j['isMine'] == true,
        from: MailPerson.fromJson((j['from'] as Map<String, dynamic>?) ?? const {}),
        to: _people(j['to']),
        cc: _people(j['cc']),
        bcc: _people(j['bcc']),
        subject: _s(j['subject']),
        bodyDelta: _s(j['bodyDelta']),
        bodyText: _s(j['bodyText']),
        attachments: ((j['attachments'] as List?) ?? const [])
            .map((e) => MailAttachment.fromJson(e as Map<String, dynamic>))
            .toList(),
        links: ((j['links'] as List?) ?? const [])
            .map((e) => MailLink.fromJson(e as Map<String, dynamic>))
            .toList(),
        sentAt: _date(j['sentAt']),
        updatedAt: _date(j['updatedAt']),
      );
}

/// One row of a folder list (a conversation, or a single draft).
class MailListItem {
  final String threadId;
  final String messageId;
  final String folder;
  final String subject;
  final String preview;
  final String fromName;
  final String toNames;
  final List<String> senders;
  final DateTime? at;
  final int count;
  final int unread;
  final bool starred;
  final bool hasAttachments;

  const MailListItem({
    required this.threadId,
    required this.messageId,
    required this.folder,
    this.subject = '',
    this.preview = '',
    this.fromName = '',
    this.toNames = '',
    this.senders = const [],
    this.at,
    this.count = 1,
    this.unread = 0,
    this.starred = false,
    this.hasAttachments = false,
  });

  bool get isUnread => unread > 0;

  factory MailListItem.fromJson(Map<String, dynamic> j) => MailListItem(
        threadId: _s(j['threadId']),
        messageId: _s(j['messageId']),
        folder: _s(j['folder']),
        subject: _s(j['subject']),
        preview: _s(j['preview']),
        fromName: _s(j['fromName']),
        toNames: _s(j['toNames']),
        senders: ((j['senders'] as List?) ?? const []).map(_s).toList(),
        at: _date(j['at']),
        count: (j['count'] as num?)?.toInt() ?? 1,
        unread: (j['unread'] as num?)?.toInt() ?? 0,
        starred: j['starred'] == true,
        hasAttachments: j['hasAttachments'] == true,
      );
}

class MailFolderPage {
  final String folder;
  final int page;
  final int limit;
  final int total;
  final List<MailListItem> items;
  const MailFolderPage({
    required this.folder,
    required this.page,
    required this.limit,
    required this.total,
    required this.items,
  });

  bool get hasMore => page * limit < total;

  factory MailFolderPage.fromJson(Map<String, dynamic> j) => MailFolderPage(
        folder: _s(j['folder']),
        page: (j['page'] as num?)?.toInt() ?? 1,
        limit: (j['limit'] as num?)?.toInt() ?? 30,
        total: (j['total'] as num?)?.toInt() ?? 0,
        items: ((j['items'] as List?) ?? const [])
            .map((e) => MailListItem.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class MailThread {
  final String threadId;
  final String subject;
  final bool starred;
  final bool trashed;
  final int unread;
  final List<MailMessage> messages;
  const MailThread({
    required this.threadId,
    required this.subject,
    this.starred = false,
    this.trashed = false,
    this.unread = 0,
    this.messages = const [],
  });

  List<MailMessage> get sentMessages => messages.where((m) => !m.isDraft).toList();

  factory MailThread.fromJson(Map<String, dynamic> j) => MailThread(
        threadId: _s(j['threadId']),
        subject: _s(j['subject']),
        starred: j['starred'] == true,
        trashed: j['trashed'] == true,
        unread: (j['unread'] as num?)?.toInt() ?? 0,
        messages: ((j['messages'] as List?) ?? const [])
            .map((e) => MailMessage.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

/// What the compose window sends to the server (draft save or send).
class MailDraftInput {
  final List<MailPerson> to;
  final List<MailPerson> cc;
  final List<MailPerson> bcc;
  final String subject;
  final String bodyDelta;
  final String bodyText;
  final List<MailAttachment> attachments;
  final List<MailLink> links;
  final String? inReplyTo;
  final String kind;

  const MailDraftInput({
    this.to = const [],
    this.cc = const [],
    this.bcc = const [],
    this.subject = '',
    this.bodyDelta = '',
    this.bodyText = '',
    this.attachments = const [],
    this.links = const [],
    this.inReplyTo,
    this.kind = '',
  });

  Map<String, dynamic> toJson() => {
        'to': to.map((p) => p.userId).toList(),
        'cc': cc.map((p) => p.userId).toList(),
        'bcc': bcc.map((p) => p.userId).toList(),
        'subject': subject,
        'bodyDelta': bodyDelta,
        'bodyText': bodyText,
        'attachments': attachments.map((a) => a.toJson()).toList(),
        'links': links.map((l) => l.toJson()).toList(),
        if (inReplyTo != null) 'inReplyTo': inReplyTo,
        if (kind.isNotEmpty) 'kind': kind,
      };
}
