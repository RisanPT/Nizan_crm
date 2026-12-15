import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/portfolio/data/video_scorecard.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

// The 5-Pillar evaluation's hint (backend GET /api/performance/portfolio-hint): her videos to the Creative Director for that month's
// works — approved the first time, versions, days to hand in (the user, 2026-12-10). A fact to weigh under Responsibility and
// Commitment; it scores nothing by itself. Shown only when she sent any.

typedef PortfolioHintKey = ({String employeeId, int year, int month});

final portfolioHintProvider = FutureProvider.autoDispose.family<VideoScore, PortfolioHintKey>((ref, k) async {
  try {
    final res = await ref
        .watch(dioProvider)
        .get('/performance/portfolio-hint', queryParameters: {'employeeId': k.employeeId, 'month': k.month, 'year': k.year});
    return VideoScore.fromJson(res.data is Map ? (res.data as Map).cast<String, dynamic>() : const {});
  } catch (e) {
    throw AppException(e, action: 'load her videos to the Creative Director');
  }
}, retry: (_, _) => null);

/// In the evaluate dialog when she sent the Creative Director videos for that month's works (nothing otherwise, or when it can't be read).
class PortfolioScoreHint extends ConsumerWidget {
  const PortfolioScoreHint({super.key, required this.employeeId, required this.year, required this.month});
  final String employeeId;
  final int year, month;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (employeeId.isEmpty) return const SizedBox.shrink();
    final v = ref.watch(portfolioHintProvider((employeeId: employeeId, year: year, month: month))).value;
    if (v == null || v.isEmpty) return const SizedBox.shrink();
    final crm = context.crmColors;
    final color = switch (v.band) {
      'low' => crm.destructive,
      'fair' => crm.warning,
      'good' => crm.success,
      _ => crm.textSecondary,
    };
    return Container(
      key: const Key('eval_portfolio_hint'),
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.video_library_outlined, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Videos to the Creative Director — ${DateFormat('MMMM yyyy').format(DateTime(year, month))} works',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: crm.textPrimary),
                ),
                Text(
                  [
                    v.countsText,
                    v.firstTimeText,
                    if (v.versionsText.isNotEmpty) v.versionsText,
                    if (v.handInText.isNotEmpty) v.handInText,
                  ].join(' · '),
                  key: const Key('eval_portfolio_hint_text'),
                  style: TextStyle(fontSize: 12.5, color: crm.textPrimary),
                ),
                Text('Weigh it under Responsibility and Commitment.', style: TextStyle(fontSize: 11.5, color: crm.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
