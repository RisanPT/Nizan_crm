import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/marketing/presentation/kit/mkt_kit.dart';
import '../../services/marketing_eod_service.dart';
import 'daily_eod_view.dart';

/// The Competitor Tracker's "Daily watch history": every submitted Competitor watch on one competitor, newest first.
Future<void> showCompetitorWatchHistory(BuildContext context, {required String competitorId, required String name}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 760),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 8, 6),
              child: Row(
                children: [
                  const Icon(Icons.travel_explore_outlined, size: 19, color: Mkt.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Daily watches · $name',
                      style: mktText(15, weight: FontWeight.w800),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(tooltip: 'Close', icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(child: _WatchList(competitorId: competitorId)),
          ],
        ),
      ),
    ),
  );
}

class _WatchList extends ConsumerWidget {
  const _WatchList({required this.competitorId});
  final String competitorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(competitorWatchesProvider(competitorId));
    return async.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(40),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Padding(
        padding: const EdgeInsets.all(16),
        child: AppErrorView(
          error: e,
          title: "Couldn't load the watches",
          onRetry: () => ref.invalidate(competitorWatchesProvider(competitorId)),
        ),
      ),
      data: (list) => list.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(16),
              child: MktEmpty(
                'No daily watches yet. The social media team adds them from the Daily EOD.',
                icon: Icons.travel_explore_outlined,
                height: 140,
              ),
            )
          : ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
              itemCount: list.length,
              separatorBuilder: (_, _) => const Divider(height: 28),
              itemBuilder: (_, i) => CompetitorWatchView(watch: list[i], showAuthor: true),
            ),
    );
  }
}
