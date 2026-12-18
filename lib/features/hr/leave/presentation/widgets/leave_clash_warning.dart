import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/bookings/data/bride_calendar.dart';
import 'package:nizan_crm/features/bookings/presentation/widgets/calendar_marks.dart';

// Before a leave is approved (the CRM report's "Other points" 3): the works, trials and shoots the person already has on those days —
// backend GET /api/calendar-marks/leave-clashes/:id. Shown in the approve dialog; approving is still allowed.

final leaveClashesProvider = FutureProvider.autoDispose.family<LeaveClashes, String>(
  (ref, leaveId) => ref.watch(brideCalendarServiceProvider).leaveClashes(leaveId),
);

class LeaveClashWarning extends ConsumerWidget {
  const LeaveClashWarning({super.key, required this.leaveId});

  final String leaveId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    return ref
        .watch(leaveClashesProvider(leaveId))
        .when(
          loading: () => const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator()),
          error: (e, _) => Text(
            'Could not check the leave days for works, trials and shoots.',
            style: TextStyle(fontSize: 12, color: crm.textSecondary),
          ),
          data: (c) {
            if (c.isEmpty) {
              return Row(
                children: [
                  Icon(Icons.check_circle_outline, size: 16, color: crm.success),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text('No work, trial or shoot on these days.', style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
                  ),
                ],
              );
            }
            return Container(
              key: const Key('leave_clash_warning'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: crm.warning.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: crm.warning.withValues(alpha: 0.5)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.warning_amber_rounded, size: 18, color: crm.warning),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${c.name.isEmpty ? 'This person' : c.name} already has ${c.items.length} on these days — reassign before or after approving.',
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: crm.textPrimary),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  for (final i in c.items)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        '${shortDay(i.day)} · ${i.kind == 'work'
                            ? 'Work'
                            : i.kind == 'trial'
                            ? 'Trial'
                            : 'Shoot'} · ${i.title}${i.sub.isEmpty ? '' : ' (${i.sub})'}',
                        style: TextStyle(fontSize: 12, color: crm.textPrimary),
                      ),
                    ),
                ],
              ),
            );
          },
        );
  }
}
