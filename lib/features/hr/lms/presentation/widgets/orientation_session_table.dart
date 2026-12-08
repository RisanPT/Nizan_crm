import 'package:flutter/material.dart';

import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/hr/lms/data/lms_models.dart';

/// A day's sessions as Time · Activity · Facilitator rows (2026-12-02),
/// like the departments' orientation PDFs. Narrow screens stack each row.
class OrientationSessionTable extends StatelessWidget {
  const OrientationSessionTable({super.key, required this.sessions});
  final List<OrientationSession> sessions;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final head = TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: crm.textSecondary);
    final body = TextStyle(fontSize: 12.5, color: crm.textPrimary, height: 1.3);
    final sub = TextStyle(fontSize: 11.5, color: crm.textSecondary);

    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= 520;
      return Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: crm.border),
        ),
        child: Column(
          children: [
            if (wide)
              Container(
                color: crm.primary.withValues(alpha: 0.06),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                child: Row(children: [
                  SizedBox(width: 110, child: Text('TIME', style: head)),
                  Expanded(flex: 3, child: Text('ACTIVITY / SESSION', style: head)),
                  Expanded(flex: 2, child: Text('FACILITATOR', style: head)),
                ]),
              ),
            for (final (i, s) in sessions.indexed)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: i.isOdd ? crm.background : null,
                  border: i == 0 && !wide ? null : Border(top: BorderSide(color: crm.border.withValues(alpha: 0.6))),
                ),
                child: wide
                    ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        SizedBox(width: 110, child: Text(s.time, style: sub)),
                        Expanded(flex: 3, child: Text(s.activity, style: body)),
                        Expanded(flex: 2, child: Text(s.facilitator, style: sub)),
                      ])
                    : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if (s.time.isNotEmpty) Text(s.time, style: sub),
                        Text(s.activity, style: body),
                        if (s.facilitator.isNotEmpty) Text(s.facilitator, style: sub),
                      ]),
              ),
          ],
        ),
      );
    });
  }
}
