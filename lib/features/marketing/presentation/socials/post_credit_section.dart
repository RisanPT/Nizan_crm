import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/marketing/presentation/kit/mkt_kit.dart';
import 'package:nizan_crm/features/marketing/presentation/portfolio/link_pickers.dart';
import 'package:nizan_crm/features/marketing/services/post_credit_service.dart';

/// The post editor's "Whose work this is": the work (booking) the post shows and the artists it is credited to — what puts it in
/// their portfolios. By itself the server credits a post from its work (its asset's or shoot's booking), else from the @handles in its
/// caption; whatever Marketing picks here wins and the automatic credit leaves it alone, until "Back to automatic".
///
/// [onChanged] gets what to add to the post's save body: {} (nothing changed), {'credit': 'auto'}, or 'bookingId' / 'artistIds'.
class PostCreditSection extends ConsumerStatefulWidget {
  const PostCreditSection({super.key, required this.postId, required this.caption, required this.onChanged});
  final String? postId;
  final TextEditingController caption;
  final ValueChanged<Map<String, dynamic>> onChanged;

  @override
  ConsumerState<PostCreditSection> createState() => _PostCreditSectionState();
}

class _PostCreditSectionState extends ConsumerState<PostCreditSection> {
  bool _loaded = false;
  bool _workTouched = false, _artistsTouched = false, _auto = false;
  String? _workId;
  String? _workLabel;
  List<CreditArtist> _artists = const [];
  String _source = '';

  void _take(PostCredit c) {
    if (_loaded) return;
    _loaded = true;
    _source = c.creditSource;
    _workId = c.work?.id;
    _workLabel = c.work?.label;
    _artists = c.artists;
  }

  void _emit() {
    widget.onChanged(_auto
        ? {'credit': 'auto'}
        : {
            if (_workTouched) 'bookingId': _workId,
            if (_artistsTouched) 'artistIds': [for (final a in _artists) a.id],
          });
  }

  Future<void> _pickWork() async {
    final r = await pickBooking(context, selectedId: _workId);
    if (r == null || !mounted) return;
    setState(() {
      _auto = false;
      _workTouched = true;
      _workId = r.value?.id;
      _workLabel = r.value == null ? null : ['#${r.value!.bookingNumber}', r.value!.customerName].where((x) => x.length > 1).join(' · ');
      if (r.value == null) {
        _keepShownArtists();
      } else if (!_artistsTouched) {
        _artists = const []; // a new work brings its own artists (unless the artists are picked too)
      }
    });
    _emit();
  }

  /// No work any more: the artists shown stay credited — as Marketing's own pick — rather than the post silently crediting nobody.
  void _keepShownArtists() {
    if (!_artistsTouched && _artists.isNotEmpty) _artistsTouched = true;
  }

  Future<void> _pickArtists() async {
    final picked = await showDialog<List<CreditArtist>>(context: context, builder: (_) => _ArtistPicker(selected: _artists));
    if (picked == null || !mounted) return;
    setState(() {
      _auto = false;
      _artistsTouched = true;
      _artists = picked;
    });
    _emit();
  }

  void _remove(CreditArtist a) {
    setState(() {
      _auto = false;
      _artistsTouched = true;
      _artists = [for (final x in _artists) if (x.id != a.id) x];
    });
    _emit();
  }

  void _backToAuto() {
    setState(() {
      _auto = true;
      _workTouched = false;
      _artistsTouched = false;
    });
    _emit();
  }

  String get _status {
    if (_auto) return 'Back to automatic: when you save, it is credited from its work, else from the @handles in the caption.';
    if (_workTouched || _artistsTouched) {
      if (_workId == null && _artists.isEmpty && (_workTouched || _artistsTouched)) {
        return 'Your choice: no work and nobody credited — it shows in no artist\'s portfolio. Credit artists, or go back to automatic.';
      }
      if (_workTouched && !_artistsTouched) return 'Your choice: the artists on this work are credited, and the automatic credit leaves it alone.';
      return 'Your choice: saved as Marketing\'s credit — the automatic credit leaves it alone.';
    }
    if (widget.postId == null) return 'Credited by itself once saved: from its asset\'s work, else from the @handles in the caption.';
    return creditSourceLabel(_source);
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.postId;
    if (id != null && !_loaded) {
      final async = ref.watch(postCreditProvider(id));
      if (async.hasValue) _take(async.requireValue);
      if (async.hasError) {
        return Padding(padding: const EdgeInsets.only(top: 4), child: AppErrorView(error: async.error!, onRetry: () => ref.invalidate(postCreditProvider(id))));
      }
      if (!async.hasValue) return const Padding(padding: EdgeInsets.all(12), child: LinearProgressIndicator(minHeight: 2));
    }
    final manual = (_source == 'manual' || _workTouched || _artistsTouched) && !_auto;
    return Column(
      key: const Key('post_credit'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Whose work this is', style: mktText(13, weight: FontWeight.w800)),
        Text('A published post shows in the portfolio of each artist credited.', style: mktText(11.5, color: Mkt.inkSoft)),
        const SizedBox(height: 6),
        Row(children: [
          Icon(manual ? Icons.edit_note_rounded : Icons.auto_awesome_rounded, size: 16, color: Mkt.primary),
          const SizedBox(width: 6),
          Expanded(child: Text(_status, key: const Key('post_credit_status'), style: mktText(11.5, color: Mkt.primary, weight: FontWeight.w700, height: 1.3))),
        ]),
        const SizedBox(height: 8),
        LinkField(
          key: const Key('post_credit_work'),
          label: 'Work (booking)',
          icon: Icons.event_note_outlined,
          hint: 'No work',
          value: _auto ? null : (_workId == null ? null : (_workLabel?.isNotEmpty == true ? _workLabel : 'The linked work')),
          onTap: _pickWork,
          onClear: () {
            setState(() {
              _auto = false;
              _workTouched = true;
              _workId = null;
              _workLabel = null;
              _keepShownArtists();
            });
            _emit();
          },
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          if (!_auto)
            for (final a in _artists)
              InputChip(
                key: Key('post_credit_artist_${a.id}'),
                label: Text(a.name, style: mktText(12, weight: FontWeight.w700)),
                avatar: const Icon(Icons.brush_outlined, size: 15),
                onDeleted: () => _remove(a),
                visualDensity: VisualDensity.compact,
              ),
          if (!_auto && _artists.isEmpty && _workTouched && !_artistsTouched && _workId != null)
            Text('The work\'s artists', style: mktText(12, color: Mkt.inkSoft)),
          ActionChip(
            key: const Key('post_credit_add_artist'),
            avatar: const Icon(Icons.person_add_alt_1_rounded, size: 16),
            label: Text(_artists.isEmpty ? 'Credit artists' : 'Change artists', style: mktText(12, weight: FontWeight.w700)),
            onPressed: _pickArtists,
            visualDensity: VisualDensity.compact,
          ),
          if (manual && id != null)
            TextButton(key: const Key('post_credit_auto'), onPressed: _backToAuto, child: const Text('Back to automatic')),
        ]),
        ListenableBuilder(
          listenable: widget.caption,
          builder: (context, _) {
            final tags = handlesInCaption(widget.caption.text);
            if (tags.isEmpty) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('The caption tags ${tags.map((h) => '@$h').join(', ')} — artists with these handles are credited when there is no work.',
                  key: const Key('post_credit_tags'), style: mktText(11, color: Mkt.inkSoft)),
            );
          },
        ),
      ],
    );
  }
}

/// Pick the artists (several) a post is credited to. → the picked list, or null when closed.
class _ArtistPicker extends ConsumerStatefulWidget {
  const _ArtistPicker({required this.selected});
  final List<CreditArtist> selected;
  @override
  ConsumerState<_ArtistPicker> createState() => _ArtistPickerState();
}

class _ArtistPickerState extends ConsumerState<_ArtistPicker> {
  String _q = '';
  late final Map<String, CreditArtist> _picked = {for (final a in widget.selected) a.id: a};

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(creditArtistsProvider(_q.trim()));
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460, maxHeight: 600),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Credit artists', style: mktText(17, weight: FontWeight.w800)),
            const SizedBox(height: 10),
            TextField(
              key: const Key('pick_artist_search'),
              autofocus: true,
              onChanged: (v) => setState(() => _q = v),
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search_rounded, size: 18), hintText: 'Name or @handle…', isDense: true, border: OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: async.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(creditArtistsProvider(_q.trim()))),
                data: (list) => list.isEmpty
                    ? MktEmpty(_q.trim().isEmpty ? 'No artists yet.' : 'No artist matches.', icon: Icons.brush_outlined)
                    : ListView(children: [
                        for (final a in list)
                          CheckboxListTile(
                            key: Key('pick_artist_${a.id}'),
                            dense: true,
                            value: _picked.containsKey(a.id),
                            title: Text(a.name, style: mktText(13, weight: FontWeight.w700)),
                            subtitle: Text(a.subtitle, style: mktText(11, color: Mkt.inkSoft)),
                            onChanged: (v) => setState(() => v == true ? _picked[a.id] = a : _picked.remove(a.id)),
                          ),
                      ]),
              ),
            ),
            const Divider(height: 14),
            Row(children: [
              Text('${_picked.length} picked', style: mktText(12, color: Mkt.inkSoft)),
              const Spacer(),
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
              const SizedBox(width: 6),
              FilledButton(key: const Key('pick_artist_done'), style: FilledButton.styleFrom(backgroundColor: Mkt.maroon), onPressed: () => Navigator.pop(context, _picked.values.toList()), child: const Text('Done')),
            ]),
          ]),
        ),
      ),
    );
  }
}
