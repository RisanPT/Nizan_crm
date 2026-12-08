import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/mail/controllers/mail_api_service.dart';
import 'package:nizan_crm/features/mail/data/mail_delta.dart';
import 'package:nizan_crm/features/mail/data/mail_models.dart';
import 'package:nizan_crm/features/mail/presentation/mail_compose.dart';
import 'package:nizan_crm/features/mail/presentation/mail_style.dart';
import 'package:nizan_crm/features/mail/presentation/mail_widgets.dart';

// Internal mail, Phase 2: signature, templates, and the Mails button on a CRM
// record (lead / booking / employee).

IconData mailLinkIcon(String type) => switch (type) {
      'lead' => Icons.person_search_outlined,
      'booking' => Icons.event_note_outlined,
      _ => Icons.badge_outlined,
    };

/// A placeholder flutter_quill can show: it pastes the text into a JSON string,
/// so line breaks, quotes and backslashes must not be in it.
String safeQuillPlaceholder(String text) =>
    text.replaceAll(RegExp(r'[\r\n\t]+'), ' ').replaceAll('"', "'").replaceAll(r'\', '/');

/// Toolbar + editor for a short formatted text (signature, template body).
class _RichField extends StatefulWidget {
  const _RichField({required this.controller, required this.placeholder, this.minHeight = 160});
  final QuillController controller;
  final String placeholder;
  final double minHeight;

  @override
  State<_RichField> createState() => _RichFieldState();
}

class _RichFieldState extends State<_RichField> {
  final _focus = FocusNode();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: MailBrand.card,
        border: Border.all(color: MailBrand.border),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          QuillSimpleToolbar(
            controller: widget.controller,
            config: const QuillSimpleToolbarConfig(
              multiRowsDisplay: false,
              showFontFamily: false,
              showFontSize: false,
              showInlineCode: false,
              showCodeBlock: false,
              showSubscript: false,
              showSuperscript: false,
              showSearchButton: false,
              showListCheck: false,
              showBackgroundColorButton: false,
              showQuote: false,
              showIndent: false,
              showHeaderStyle: false,
            ),
          ),
          const Divider(height: 1, color: MailBrand.border),
          Padding(
            padding: const EdgeInsets.all(14),
            child: QuillEditor(
              controller: widget.controller,
              focusNode: _focus,
              scrollController: _scroll,
              config: QuillEditorConfig(
                // flutter_quill builds the placeholder by pasting it into a JSON string:
                // a line break, quote or backslash there crashes the editor.
                placeholder: safeQuillPlaceholder(widget.placeholder),
                minHeight: widget.minHeight,
                maxHeight: 360,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A labelled text field in the Mail look (cream fill, rounded, maroon focus).
class _BrandField extends StatelessWidget {
  const _BrandField({required this.controller, required this.label, this.hint, this.maxLength});
  final TextEditingController controller;
  final String label;
  final String? hint;
  final int? maxLength;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color c, [double w = 1]) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c, width: w));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label.toUpperCase(), style: MailBrand.eyebrow()),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          maxLength: maxLength,
          cursorColor: MailBrand.maroon,
          style: MailBrand.text(14.5),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: MailBrand.text(14, color: MailBrand.inkSoft),
            counterText: '',
            filled: true,
            fillColor: MailBrand.page,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            border: border(MailBrand.border),
            enabledBorder: border(MailBrand.border),
            focusedBorder: border(MailBrand.maroon, 1.4),
          ),
        ),
      ],
    );
  }
}

/// A switch row in the Mail look.
class _BrandSwitch extends StatelessWidget {
  const _BrandSwitch({required this.value, required this.onChanged, required this.title, this.subtitle});
  final bool value;
  final ValueChanged<bool> onChanged;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Material(
        color: MailBrand.page,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: MailBrand.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: SwitchListTile(
          value: value,
          onChanged: onChanged,
          activeThumbColor: Colors.white,
          activeTrackColor: MailBrand.maroon,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          title: Text(title, style: MailBrand.text(14, weight: FontWeight.w600)),
          subtitle: subtitle == null ? null : Text(subtitle!, style: MailBrand.text(12.5, color: MailBrand.inkSoft)),
        ),
      );
}

QuillController _controllerFor(String delta, String text) => QuillController(
      document: delta.isEmpty && text.isEmpty ? Document() : mailDocument(delta, text),
      selection: const TextSelection.collapsed(offset: 0),
    );

String _deltaOf(QuillController c) => jsonEncode(c.document.toDelta().toJson());
String _textOf(QuillController c) => c.document.toPlainText().trimRight();

// ── signature ──────────────────────────────────────────────────────────────────

Future<void> showMailSignatureDialog(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const _SignatureDialog());

class _SignatureDialog extends ConsumerStatefulWidget {
  const _SignatureDialog();
  @override
  ConsumerState<_SignatureDialog> createState() => _SignatureDialogState();
}

class _SignatureDialogState extends ConsumerState<_SignatureDialog> {
  QuillController? _c;
  bool _auto = true;
  bool _saving = false;

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final c = _c;
    if (c == null) return;
    setState(() => _saving = true);
    try {
      final text = _textOf(c);
      await ref.read(mailApiServiceProvider).updateSettings(MailSettingsData(
            signatureDelta: text.trim().isEmpty ? '' : _deltaOf(c),
            signatureText: text,
            autoSignature: _auto,
          ));
      ref.invalidate(mailSettingsProvider);
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(content: Text('Signature saved')));
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showErrorSnackBar(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(mailSettingsProvider);
    final s = async.asData?.value;
    if (s != null && _c == null) {
      _c = _controllerFor(s.signatureDelta, s.signatureText);
      _auto = s.autoSignature;
    }
    return MailDialog(
      title: 'Your signature',
      icon: Icons.draw_outlined,
      width: 600,
      actions: [
        mailQuietButton('Cancel', _saving ? null : () => Navigator.pop(context)),
        FilledButton(style: MailBrand.filled(), onPressed: _saving || _c == null ? null : _save, child: const Text('Save')),
      ],
      child: _c == null
          ? (async.hasError
              ? AppErrorView(error: async.error, compact: true, onRetry: () => ref.invalidate(mailSettingsProvider))
              : const SizedBox(height: 120, child: Center(child: CircularProgressIndicator(color: MailBrand.maroon))))
          : SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Shown at the end of the mails you write. Only you can see and change it.',
                      style: MailBrand.text(13.5, color: MailBrand.inkSoft)),
                  const SizedBox(height: 14),
                  _RichField(controller: _c!, placeholder: 'e.g. Asha Menon, Sales Manager, Team N Makeovers', minHeight: 110),
                  const SizedBox(height: 10),
                  _BrandSwitch(
                    value: _auto,
                    onChanged: (v) => setState(() => _auto = v),
                    title: 'Add it to new mails, replies and forwards',
                  ),
                ],
              ),
            ),
    );
  }
}

// ── templates ──────────────────────────────────────────────────────────────────

/// Create (no [existing]) or edit a template. The compose window passes its
/// current subject / text to "save this mail as a template".
Future<void> showMailTemplateEditor(
  BuildContext context, {
  MailTemplate? existing,
  String initialSubject = '',
  String initialDelta = '',
  String initialText = '',
}) =>
    showDialog<void>(
      context: context,
      builder: (_) => _TemplateEditor(
        existing: existing,
        initialSubject: existing?.subject ?? initialSubject,
        initialDelta: existing?.bodyDelta ?? initialDelta,
        initialText: existing?.bodyText ?? initialText,
      ),
    );

class _TemplateEditor extends ConsumerStatefulWidget {
  const _TemplateEditor({this.existing, required this.initialSubject, required this.initialDelta, required this.initialText});
  final MailTemplate? existing;
  final String initialSubject;
  final String initialDelta;
  final String initialText;

  @override
  ConsumerState<_TemplateEditor> createState() => _TemplateEditorState();
}

class _TemplateEditorState extends ConsumerState<_TemplateEditor> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _subject = TextEditingController(text: widget.initialSubject);
  late final _body = _controllerFor(widget.initialDelta, widget.initialText);
  late bool _shared = widget.existing?.shared ?? false;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _subject.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(content: Text('Give the template a name.')));
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(mailApiServiceProvider).saveTemplate(
            id: widget.existing?.id,
            name: _name.text.trim(),
            subject: _subject.text.trim(),
            bodyDelta: _deltaOf(_body),
            bodyText: _textOf(_body),
            shared: _shared,
          );
      ref.invalidate(mailTemplatesProvider);
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(content: Text('Template saved')));
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showErrorSnackBar(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final canShare = ref.watch(mailTemplatesProvider).asData?.value.canManageShared ?? false;
    final editing = widget.existing != null;
    return MailDialog(
      title: editing ? 'Edit template' : 'New template',
      eyebrow: 'MAIL TEMPLATES',
      icon: Icons.article_outlined,
      width: 680,
      actions: [
        mailQuietButton('Cancel', _saving ? null : () => Navigator.pop(context)),
        FilledButton(style: MailBrand.filled(), onPressed: _saving ? null : _save, child: const Text('Save template')),
      ],
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _BrandField(controller: _name, label: 'Template name', hint: 'e.g. Leave approval notice', maxLength: 120),
            const SizedBox(height: 12),
            _BrandField(controller: _subject, label: 'Subject', hint: 'e.g. Team meeting on {{date}}', maxLength: 300),
            const SizedBox(height: 14),
            _RichField(controller: _body, placeholder: 'Template text…', minHeight: 180),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(color: MailBrand.goldSoft, borderRadius: BorderRadius.circular(10)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.auto_awesome_outlined, size: 16, color: MailBrand.goldDark),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('You can use $placeholderHelp — they are filled in when the template is used.',
                        style: MailBrand.text(12.5, color: MailBrand.ink)),
                  ),
                ],
              ),
            ),
            // Only admin / HR decide what everyone sees; an existing template keeps its kind.
            if (canShare && !editing) ...[
              const SizedBox(height: 8),
              _BrandSwitch(
                value: _shared,
                onChanged: (v) => setState(() => _shared = v),
                title: 'Share with everyone',
                subtitle: 'Off = only you see this template',
              ),
            ],
            if (editing && widget.existing!.shared)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(
                  children: [
                    const Icon(Icons.groups_outlined, size: 16, color: MailBrand.maroon),
                    const SizedBox(width: 6),
                    Text('Shared with everyone', style: MailBrand.text(12.5, weight: FontWeight.w600, color: MailBrand.maroon)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Future<void> showMailTemplatesManager(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const _TemplatesManager());

class _TemplatesManager extends ConsumerWidget {
  const _TemplatesManager();

  Future<void> _delete(BuildContext context, WidgetRef ref, MailTemplate t) async {
    final yes = await showMailConfirm(
      context,
      title: 'Delete "${t.name}"?',
      icon: Icons.delete_outline_rounded,
      danger: true,
      confirmLabel: 'Delete',
      message: t.shared
          ? 'This template is shared: it disappears for everyone. Mails already sent are not changed.'
          : 'The template is deleted. Mails already sent are not changed.',
    );
    if (!yes) return;
    try {
      await ref.read(mailApiServiceProvider).deleteTemplate(t.id);
      ref.invalidate(mailTemplatesProvider);
    } catch (e) {
      if (context.mounted) showErrorSnackBar(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(mailTemplatesProvider);
    return MailDialog(
      title: 'Mail templates',
      eyebrow: 'MAIL TEMPLATES',
      icon: Icons.article_outlined,
      width: 620,
      bodyPadding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      headerAction: Padding(
        padding: const EdgeInsets.only(right: 4),
        child: FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: MailBrand.gold,
            foregroundColor: MailBrand.maroonDeep,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
          ),
          onPressed: () => showMailTemplateEditor(context),
          icon: const Icon(Icons.add, size: 18),
          label: const Text('New'),
        ),
      ),
      actions: [mailQuietButton('Close', () => Navigator.pop(context))],
      child: SizedBox(
        height: 420,
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator(color: MailBrand.maroon)),
          error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(mailTemplatesProvider)),
          data: (list) => list.templates.isEmpty
              ? const MailEmptyState(
                  icon: Icons.article_outlined,
                  title: 'No templates yet',
                  subtitle: 'Write a mail and choose "Save this mail as a template", or press New.',
                )
              : ListView.separated(
                  itemCount: list.templates.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final t = list.templates[i];
                    return Container(
                      decoration: BoxDecoration(
                        color: MailBrand.card,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: MailBrand.border),
                      ),
                      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: t.shared ? MailBrand.goldSoft : MailBrand.maroonSoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(t.shared ? Icons.groups_outlined : Icons.person_outline,
                                size: 20, color: t.shared ? MailBrand.goldDark : MailBrand.maroon),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(t.name, style: MailBrand.text(14.5, weight: FontWeight.w700)),
                                const SizedBox(height: 2),
                                Text(
                                  [
                                    if (t.shared) 'Shared${t.ownerName.isEmpty ? '' : ' by ${t.ownerName}'}' else 'Only you',
                                    if (t.subject.isNotEmpty) t.subject,
                                  ].join(' · '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: MailBrand.text(12.5, color: MailBrand.inkSoft),
                                ),
                              ],
                            ),
                          ),
                          if (t.canEdit) ...[
                            IconButton(
                              tooltip: 'Edit',
                              color: MailBrand.maroon,
                              onPressed: () => showMailTemplateEditor(context, existing: t),
                              icon: const Icon(Icons.edit_outlined, size: 20),
                            ),
                            IconButton(
                              tooltip: 'Delete',
                              color: MailBrand.inkSoft,
                              onPressed: () => _delete(context, ref, t),
                              icon: const Icon(Icons.delete_outline, size: 20),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}

// ── the Mails button on a CRM record ───────────────────────────────────────────

/// "Mails" with a count, for a lead / booking / employee screen. Opens the
/// signed-in person's own mails about the record and "New mail about this".
class MailRecordButton extends ConsumerWidget {
  const MailRecordButton({super.key, required this.type, required this.id, required this.label, this.compact = false});
  final String type; // lead | booking | employee
  final String id;
  final String label;

  /// Icon only (for an app bar).
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (id.isEmpty) return const SizedBox.shrink();
    final count = ref.watch(mailLinkedProvider((type: type, id: id))).asData?.value.length ?? 0;
    void open() => showMailsAboutRecord(context, link: MailLink(type: type, id: id, label: label));
    final badge = count > 0 ? ' ($count)' : '';
    if (compact) {
      return IconButton(
        tooltip: 'Mails about this$badge',
        onPressed: open,
        icon: Badge(
          isLabelVisible: count > 0,
          backgroundColor: MailBrand.maroon,
          label: Text('$count'),
          child: const Icon(Icons.mail_outline_rounded),
        ),
      );
    }
    return OutlinedButton.icon(
      style: MailBrand.outlined(),
      onPressed: open,
      icon: const Icon(Icons.mail_outline_rounded, size: 18),
      label: Text('Mails$badge'),
    );
  }
}

Future<void> showMailsAboutRecord(BuildContext context, {required MailLink link}) =>
    showDialog<void>(context: context, builder: (_) => _MailsAboutRecord(link: link, host: context));

class _MailsAboutRecord extends ConsumerWidget {
  const _MailsAboutRecord({required this.link, required this.host});
  final MailLink link;

  /// The record screen's context: used after this dialog has closed.
  final BuildContext host;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(mailLinkedProvider((type: link.type, id: link.id)));
    return MailDialog(
      title: 'Mails about ${link.label}',
      eyebrow: switch (link.type) { 'lead' => 'LEAD', 'booking' => 'BOOKING', _ => 'EMPLOYEE' },
      icon: mailLinkIcon(link.type),
      width: 600,
      bodyPadding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      actions: [
        mailQuietButton('Close', () => Navigator.pop(context)),
        FilledButton.icon(
          style: MailBrand.filled(),
          onPressed: () async {
            Navigator.pop(context);
            if (host.mounted) await showMailCompose(host, seed: MailComposeSeed.about(link));
          },
          icon: const Icon(Icons.edit_outlined, size: 18),
          label: const Text('New mail about this'),
        ),
      ],
      child: SizedBox(
        height: 400,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
              child: Row(
                children: [
                  const Icon(Icons.lock_outline_rounded, size: 14, color: MailBrand.goldDark),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text('Only mails you sent or received are listed.',
                        style: MailBrand.text(12.5, color: MailBrand.inkSoft)),
                  ),
                ],
              ),
            ),
            Expanded(
              child: async.when(
                loading: () => const Center(child: CircularProgressIndicator(color: MailBrand.maroon)),
                error: (e, _) => AppErrorView(
                    error: e, onRetry: () => ref.invalidate(mailLinkedProvider((type: link.type, id: link.id)))),
                data: (items) => items.isEmpty
                    ? const MailEmptyState(
                        icon: Icons.mail_outline_rounded,
                        title: 'No mails about this yet',
                        subtitle: 'Start one with "New mail about this".',
                      )
                    : ListView.separated(
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemBuilder: (_, i) {
                          final it = items[i];
                          return Material(
                            color: it.isUnread ? MailBrand.maroonSoft : MailBrand.page,
                            borderRadius: BorderRadius.circular(14),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () {
                                Navigator.pop(context);
                                if (host.mounted) host.push('/mail/thread/${it.threadId}');
                              },
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
                                child: Row(
                                  children: [
                                    MailAvatar(name: it.fromName, size: 36),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(it.subject.isEmpty ? '(no subject)' : it.subject,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: MailBrand.text(14,
                                                  weight: it.isUnread ? FontWeight.w700 : FontWeight.w600,
                                                  color: it.isUnread ? MailBrand.maroon : MailBrand.ink)),
                                          const SizedBox(height: 2),
                                          Text('${it.fromName} · ${it.preview}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: MailBrand.text(12.5, color: MailBrand.inkSoft)),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(mailListTime(it.at), style: MailBrand.text(12, color: MailBrand.inkSoft)),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
