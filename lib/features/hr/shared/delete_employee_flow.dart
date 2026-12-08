import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/models/employee.dart';
import 'package:nizan_crm/services/employee_service.dart';

/// Delete a staff member (Staff Directory, Fleet → Drivers). 2026-12-02.
///
/// Asks the server first what deleting would do. Active staff with a login,
/// reports or a department are refused with the reason. For a leaver
/// (Inactive / offboarded) the confirm dialog lists what changes: their
/// switched-off login is removed, reports move up, departments lose their head.
/// → true when the record was deleted.
Future<bool> confirmAndDeleteEmployee(
  BuildContext context,
  WidgetRef ref,
  Employee employee, {
  String noun = 'Staff',
}) async {
  final service = ref.read(employeeServiceProvider);
  final Map<String, dynamic> plan;
  try {
    plan = await service.previewDeleteEmployee(employee.id);
  } catch (e) {
    if (context.mounted) showErrorSnackBar(context, e);
    return false;
  }
  if (!context.mounted) return false;

  if (plan['canDelete'] != true) {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Can't delete ${employee.name}"),
        content: Text('${plan['message'] ?? 'This staff member cannot be deleted.'}'),
        actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK'))],
      ),
    );
    return false;
  }

  final logins = (plan['loginsRemoved'] as List? ?? const []).map((e) => '$e').toList();
  final reportsMoved = (plan['reportsMoved'] as num?)?.toInt() ?? 0;
  final newManager = plan['newManager'] as String?;
  final depts = (plan['departmentsCleared'] as List? ?? const []).map((e) => '$e').toList();
  final changes = <String>[
    if (logins.isNotEmpty) 'Their switched-off CRM login (${logins.join(', ')}) will be removed.',
    if (reportsMoved > 0)
      newManager != null
          ? '$reportsMoved staff reporting to them will report to $newManager.'
          : '$reportsMoved staff reporting to them will have no reporting manager.',
    if (depts.isNotEmpty) '${depts.join(', ')} will have no department head.',
  ];

  final destructive = Theme.of(context).colorScheme.error;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Delete $noun'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Delete ${employee.name}? This removes the staff record for good and cannot be undone.'),
            if (changes.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text('This will also:', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              for (final c in changes)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [const Text('•  '), Expanded(child: Text(c))],
                  ),
                ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          style: TextButton.styleFrom(foregroundColor: destructive),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (ok != true) return false;

  try {
    await service.deleteEmployee(employee.id);
    return true;
  } catch (e) {
    if (context.mounted) showErrorSnackBar(context, e);
    return false;
  }
}
