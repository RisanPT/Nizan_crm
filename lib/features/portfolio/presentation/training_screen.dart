import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/artist_gallery_screen.dart' show showGalleryWork;
import 'package:nizan_crm/features/portfolio/presentation/feed_tile.dart';
import 'package:nizan_crm/features/portfolio/presentation/item_rejection_widgets.dart';
import 'package:nizan_crm/features/portfolio/presentation/reel_style.dart';
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';

// TRAINING — every photo / video kept out of the gallery as Rejected (backend GET /artist-portfolio/training), newest first, each with
// whose work, the bride, why and who said so. For the Artist Head, the Creative Director and management: what not to do, and why. The
// artist sees her own in her portfolio. Opened from the Artist Gallery and from the head's reviews.

/// Opens the Training list over the current screen.
Future<void> openTrainingList(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const TrainingScreen()));

class TrainingScreen extends ConsumerStatefulWidget {
  const TrainingScreen({super.key});
  @override
  ConsumerState<TrainingScreen> createState() => _TrainingScreenState();
}

class _TrainingScreenState extends ConsumerState<TrainingScreen> {
  TrainingQuery _q = const TrainingQuery();
  int _pages = 1;

  void _set(TrainingQuery q) => setState(() {
    _q = q;
    _pages = 1;
  });

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final access = ref.watch(effectiveAccessProvider);
    final pages = [for (var i = 1; i <= _pages; i++) ref.watch(trainingProvider(_q.copyWith(page: i)))];
    final first = pages.first;
    final items = [for (final p in pages) ...?p.value?.items];
    final last = pages.last.value;
    final artists = ref.watch(portfolioArtistsProvider).value ?? const <PortfolioArtist>[];
    final width = MediaQuery.sizeOf(context).width;
    final phone = width < 600;
    final tileWidth = phone ? (width - 24 - 8) / 2 : 180.0;

    return Scaffold(
      key: const Key('training_screen'),
      backgroundColor: Reel.ground,
      appBar: AppBar(title: const Text('Training — rejected work')),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(trainingProvider),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 935),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Photos and videos kept out of the gallery as Rejected — each with why and who said so. Use them to train the artists; each artist sees her own in her portfolio.',
                      style: TextStyle(fontSize: 12.5, color: crm.textSecondary),
                    ),
                    const SizedBox(height: 10),
                    // why — with how many carry each reason
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        ChoiceChip(
                          key: const Key('training_reason_all'),
                          label: const Text('All reasons'),
                          selected: _q.reason.isEmpty,
                          onSelected: (_) => _set(_q.copyWith(reason: '', page: 1)),
                        ),
                        for (final r in first.value?.reasons ?? const <({String key, String label, int count})>[])
                          ChoiceChip(
                            key: Key('training_reason_${r.key}'),
                            label: Text('${r.label} (${r.count})'),
                            selected: _q.reason == r.key,
                            onSelected: (_) => _set(_q.copyWith(reason: _q.reason == r.key ? '' : r.key, page: 1)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SegmentedButton<String>(
                          key: const Key('training_type'),
                          segments: const [
                            ButtonSegment(value: '', label: Text('All')),
                            ButtonSegment(value: 'image', label: Text('Photos')),
                            ButtonSegment(value: 'video', label: Text('Videos')),
                          ],
                          selected: {_q.type},
                          showSelectedIcon: false,
                          onSelectionChanged: (s) => _set(_q.copyWith(type: s.first, page: 1)),
                        ),
                        DropdownButton<String>(
                          key: const Key('training_artist'),
                          value: _q.artist,
                          underline: const SizedBox.shrink(),
                          items: [
                            const DropdownMenuItem(value: '', child: Text('Every artist')),
                            for (final a in artists) DropdownMenuItem(value: a.id, child: Text(a.name)),
                          ],
                          onChanged: (v) => _set(_q.copyWith(artist: v ?? '', page: 1)),
                        ),
                        if (first.value != null)
                          Text(
                            '${first.value!.total} rejected',
                            key: const Key('training_total'),
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: crm.textSecondary),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (first.isLoading && items.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (first.hasError && items.isEmpty)
                      AppErrorView(error: first.error!, onRetry: () => ref.invalidate(trainingProvider))
                    else if (items.isEmpty)
                      Padding(
                        key: const Key('training_empty'),
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Nothing rejected${_q.reason.isEmpty && _q.type.isEmpty && _q.artist.isEmpty ? ' yet' : ' with these filters'}.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: crm.textSecondary),
                        ),
                      )
                    else ...[
                      Wrap(
                        spacing: 8,
                        runSpacing: 12,
                        children: [
                          for (final p in items)
                            SizedBox(
                              key: Key('training_item_${p.id}'),
                              width: tileWidth,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  FeedTile(
                                    picture: p.picture,
                                    video: p.isVideo,
                                    byline: p.client,
                                    caption: p.artists.map((a) => a.name).join(', '),
                                    badge: 'Rejected',
                                    badgeColor: Reel.red,
                                    previewId: p.previewId,
                                    onTap: () => showGalleryWork(context, post: p, canManage: access.canManageArtistGallery),
                                  ),
                                  if (p.rejection != null) ...[
                                    const SizedBox(height: 4),
                                    ItemRejectionNote(rejection: p.rejection!, compact: true),
                                    if (p.rejection!.byName.isNotEmpty)
                                      Text('by ${p.rejection!.byName}', style: TextStyle(fontSize: 11, color: crm.textSecondary)),
                                  ],
                                ],
                              ),
                            ),
                        ],
                      ),
                      if (last?.hasMore ?? false)
                        Padding(
                          padding: const EdgeInsets.only(top: 14),
                          child: Center(
                            child: OutlinedButton(key: const Key('training_more'), onPressed: () => setState(() => _pages++), child: const Text('Show more')),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
