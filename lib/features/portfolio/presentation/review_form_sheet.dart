import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';

/// The one review form — an artist's review of a colleague's post (peer), or the Artist Head's review of an artist (head): a row
/// of stars per area (Overall needed) and two notes. [onSave] gets { ratings, wentWell, improve } and throws to refuse (the error is
/// shown in the form). → true when saved.
Future<bool> showReviewForm(
  BuildContext context, {
  required String title,
  String subtitle = '',
  String? note,
  WorkReviewEntry? initial,
  required Future<void> Function(Map<String, dynamic> body) onSave,
}) async {
  final form = _ReviewForm(title: title, subtitle: subtitle, note: note, initial: initial, onSave: onSave);
  final saved = MediaQuery.sizeOf(context).width >= 700
      ? await showDialog<bool>(context: context, builder: (_) => Dialog(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: form)))
      : await showModalBottomSheet<bool>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          showDragHandle: true,
          builder: (c) => Padding(padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom), child: form),
        );
  return saved == true;
}

class _ReviewForm extends StatefulWidget {
  const _ReviewForm({required this.title, required this.subtitle, this.note, this.initial, required this.onSave});
  final String title, subtitle;
  final String? note;
  final WorkReviewEntry? initial;
  final Future<void> Function(Map<String, dynamic> body) onSave;

  @override
  State<_ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends State<_ReviewForm> {
  late final Map<String, int> _stars = {...?widget.initial?.ratings};
  late final _well = TextEditingController(text: widget.initial?.wentWell ?? '');
  late final _better = TextEditingController(text: widget.initial?.improve ?? '');
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _well.dispose();
    _better.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if ((_stars['overall'] ?? 0) == 0) {
      setState(() => _error = 'Give the work an overall rating.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave({
        'ratings': {for (final e in _stars.entries) if (e.value > 0) e.key: e.value},
        'wentWell': _well.text.trim(),
        'improve': _better.text.trim(),
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() { _saving = false; _error = friendlyErrorMessage(e); });
    }
  }

  Widget _row(String key, String label) {
    final v = _stars[key] ?? 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(children: [
        Expanded(child: Text(label, style: TextStyle(fontSize: 13, fontWeight: key == 'overall' ? FontWeight.w800 : FontWeight.w600))),
        for (var i = 1; i <= 5; i++)
          IconButton(
            key: Key('review_${key}_$i'),
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            tooltip: '$i star${i == 1 ? '' : 's'}',
            onPressed: () => setState(() => _stars[key] = v == i && key != 'overall' ? 0 : i),
            icon: Icon(i <= v ? Icons.star_rounded : Icons.star_outline_rounded, color: i <= v ? Colors.amber.shade700 : Colors.grey, size: 24),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return SingleChildScrollView(
      key: const Key('review_form'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(widget.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        if (widget.subtitle.isNotEmpty) Text(widget.subtitle, style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
        if (widget.note != null)
          Padding(padding: const EdgeInsets.only(top: 6), child: Text(widget.note!, style: TextStyle(fontSize: 12, color: crm.primary, fontWeight: FontWeight.w600))),
        const SizedBox(height: 10),
        for (final (key, label) in kRatingAreas) _row(key, label),
        const SizedBox(height: 8),
        TextField(key: const Key('review_well'), controller: _well, minLines: 2, maxLines: 4, maxLength: 1000, decoration: const InputDecoration(labelText: 'What went well', border: OutlineInputBorder(), isDense: true)),
        const SizedBox(height: 4),
        TextField(key: const Key('review_better'), controller: _better, minLines: 2, maxLines: 4, maxLength: 1000, decoration: const InputDecoration(labelText: 'What to do better', border: OutlineInputBorder(), isDense: true)),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(_error!, key: const Key('review_error'), style: TextStyle(color: crm.destructive, fontWeight: FontWeight.w600, fontSize: 12.5))),
        const SizedBox(height: 10),
        Row(children: [
          const Spacer(),
          TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
          const SizedBox(width: 8),
          FilledButton(
            key: const Key('review_save'),
            onPressed: _saving ? null : _save,
            child: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Save review'),
          ),
        ]),
      ]),
    );
  }
}

/// Stars as text: "★★★★☆".
String starsText(num value) {
  final n = value.round().clamp(0, 5);
  return '${'★' * n}${'☆' * (5 - n)}';
}

/// A saved review, read-only: who, the stars, the areas and the notes.
class ReviewCard extends StatelessWidget {
  const ReviewCard({super.key, required this.title, required this.review, this.trailing});
  final String title;
  final WorkReviewEntry review;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final areas = [for (final (k, label) in kRatingAreas) if (k != 'overall' && (review.ratings[k] ?? 0) > 0) '$label ${review.ratings[k]}★'];
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: crm.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
          Text(starsText(review.overall), style: TextStyle(color: Colors.amber.shade800, fontSize: 15)),
          ?trailing,
        ]),
        if (review.byName.isNotEmpty || review.workClient.isNotEmpty)
          Text([if (review.workClient.isNotEmpty) review.workClient, if (review.workDay.isNotEmpty) _day(review.workDay), if (review.byName.isNotEmpty) 'by ${review.byName}'].join(' · '), style: TextStyle(fontSize: 11.5, color: crm.textSecondary)),
        if (areas.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(areas.join(' · '), style: TextStyle(fontSize: 12, color: crm.textSecondary))),
        if (review.wentWell.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Went well: ${review.wentWell}', style: const TextStyle(fontSize: 12.5))),
        if (review.improve.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text('Do better: ${review.improve}', style: const TextStyle(fontSize: 12.5))),
      ]),
    );
  }
}

String _day(String day) {
  final d = DateTime.tryParse(day);
  return d == null ? day : DateFormat('EEE d MMM').format(d);
}
