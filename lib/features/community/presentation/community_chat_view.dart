import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/features/community/controllers/community_api_service.dart';
import 'package:nizan_crm/features/community/data/community_models.dart';
import 'package:nizan_crm/features/community/presentation/community_dialogs.dart';
import 'package:nizan_crm/features/community/presentation/community_widgets.dart';
import 'package:nizan_crm/features/mail/data/mail_models.dart' show MailAttachment;
import 'package:nizan_crm/features/mail/presentation/mail_compose.dart'
    show mailFileExtensions, mailMaxAttachments, mailMaxFileBytes, mailMimeFor;
import 'package:nizan_crm/features/mail/presentation/mail_style.dart';
import 'package:nizan_crm/features/mail/presentation/mail_widgets.dart';
import 'package:nizan_crm/providers/dio_provider.dart' show apiBaseUrl;

const _pollEvery = Duration(seconds: 5);

/// One open group: header, pinned bar, messages, and the box to write in.
/// New, edited and deleted messages arrive by asking the server for changes
/// every few seconds.
class CommunityChatView extends ConsumerStatefulWidget {
  const CommunityChatView({super.key, required this.groupId, required this.onGone, this.onBack});
  final String groupId;

  /// The person left, was taken out, or the group was deleted.
  final VoidCallback onGone;
  final VoidCallback? onBack;

  @override
  ConsumerState<CommunityChatView> createState() => _CommunityChatViewState();
}

class _CommunityChatViewState extends ConsumerState<CommunityChatView> with WidgetsBindingObserver {
  final Map<String, CommunityMessage> _byId = {};
  final Set<String> _hidden = {}; // deleted for me on this screen
  List<CommunityMessage> _pinned = const [];
  String _since = '';
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingOlder = false;
  bool _checking = false;
  Object? _error;
  Timer? _timer;
  String _readUpTo = '';

  final _scroll = ScrollController();
  final _text = TextEditingController();
  final _focus = FocusNode();
  CommunityMessage? _replyTo;
  CommunityMessage? _editing;
  List<MailAttachment> _files = const [];
  final List<String> _uploading = [];
  bool _sending = false;

  // The id of the message being sent: kept when a send fails, so trying again
  // can't post it twice.
  String? _clientId;

  bool _searching = false;
  final _search = TextEditingController();
  Timer? _searchWait;
  List<CommunityMessage>? _found;

  CommunityApiService get _api => ref.read(communityApiServiceProvider);
  String get _id => widget.groupId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) _loadOlder();
    });
    _load();
    _timer = Timer.periodic(_pollEvery, (_) => _check());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _searchWait?.cancel();
    _scroll.dispose();
    _text.dispose();
    _focus.dispose();
    _search.dispose();
    super.dispose();
  }

  bool get _onScreen {
    final s = WidgetsBinding.instance.lifecycleState;
    return s == null || s == AppLifecycleState.resumed;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  void _put(Iterable<CommunityMessage> list) {
    for (final m in list) {
      if (!_hidden.contains(m.id)) _byId[m.id] = m;
      // quotes of an edited or deleted message follow it
      for (final e in _byId.entries.toList()) {
        final q = e.value.replyTo;
        if (q != null && q.id == m.id && q.text != m.summary) _byId[e.key] = _withQuote(e.value, m);
      }
    }
  }

  static CommunityMessage _withQuote(CommunityMessage m, CommunityMessage original) => CommunityMessage(
        id: m.id,
        senderId: m.senderId,
        senderName: m.senderName,
        isMine: m.isMine,
        text: m.text,
        attachments: m.attachments,
        replyTo: CommunityQuote(id: original.id, senderName: original.senderName, text: original.summary),
        edited: m.edited,
        deleted: m.deleted,
        deletedByAdmin: m.deletedByAdmin,
        pinned: m.pinned,
        at: m.at,
      );

  Future<void> _load() async {
    try {
      final page = await _api.getMessages(_id);
      if (!mounted) return;
      setState(() {
        _byId.clear();
        _put(page.messages);
        _since = page.now;
        _hasMore = page.hasMore;
        _loading = false;
        _error = null;
      });
      _markRead();
      await _loadPinned();
    } catch (e) {
      if (!mounted) return;
      if (_wentAway(e)) return;
      setState(() {
        _loading = false;
        _error = e;
      });
    }
  }

  bool _wentAway(Object e) {
    if (errorKind(e) != 1) return false;
    widget.onGone();
    return true;
  }

  Future<void> _loadPinned() async {
    try {
      final page = await _api.getMessages(_id, pinned: true);
      if (mounted) setState(() => _pinned = page.messages.reversed.toList());
    } catch (_) {
      // the chat works without its pinned bar
    }
  }

  /// What changed since the last answer.
  Future<void> _check() async {
    if (_checking || _loading || !_onScreen) return;
    if (_since.isEmpty) return _load();
    _checking = true;
    try {
      final page = await _api.getMessages(_id, since: _since);
      if (!mounted) return;
      if (page.hasMore) return await _load();
      _since = page.now;
      final changed = page.messages.where((m) => !_same(_byId[m.id], m)).toList();
      if (changed.isNotEmpty) {
        // An old message that changed but isn't loaded stays unloaded, or it would sit above a gap.
        final oldest = _hasMore && _byId.isNotEmpty ? _ordered().last.at : null;
        setState(() => _put(changed.where((m) => oldest == null || !m.at.isBefore(oldest))));
        if (changed.any((m) => m.isSystem)) ref.invalidate(communityGroupProvider(_id));
        ref.invalidate(communityGroupsProvider);
        await _loadPinned();
      }
      _markRead();
    } catch (e) {
      if (mounted) _wentAway(e); // offline: try again on the next tick
    } finally {
      _checking = false;
    }
  }

  static bool _same(CommunityMessage? a, CommunityMessage b) =>
      a != null && a.text == b.text && a.edited == b.edited && a.deleted == b.deleted && a.pinned == b.pinned;

  Future<void> _loadOlder() async {
    if (_loadingOlder || !_hasMore || _byId.isEmpty) return;
    setState(() => _loadingOlder = true);
    try {
      final page = await _api.getMessages(_id, before: _ordered().last.id);
      if (!mounted) return;
      setState(() {
        _put(page.messages);
        _hasMore = page.hasMore;
      });
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _loadingOlder = false);
    }
  }

  /// Newest first (the list is drawn from the bottom up).
  List<CommunityMessage> _ordered() {
    final list = _byId.values.toList();
    list.sort((a, b) {
      final c = b.at.compareTo(a.at);
      return c != 0 ? c : b.id.compareTo(a.id);
    });
    return list;
  }

  Future<void> _markRead() async {
    if (_byId.isEmpty || !_onScreen) return;
    final newest = _ordered().first.id;
    if (newest == _readUpTo) return;
    final before = _readUpTo;
    _readUpTo = newest;
    try {
      await _api.markRead(_id, newest);
      if (mounted) ref.read(communityRefreshProvider.notifier).bump();
    } catch (_) {
      _readUpTo = before; // next check tries again
    }
  }

  // ── writing ──

  void _cancelContext() => setState(() {
        if (_editing != null) _text.clear();
        _editing = null;
        _replyTo = null;
      });

  Future<void> _submit() async {
    final text = _text.text.trim();
    if (_sending || _uploading.isNotEmpty) return;
    final editing = _editing;
    if (text.isEmpty && _files.isEmpty && (editing == null || editing.attachments.isEmpty)) return;
    setState(() => _sending = true);
    try {
      final CommunityMessage saved;
      if (editing != null) {
        saved = await _api.edit(_id, editing.id, text);
      } else {
        _clientId ??= '${DateTime.now().microsecondsSinceEpoch}-${identityHashCode(this)}';
        saved = await _api.send(_id, text: text, clientId: _clientId!, attachments: _files, replyTo: _replyTo?.id);
      }
      if (!mounted) return;
      setState(() {
        _put([saved]);
        _clientId = null;
        _text.clear();
        _files = const [];
        _replyTo = null;
        _editing = null;
      });
      if (editing == null && _scroll.hasClients) _scroll.jumpTo(0);
      _markRead();
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) {
        setState(() => _sending = false);
        _focus.requestFocus();
      }
    }
  }

  Future<void> _attach() async {
    final room = mailMaxAttachments - _files.length - _uploading.length;
    if (room <= 0) return showWarningSnackBar(context, 'You can attach up to $mailMaxAttachments files.');
    final picked = await FilePicker.pickFiles(
      allowMultiple: true,
      withData: true,
      type: FileType.custom,
      allowedExtensions: mailFileExtensions,
    );
    if (picked == null || !mounted) return;
    if (picked.files.length > room) {
      showWarningSnackBar(context, 'Only the first files were added (max $mailMaxAttachments).');
    }
    for (final f in picked.files.take(room)) {
      final bytes = f.bytes;
      if (bytes == null) continue;
      if (bytes.length > mailMaxFileBytes) {
        showWarningSnackBar(context, '${f.name} is larger than 10 MB.');
        continue;
      }
      setState(() => _uploading.add(f.name));
      try {
        final att = await _api.upload(_id, name: f.name, bytes: bytes, mime: mailMimeFor(f.name));
        if (!mounted) return;
        setState(() => _files = [..._files, att]);
      } catch (e) {
        if (mounted) showErrorSnackBar(context, e);
      } finally {
        if (mounted) setState(() => _uploading.remove(f.name));
      }
      if (!mounted) return;
    }
  }

  // ── a message's menu ──

  Future<void> _act(CommunityMessage m, CommunityAction action, {required bool groupAdmin}) async {
    try {
      switch (action) {
        case CommunityAction.reply:
          setState(() {
            if (_editing != null) _text.clear();
            _editing = null;
            _replyTo = m;
          });
          _focus.requestFocus();
        case CommunityAction.edit:
          setState(() {
            _replyTo = null;
            _editing = m;
            _text.text = m.text;
            _text.selection = TextSelection.collapsed(offset: m.text.length);
          });
          _focus.requestFocus();
        case CommunityAction.copy:
          await Clipboard.setData(ClipboardData(text: m.text));
          if (mounted) showSuccessSnackBar(context, 'Copied');
        case CommunityAction.pin:
          final saved = await _api.pin(_id, m.id, !m.pinned);
          if (!mounted) return;
          setState(() => _put([saved]));
          await _loadPinned();
        case CommunityAction.seen:
          await showDialog<void>(context: context, builder: (_) => CommunitySeenDialog(groupId: _id, messageId: m.id));
        case CommunityAction.delete:
          await _delete(m, groupAdmin: groupAdmin);
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    }
  }

  Future<void> _delete(CommunityMessage m, {required bool groupAdmin}) async {
    final choice = await showDialog<String>(
      context: context,
      builder: (c) => MailDialog(
        eyebrow: 'COMMUNITY',
        title: 'Delete message?',
        icon: Icons.delete_outline_rounded,
        width: 460,
        actions: [
          mailQuietButton('Cancel', () => Navigator.pop(c)),
          OutlinedButton(style: MailBrand.outlined(), onPressed: () => Navigator.pop(c, 'me'), child: const Text('Delete for me')),
          if (m.canDeleteForAll(DateTime.now(), groupAdmin: groupAdmin))
            FilledButton(
              style: MailBrand.filled().copyWith(backgroundColor: const WidgetStatePropertyAll(Color(0xFFB42318))),
              onPressed: () => Navigator.pop(c, 'everyone'),
              child: const Text('Delete for everyone'),
            ),
        ],
        child: Text(
          m.isMine || m.deleted
              ? 'This cannot be undone.'
              : 'This message is from ${m.senderName}. This cannot be undone.',
          style: MailBrand.text(14.5, height: 1.5),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'everyone') {
      final saved = await _api.deleteForEveryone(_id, m.id);
      if (!mounted) return;
      setState(() {
        _put([saved]);
        if (_editing?.id == m.id) {
          _editing = null;
          _text.clear();
        }
        if (_replyTo?.id == m.id) _replyTo = null;
      });
    } else {
      await _api.deleteForMe(_id, m.id);
      if (!mounted) return;
      setState(() {
        _hidden.add(m.id);
        _byId.remove(m.id);
      });
    }
    ref.invalidate(communityGroupsProvider);
    await _loadPinned();
  }

  // ── search ──

  void _onSearch(String v) {
    _searchWait?.cancel();
    _searchWait = Timer(const Duration(milliseconds: 350), () async {
      final q = v.trim();
      if (q.isEmpty) return setState(() => _found = null);
      try {
        final page = await _api.getMessages(_id, q: q);
        if (mounted && _search.text.trim() == q) setState(() => _found = page.messages.reversed.toList());
      } catch (e) {
        if (mounted) showErrorSnackBar(context, e);
      }
    });
  }

  void _toggleSearch() => setState(() {
        _searching = !_searching;
        _search.clear();
        _found = null;
      });

  Future<void> _openInfo() async {
    final gone = await showDialog<bool>(context: context, builder: (_) => CommunityGroupDialog(groupId: _id));
    if (gone == true && mounted) widget.onGone();
  }

  String _fileUrl(String messageId, int i) {
    final token = ref.read(authSessionProvider)?.token ?? '';
    return '$apiBaseUrl/community/groups/$_id/messages/$messageId/files/$i?token=${Uri.encodeQueryComponent(token)}';
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(communityGroupProvider(_id));
    final group = async.asData?.value ?? async.unwrapPrevious().asData?.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(group),
        if (_searching)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: TextField(
              key: const Key('community_search'),
              controller: _search,
              autofocus: true,
              onChanged: _onSearch,
              decoration: communityInput('Search in this group', icon: Icons.search_rounded),
            ),
          )
        else if (_pinned.isNotEmpty)
          _PinnedBar(pinned: _pinned),
        Expanded(child: ColoredBox(color: MailBrand.page, child: _messages(group))),
        if (group != null) group.canPost ? _composer() : const _ReadOnlyBar(),
      ],
    );
  }

  Widget _header(CommunityGroup? group) => Container(
        padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
        decoration: const BoxDecoration(color: MailBrand.card, border: Border(bottom: BorderSide(color: MailBrand.border))),
        child: Row(
          children: [
            if (widget.onBack != null)
              IconButton(tooltip: 'Back', onPressed: widget.onBack, icon: const Icon(Icons.arrow_back_rounded)),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: group == null ? null : _openInfo,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Row(
                    children: [
                      CommunityAvatar(name: group?.name ?? '', isTeam: group?.team.isNotEmpty ?? false),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(group?.name ?? '',
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: MailBrand.serif(22, color: MailBrand.maroon)),
                            if (group != null)
                              Text(
                                '${group.members.length} ${group.members.length == 1 ? 'member' : 'members'}'
                                '${group.onlyAdminsPost ? ' · only admins write' : ''}${group.muted ? ' · muted' : ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: MailBrand.text(12.5, color: MailBrand.inkSoft),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: _searching ? 'Close search' : 'Search',
              color: MailBrand.maroon,
              onPressed: _toggleSearch,
              icon: Icon(_searching ? Icons.close_rounded : Icons.search_rounded),
            ),
            IconButton(
              tooltip: 'Group info',
              color: MailBrand.maroon,
              onPressed: group == null ? null : _openInfo,
              icon: const Icon(Icons.info_outline_rounded),
            ),
          ],
        ),
      );

  Widget _messages(CommunityGroup? group) {
    if (_loading) return const Center(child: CircularProgressIndicator(color: MailBrand.maroon));
    if (_error != null) {
      return AppErrorView(
        error: _error,
        onRetry: () {
          setState(() => _loading = true);
          _load();
        },
      );
    }
    final found = _found;
    final list = found ?? _ordered();
    if (list.isEmpty) {
      return MailEmptyState(
        icon: found == null ? Icons.forum_outlined : Icons.search_off_rounded,
        title: found == null ? 'No messages yet' : 'No message matches.',
        subtitle: found == null ? 'Write the first update for this group.' : null,
      );
    }
    final admin = group?.isAdmin ?? false;
    return ListView.builder(
      controller: found == null ? _scroll : null,
      reverse: found == null,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      itemCount: list.length + (found == null && _loadingOlder ? 1 : 0),
      itemBuilder: (context, i) {
        if (i == list.length) {
          return const Padding(
            padding: EdgeInsets.all(12),
            child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
          );
        }
        final m = list[i];
        // The message above this one on the screen (older in the chat, newer in search results).
        final above = found == null ? (i + 1 < list.length ? list[i + 1] : null) : (i > 0 ? list[i - 1] : null);
        final newDay = above == null || !DateUtils.isSameDay(above.at, m.at);
        return Column(
          key: ValueKey(m.id),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (newDay) CommunityNote(text: _dayLabel(m.at)),
            if (m.isSystem)
              CommunityNote(text: m.text, quiet: true)
            else
              CommunityBubble(
                message: m,
                showSender: !m.isMine && (newDay || above.isSystem || above.senderId != m.senderId),
                groupAdmin: admin,
                canPost: group?.canPost ?? false,
                fileUrl: (i) => _fileUrl(m.id, i),
                onAction: (a) => _act(m, a, groupAdmin: admin),
              ),
          ],
        );
      },
    );
  }

  static String _dayLabel(DateTime t) {
    final now = DateTime.now();
    if (DateUtils.isSameDay(t, now)) return 'Today';
    if (DateUtils.isSameDay(t, DateTime(now.year, now.month, now.day - 1))) return 'Yesterday';
    return DateFormat(t.year == now.year ? 'EEE, d MMM' : 'd MMM yyyy').format(t);
  }

  Widget _composer() {
    final about = _editing ?? _replyTo;
    // Enter sends on a computer; on a phone it makes a new line.
    final enterSends = switch (defaultTargetPlatform) {
      TargetPlatform.android || TargetPlatform.iOS => false,
      _ => true,
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      decoration: const BoxDecoration(color: MailBrand.card, border: Border(top: BorderSide(color: MailBrand.border))),
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (about != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: CommunityQuoteBox(
                        title: _editing != null
                            ? 'Editing your message'
                            : 'Reply to ${about.isMine ? 'yourself' : about.senderName}',
                        text: about.summary,
                      ),
                    ),
                    IconButton(tooltip: 'Cancel', onPressed: _cancelContext, icon: const Icon(Icons.close_rounded, size: 20)),
                  ],
                ),
              ),
            if (_editing == null && (_files.isNotEmpty || _uploading.isNotEmpty))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final f in _files)
                      MailAttachmentChip(
                        attachment: f,
                        onRemove: _sending ? null : () => setState(() => _files = _files.where((x) => x != f).toList()),
                      ),
                    for (final n in _uploading) MailAttachmentChip(attachment: MailAttachment(url: '', name: n), uploading: true),
                  ],
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (_editing == null)
                  IconButton(
                    tooltip: 'Attach files',
                    color: MailBrand.goldDark,
                    onPressed: _sending ? null : _attach,
                    icon: const Icon(Icons.attach_file_rounded),
                  ),
                Expanded(
                  child: CallbackShortcuts(
                    bindings: {if (enterSends) const SingleActivator(LogicalKeyboardKey.enter): _submit},
                    child: TextField(
                      key: const Key('community_input'),
                      controller: _text,
                      focusNode: _focus,
                      minLines: 1,
                      maxLines: 5,
                      maxLength: 5000,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: communityInput('Write a message').copyWith(counterText: ''),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  key: const Key('community_send'),
                  tooltip: _editing != null ? 'Save' : 'Send',
                  style: IconButton.styleFrom(backgroundColor: MailBrand.maroon, foregroundColor: Colors.white),
                  onPressed: _sending || _uploading.isNotEmpty ? null : _submit,
                  icon: _sending
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Icon(_editing != null ? Icons.check_rounded : Icons.send_rounded, size: 20),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ReadOnlyBar extends StatelessWidget {
  const _ReadOnlyBar();
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: const BoxDecoration(color: MailBrand.card, border: Border(top: BorderSide(color: MailBrand.border))),
        child: Text('Only group admins can write here.',
            textAlign: TextAlign.center, style: MailBrand.text(13.5, color: MailBrand.inkSoft)),
      );
}

/// The latest pinned message; tapping shows them all in full.
class _PinnedBar extends StatelessWidget {
  const _PinnedBar({required this.pinned});
  final List<CommunityMessage> pinned; // newest first

  @override
  Widget build(BuildContext context) => Material(
        color: MailBrand.goldSoft,
        child: InkWell(
          key: const Key('community_pinned'),
          onTap: () => showDialog<void>(
            context: context,
            builder: (_) => MailDialog(
              eyebrow: 'COMMUNITY',
              title: 'Pinned messages',
              icon: Icons.push_pin_outlined,
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: pinned.length,
                separatorBuilder: (_, _) => const Divider(color: MailBrand.border, height: 24),
                itemBuilder: (_, i) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${pinned[i].senderName} · ${mailFullTime(pinned[i].at)}',
                        style: MailBrand.text(12, weight: FontWeight.w600, color: MailBrand.goldDark)),
                    const SizedBox(height: 4),
                    SelectableText(pinned[i].summary, style: MailBrand.text(14.5, height: 1.45)),
                  ],
                ),
              ),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                const Icon(Icons.push_pin_rounded, size: 16, color: MailBrand.goldDark),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(pinned.first.summary.replaceAll('\n', ' '),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: MailBrand.text(13.5, weight: FontWeight.w600)),
                ),
                if (pinned.length > 1)
                  Text('+${pinned.length - 1} more',
                      style: MailBrand.text(12, weight: FontWeight.w700, color: MailBrand.goldDark)),
              ],
            ),
          ),
        ),
      );
}
