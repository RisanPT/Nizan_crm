import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

// The 5-Pillar evaluation's hint (backend GET /api/performance/emergency-hint): her emergency leaves that month — how many, the days,
// the loss of pay HR settled, the works they hit and how those went. A fact to weigh under Commitment / Responsibility; it scores
// nothing by itself.

int _i(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
double _d(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
String _n(double v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

class EmergencyHint {
  const EmergencyHint({this.leaves = 0, this.days = 0, this.lopDays = 0, this.payPending = 0, this.works = 0, this.covered = 0, this.handled = 0, this.missed = 0, this.open = 0});
  final int leaves, payPending, works, covered, handled, missed, open;
  final double days, lopDays;
  factory EmergencyHint.fromJson(Map<String, dynamic> j) => EmergencyHint(
        leaves: _i(j['leaves']),
        days: _d(j['days']),
        lopDays: _d(j['lopDays']),
        payPending: _i(j['payPending']),
        works: _i(j['works']),
        covered: _i(j['covered']),
        handled: _i(j['handled']),
        missed: _i(j['missed']),
        open: _i(j['open']),
      );

  /// "1 emergency leave, 3 days (1 day loss of pay) · 2 works hit: 1 covered, 1 missed".
  String get text {
    final pay = payPending > 0 ? 'pay to review' : lopDays > 0 ? '${_n(lopDays)} ${lopDays == 1 ? 'day' : 'days'} loss of pay' : 'paid';
    final head = '$leaves emergency ${leaves == 1 ? 'leave' : 'leaves'}, ${_n(days)} ${days == 1 ? 'day' : 'days'} ($pay)';
    if (works == 0) return '$head · no works hit';
    final how = [if (covered > 0) '$covered covered', if (handled > 0) '$handled handled', if (missed > 0) '$missed missed', if (open > 0) '$open open'].join(', ');
    return '$head · $works ${works == 1 ? 'work' : 'works'} hit: $how';
  }
}

typedef EmergencyHintKey = ({String employeeId, int year, int month});

final emergencyHintProvider = FutureProvider.autoDispose.family<EmergencyHint, EmergencyHintKey>((ref, k) async {
  try {
    final res = await ref.watch(dioProvider).get('/performance/emergency-hint', queryParameters: {'employeeId': k.employeeId, 'month': k.month, 'year': k.year});
    return EmergencyHint.fromJson(res.data is Map ? (res.data as Map).cast<String, dynamic>() : const {});
  } catch (e) {
    throw AppException(e, action: 'load her emergency leave');
  }
}, retry: (_, _) => null);

/// Shown in the evaluate dialog when she had emergency leave that month (nothing otherwise, or when it can't be read).
class EmergencyLeaveHint extends ConsumerWidget {
  const EmergencyLeaveHint({super.key, required this.employeeId, required this.year, required this.month});
  final String employeeId;
  final int year, month;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (employeeId.isEmpty) return const SizedBox.shrink();
    final h = ref.watch(emergencyHintProvider((employeeId: employeeId, year: year, month: month))).value;
    if (h == null || h.leaves == 0) return const SizedBox.shrink();
    final crm = context.crmColors;
    final color = h.missed > 0 ? crm.destructive : crm.warning;
    return Container(
      key: const Key('eval_emergency_hint'),
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10), border: Border.all(color: color.withValues(alpha: 0.3))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.person_off_outlined, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Emergency leave in ${DateFormat('MMMM yyyy').format(DateTime(year, month))}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: crm.textPrimary)),
            Text(h.text, style: TextStyle(fontSize: 12.5, color: crm.textPrimary)),
            Text('Weigh it under Commitment and Responsibility.', style: TextStyle(fontSize: 11.5, color: crm.textSecondary)),
          ]),
        ),
      ]),
    );
  }
}
