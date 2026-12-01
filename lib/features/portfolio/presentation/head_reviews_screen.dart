import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/portfolio_screen.dart' show ReviewsList;
import 'package:nizan_crm/features/portfolio/presentation/review_form_sheet.dart';
import 'package:nizan_crm/features/portfolio/presentation/work_detail_sheet.dart' show dayLabel;
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';

/// The Artist Head's reviews (route /artist-head/reviews): the works of the last two weeks still waiting for the head's review of each
/// artist (oldest first) — with who still owes the raw files — and one artist's reviews of every kind.
class HeadReviewsScreen extends ConsumerWidget {
  const HeadReviewsScreen({super.key});

  Future<void> _review(BuildContext context, WidgetRef ref, HeadQueueItem w, ({String id, String name, String role, WorkReviewEntry? head}) a) async {
    final saved = await showReviewForm(
      context,
      title: 'Review ${a.name}',
      subtitle: '${w.client} · ${w.days.map(dayLabel).join(', ')}',
      note: '${a.name} sees this review and is told.',
      initial: a.head,
      onSave: (b) => ref.read(portfolioServiceProvider).saveHeadReview(w.bookingId, a.id, b),
    );
    if (saved) refreshPortfolioScreens(ref);
  }

  void _artist(BuildContext context, String id, String name) => showDialog<void>(
        context: context,
        builder: (c) => Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640, maxHeight: 760),
            child: Consumer(
              builder: (c, ref, _) => Column(children: [
                ListTile(title: Text(name, style: const TextStyle(fontWeight: FontWeight.w800)), trailing: IconButton(onPressed: () => Navigator.pop(c), icon: const Icon(Icons.close_rounded))),
                Expanded(
                  child: ref.watch(headArtistReviewsProvider(id)).when(
                        loading: () => const Center(child: CircularProgressIndicator()),
                        error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(headArtistReviewsProvider(id))),
                        data: (r) => ReviewsList(reviews: r),
                      ),
                ),
              ]),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final async = ref.watch(headQueueProvider);
    return Scaffold(
      key: const Key('head_reviews_screen'),
      backgroundColor: crm.background,
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(headQueueProvider),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920),
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), children: [
          const Text('Artists\' work to review', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          Text('The last two weeks\' works, oldest first, until each artist on them has your review.', style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
          const SizedBox(height: 12),
          ...async.when(
            loading: () => [const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))],
            error: (e, _) => [AppErrorView(error: e, onRetry: () => ref.invalidate(headQueueProvider))],
            data: (items) => items.isEmpty
                ? [Padding(padding: const EdgeInsets.all(32), child: Text('Every work is reviewed. 🎉', key: const Key('head_queue_empty'), textAlign: TextAlign.center, style: TextStyle(color: crm.textSecondary)))]
                : [
                    for (final w in items)
                      Card(
                        key: Key('head_work_${w.bookingId}'),
                        elevation: 0,
                        margin: const EdgeInsets.only(bottom: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: crm.border)),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(w.client.isEmpty ? 'A work' : w.client, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                            Text([w.days.map(dayLabel).join(', '), if (w.services.isNotEmpty) w.services.first, if (w.place.isNotEmpty) w.place, '${w.posts} post${w.posts == 1 ? '' : 's'}'].join(' · '), style: TextStyle(fontSize: 12, color: crm.textSecondary)),
                            if (w.rawOwed.isNotEmpty)
                              Padding(padding: const EdgeInsets.only(top: 4), child: Text('Raw files still owed: ${w.rawOwed.map(dayLabel).join(', ')}', style: TextStyle(fontSize: 12, color: crm.warning, fontWeight: FontWeight.w700))),
                            const SizedBox(height: 6),
                            for (final a in w.artists)
                              ListTile(
                                key: Key('head_artist_${w.bookingId}_${a.id}'),
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                title: InkWell(onTap: () => _artist(context, a.id, a.name), child: Text('${a.name} · ${a.role}', style: TextStyle(fontWeight: FontWeight.w700, color: crm.primary))),
                                subtitle: Text(a.head == null ? 'Waiting for your review' : 'Your review ${a.head!.overall}★'),
                                trailing: TextButton(onPressed: () => _review(context, ref, w, a), child: Text(a.head == null ? 'Review' : 'Change')),
                              ),
                          ]),
                        ),
                      ),
                  ],
          ),
        ]),
          ),
        ),
      ),
    );
  }
}
