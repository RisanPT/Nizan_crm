import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/mail/data/mail_models.dart';
import 'package:nizan_crm/features/mail/presentation/mail_style.dart';

/// Gmail-style list time: time today, "12 Nov" this year, "12/11/25" older.
String mailListTime(DateTime? t) {
  if (t == null) return '';
  final now = DateTime.now();
  if (t.year == now.year && t.month == now.month && t.day == now.day) return DateFormat('h:mm a').format(t);
  if (t.year == now.year) return DateFormat('d MMM').format(t);
  return DateFormat('dd/MM/yy').format(t);
}

/// Full time shown on an open message: "Mon, 30 Nov 2026, 10:15 AM".
String mailFullTime(DateTime? t) => t == null ? '' : DateFormat('EEE, d MMM yyyy, h:mm a').format(t);

class MailAvatar extends StatelessWidget {
  const MailAvatar({super.key, required this.name, this.size = 36});
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final parts = trimmed.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    final initials = parts.isEmpty
        ? '?'
        : (parts.length == 1 ? parts.first[0] : '${parts.first[0]}${parts.last[0]}').toUpperCase();
    final color = MailBrand.avatarColors[trimmed.hashCode.abs() % MailBrand.avatarColors.length];
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(1.5),
      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: MailBrand.gold.withValues(alpha: 0.55))),
      child: CircleAvatar(
        backgroundColor: color,
        child: Text(initials,
            style: TextStyle(color: Colors.white, fontSize: size * 0.36, fontWeight: FontWeight.w600, letterSpacing: 0.3)),
      ),
    );
  }
}

/// Builds a Quill document from stored Delta JSON, falling back to plain text.
Document mailDocument(String bodyDelta, String bodyText) {
  if (bodyDelta.isNotEmpty) {
    try {
      final ops = jsonDecode(bodyDelta);
      if (ops is List && ops.isNotEmpty) return Document.fromJson(ops);
    } catch (_) {
      // fall through to the plain text
    }
  }
  final text = bodyText.endsWith('\n') ? bodyText : '$bodyText\n';
  return Document()..insert(0, text.substring(0, text.length - 1));
}

/// A sent message's formatted body, read-only (links open in the browser).
class MailBodyView extends StatefulWidget {
  const MailBodyView({super.key, required this.bodyDelta, required this.bodyText});
  final String bodyDelta;
  final String bodyText;

  @override
  State<MailBodyView> createState() => _MailBodyViewState();
}

class _MailBodyViewState extends State<MailBodyView> {
  late QuillController _controller;
  final _focus = FocusNode();
  final _scroll = ScrollController();

  QuillController _make() => QuillController(
        document: mailDocument(widget.bodyDelta, widget.bodyText),
        selection: const TextSelection.collapsed(offset: 0),
        readOnly: true,
      );

  @override
  void initState() {
    super.initState();
    _controller = _make();
  }

  @override
  void didUpdateWidget(MailBodyView old) {
    super.didUpdateWidget(old);
    if (old.bodyDelta != widget.bodyDelta || old.bodyText != widget.bodyText) {
      _controller.dispose();
      _controller = _make();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return QuillEditor(
      controller: _controller,
      focusNode: _focus,
      scrollController: _scroll,
      config: QuillEditorConfig(
        scrollable: false,
        showCursor: false,
        enableInteractiveSelection: true,
        onLaunchUrl: (url) async {
          final uri = Uri.tryParse(url);
          if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http' || uri.scheme == 'mailto')) {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          }
        },
      ),
    );
  }
}

IconData _fileIcon(MailAttachment a) {
  final n = a.name.toLowerCase();
  if (a.isImage) return Icons.image_outlined;
  if (n.endsWith('.pdf')) return Icons.picture_as_pdf_outlined;
  if (n.endsWith('.xls') || n.endsWith('.xlsx') || n.endsWith('.csv')) return Icons.table_chart_outlined;
  if (n.endsWith('.ppt') || n.endsWith('.pptx')) return Icons.slideshow_outlined;
  return Icons.description_outlined;
}

/// An attachment as a chip: tap opens / downloads it; [onRemove] shows an ×.
class MailAttachmentChip extends StatelessWidget {
  const MailAttachmentChip({super.key, required this.attachment, this.onRemove, this.uploading = false, this.openUrl});
  final MailAttachment attachment;
  final VoidCallback? onRemove;
  final bool uploading;

  /// Where tapping opens the file. On a received / sent mail this is the
  /// server's download link (right file type, only for people on the mail);
  /// defaults to the stored link (the compose window's own fresh uploads).
  final String? openUrl;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Material(
      color: MailBrand.page,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: MailBrand.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: uploading || (openUrl ?? attachment.url).isEmpty
            ? null
            : () async {
                final ok = await launchUrl(Uri.parse(openUrl ?? attachment.url), mode: LaunchMode.externalApplication)
                    .catchError((_) => false);
                if (!ok && context.mounted) {
                  ScaffoldMessenger.maybeOf(context)
                      ?.showSnackBar(SnackBar(content: Text('Could not open ${attachment.name}')));
                }
              },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (uploading)
                const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              else
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(color: MailBrand.maroonSoft, borderRadius: BorderRadius.circular(8)),
                  child: Icon(_fileIcon(attachment), size: 16, color: MailBrand.maroon),
                ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 200),
                child: Text(attachment.name,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: crm.textPrimary, fontWeight: FontWeight.w500)),
              ),
              if (attachment.sizeLabel.isNotEmpty) ...[
                const SizedBox(width: 6),
                Text(attachment.sizeLabel, style: TextStyle(fontSize: 12, color: crm.textSecondary)),
              ],
              if (onRemove != null)
                IconButton(
                  tooltip: 'Remove',
                  visualDensity: VisualDensity.compact,
                  iconSize: 16,
                  onPressed: onRemove,
                  icon: const Icon(Icons.close),
                )
              else
                const SizedBox(width: 4),
            ],
          ),
        ),
      ),
    );
  }
}

String peopleNames(List<MailPerson> people, {String? meId}) =>
    people.map((p) => p.userId == meId ? 'me' : p.name).join(', ');
