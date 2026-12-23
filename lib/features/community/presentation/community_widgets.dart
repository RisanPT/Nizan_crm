import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:nizan_crm/features/community/data/community_models.dart';
import 'package:nizan_crm/features/mail/presentation/mail_style.dart';
import 'package:nizan_crm/features/mail/presentation/mail_widgets.dart';

/// Rounded cream field, as in the rest of the Team N screens.
InputDecoration communityInput(String hint, {IconData? icon}) {
  OutlineInputBorder border(Color c) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide(color: c));
  return InputDecoration(
    hintText: hint,
    isDense: true,
    filled: true,
    fillColor: MailBrand.page,
    prefixIcon: icon == null ? null : Icon(icon, size: 20, color: MailBrand.inkSoft),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    border: border(MailBrand.border),
    enabledBorder: border(MailBrand.border),
    focusedBorder: border(MailBrand.maroonLight),
  );
}

/// A group's round badge: maroon for a team group, gold for a hand-picked one.
class CommunityAvatar extends StatelessWidget {
  const CommunityAvatar({super.key, required this.name, required this.isTeam, this.size = 42});
  final String name;
  final bool isTeam;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isTeam ? MailBrand.maroon : MailBrand.goldSoft,
          border: Border.all(color: MailBrand.gold.withValues(alpha: 0.7)),
        ),
        child: Icon(isTeam ? Icons.groups_rounded : Icons.forum_rounded,
            size: size * 0.5, color: isTeam ? MailBrand.gold : MailBrand.goldDark),
      );
}

/// A small label: "TEAM", "Admin".
class CommunityTag extends StatelessWidget {
  const CommunityTag(this.label, {super.key});
  final String label;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(color: MailBrand.goldSoft, borderRadius: BorderRadius.circular(8)),
        child: Text(label, style: MailBrand.text(10.5, weight: FontWeight.w700, color: MailBrand.goldDark)),
      );
}

/// The day, or "Asha added Binu", centred between messages.
class CommunityNote extends StatelessWidget {
  const CommunityNote({super.key, required this.text, this.quiet = false});
  final String text;
  final bool quiet;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: quiet
                ? null
                : BoxDecoration(
                    color: MailBrand.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: MailBrand.border),
                  ),
            child: Text(text,
                textAlign: TextAlign.center,
                style: MailBrand.text(12, weight: quiet ? FontWeight.w400 : FontWeight.w600, color: MailBrand.inkSoft)),
          ),
        ),
      );
}

/// The message being replied to, with a gold edge.
class CommunityQuoteBox extends StatelessWidget {
  const CommunityQuoteBox({super.key, required this.title, required this.text, this.color = MailBrand.page});
  final String title;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
          decoration: BoxDecoration(color: color, border: const Border(left: BorderSide(color: MailBrand.gold, width: 3))),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MailBrand.text(12, weight: FontWeight.w700, color: MailBrand.goldDark)),
              Text(text.replaceAll('\n', ' '),
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: MailBrand.text(12.5, color: MailBrand.inkSoft)),
            ],
          ),
        ),
      );
}

enum CommunityAction { reply, edit, copy, pin, seen, delete }

/// One message. The ⌄ in its corner, a right click or a long press opens its menu.
class CommunityBubble extends StatefulWidget {
  const CommunityBubble({
    super.key,
    required this.message,
    required this.showSender,
    required this.groupAdmin,
    required this.canPost,
    required this.fileUrl,
    required this.onAction,
  });
  final CommunityMessage message;
  final bool showSender;
  final bool groupAdmin;
  final bool canPost;
  final String Function(int index) fileUrl;
  final ValueChanged<CommunityAction> onAction;

  @override
  State<CommunityBubble> createState() => _CommunityBubbleState();
}

class _CommunityBubbleState extends State<CommunityBubble> {
  final _menu = GlobalKey<PopupMenuButtonState<CommunityAction>>();

  List<PopupMenuEntry<CommunityAction>> _items(BuildContext context) {
    final m = widget.message;
    PopupMenuItem<CommunityAction> item(CommunityAction a, IconData icon, String label) => PopupMenuItem(
          value: a,
          height: 42,
          child: Row(children: [
            Icon(icon, size: 18, color: a == CommunityAction.delete ? const Color(0xFFB42318) : MailBrand.maroon),
            const SizedBox(width: 12),
            Text(label, style: MailBrand.text(14)),
          ]),
        );
    return [
      if (!m.deleted) ...[
        if (widget.canPost) item(CommunityAction.reply, Icons.reply_rounded, 'Reply'),
        if (m.canEdit(DateTime.now())) item(CommunityAction.edit, Icons.edit_outlined, 'Edit'),
        if (m.text.isNotEmpty) item(CommunityAction.copy, Icons.copy_rounded, 'Copy text'),
        if (widget.groupAdmin) item(CommunityAction.pin, Icons.push_pin_outlined, m.pinned ? 'Unpin' : 'Pin'),
        if (m.isMine) item(CommunityAction.seen, Icons.done_all_rounded, 'Seen by'),
      ],
      item(CommunityAction.delete, Icons.delete_outline_rounded, 'Delete'),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.message;
    return Padding(
      padding: EdgeInsets.only(top: widget.showSender ? 8 : 3),
      child: Align(
        alignment: m.isMine ? Alignment.centerRight : Alignment.centerLeft,
        child: LayoutBuilder(
          builder: (context, box) => ConstrainedBox(
            constraints: BoxConstraints(maxWidth: box.maxWidth > 700 ? 520 : box.maxWidth * 0.84),
            child: GestureDetector(
              onLongPress: () => _menu.currentState?.showButtonMenu(),
              onSecondaryTap: () => _menu.currentState?.showButtonMenu(),
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                decoration: BoxDecoration(
                  color: m.isMine ? MailBrand.maroonSoft : MailBrand.card,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(14),
                    topRight: const Radius.circular(14),
                    bottomLeft: Radius.circular(m.isMine ? 14 : 4),
                    bottomRight: Radius.circular(m.isMine ? 4 : 14),
                  ),
                  border: Border.all(color: m.isMine ? const Color(0xFFE3CDD2) : MailBrand.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Flexible(child: _content(m)),
                    PopupMenuButton<CommunityAction>(
                      key: _menu,
                      tooltip: 'Message options',
                      color: MailBrand.card,
                      padding: EdgeInsets.zero,
                      onSelected: widget.onAction,
                      itemBuilder: _items,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 4),
                        child: Icon(Icons.expand_more_rounded, size: 18, color: MailBrand.inkSoft),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(CommunityMessage m) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.showSender)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(m.senderName,
                  style: MailBrand.text(12.5,
                      weight: FontWeight.w700,
                      color: MailBrand.avatarColors[m.senderId.hashCode.abs() % MailBrand.avatarColors.length])),
            ),
          if (m.replyTo != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: CommunityQuoteBox(
                title: m.replyTo!.senderName,
                text: m.replyTo!.text,
                color: m.isMine ? Colors.white54 : MailBrand.page,
              ),
            ),
          if (m.deleted)
            Text(m.deletedByAdmin ? 'This message was deleted by an admin' : 'This message was deleted',
                style: MailBrand.text(14, color: MailBrand.inkSoft).copyWith(fontStyle: FontStyle.italic))
          else ...[
            for (var i = 0; i < m.attachments.length; i++)
              Padding(padding: const EdgeInsets.only(bottom: 6), child: _file(m, i)),
            if (m.text.isNotEmpty) Text(m.text, style: MailBrand.text(14.5, height: 1.4)),
          ],
          const SizedBox(height: 3),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (m.pinned)
                const Padding(
                  padding: EdgeInsets.only(right: 4),
                  child: Icon(Icons.push_pin_rounded, size: 12, color: MailBrand.goldDark),
                ),
              Text('${m.edited ? 'Edited · ' : ''}${DateFormat('h:mm a').format(m.at)}',
                  style: MailBrand.text(11, color: MailBrand.inkSoft)),
            ],
          ),
        ],
      );

  Widget _file(CommunityMessage m, int i) {
    final file = m.attachments[i];
    final chip = MailAttachmentChip(attachment: file, openUrl: widget.fileUrl(i));
    if (!file.isImage) return chip;
    return InkWell(
      onTap: () => launchUrl(Uri.parse(widget.fileUrl(i)), mode: LaunchMode.externalApplication),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 260, maxWidth: 320),
          child: Image.network(
            widget.fileUrl(i),
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => chip,
            loadingBuilder: (_, child, progress) =>
                progress == null ? child : const SizedBox(width: 200, height: 140, child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
          ),
        ),
      ),
    );
  }
}
