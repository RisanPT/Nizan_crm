import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flutter_quill/quill_delta.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/features/mail/controllers/mail_api_service.dart';
import 'package:nizan_crm/features/mail/data/mail_delta.dart';
import 'package:nizan_crm/features/mail/data/mail_models.dart';
import 'package:nizan_crm/features/mail/presentation/mail_extras.dart';
import 'package:nizan_crm/features/mail/presentation/mail_style.dart';
import 'package:nizan_crm/features/mail/presentation/mail_widgets.dart';

const mailMaxAttachments = 5;
const mailMaxFileBytes = 10 * 1024 * 1024;
const mailFileExtensions = ['pdf', 'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx', 'txt', 'csv', 'jpg', 'jpeg', 'png', 'webp', 'gif'];

/// What the compose window opens with: a blank mail, a reply / reply-all /
/// forward, or an existing draft.
class MailComposeSeed {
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
  final String? draftId;

  const MailComposeSeed({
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
    this.draftId,
  });

  /// A new mail about a CRM record (from the record's Mails button).
  factory MailComposeSeed.about(MailLink link) => MailComposeSeed(links: [link]);

  factory MailComposeSeed.fromDraft(MailMessage d) => MailComposeSeed(
        to: d.to,
        cc: d.cc,
        bcc: d.bcc,
        subject: d.subject,
        bodyDelta: d.bodyDelta,
        bodyText: d.bodyText,
        attachments: d.attachments,
        links: d.links,
        inReplyTo: d.inReplyTo,
        kind: d.kind,
        draftId: d.id,
      );

  static String _prefixed(String prefix, String subject) {
    final s = subject.trim();
    return s.toLowerCase().startsWith(prefix.toLowerCase()) ? s : '$prefix $s';
  }

  /// Reply to [m]. Reply-all adds everyone else on it (never BCC, never me).
  factory MailComposeSeed.reply(MailMessage m, {required String meId, bool all = false}) {
    final to = <MailPerson>[];
    final cc = <MailPerson>[];
    if (m.isMine) {
      // Replying to your own mail goes to the people you wrote to.
      to.addAll(m.to);
      if (all) cc.addAll(m.cc);
    } else {
      to.add(m.from);
      if (all) {
        to.addAll(m.to.where((p) => p.userId != meId));
        cc.addAll(m.cc.where((p) => p.userId != meId));
      }
    }
    return MailComposeSeed(
      to: to.toSet().toList(),
      cc: cc.where((p) => !to.contains(p)).toSet().toList(),
      subject: _prefixed('Re:', m.subject),
      // a reply stays about the same records
      links: m.links,
      inReplyTo: m.id,
      kind: all ? 'reply_all' : 'reply',
    );
  }

  /// Forward [m] with its text and attachments, to new recipients.
  factory MailComposeSeed.forward(MailMessage m) {
    final header = '\n\n---------- Forwarded message ----------\n'
        'From: ${m.from.name}\n'
        'Date: ${mailFullTime(m.sentAt)}\n'
        'Subject: ${m.subject}\n'
        'To: ${m.to.map((p) => p.name).join(', ')}\n'
        '${m.cc.isEmpty ? '' : 'Cc: ${m.cc.map((p) => p.name).join(', ')}\n'}'
        '\n';
    List<dynamic> original;
    try {
      final parsed = jsonDecode(m.bodyDelta);
      original = parsed is List && parsed.isNotEmpty ? parsed : [{'insert': '${m.bodyText}\n'}];
    } catch (_) {
      original = [{'insert': '${m.bodyText}\n'}];
    }
    final ops = [{'insert': header}, ...original];
    return MailComposeSeed(
      subject: _prefixed('Fwd:', m.subject),
      bodyDelta: jsonEncode(ops),
      bodyText: '$header${m.bodyText}',
      attachments: m.attachments,
      links: m.links,
      inReplyTo: m.id,
      kind: 'forward',
    );
  }
}

/// Opens the compose window: a dialog on wide screens, a full screen on phones.
/// Returns true when the mail was sent.
Future<bool> showMailCompose(BuildContext context, {MailComposeSeed seed = const MailComposeSeed()}) async {
  final wide = MediaQuery.sizeOf(context).width >= 760;
  final bool? sent;
  if (wide) {
    sent = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => Dialog(
        insetPadding: const EdgeInsets.all(24),
        clipBehavior: Clip.antiAlias,
        backgroundColor: MailBrand.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820, maxHeight: 720),
          child: MailComposeView(seed: seed),
        ),
      ),
    );
  } else {
    sent = await Navigator.of(context, rootNavigator: true).push<bool>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => Scaffold(backgroundColor: MailBrand.card, body: SafeArea(child: MailComposeView(seed: seed))),
      ),
    );
  }
  return sent == true;
}

class MailComposeView extends ConsumerStatefulWidget {
  const MailComposeView({super.key, required this.seed});
  final MailComposeSeed seed;

  @override
  ConsumerState<MailComposeView> createState() => _MailComposeViewState();
}

class _PendingFile {
  final String name;
  _PendingFile(this.name);
}

class _MailComposeViewState extends ConsumerState<MailComposeView> {
  late List<MailPerson> _to = [...widget.seed.to];
  late List<MailPerson> _cc = [...widget.seed.cc];
  late List<MailPerson> _bcc = [...widget.seed.bcc];
  late bool _showCcBcc = widget.seed.cc.isNotEmpty || widget.seed.bcc.isNotEmpty;
  late final _subject = TextEditingController(text: widget.seed.subject);
  late final QuillController _body;
  final _bodyFocus = FocusNode();
  final _bodyScroll = ScrollController();
  late List<MailAttachment> _attachments = [...widget.seed.attachments];
  late List<MailLink> _links = [...widget.seed.links];
  final List<_PendingFile> _uploading = [];

  /// The body text the window opened with (incl. the signature): a mail whose
  /// body is only that, with nothing else filled in, is not saved as a draft.
  String _baseline = '';

  late String? _draftId = widget.seed.draftId;
  Timer? _autosave;
  bool _dirty = false;
  bool _saving = false;
  bool _sending = false;
  String _saveNote = '';

  @override
  void initState() {
    super.initState();
    _body = QuillController(
      document: widget.seed.bodyDelta.isEmpty && widget.seed.bodyText.isEmpty
          ? Document()
          : mailDocument(widget.seed.bodyDelta, widget.seed.bodyText),
      selection: const TextSelection.collapsed(offset: 0),
    );
    _body.document.changes.listen((_) => _changed());
    _subject.addListener(_changed);
    _baseline = _plainText;
    // A draft already carries its signature; everything else gets it added.
    if (widget.seed.draftId == null) _addSignature();
  }

  Future<void> _addSignature() async {
    try {
      final s = await ref.read(mailSettingsProvider.future);
      if (!mounted || !s.autoSignature || !s.hasSignature) return;
      _insertSignature(s);
    } catch (_) {
      // No signature is better than a blocked compose window.
    }
  }

  /// Puts the signature at the top (above a forwarded / template text),
  /// leaving the first line free to type on.
  void _insertSignature(MailSettingsData s) {
    final sigOps = deltaOps(s.signatureDelta, s.signatureText);
    final ops = <Map<String, dynamic>>[
      {'insert': '\n\n'},
      ...sigOps,
    ];
    final wasBaseline = _plainText.trim() == _baseline.trim();
    _body.compose(Delta.fromJson(ops), const TextSelection.collapsed(offset: 0), ChangeSource.local);
    _body.updateSelection(const TextSelection.collapsed(offset: 0), ChangeSource.local);
    if (wasBaseline) _baseline = _plainText;
  }

  @override
  void dispose() {
    _autosave?.cancel();
    _subject.dispose();
    _body.dispose();
    _bodyFocus.dispose();
    _bodyScroll.dispose();
    super.dispose();
  }

  void _changed() {
    if (_sending) return;
    _dirty = true;
    _autosave?.cancel();
    _autosave = Timer(const Duration(seconds: 4), () => _saveDraft(quiet: true));
  }

  void _setPeople(void Function() change) {
    setState(change);
    _changed();
  }

  String get _plainText => _body.document.toPlainText().trimRight();

  bool get _hasContent =>
      _to.isNotEmpty || _cc.isNotEmpty || _bcc.isNotEmpty || _subject.text.trim().isNotEmpty ||
      (_plainText.trim().isNotEmpty && _plainText.trim() != _baseline.trim()) || _attachments.isNotEmpty ||
      widget.seed.draftId != null;

  MailDraftInput get _input => MailDraftInput(
        to: _to,
        cc: _cc,
        bcc: _bcc,
        subject: _subject.text.trim(),
        bodyDelta: jsonEncode(_body.document.toDelta().toJson()),
        bodyText: _plainText,
        attachments: _attachments,
        links: _links,
        inReplyTo: widget.seed.inReplyTo,
        kind: widget.seed.kind,
      );

  Future<bool> _saveDraft({bool quiet = false}) async {
    if (_sending || _saving || !_dirty || !_hasContent) return true;
    if (_uploading.isNotEmpty) {
      // Wait for the files; the next change or close saves again.
      _changed();
      return true;
    }
    _saving = true;
    _dirty = false;
    try {
      final api = ref.read(mailApiServiceProvider);
      if (_draftId == null) {
        final d = await api.createDraft(_input);
        _draftId = d.id;
      } else {
        await api.updateDraft(_draftId!, _input);
      }
      ref.read(mailRefreshProvider.notifier).bump();
      if (mounted) setState(() => _saveNote = 'Draft saved');
      return true;
    } catch (e) {
      _dirty = true;
      if (!quiet && mounted) showErrorSnackBar(context, e);
      return false;
    } finally {
      _saving = false;
    }
  }

  Future<void> _close() async {
    _autosave?.cancel();
    if (_hasContent && _dirty) {
      final ok = await _saveDraft();
      if (!ok) return;
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(content: Text('Saved to Drafts')));
      }
    }
    if (mounted) Navigator.of(context).pop(false);
  }

  Future<void> _discard() async {
    _autosave?.cancel();
    if (_hasContent || _draftId != null) {
      final yes = await showMailConfirm(
        context,
        title: 'Discard this draft?',
        message: 'The draft will be deleted.',
        confirmLabel: 'Discard',
        cancelLabel: 'Keep editing',
        icon: Icons.delete_outline_rounded,
        danger: true,
      );
      if (!yes) return;
    }
    if (_draftId != null) {
      try {
        await ref.read(mailApiServiceProvider).deleteDraft(_draftId!);
        ref.read(mailRefreshProvider.notifier).bump();
      } catch (e) {
        if (mounted) showErrorSnackBar(context, e);
        return;
      }
    }
    if (mounted) Navigator.of(context).pop(false);
  }

  Future<void> _send() async {
    String? problem;
    if (_to.isEmpty && _cc.isEmpty && _bcc.isEmpty) {
      problem = 'Add at least one recipient.';
    } else if (_subject.text.trim().isEmpty) {
      problem = 'Add a subject.';
    } else if (_plainText.trim().isEmpty && _attachments.isEmpty) {
      problem = 'Write a message or attach a file.';
    } else if (_uploading.isNotEmpty) {
      problem = 'Wait for the attachments to finish uploading.';
    }
    if (problem != null) {
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(problem)));
      return;
    }
    _autosave?.cancel();
    // A draft save may be in flight: let it land so Send uses its id.
    while (_saving) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    setState(() => _sending = true);
    try {
      await ref.read(mailApiServiceProvider).send(_input, draftId: _draftId);
      ref.read(mailRefreshProvider.notifier).bump();
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(content: Text('Mail sent')));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _sending = false);
        showErrorSnackBar(context, e);
      }
    }
  }

  // ── templates (Phase 2) ──

  bool get _userWroteSomething => _subject.text.trim().isNotEmpty || _plainText.trim() != _baseline.trim();

  Future<void> _applyTemplate(MailTemplate t) async {
    if (_userWroteSomething) {
      final yes = await showMailConfirm(
        context,
        title: 'Use "${t.name}"?',
        message: 'The template replaces the subject and text you have written. Recipients and attachments stay.',
        confirmLabel: 'Use template',
        icon: Icons.article_outlined,
      );
      if (!yes || !mounted) return;
    }
    final session = ref.read(authSessionProvider);
    final values = templateValues(
      myName: session?.name ?? '',
      recipientName: _to.length == 1 ? _to.first.name : '',
    );
    if (t.subject.isNotEmpty) _subject.text = fillText(t.subject, values);
    // Replace the text in place (keeps the editor's change listener).
    final len = _body.document.length;
    if (len > 1) _body.replaceText(0, len - 1, '', const TextSelection.collapsed(offset: 0));
    _body.compose(
      Delta.fromJson(fillOps(deltaOps(t.bodyDelta, t.bodyText), values)),
      const TextSelection.collapsed(offset: 0),
      ChangeSource.local,
    );
    _baseline = '';
    final s = ref.read(mailSettingsProvider).asData?.value;
    if (s != null && s.autoSignature && s.hasSignature) {
      // signature under the template text
      final end = _body.document.length - 1;
      _body.compose(
        Delta()
          ..retain(end)
          ..concat(Delta.fromJson([
            {'insert': '\n'},
            ...deltaOps(s.signatureDelta, s.signatureText),
          ])),
        TextSelection.collapsed(offset: end),
        ChangeSource.local,
      );
    }
    _body.updateSelection(const TextSelection.collapsed(offset: 0), ChangeSource.local);
    _changed();
    if (mounted) setState(() {});
  }

  Future<void> _saveAsTemplate() async {
    if (_subject.text.trim().isEmpty && _plainText.trim().isEmpty) {
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(const SnackBar(content: Text('Write a subject or some text first.')));
      return;
    }
    await showMailTemplateEditor(
      context,
      initialSubject: _subject.text.trim(),
      initialDelta: jsonEncode(_body.document.toDelta().toJson()),
      initialText: _plainText,
    );
  }

  Widget _templatesButton() {
    final async = ref.watch(mailTemplatesProvider);
    final list = async.asData?.value;
    return PopupMenuButton<Object>(
      tooltip: 'Templates',
      icon: const Icon(Icons.article_outlined),
      enabled: !_sending,
      onSelected: (v) {
        if (v is MailTemplate) {
          _applyTemplate(v);
        } else if (v == 'save') {
          _saveAsTemplate();
        } else if (v == 'manage') {
          showMailTemplatesManager(context);
        }
      },
      itemBuilder: (_) => [
        if (list == null)
          PopupMenuItem<Object>(
            enabled: false,
            child: Text(async.hasError ? 'Could not load templates' : 'Loading templates…'),
          )
        else if (list.templates.isEmpty)
          const PopupMenuItem<Object>(enabled: false, child: Text('No templates yet'))
        else
          for (final t in list.templates)
            PopupMenuItem<Object>(
              value: t,
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(t.shared ? Icons.groups_outlined : Icons.person_outline, size: 20),
                title: Text(t.name),
                subtitle: t.subject.isEmpty ? null : Text(t.subject, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ),
        const PopupMenuDivider(),
        const PopupMenuItem<Object>(value: 'save', child: Text('Save this mail as a template')),
        const PopupMenuItem<Object>(value: 'manage', child: Text('Manage templates…')),
      ],
    );
  }

  Future<void> _attach() async {
    final room = mailMaxAttachments - _attachments.length - _uploading.length;
    if (room <= 0) {
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(const SnackBar(content: Text('You can attach up to $mailMaxAttachments files.')));
      return;
    }
    final picked = await FilePicker.pickFiles(
      allowMultiple: true,
      withData: true,
      type: FileType.custom,
      allowedExtensions: mailFileExtensions,
    );
    if (picked == null || !mounted) return;
    final files = picked.files.take(room).toList();
    if (picked.files.length > room) {
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(const SnackBar(content: Text('Only the first files were added (max $mailMaxAttachments).')));
    }
    final api = ref.read(mailApiServiceProvider);
    for (final f in files) {
      final bytes = f.bytes;
      if (bytes == null) continue;
      if (bytes.length > mailMaxFileBytes) {
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(SnackBar(content: Text('${f.name} is larger than 10 MB.')));
        continue;
      }
      final pending = _PendingFile(f.name);
      setState(() => _uploading.add(pending));
      try {
        final att = await api.uploadAttachment(name: f.name, bytes: bytes, mime: mailMimeFor(f.name));
        if (!mounted) return;
        setState(() {
          _uploading.remove(pending);
          _attachments = [..._attachments, att];
        });
        _changed();
      } catch (e) {
        if (!mounted) return;
        setState(() => _uploading.remove(pending));
        showErrorSnackBar(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final recipients = ref.watch(mailRecipientsProvider);
    final all = recipients.asData?.value ?? const <MailRecipient>[];
    final title = switch (widget.seed.kind) {
      'reply' || 'reply_all' => 'Reply',
      'forward' => 'Forward',
      _ => widget.seed.draftId != null ? 'Draft' : 'New mail',
    };

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_sending) _close();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── title bar ──
          Container(
            decoration: const BoxDecoration(gradient: MailBrand.headerGradient),
            padding: const EdgeInsets.fromLTRB(22, 14, 10, 14),
            child: Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('INTERNAL MAIL', style: MailBrand.eyebrow(color: MailBrand.gold)),
                    const SizedBox(height: 2),
                    Text(title, style: MailBrand.serif(24, color: Colors.white)),
                  ],
                ),
                const Spacer(),
                if (_saveNote.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Row(
                      children: [
                        const Icon(Icons.cloud_done_outlined, size: 15, color: MailBrand.gold),
                        const SizedBox(width: 5),
                        Text(_saveNote, style: MailBrand.text(12, color: Colors.white70)),
                      ],
                    ),
                  ),
                IconButton(
                  tooltip: 'Save and close',
                  color: Colors.white,
                  onPressed: _sending ? null : _close,
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          if (recipients.hasError)
            Padding(
              padding: const EdgeInsets.all(8),
              child: AppErrorView(
                error: recipients.error,
                compact: true,
                onRetry: () => ref.invalidate(mailRecipientsProvider),
              ),
            ),
          // ── recipients + subject ──
          _RecipientRow(
            label: 'To',
            people: _to,
            all: all,
            exclude: {..._to, ..._cc, ..._bcc},
            onChanged: (v) => _setPeople(() => _to = v),
            trailing: _showCcBcc
                ? null
                : TextButton(
                    style: TextButton.styleFrom(foregroundColor: MailBrand.maroon),
                    onPressed: () => setState(() => _showCcBcc = true),
                    child: const Text('Cc  Bcc'),
                  ),
          ),
          if (_showCcBcc) ...[
            _RecipientRow(
              label: 'Cc',
              people: _cc,
              all: all,
              exclude: {..._to, ..._cc, ..._bcc},
              onChanged: (v) => _setPeople(() => _cc = v),
            ),
            _RecipientRow(
              label: 'Bcc',
              people: _bcc,
              all: all,
              exclude: {..._to, ..._cc, ..._bcc},
              onChanged: (v) => _setPeople(() => _bcc = v),
            ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 4, 22, 0),
            child: TextField(
              controller: _subject,
              maxLength: 300,
              cursorColor: MailBrand.maroon,
              decoration: InputDecoration(
                hintText: 'Subject',
                hintStyle: MailBrand.serif(22, weight: FontWeight.w600, color: MailBrand.inkSoft.withValues(alpha: 0.6)),
                filled: false,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                counterText: '',
              ),
              style: MailBrand.serif(22, color: MailBrand.maroon),
            ),
          ),
          if (_links.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final l in _links)
                    InputChip(
                      avatar: Icon(mailLinkIcon(l.type), size: 16, color: MailBrand.maroon),
                      label: Text(l.label.isEmpty ? 'Linked record' : l.label),
                      labelStyle: MailBrand.text(12.5, weight: FontWeight.w600, color: MailBrand.maroon),
                      backgroundColor: MailBrand.maroonSoft,
                      side: BorderSide.none,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      tooltip: 'This mail is about this record — it shows in the record\'s Mails',
                      visualDensity: VisualDensity.compact,
                      onDeleted: _sending
                          ? null
                          : () {
                              setState(() => _links = _links.where((x) => x != l).toList());
                              _changed();
                            },
                    ),
                ],
              ),
            ),
          const Divider(height: 1, color: MailBrand.border),
          // ── formatting toolbar ──
          Container(
            color: MailBrand.card,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: QuillSimpleToolbar(
              controller: _body,
              config: const QuillSimpleToolbarConfig(
                multiRowsDisplay: false,
                showFontFamily: false,
                showFontSize: false,
                showSmallButton: false,
                showInlineCode: false,
                showCodeBlock: false,
                showSubscript: false,
                showSuperscript: false,
                showSearchButton: false,
                showListCheck: false,
                showBackgroundColorButton: false,
                showDirection: false,
                showAlignmentButtons: true,
                showJustifyAlignment: false,
              ),
            ),
          ),
          const Divider(height: 1, color: MailBrand.border),
          // ── body ──
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 12),
              child: QuillEditor(
                controller: _body,
                focusNode: _bodyFocus,
                scrollController: _bodyScroll,
                config: const QuillEditorConfig(
                  placeholder: 'Write your message…',
                  expands: true,
                ),
              ),
            ),
          ),
          if (_attachments.isNotEmpty || _uploading.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 10),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final a in _attachments)
                    MailAttachmentChip(
                      attachment: a,
                      onRemove: _sending
                          ? null
                          : () {
                              setState(() => _attachments = _attachments.where((x) => x != a).toList());
                              _changed();
                            },
                    ),
                  for (final p in _uploading)
                    MailAttachmentChip(attachment: MailAttachment(url: '', name: p.name), uploading: true),
                ],
              ),
            ),
          const Divider(height: 1, color: MailBrand.border),
          // ── actions ──
          Container(
            color: MailBrand.page,
            padding: const EdgeInsets.fromLTRB(18, 12, 10, 12),
            child: IconTheme.merge(
              data: const IconThemeData(color: MailBrand.maroon),
              child: Row(
              children: [
                FilledButton.icon(
                  style: MailBrand.filled(padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 14)),
                  onPressed: _sending ? null : _send,
                  icon: _sending
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.send_rounded, size: 18),
                  label: const Text('Send'),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Attach files (PDF, Word, Excel, images · max 10 MB each)',
                  onPressed: _sending ? null : _attach,
                  icon: const Icon(Icons.attach_file_rounded),
                ),
                _templatesButton(),
                const Spacer(),
                IconButton(
                  tooltip: 'Discard draft',
                  onPressed: _sending ? null : _discard,
                  icon: const Icon(Icons.delete_outline_rounded, color: MailBrand.inkSoft),
                ),
              ],
            ),
            ),
          ),
        ],
      ),
    );
  }
}

String? mailMimeFor(String name) {
  final ext = name.split('.').last.toLowerCase();
  return switch (ext) {
    'pdf' => 'application/pdf',
    'doc' => 'application/msword',
    'docx' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'xls' => 'application/vnd.ms-excel',
    'xlsx' => 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'ppt' => 'application/vnd.ms-powerpoint',
    'pptx' => 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    'txt' => 'text/plain',
    'csv' => 'text/csv',
    'jpg' || 'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    'webp' => 'image/webp',
    'gif' => 'image/gif',
    _ => null,
  };
}

/// "To  [Asha ×] [Binu ×] [type a name…]" with staff suggestions.
class _RecipientRow extends StatefulWidget {
  const _RecipientRow({
    required this.label,
    required this.people,
    required this.all,
    required this.exclude,
    required this.onChanged,
    this.trailing,
  });

  final String label;
  final List<MailPerson> people;
  final List<MailRecipient> all;
  final Set<MailPerson> exclude;
  final ValueChanged<List<MailPerson>> onChanged;
  final Widget? trailing;

  @override
  State<_RecipientRow> createState() => _RecipientRowState();
}

class _RecipientRowState extends State<_RecipientRow> {
  final _text = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  static const _deptPrefix = 'dept:';

  Iterable<MailRecipient> _options(TextEditingValue v) {
    final q = v.text.trim().toLowerCase();
    if (q.isEmpty) return const [];
    // "Everyone in <department>" first (Phase 2): adds the whole team at once.
    final byDept = <String, int>{};
    for (final r in widget.all) {
      if (r.department.isEmpty || widget.exclude.contains(r)) continue;
      if (r.department.toLowerCase().contains(q)) byDept[r.department] = (byDept[r.department] ?? 0) + 1;
    }
    final depts = (byDept.keys.toList()..sort()).map((d) => MailRecipient(
          userId: '$_deptPrefix$d',
          name: 'Everyone in $d',
          role: '${byDept[d]} ${byDept[d] == 1 ? 'person' : 'people'}',
          department: d,
        ));
    final people = widget.all
        .where((r) => !widget.exclude.contains(r))
        .where((r) =>
            r.name.toLowerCase().contains(q) ||
            r.email.toLowerCase().contains(q) ||
            r.department.toLowerCase().contains(q));
    return [...depts.take(3), ...people.take(8)];
  }

  void _select(MailRecipient r) {
    if (r.userId.startsWith(_deptPrefix)) {
      final team = widget.all
          .where((p) => p.department == r.department && !widget.exclude.contains(p))
          .map((p) => MailPerson(userId: p.userId, name: p.name, email: p.email));
      widget.onChanged([...widget.people, ...team]);
    } else {
      widget.onChanged([...widget.people, MailPerson(userId: r.userId, name: r.name, email: r.email)]);
    }
    _text.clear();
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: MailBrand.border))),
      padding: const EdgeInsets.fromLTRB(22, 6, 10, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 40,
            child: Text(widget.label, style: MailBrand.text(13.5, weight: FontWeight.w600, color: MailBrand.goldDark)),
          ),
          Expanded(
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final p in widget.people)
                  InputChip(
                    avatar: MailAvatar(name: p.name, size: 22),
                    label: Text(p.name),
                    labelStyle: MailBrand.text(13, weight: FontWeight.w600, color: MailBrand.ink),
                    backgroundColor: MailBrand.maroonSoft,
                    side: BorderSide.none,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    deleteIconColor: MailBrand.maroon,
                    visualDensity: VisualDensity.compact,
                    onDeleted: () => widget.onChanged(widget.people.where((x) => x != p).toList()),
                  ),
                SizedBox(
                  width: 220,
                  child: RawAutocomplete<MailRecipient>(
                    textEditingController: _text,
                    focusNode: _focus,
                    optionsBuilder: _options,
                    displayStringForOption: (r) => r.name,
                    onSelected: _select,
                    fieldViewBuilder: (context, controller, focusNode, onSubmit) => TextField(
                      controller: controller,
                      focusNode: focusNode,
                      cursorColor: MailBrand.maroon,
                      style: MailBrand.text(14),
                      decoration: InputDecoration(
                        isDense: true,
                        filled: false,
                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        hintText: widget.people.isEmpty ? 'Type a name or department' : null,
                        hintStyle: MailBrand.text(14, color: MailBrand.inkSoft),
                      ),
                      onSubmitted: (_) => onSubmit(),
                    ),
                    optionsViewBuilder: (context, onSelected, options) => Align(
                      alignment: Alignment.topLeft,
                      child: Material(
                        elevation: 6,
                        borderRadius: BorderRadius.circular(8),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 340, maxHeight: 320),
                          child: ListView(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            shrinkWrap: true,
                            children: [
                              for (final r in options)
                                ListTile(
                                  dense: true,
                                  leading: r.userId.startsWith(_deptPrefix)
                                      ? const CircleAvatar(radius: 15, child: Icon(Icons.groups_outlined, size: 18))
                                      : MailAvatar(name: r.name, size: 30),
                                  title: Text(r.name),
                                  subtitle: Text(
                                    r.userId.startsWith(_deptPrefix)
                                        ? r.role
                                        : [r.department, r.email].where((s) => s.isNotEmpty).join(' · '),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  onTap: () => onSelected(r),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          ?widget.trailing,
        ],
      ),
    );
  }
}
