import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/features/mail/controllers/mail_api_service.dart';
import 'package:nizan_crm/features/mail/data/mail_models.dart';
import 'package:nizan_crm/features/mail/presentation/mail_compose.dart';
import 'package:nizan_crm/features/mail/presentation/mail_extras.dart' show mailLinkIcon;
import 'package:nizan_crm/features/mail/presentation/mail_pdf.dart';
import 'package:nizan_crm/features/mail/presentation/mail_style.dart';
import 'package:nizan_crm/features/mail/presentation/mail_widgets.dart';
import 'package:nizan_crm/providers/dio_provider.dart' show apiBaseUrl;

/// Full-screen conversation (phones, and links from notifications).
class MailThreadPage extends StatelessWidget {
  const MailThreadPage({super.key, required this.threadId});
  final String threadId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MailBrand.card,
      body: SafeArea(
        child: MailThreadView(
          threadId: threadId,
          onClose: () => context.canPop() ? context.pop() : context.go('/mail'),
        ),
      ),
    );
  }
}

/// One conversation: subject, actions, and every message the user holds,
/// oldest first; older ones collapsed to a line (tap to open), like Gmail.
class MailThreadView extends ConsumerStatefulWidget {
  const MailThreadView({super.key, required this.threadId, this.onClose});
  final String threadId;

  /// Back / close (leaves the reading pane or the page). Also called after the
  /// conversation is moved to Trash or deleted.
  final VoidCallback? onClose;

  @override
  ConsumerState<MailThreadView> createState() => _MailThreadViewState();
}

class _MailThreadViewState extends ConsumerState<MailThreadView> {
  final Set<String> _expanded = {};
  String _markedReadFor = '';
  bool _busy = false;

  void _markReadOnce(MailThread t) {
    if (t.unread == 0 || _markedReadFor == t.threadId) return;
    _markedReadFor = t.threadId;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await ref.read(mailApiServiceProvider).updateThread(t.threadId, read: true);
        ref.read(mailRefreshProvider.notifier).bump();
      } catch (_) {
        // Not worth an error: it stays bold until the next open.
      }
    });
  }

  Future<void> _act(Future<void> Function() action, {String? done, bool close = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      ref.read(mailRefreshProvider.notifier).bump();
      if (!mounted) return;
      if (done != null) ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(done)));
      if (close) widget.onClose?.call();
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteForever(String threadId) async {
    final yes = await showMailConfirm(
      context,
      title: 'Delete forever?',
      message: 'This removes the conversation from your mailbox for good. It can\'t be undone. Other people keep their own copies.',
      confirmLabel: 'Delete forever',
      icon: Icons.delete_forever_outlined,
      danger: true,
    );
    if (!yes) return;
    final api = ref.read(mailApiServiceProvider);
    await _act(() => api.deleteForever(threadId), done: 'Deleted', close: true);
  }

  Future<void> _compose(MailComposeSeed seed) async {
    await showMailCompose(context, seed: seed);
  }

  Future<void> _print(String subject, List<MailMessage> messages, {bool download = false}) async {
    if (messages.isEmpty) return;
    try {
      await printMail(subject: subject, messages: messages, download: download);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e, fallback: 'Could not make the PDF.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(mailThreadProvider(widget.threadId));
    final session = ref.watch(authSessionProvider);
    final meId = session?.userId ?? '';
    final token = session?.token ?? '';

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator(color: MailBrand.maroon)),
      error: (e, _) => Center(
        child: AppErrorView(error: e, onRetry: () => ref.invalidate(mailThreadProvider(widget.threadId))),
      ),
      data: (t) {
        _markReadOnce(t);
        final api = ref.read(mailApiServiceProvider);
        final sent = t.sentMessages;
        final last = sent.isEmpty ? null : sent.last;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── toolbar ──
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: const BoxDecoration(
                color: MailBrand.card,
                border: Border(bottom: BorderSide(color: MailBrand.border)),
              ),
              child: IconTheme.merge(
                data: const IconThemeData(color: MailBrand.inkSoft),
                child: Row(
                children: [
                  if (widget.onClose != null)
                    IconButton(tooltip: 'Back', onPressed: widget.onClose, icon: const Icon(Icons.arrow_back)),
                  if (t.trashed)
                    TextButton.icon(
                      onPressed: _busy
                          ? null
                          : () => _act(() => api.updateThread(t.threadId, trashed: false), done: 'Moved back from Trash'),
                      icon: const Icon(Icons.restore_from_trash_outlined, size: 18),
                      label: const Text('Restore'),
                    )
                  else
                    IconButton(
                      tooltip: 'Move to Trash',
                      onPressed: _busy
                          ? null
                          : () => _act(() => api.updateThread(t.threadId, trashed: true), done: 'Moved to Trash', close: true),
                      icon: const Icon(Icons.delete_outline_rounded),
                    ),
                  if (t.trashed)
                    TextButton.icon(
                      onPressed: _busy ? null : () => _deleteForever(t.threadId),
                      icon: const Icon(Icons.delete_forever_outlined, size: 18),
                      label: const Text('Delete forever'),
                    ),
                  IconButton(
                    tooltip: 'Mark as unread',
                    onPressed: _busy
                        ? null
                        : () => _act(() => api.updateThread(t.threadId, read: false), close: true),
                    icon: const Icon(Icons.mark_email_unread_outlined),
                  ),
                  const Spacer(),
                  PopupMenuButton<String>(
                    tooltip: 'Print or save as PDF',
                    icon: const Icon(Icons.print_outlined),
                    onSelected: (v) => _print(t.subject, sent, download: v == 'download'),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'print', child: Text('Print conversation (letterhead)')),
                      PopupMenuItem(value: 'download', child: Text('Download as PDF')),
                    ],
                  ),
                  IconButton(
                    tooltip: t.starred ? 'Remove star' : 'Star',
                    onPressed: _busy ? null : () => _act(() => api.updateThread(t.threadId, starred: !t.starred)),
                    icon: Icon(t.starred ? Icons.star_rounded : Icons.star_border_rounded,
                        color: t.starred ? MailBrand.star : null),
                  ),
                ],
              ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 22, 24, 28),
                children: [
                  Row(
                    children: [
                      Text('INTERNAL MAIL', style: MailBrand.eyebrow()),
                      const SizedBox(width: 10),
                      if (sent.length > 1)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(color: MailBrand.goldSoft, borderRadius: BorderRadius.circular(10)),
                          child: Text('${sent.length} messages',
                              style: MailBrand.text(11, weight: FontWeight.w700, color: MailBrand.goldDark)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SelectableText(
                    t.subject.isEmpty ? '(no subject)' : t.subject,
                    style: MailBrand.serif(32, color: MailBrand.maroon),
                  ),
                  const SizedBox(height: 10),
                  const MailGoldRule(width: 48),
                  const SizedBox(height: 20),
                  for (final m in t.messages)
                    _MessageCard(
                      message: m,
                      meId: meId,
                      expanded: m == t.messages.last || m.isDraft || _expanded.contains(m.id),
                      onToggle: () => setState(() {
                        if (!_expanded.remove(m.id)) _expanded.add(m.id);
                      }),
                      onEditDraft: () => _compose(MailComposeSeed.fromDraft(m)),
                      onReply: () => _compose(MailComposeSeed.reply(m, meId: meId)),
                      onReplyAll: () => _compose(MailComposeSeed.reply(m, meId: meId, all: true)),
                      onForward: () => _compose(MailComposeSeed.forward(m)),
                      onPrint: () => _print(m.subject, [m]),
                      attachmentUrl: (id, i) =>
                          '$apiBaseUrl/mail/attachments/$id/$i?token=${Uri.encodeQueryComponent(token)}',
                    ),
                  if (last != null) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        FilledButton.icon(
                          style: MailBrand.filled(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12)),
                          onPressed: () => _compose(MailComposeSeed.reply(last, meId: meId)),
                          icon: const Icon(Icons.reply_rounded, size: 18),
                          label: const Text('Reply'),
                        ),
                        if (_others(last, meId) > 1)
                          OutlinedButton.icon(
                            style: MailBrand.outlined(),
                            onPressed: () => _compose(MailComposeSeed.reply(last, meId: meId, all: true)),
                            icon: const Icon(Icons.reply_all_rounded, size: 18),
                            label: const Text('Reply all'),
                          ),
                        OutlinedButton.icon(
                          style: MailBrand.outlined(),
                          onPressed: () => _compose(MailComposeSeed.forward(last)),
                          icon: const Icon(Icons.forward_rounded, size: 18),
                          label: const Text('Forward'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  /// People other than me on a message (decides whether Reply all is offered).
  int _others(MailMessage m, String meId) =>
      {m.from, ...m.to, ...m.cc}.where((p) => p.userId != meId).length;
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.message,
    required this.meId,
    required this.expanded,
    required this.onToggle,
    required this.onEditDraft,
    required this.onReply,
    required this.onReplyAll,
    required this.onForward,
    required this.onPrint,
    required this.attachmentUrl,
  });

  final VoidCallback onPrint;

  /// The server link that opens attachment [index] of message [messageId].
  final String Function(String messageId, int index) attachmentUrl;
  final MailMessage message;
  final String meId;
  final bool expanded;
  final VoidCallback onToggle;
  final VoidCallback onEditDraft;
  final VoidCallback onReply;
  final VoidCallback onReplyAll;
  final VoidCallback onForward;

  @override
  Widget build(BuildContext context) {
    final m = message;
    final fromLabel = m.from.userId == meId ? 'Me' : m.from.name;
    final when = mailFullTime(m.sentAt ?? m.updatedAt);

    if (!expanded) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: MailBrand.page,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
              child: Row(
                children: [
                  MailAvatar(name: m.from.name, size: 32),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 140,
                    child: Text(fromLabel,
                        overflow: TextOverflow.ellipsis, style: MailBrand.text(14, weight: FontWeight.w600)),
                  ),
                  Expanded(
                    child: Text(m.bodyText.replaceAll(RegExp(r'\s+'), ' '),
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: MailBrand.text(13, color: MailBrand.inkSoft)),
                  ),
                  if (m.attachments.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    const Icon(Icons.attach_file_rounded, size: 15, color: MailBrand.goldDark),
                    Text('${m.attachments.length}', style: MailBrand.text(12, color: MailBrand.goldDark)),
                  ],
                  const SizedBox(width: 12),
                  Text(mailListTime(m.sentAt), style: MailBrand.text(12, color: MailBrand.inkSoft)),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final toLine = [
      if (m.to.isNotEmpty) 'to ${peopleNames(m.to, meId: meId)}',
      if (m.cc.isNotEmpty) 'cc ${peopleNames(m.cc, meId: meId)}',
      if (m.bcc.isNotEmpty) 'bcc ${peopleNames(m.bcc, meId: meId)}',
    ].join('  ·  ');

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(18, 16, 8, 20),
      decoration: BoxDecoration(
        color: MailBrand.card,
        borderRadius: BorderRadius.circular(MailBrand.radius),
        border: Border.all(color: m.isDraft ? MailBrand.gold : MailBrand.border, width: m.isDraft ? 1.4 : 1),
        boxShadow: const [BoxShadow(color: Color(0x0A3E111B), blurRadius: 12, offset: Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MailAvatar(name: m.from.name),
              const SizedBox(width: 12),
              Expanded(
                child: InkWell(
                  onTap: m.isDraft ? null : onToggle,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(fromLabel,
                                overflow: TextOverflow.ellipsis,
                                style: MailBrand.text(15.5, weight: FontWeight.w700)),
                          ),
                          if (m.from.email.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text('<${m.from.email}>',
                                  overflow: TextOverflow.ellipsis,
                                  style: MailBrand.text(12, color: MailBrand.inkSoft)),
                            ),
                          ],
                          if (m.isDraft) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                              decoration: BoxDecoration(color: MailBrand.goldSoft, borderRadius: BorderRadius.circular(6)),
                              child: Text('Draft', style: MailBrand.text(11, weight: FontWeight.w700, color: MailBrand.goldDark)),
                            ),
                          ],
                          if (m.kind == 'forward') ...[
                            const SizedBox(width: 8),
                            const Icon(Icons.forward_rounded, size: 14, color: MailBrand.goldDark),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(toLine, style: MailBrand.text(12, color: MailBrand.inkSoft)),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 2, left: 8),
                child: Text(when, style: MailBrand.text(12, color: MailBrand.inkSoft)),
              ),
              if (m.isDraft)
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: MailBrand.maroon),
                  onPressed: onEditDraft,
                  child: const Text('Edit'),
                )
              else
                PopupMenuButton<String>(
                  tooltip: 'More',
                  iconColor: MailBrand.inkSoft,
                  icon: const Icon(Icons.more_vert, size: 20),
                  onSelected: (v) => switch (v) {
                    'reply' => onReply(),
                    'reply_all' => onReplyAll(),
                    'print' => onPrint(),
                    _ => onForward(),
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'reply', child: Text('Reply')),
                    PopupMenuItem(value: 'reply_all', child: Text('Reply all')),
                    PopupMenuItem(value: 'forward', child: Text('Forward')),
                    PopupMenuDivider(),
                    PopupMenuItem(value: 'print', child: Text('Print this mail (letterhead)')),
                  ],
                ),
            ],
          ),
          if (m.links.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(48, 10, 8, 0),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final l in m.links)
                    ActionChip(
                      avatar: Icon(mailLinkIcon(l.type), size: 16, color: MailBrand.maroon),
                      label: Text(l.label.isEmpty ? 'Linked record' : l.label),
                      labelStyle: MailBrand.text(12.5, weight: FontWeight.w600, color: MailBrand.maroon),
                      backgroundColor: MailBrand.maroonSoft,
                      side: BorderSide.none,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      tooltip: 'Open this record',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => context.push(l.route),
                    ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(50, 14, 12, 0),
            child: DefaultTextStyle.merge(
              style: MailBrand.text(14.5, height: 1.55),
              child: MailBodyView(bodyDelta: m.bodyDelta, bodyText: m.bodyText),
            ),
          ),
          if (m.attachments.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(48, 14, 8, 0),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < m.attachments.length; i++)
                    MailAttachmentChip(
                      attachment: m.attachments[i],
                      // a draft's files are the writer's own fresh uploads; a sent mail's go through the server
                      openUrl: m.isDraft ? null : attachmentUrl(m.id, i),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
