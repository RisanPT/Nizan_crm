import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:nizan_crm/features/hr/recruitment/data/recruitment_models.dart';

// Offer letter Responsibilities editor (2026-12-16): the plain box was hard to
// use. Same text format as before (a heading per line, "- " for a point under
// it) so nothing changes for saved offers, but now with:
//   • "+ Heading" / "+ Point" buttons,
//   • Enter after a point starts the next point; Enter on an empty point ends the list,
//   • Edit / Preview switch showing the section as the letter prints it,
//   • Expand → a large editor with the preview beside it.

/// Continues "- " bullets on Enter; Enter on an empty "- " line removes it.
class ResponsibilityBulletFormatter extends TextInputFormatter {
  const ResponsibilityBulletFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final sel = newValue.selection;
    if (!sel.isCollapsed || sel.baseOffset <= 0) return newValue;
    if (newValue.text.length != oldValue.text.length + 1) return newValue;
    final pos = sel.baseOffset;
    if (newValue.text[pos - 1] != '\n') return newValue;

    final before = newValue.text.substring(0, pos - 1);
    final lineStart = before.lastIndexOf('\n') + 1;
    final line = before.substring(lineStart);
    if (RegExp(r'^\s*-\s*$').hasMatch(line)) {
      // Empty point: drop it and stay on that line (ends the list).
      final text = newValue.text.substring(0, lineStart) + newValue.text.substring(pos);
      return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: lineStart));
    }
    if (RegExp(r'^\s*-\s*\S').hasMatch(line)) {
      final text = '${newValue.text.substring(0, pos)}- ${newValue.text.substring(pos)}';
      return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: pos + 2));
    }
    return newValue;
  }
}

/// Inserts a new line at the cursor (or the end): a heading with its
/// placeholder selected, or a "- " point ready to type.
void insertResponsibilityLine(TextEditingController c, {required bool point}) {
  final text = c.text;
  var at = c.selection.isValid ? c.selection.end : text.length;
  if (at < 0 || at > text.length) at = text.length;
  // Go to the end of the current line so a line is never split.
  final nl = text.indexOf('\n', at);
  at = nl == -1 ? text.length : nl;
  final needsBreak = at > 0 && text[at - 1] != '\n';
  final prefix = needsBreak ? '\n' : '';
  const placeholder = 'New heading';
  final insert = point ? '$prefix- ' : '$prefix$placeholder';
  final updated = text.substring(0, at) + insert + text.substring(at);
  final caret = at + insert.length;
  c.value = TextEditingValue(
    text: updated,
    selection: point
        ? TextSelection.collapsed(offset: caret)
        : TextSelection(baseOffset: caret - placeholder.length, extentOffset: caret),
  );
}

List<String> _lines(String text) => text.split('\n').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();

/// "3 headings · 9 points".
String responsibilityCountLabel(String text) {
  final s = responsibilitySections(_lines(text));
  final h = s.where((x) => x.title.isNotEmpty).length;
  final p = s.fold<int>(0, (n, x) => n + x.bullets.length);
  if (h == 0 && p == 0) return 'Empty';
  return '$h heading${h == 1 ? '' : 's'} · $p point${p == 1 ? '' : 's'}';
}

/// The Responsibilities section as the offer letter prints it.
class OfferResponsibilitiesPreview extends StatelessWidget {
  const OfferResponsibilitiesPreview({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final sections = responsibilitySections(_lines(text));
    const body = TextStyle(fontSize: 12.5, height: 1.4, color: Colors.black87);
    if (sections.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: Text(
          'Nothing typed — the letter will print the general list of duties. '
          'Add headings and points for this post.',
          style: TextStyle(fontSize: 12.5, color: Color(0xFFB45309)),
        ),
      );
    }
    final structured = sections.any((s) => s.bullets.isNotEmpty);
    final children = <Widget>[
      const Text('RESPONSIBILITIES:-',
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, decoration: TextDecoration.underline)),
      const SizedBox(height: 8),
    ];
    var n = 0;
    for (final s in sections) {
      if (s.title.isNotEmpty) {
        n++;
        children.add(Padding(
          padding: EdgeInsets.only(top: n == 1 ? 0 : (structured ? 10 : 4), bottom: 4),
          child: Text('$n.${structured ? '' : ' '}${s.title}',
              style: body.copyWith(fontWeight: structured ? FontWeight.w800 : FontWeight.w400)),
        ));
      }
      for (final b in s.bullets) {
        children.add(Padding(
          padding: const EdgeInsets.only(left: 14, bottom: 2),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(padding: EdgeInsets.only(top: 6, right: 8), child: CircleAvatar(radius: 2.5, backgroundColor: Colors.black87)),
            Expanded(child: Text(b, style: body)),
          ]),
        ));
      }
    }
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
    );
  }
}

/// The editor used in Generate Offer. [controller] holds the plain text that is
/// saved (one line per heading / "- " point).
class OfferResponsibilitiesEditor extends StatefulWidget {
  const OfferResponsibilitiesEditor({super.key, required this.controller, this.footer});
  final TextEditingController controller;

  /// Shown under the box (e.g. where the text came from + "Reload from JD").
  final Widget? footer;

  @override
  State<OfferResponsibilitiesEditor> createState() => _OfferResponsibilitiesEditorState();
}

class _OfferResponsibilitiesEditorState extends State<OfferResponsibilitiesEditor> {
  bool _preview = false;
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
  }

  @override
  void didUpdateWidget(covariant OfferResponsibilitiesEditor old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    _focus.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _insert(bool point) {
    setState(() => _preview = false);
    insertResponsibilityLine(widget.controller, point: point);
    _focus.requestFocus();
  }

  Future<void> _expand() async {
    await showDialog<void>(
      context: context,
      builder: (_) => _ExpandedResponsibilitiesDialog(controller: widget.controller),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final border = Theme.of(context).dividerColor;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        const Expanded(
          child: Text('Responsibilities on the offer letter', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        ),
        Text(responsibilityCountLabel(c.text), style: const TextStyle(fontSize: 11.5, color: Colors.grey)),
      ]),
      const SizedBox(height: 6),
      Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        OutlinedButton.icon(
          onPressed: () => _insert(false),
          icon: const Icon(Icons.title_rounded, size: 15),
          label: const Text('+ Heading', style: TextStyle(fontSize: 12)),
          style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
        ),
        OutlinedButton.icon(
          onPressed: () => _insert(true),
          icon: const Icon(Icons.format_list_bulleted_rounded, size: 15),
          label: const Text('+ Point', style: TextStyle(fontSize: 12)),
          style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
        ),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          style: const ButtonStyle(visualDensity: VisualDensity.compact),
          segments: const [
            ButtonSegment(value: false, label: Text('Edit', style: TextStyle(fontSize: 12))),
            ButtonSegment(value: true, label: Text('Preview', style: TextStyle(fontSize: 12))),
          ],
          selected: {_preview},
          onSelectionChanged: (v) => setState(() => _preview = v.first),
        ),
        TextButton.icon(
          onPressed: _expand,
          icon: const Icon(Icons.open_in_full_rounded, size: 15),
          label: const Text('Expand', style: TextStyle(fontSize: 12)),
        ),
      ]),
      const SizedBox(height: 8),
      if (_preview)
        Container(
          constraints: const BoxConstraints(minHeight: 200, maxHeight: 380),
          decoration: BoxDecoration(border: Border.all(color: border), borderRadius: BorderRadius.circular(6)),
          child: SingleChildScrollView(child: OfferResponsibilitiesPreview(text: c.text)),
        )
      else
        _ResponsibilitiesField(controller: c, focusNode: _focus, minLines: 10, maxLines: 18),
      const SizedBox(height: 4),
      const Text(
        'A heading on its own line is numbered 1, 2, 3… · a line starting with "- " is a point under it · '
        'press Enter after a point for the next one, Enter on an empty point to finish.',
        style: TextStyle(fontSize: 11, color: Colors.grey),
      ),
      ?widget.footer,
    ]);
  }
}

class _ResponsibilitiesField extends StatelessWidget {
  const _ResponsibilitiesField({required this.controller, this.focusNode, required this.minLines, this.maxLines});
  final TextEditingController controller;
  final FocusNode? focusNode;
  final int minLines;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      minLines: minLines,
      maxLines: maxLines,
      keyboardType: TextInputType.multiline,
      inputFormatters: const [ResponsibilityBulletFormatter()],
      style: const TextStyle(fontSize: 13, height: 1.45),
      decoration: const InputDecoration(
        hintText: 'Campaign Management\n- Plan and run paid campaigns on Meta and Google Ads\n- Manage campaign budgets\n'
            'Content Creation\n- Create reels, posts and stories',
        alignLabelWithHint: true,
        border: OutlineInputBorder(),
        isDense: true,
      ),
    );
  }
}

/// Large editor: the box on the left, the letter preview on the right
/// (stacked on narrow screens). Edits the same controller.
class _ExpandedResponsibilitiesDialog extends StatefulWidget {
  const _ExpandedResponsibilitiesDialog({required this.controller});
  final TextEditingController controller;
  @override
  State<_ExpandedResponsibilitiesDialog> createState() => _ExpandedResponsibilitiesDialogState();
}

class _ExpandedResponsibilitiesDialogState extends State<_ExpandedResponsibilitiesDialog> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    _focus.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _insert(bool point) {
    insertResponsibilityLine(widget.controller, point: point);
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 900;
    final border = Theme.of(context).dividerColor;
    final editor = _ResponsibilitiesField(controller: widget.controller, focusNode: _focus, minLines: 24, maxLines: null);
    final preview = Container(
      decoration: BoxDecoration(border: Border.all(color: border), borderRadius: BorderRadius.circular(6)),
      child: SingleChildScrollView(child: OfferResponsibilitiesPreview(text: widget.controller.text)),
    );
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 1200, maxHeight: size.height * 0.92),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const Expanded(
                child: Text('Responsibilities on the offer letter', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              ),
              Text(responsibilityCountLabel(widget.controller.text), style: const TextStyle(fontSize: 12, color: Colors.grey)),
              const SizedBox(width: 8),
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
            ]),
            Wrap(spacing: 6, children: [
              OutlinedButton.icon(
                onPressed: () => _insert(false),
                icon: const Icon(Icons.title_rounded, size: 15),
                label: const Text('+ Heading'),
              ),
              OutlinedButton.icon(
                onPressed: () => _insert(true),
                icon: const Icon(Icons.format_list_bulleted_rounded, size: 15),
                label: const Text('+ Point'),
              ),
            ]),
            const SizedBox(height: 10),
            Expanded(
              child: wide
                  ? Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(child: SingleChildScrollView(child: editor)),
                      const SizedBox(width: 14),
                      Expanded(child: preview),
                    ])
                  : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(child: SingleChildScrollView(child: editor)),
                      const SizedBox(height: 10),
                      Expanded(child: preview),
                    ]),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
            ),
          ]),
        ),
      ),
    );
  }
}
