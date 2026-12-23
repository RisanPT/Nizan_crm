import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/hr/letters/data/offer_letter_layout.dart';
import 'package:nizan_crm/features/hr/letters/utils/nizan_hr_document_pdf.dart';
import 'package:nizan_crm/features/hr/recruitment/data/recruitment_models.dart';

/// Draws the PDF's pages for the preview (a test puts a stand-in here: the
/// renderer needs the platform). PdfPreview is not used: it drops an update
/// that arrives while it is still drawing, leaving an old page on screen.
final offerLetterPagesProvider = Provider<Future<List<Widget>> Function(Uint8List pdf)>((ref) => (pdf) async => [
      await for (final page in Printing.raster(pdf, dpi: 130))
        AspectRatio(
          aspectRatio: page.width / page.height,
          child: Image.memory(await page.toPng(), fit: BoxFit.fill, gaplessPlayback: true),
        ),
    ]);

/// Changes a section starting from its latest state.
typedef SectionEdit = LetterSection Function(LetterSection s);

/// Example offer behind the template's preview.
final kSampleOffer = Offer(
  id: 'sample',
  candidateName: 'Candidate Name',
  designation: 'Designation',
  department: 'Department',
  salary: 20000,
  basicSalary: 20000,
  reportingTo: 'Reporting Manager',
  probationMonths: 3,
  salaryAfterProbation: 22000,
  responsibilities: const [
    'First responsibility',
    '- A point from the offer is printed here.',
    '- Another point from the offer.',
    'Second responsibility',
    '- A point from the offer is printed here.',
  ],
);

/// Opens the full-screen letter editor. → true when it was saved.
Future<bool> showOfferLetterEditor(
  BuildContext context, {
  required String title,
  required String note,
  required List<LetterSection> sections,
  required Offer offer,
  required Future<void> Function(List<LetterSection> sections) onSave,
  required String resetLabel,
  required Future<List<LetterSection>> Function() onReset,
}) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      useSafeArea: false,
      builder: (_) => Dialog.fullscreen(
        child: OfferLetterEditor(
          title: title,
          note: note,
          sections: sections,
          offer: offer,
          onSave: onSave,
          resetLabel: resetLabel,
          onReset: onReset,
        ),
      ),
    ) ??
    false;

/// HR's offer-letter editor (2026-12-23): sections are dragged up or down,
/// given space or a new page, and typed in, beside the real PDF.
class OfferLetterEditor extends ConsumerStatefulWidget {
  const OfferLetterEditor({
    super.key,
    required this.title,
    required this.note,
    required this.sections,
    required this.offer,
    required this.onSave,
    required this.resetLabel,
    required this.onReset,
  });

  final String title;
  final String note;

  /// Empty = the standard layout.
  final List<LetterSection> sections;
  final Offer offer;
  final Future<void> Function(List<LetterSection> sections) onSave;
  final String resetLabel;
  final Future<List<LetterSection>> Function() onReset;

  @override
  ConsumerState<OfferLetterEditor> createState() => _OfferLetterEditorState();
}

class _OfferLetterEditorState extends ConsumerState<OfferLetterEditor> {
  late List<LetterSection> _sections;
  String? _open; // id of the section being typed in
  bool _dirty = false;
  bool _saving = false;
  bool _showPreview = false; // phones: Edit | Preview
  int _load = 0; // new on reset, so open fields start again

  Timer? _debounce;
  List<Widget>? _pages;
  bool _cannotPrint = false;
  bool _viewFailed = false;
  bool _rendering = false;
  bool _renderAgain = false;
  final _previewScroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _sections = _start(widget.sections);
    _render();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _previewScroll.dispose();
    super.dispose();
  }

  List<LetterSection> _start(List<LetterSection> s) => s.isEmpty ? standardOfferLetterSections() : List.of(s);

  Future<Uint8List?> _buildPdf() async {
    try {
      return await generateOfferLetterPdf(offer: widget.offer, sections: _sections);
    } catch (_) {
      return null;
    }
  }

  /// One drawing at a time; edits made meanwhile are drawn right after it.
  Future<void> _render() async {
    if (_rendering) {
      _renderAgain = true;
      return;
    }
    _rendering = true;
    do {
      _renderAgain = false;
      final pdf = await _buildPdf();
      if (!mounted) return;
      List<Widget>? pages;
      if (pdf != null) {
        try {
          pages = await ref.read(offerLetterPagesProvider)(pdf);
        } catch (_) {
          pages = null;
        }
        if (!mounted) return;
      }
      setState(() {
        _cannotPrint = pdf == null;
        _viewFailed = pdf != null && pages == null;
        _pages = pages ?? _pages;
      });
    } while (_renderAgain);
    _rendering = false;
  }

  void _change(List<LetterSection> next) {
    setState(() {
      _sections = next;
      _dirty = true;
    });
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 700), _render);
  }

  void _update(String id, SectionEdit edit) => _change([for (final x in _sections) x.id == id ? edit(x) : x]);

  void _move(int from, int to) {
    final next = List.of(_sections);
    next.insert(to, next.removeAt(from));
    _change(next);
  }

  void _add(LetterSectionKind kind, {int? after}) {
    final id = 's${DateTime.now().microsecondsSinceEpoch}';
    final standard = standardOfferLetterSections().where((s) => s.kind == kind).firstOrNull;
    final s = kind == LetterSectionKind.text
        ? LetterSection(id: id, title: 'New section', spaceBefore: 15)
        : standard!.copyWith(id: id, pageBreakBefore: false, spaceBefore: 15);
    _change(List.of(_sections)..insert(after == null ? _sections.length : after + 1, s));
    setState(() => _open = id);
  }

  Future<bool> _confirm(String title, String message, String yes) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(yes)),
          ],
        ),
      ) ??
      false;

  Future<void> _delete(LetterSection s) async {
    if (!await _confirm('Remove this section?', '"${s.displayName}" will be taken out of the letter.', 'Remove')) return;
    if (mounted) _change(_sections.where((x) => x.id != s.id).toList());
  }

  Future<void> _reset() async {
    if (!await _confirm('${widget.resetLabel}?', 'Your changes on this screen will be replaced. Nothing is saved until you press Save.', 'Replace')) return;
    try {
      final s = await widget.onReset();
      if (!mounted) return;
      _load++;
      _open = null;
      _change(_start(s));
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    }
  }

  Future<void> _close() async {
    if (_dirty && !await _confirm('Close without saving?', 'Your changes to the letter will be lost.', 'Close')) return;
    if (mounted) Navigator.of(context).pop(false);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final pdf = await _buildPdf(); // the last edits must print
    if (!mounted) return;
    if (pdf == null) {
      setState(() {
        _saving = false;
        _cannotPrint = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('This letter cannot be printed yet. Check the preview message.')));
      return;
    }
    try {
      await widget.onSave(_sections);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showErrorSnackBar(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving) _close();
      },
      child: Scaffold(
        backgroundColor: crm.background,
        appBar: AppBar(
          backgroundColor: crm.surface,
          leading: IconButton(tooltip: 'Close', icon: const Icon(Icons.close), onPressed: _saving ? null : _close),
          title: Text(widget.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          actions: [
            if (wide)
              TextButton.icon(
                onPressed: _saving ? null : _reset,
                icon: const Icon(Icons.restart_alt, size: 18),
                label: Text(widget.resetLabel),
              )
            else
              IconButton(tooltip: widget.resetLabel, onPressed: _saving ? null : _reset, icon: const Icon(Icons.restart_alt)),
            const SizedBox(width: 8),
            FilledButton(onPressed: _saving || !_dirty ? null : _save, child: Text(_saving ? 'Saving…' : 'Save')),
            const SizedBox(width: 12),
          ],
        ),
        body: wide
            ? Row(children: [Expanded(flex: 11, child: _editor(crm)), VerticalDivider(width: 1, color: crm.border), Expanded(flex: 9, child: _preview(crm))])
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: false, label: Text('Edit'), icon: Icon(Icons.edit_outlined)),
                        ButtonSegment(value: true, label: Text('Preview'), icon: Icon(Icons.picture_as_pdf_outlined)),
                      ],
                      selected: {_showPreview},
                      onSelectionChanged: (v) => setState(() => _showPreview = v.first),
                    ),
                  ),
                  Expanded(child: _showPreview ? _preview(crm) : _editor(crm)),
                ],
              ),
      ),
    );
  }

  Widget _preview(CrmTheme crm) {
    if (_cannotPrint || _viewFailed) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _cannotPrint
                ? 'This letter cannot be printed. A point or signature may be longer than a page: shorten it or split it.'
                : 'The preview could not be shown here. You can still save, then use Download Letter.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final pages = _pages;
    if (pages == null) return const Center(child: CircularProgressIndicator());
    return ListView.separated(
      controller: _previewScroll,
      padding: const EdgeInsets.all(16),
      itemCount: pages.length,
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (_, i) => Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 760),
          decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(0, 2))]),
          child: pages[i],
        ),
      ),
    );
  }

  Widget _editor(CrmTheme crm) {
    final problems = letterProblems(_sections);
    return ReorderableListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
      buildDefaultDragHandles: false,
      onReorderItem: _move,
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.note, style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
          for (final p in problems)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: crm.warning.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
              child: Text(p, style: TextStyle(fontSize: 12.5, color: crm.textPrimary)),
            ),
          const SizedBox(height: 12),
        ],
      ),
      footer: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Align(alignment: Alignment.centerLeft, child: _addButton()),
      ),
      itemCount: _sections.length,
      itemBuilder: (context, i) => _SectionCard(
        key: ValueKey('$_load:${_sections[i].id}'),
        index: i,
        section: _sections[i],
        open: _open == _sections[i].id,
        onToggle: () => setState(() => _open = _open == _sections[i].id ? null : _sections[i].id),
        onChanged: (edit) => _update(_sections[i].id, edit),
        onAddBelow: () => _add(LetterSectionKind.text, after: i),
        onDelete: _sections.length > 1 ? () => _delete(_sections[i]) : null,
      ),
    );
  }

  Widget _addButton() {
    final missing = [
      for (final k in LetterSectionKind.values)
        if (k == LetterSectionKind.text || !_sections.any((s) => s.kind == k)) k,
    ];
    return PopupMenuButton<LetterSectionKind>(
      tooltip: 'Add a section',
      onSelected: _add,
      itemBuilder: (_) => [for (final k in missing) PopupMenuItem(value: k, child: Text(k.label))],
      child: const Padding(
        padding: EdgeInsets.all(10),
        child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.add, size: 18), SizedBox(width: 6), Text('Add section')]),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    super.key,
    required this.index,
    required this.section,
    required this.open,
    required this.onToggle,
    required this.onChanged,
    required this.onAddBelow,
    required this.onDelete,
  });

  final int index;
  final LetterSection section;
  final bool open;
  final VoidCallback onToggle;
  final ValueChanged<SectionEdit> onChanged;
  final VoidCallback onAddBelow;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final s = section;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (s.pageBreakBefore && index > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Expanded(child: Divider(color: crm.primary)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text('NEW PAGE', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: crm.primary)),
                ),
                Expanded(child: Divider(color: crm.primary)),
              ],
            ),
          ),
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: crm.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: open ? crm.primary : crm.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ReorderableDragStartListener(
                    index: index,
                    child: const MouseRegion(
                      cursor: SystemMouseCursors.grab,
                      child: Tooltip(message: 'Drag to move', child: Padding(padding: EdgeInsets.all(12), child: Icon(Icons.drag_indicator, size: 20))),
                    ),
                  ),
                  Expanded(
                    child: InkWell(
                      onTap: onToggle,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(s.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ),
                  IconButton(tooltip: open ? 'Close section' : 'Edit section', onPressed: onToggle, icon: Icon(open ? Icons.expand_less : Icons.edit_outlined, size: 19)),
                  PopupMenuButton<String>(
                    tooltip: 'More',
                    onSelected: (v) => v == 'add' ? onAddBelow() : onDelete?.call(),
                    itemBuilder: (_) => [
                      const PopupMenuItem(value: 'add', child: Text('Add section below')),
                      PopupMenuItem(value: 'delete', enabled: onDelete != null, child: const Text('Remove section')),
                    ],
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                child: Wrap(
                  spacing: 14,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Space above', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
                        IconButton(
                          tooltip: 'Less space',
                          visualDensity: VisualDensity.compact,
                          onPressed: s.spaceBefore > 0 ? () => onChanged((s) => s.copyWith(spaceBefore: s.spaceBefore - 5)) : null,
                          icon: const Icon(Icons.remove, size: 16),
                        ),
                        Text('${s.spaceBefore}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                        IconButton(
                          tooltip: 'More space',
                          visualDensity: VisualDensity.compact,
                          onPressed: s.spaceBefore < LetterSection.maxSpace ? () => onChanged((s) => s.copyWith(spaceBefore: s.spaceBefore + 5)) : null,
                          icon: const Icon(Icons.add, size: 16),
                        ),
                      ],
                    ),
                    if (index > 0)
                      FilterChip(
                        label: const Text('Start on new page', style: TextStyle(fontSize: 12)),
                        selected: s.pageBreakBefore,
                        onSelected: (v) => onChanged((s) => s.copyWith(pageBreakBefore: v)),
                      ),
                    if (s.kind == LetterSectionKind.text || s.kind == LetterSectionKind.responsibilities)
                      DropdownButton<LetterSpacing>(
                        value: s.spacing,
                        isDense: true,
                        underline: const SizedBox.shrink(),
                        style: TextStyle(fontSize: 12.5, color: crm.textPrimary),
                        items: [for (final v in LetterSpacing.values) DropdownMenuItem(value: v, child: Text('Line spacing: ${v.label}'))],
                        onChanged: (v) => onChanged((s) => s.copyWith(spacing: v)),
                      ),
                  ],
                ),
              ),
              if (open)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                  child: _SectionFields(section: s, onChanged: onChanged),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Heading and content of the open section.
class _SectionFields extends StatefulWidget {
  const _SectionFields({required this.section, required this.onChanged});
  final LetterSection section;
  final ValueChanged<SectionEdit> onChanged;

  @override
  State<_SectionFields> createState() => _SectionFieldsState();
}

class _SectionFieldsState extends State<_SectionFields> {
  late final _title = TextEditingController(text: widget.section.title);
  QuillController? _body;
  StreamSubscription<Object?>? _sub;
  final _focus = FocusNode();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    if (widget.section.kind != LetterSectionKind.text) return;
    final ops = letterOps(widget.section.body);
    Document doc;
    try {
      doc = ops.isEmpty ? Document() : Document.fromJson(ops);
    } catch (_) {
      doc = Document()..insert(0, letterLines(widget.section.body).map((l) => l.text).join('\n'));
    }
    final c = QuillController(document: doc, selection: const TextSelection.collapsed(offset: 0));
    _body = c;
    // Only real edits, not cursor moves.
    _sub = doc.changes.listen((_) {
      final ops = letterOps(jsonEncode(c.document.toDelta().toJson()));
      widget.onChanged((s) => s.copyWith(body: jsonEncode(ops)));
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _title.dispose();
    _body?.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _insertDetail(String key) {
    final c = _body!;
    final at = c.selection.isValid ? c.selection.start : 0;
    final len = c.selection.isValid ? c.selection.end - at : 0;
    final text = '{{$key}}';
    c.replaceText(at, len, text, TextSelection.collapsed(offset: at + text.length));
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final s = widget.section;
    final hint = TextStyle(fontSize: 12.5, color: crm.textSecondary);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _title,
          maxLength: 200,
          decoration: const InputDecoration(labelText: 'Heading (leave empty for none)', isDense: true, counterText: ''),
          onChanged: (v) => widget.onChanged((s) => s.copyWith(title: v)),
        ),
        const SizedBox(height: 10),
        ...switch (s.kind) {
          LetterSectionKind.responsibilities => [Text('The responsibilities come from each offer. Change them in the offer form.', style: hint)],
          LetterSectionKind.salary => [Text('The salary table and its notes come from each offer.', style: hint)],
          LetterSectionKind.signatures => _signatureFields(crm),
          LetterSectionKind.text => [
              Container(
                decoration: BoxDecoration(border: Border.all(color: crm.border), borderRadius: BorderRadius.circular(8)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    QuillSimpleToolbar(
                      controller: _body!,
                      config: const QuillSimpleToolbarConfig(
                        multiRowsDisplay: true,
                        showFontFamily: false,
                        showSmallButton: false,
                        showInlineCode: false,
                        showCodeBlock: false,
                        showQuote: false,
                        showLink: false,
                        showSubscript: false,
                        showSuperscript: false,
                        showSearchButton: false,
                        showListCheck: false,
                        showColorButton: false,
                        showBackgroundColorButton: false,
                        showDirection: false,
                        showAlignmentButtons: true,
                      ),
                    ),
                    Divider(height: 1, color: crm.border),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 120),
                      child: QuillEditor(
                        controller: _body!,
                        focusNode: _focus,
                        scrollController: _scroll,
                        config: const QuillEditorConfig(scrollable: false, padding: EdgeInsets.all(12), placeholder: 'Type here'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  PopupMenuButton<String>(
                    tooltip: 'Insert a detail from the offer',
                    onSelected: _insertDetail,
                    itemBuilder: (_) => [for (final e in kLetterDetails.entries) PopupMenuItem(value: e.key, child: Text(e.value))],
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.data_object, size: 17, color: crm.primary),
                        const SizedBox(width: 6),
                        Text('Insert detail', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: crm.primary)),
                      ]),
                    ),
                  ),
                  FilterChip(
                    label: const Text('Only when there is probation', style: TextStyle(fontSize: 12)),
                    selected: s.onlyWithProbation,
                    onSelected: (v) => widget.onChanged((s) => s.copyWith(onlyWithProbation: v)),
                  ),
                ],
              ),
              Text('Words like {{name}} are filled in from the offer.', style: hint),
            ],
        },
      ],
    );
  }

  List<Widget> _signatureFields(CrmTheme crm) {
    final rows = widget.section.rows;
    void set(int i, SignatureRow Function(SignatureRow r) edit) =>
        widget.onChanged((s) => s.copyWith(rows: [for (var x = 0; x < s.rows.length; x++) x == i ? edit(s.rows[x]) : s.rows[x]]));
    Widget bold(bool on, VoidCallback tap) => IconButton(
          tooltip: 'Bold',
          visualDensity: VisualDensity.compact,
          onPressed: tap,
          icon: Icon(Icons.format_bold, size: 18, color: on ? crm.primary : crm.textSecondary.withValues(alpha: 0.5)),
        );
    return [
      for (var i = 0; i < rows.length; i++)
        Padding(
          // Row count in the key: removing a line must not leave its text behind.
          key: ValueKey('sig-$i-${rows.length}'),
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              Expanded(
                child: TextFormField(
                  initialValue: rows[i].left,
                  decoration: InputDecoration(labelText: i == 0 ? 'Company side' : null, isDense: true),
                  onChanged: (v) => set(i, (r) => r.copyWith(left: v)),
                ),
              ),
              bold(rows[i].boldLeft, () => set(i, (r) => r.copyWith(boldLeft: !r.boldLeft))),
              Expanded(
                child: TextFormField(
                  initialValue: rows[i].right,
                  decoration: InputDecoration(labelText: i == 0 ? 'Candidate side' : null, isDense: true),
                  onChanged: (v) => set(i, (r) => r.copyWith(right: v)),
                ),
              ),
              bold(rows[i].boldRight, () => set(i, (r) => r.copyWith(boldRight: !r.boldRight))),
              IconButton(
                tooltip: 'Remove line',
                visualDensity: VisualDensity.compact,
                onPressed: () => widget.onChanged((s) => s.copyWith(rows: List.of(s.rows)..removeAt(i))),
                icon: const Icon(Icons.close, size: 17),
              ),
            ],
          ),
        ),
      if (rows.length < 12)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => widget.onChanged((s) => s.copyWith(rows: [...s.rows, const SignatureRow()])),
            icon: const Icon(Icons.add, size: 17),
            label: const Text('Add line'),
          ),
        ),
    ];
  }
}
