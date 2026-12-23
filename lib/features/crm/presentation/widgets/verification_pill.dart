import 'package:flutter/material.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';

/// The client verification's stages, in the order the filter shows them.
const kVerificationStages = [
  ('pending', 'Verification pending'),
  ('review', 'To approve'),
  ('not_sent', 'Not sent'),
  ('verified', 'Verified'),
  ('later', 'Not due yet'),
];

String verificationLabel(String status) => kVerificationStages.where((s) => s.$1 == status).firstOrNull?.$2 ?? status;

class VerificationPill extends StatelessWidget {
  const VerificationPill(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final (color, icon) = switch (status) {
      'pending' => (crm.warning, Icons.hourglass_bottom_rounded),
      'review' => (crm.primary, Icons.fact_check_outlined),
      'not_sent' => (crm.destructive, Icons.mark_chat_unread_outlined),
      'verified' => (crm.success, Icons.verified_outlined),
      _ => (crm.textSecondary, Icons.schedule_rounded),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 5),
        Text(verificationLabel(status), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: color)),
      ]),
    );
  }
}
