import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/portfolio_screen.dart' show ReviewsList;
import 'package:nizan_crm/features/portfolio/presentation/rejection_widgets.dart';
import 'package:nizan_crm/features/portfolio/presentation/review_form_sheet.dart';
import 'package:nizan_crm/features/portfolio/presentation/training_screen.dart' show openTrainingList;
import 'package:nizan_crm/features/portfolio/presentation/work_detail_sheet.dart' show dayLabel;
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';

typedef _QueueArtist = ({String id, String name, String role, WorkReviewEntry? head, WorkRejection? rejection, List<String> reviewedBy, bool gone});

/// The Artist Head's reviews (route /artist-head/reviews): the works of the last two weeks still waiting for the head's review of each
/// artist (oldest first) — with who still owes the raw files — and one artist's reviews of every kind. An artist's work can be rejected
/// for the portfolio (she is told why and sends it again); a work sent again comes first, whatever its day, until it is accepted.
class HeadReviewsScreen extends ConsumerWidget {
  const HeadReviewsScreen({super.key});

  Future<void> _reject(BuildContext context, WidgetRef ref, HeadQueueItem w, _QueueArtist a) async {
    final done = await showRejectWorkDialog(context, bookingId: w.bookingId, artistId: a.id, artistName: a.name, client: w.client);
    if (!done || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${a.name}\'s work is rejected — she is told why.')));
    refreshPortfolioScreens(ref);
  }

  Future<void> _accept(BuildContext context, WidgetRef ref, HeadQueueItem w, _QueueArtist a) async {
    try {
      await ref.read(portfolioServiceProvider).acceptWork(w.bookingId, a.id);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${a.name}\'s work is accepted — back in the portfolio.')));
      refreshPortfolioScreens(ref);
    } catch (e) {
      if (context.mounted) showErrorSnackBar(context, e);
    }
  }

  Future<void> _review(BuildContext context, WidgetRef ref, HeadQueueItem w, _QueueArtist a) async {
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
          Row(children: [
            const Expanded(child: Text('Artists\' work to review', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
            // the photos / videos kept out of the gallery as Rejected — to train the artists with
            OutlinedButton.icon(key: const Key('head_training'), onPressed: () => openTrainingList(context), icon: const Icon(Icons.school_outlined, size: 18), label: const Text('Training')),
          ]),
          Text('The last two weeks\' works, oldest first, until each artist on them has your review. Works sent again after a rejection come first.', style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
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
                            Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                              Text(w.client.isEmpty ? 'A work' : w.client, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                              if (w.resubmitted > 0)
                                Text('${w.resubmitted} sent again', key: Key('head_resubmitted_${w.bookingId}'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: crm.warning)),
                            ]),
                            Text([w.days.map(dayLabel).join(', '), if (w.services.isNotEmpty) w.services.first, if (w.place.isNotEmpty) w.place, '${w.posts} post${w.posts == 1 ? '' : 's'}'].join(' · '), style: TextStyle(fontSize: 12, color: crm.textSecondary)),
                            if (w.rawOwed.isNotEmpty)
                              Padding(padding: const EdgeInsets.only(top: 4), child: Text('Raw files still owed: ${w.rawOwed.map(dayLabel).join(', ')}', style: TextStyle(fontSize: 12, color: crm.warning, fontWeight: FontWeight.w700))),
                            const SizedBox(height: 6),
                            for (final a in w.artists)
                              _ArtistRow(
                                key: Key('head_artist_${w.bookingId}_${a.id}'),
                                bookingId: w.bookingId,
                                artist: a,
                                onOpen: () => _artist(context, a.id, a.name),
                                onReview: () => _review(context, ref, w, a),
                                onReject: () => _reject(context, ref, w, a),
                                onAccept: () => _accept(context, ref, w, a),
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

/// One artist on a work in the head's queue: her review (or that it waits), her rejection (why, and what she said when she sent it
/// again), and what the head can do — review, reject, accept. The buttons wrap under the name on a phone.
class _ArtistRow extends StatelessWidget {
  const _ArtistRow({super.key, required this.bookingId, required this.artist, required this.onOpen, required this.onReview, required this.onReject, required this.onAccept});
  final String bookingId;
  final _QueueArtist artist;
  final VoidCallback onOpen, onReview, onReject, onAccept;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final a = artist;
    final r = a.rejection;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          InkWell(onTap: onOpen, child: Text('${a.name} · ${a.role}', style: TextStyle(fontWeight: FontWeight.w700, color: crm.primary))),
          if (r != null && r.open) RejectionChip(key: Key('head_rejection_${bookingId}_${a.id}'), rejection: r, forHead: true),
        ]),
        Text(
          a.head != null
              ? 'Your review ${a.head!.overall}★${a.reviewedBy.isEmpty ? '' : ' · also reviewed by ${a.reviewedBy.join(', ')}'}'
              : a.reviewedBy.isNotEmpty
                  ? 'Reviewed by ${a.reviewedBy.join(', ')}'
                  : a.gone
                      ? 'Not on this booking now — accept it to close her rejection'
                      : 'Waiting for your review',
          key: Key('head_review_state_${bookingId}_${a.id}'),
          style: TextStyle(fontSize: 12.5, color: crm.textSecondary),
        ),
        if (r != null && r.open) ...[
          Text(r.reasons.map((x) => x.label).join(' · '), style: const TextStyle(fontSize: 12.5)),
          if (r.note.isNotEmpty) Text('"${r.note}"${r.byName.isEmpty ? '' : ' — ${r.byName}'}', style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: crm.textSecondary)),
          if (r.resubmitted && r.resubmitNote.isNotEmpty) Text('She says: "${r.resubmitNote}"', key: Key('head_resubmit_note_${bookingId}_${a.id}'), style: TextStyle(fontSize: 12.5, color: crm.textPrimary, fontWeight: FontWeight.w600)),
        ],
        Wrap(spacing: 4, children: [
          if (!a.gone) TextButton(key: Key('head_review_${bookingId}_${a.id}'), onPressed: onReview, child: Text(a.head == null ? 'Review' : 'Change review')),
          if (!a.gone && (r == null || !r.rejected))
            TextButton.icon(
              key: Key('head_reject_${bookingId}_${a.id}'),
              onPressed: onReject,
              style: TextButton.styleFrom(foregroundColor: crm.destructive),
              icon: const Icon(Icons.block_rounded, size: 16),
              label: Text(r != null && r.resubmitted ? 'Reject again' : 'Reject'),
            ),
          if (r != null && r.open)
            TextButton.icon(
              key: Key('head_accept_${bookingId}_${a.id}'),
              onPressed: onAccept,
              style: TextButton.styleFrom(foregroundColor: crm.success),
              icon: const Icon(Icons.check_circle_outline_rounded, size: 16),
              label: const Text('Accept'),
            ),
        ]),
      ]),
    );
  }
}
