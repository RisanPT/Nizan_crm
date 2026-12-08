import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/hr/lms/data/lms_models.dart';
import 'package:nizan_crm/features/hr/lms/service/lms_service.dart';

/// Opens a plan's orientation PDF in a new browser tab (through the server).
Future<void> openOrientationPdf(BuildContext context, WidgetRef ref, String planId) async {
  final token = ref.read(authSessionProvider)?.token ?? '';
  final ok = await launchUrl(
    Uri.parse(LmsService.orientationPdfUrl(planId, token)),
    mode: LaunchMode.externalApplication,
  ).catchError((_) => false);
  if (!ok && context.mounted) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(content: Text('Could not open the orientation PDF')));
  }
}

String _fmtDate(DateTime? d) {
  if (d == null) return '';
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${m[d.month - 1]} ${d.year}';
}

String _fmtSize(int bytes) {
  if (bytes <= 0) return '';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// The department's orientation PDF on a plan (2026-12-02): shows the file and
/// Open; HR ([canEdit]) can also Upload, Replace and Remove it.
/// [compact] = the one-line version used in the plan list.
class OrientationPdfBar extends ConsumerStatefulWidget {
  const OrientationPdfBar({super.key, required this.plan, required this.canEdit, this.compact = false});

  final OrientationPlan plan;
  final bool canEdit;
  final bool compact;

  @override
  ConsumerState<OrientationPdfBar> createState() => _OrientationPdfBarState();
}

class _OrientationPdfBarState extends ConsumerState<OrientationPdfBar> {
  bool _busy = false;

  Future<void> _upload(OrientationPlan plan) async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
      withData: true,
    );
    final file = picked?.files.firstOrNull;
    if (file == null || file.bytes == null || !mounted) return;
    if (!file.name.toLowerCase().endsWith('.pdf')) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Choose a PDF file')));
      return;
    }
    if (file.size > 20 * 1024 * 1024) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('That PDF is too large (max 20 MB)')));
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(lmsServiceProvider).uploadOrientationPdf(plan.id, file.bytes!, file.name);
      ref.invalidate(orientationPlansProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(plan.hasPdf ? 'Orientation PDF replaced' : 'Orientation PDF uploaded')),
        );
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(OrientationPlan plan) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove orientation PDF?'),
        content: Text('"${plan.documentName}" will be removed from ${plan.roleTitle} (${plan.department}).'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: Theme.of(ctx).colorScheme.error),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(lmsServiceProvider).removeOrientationPdf(plan.id);
      ref.invalidate(orientationPlansProvider);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    // Always the latest copy, so the bar updates inside an open dialog too.
    final plans = ref.watch(orientationPlansProvider).asData?.value;
    final plan = plans?.where((p) => p.id == widget.plan.id).firstOrNull ?? widget.plan;
    const pdfRed = Color(0xFFB42318);

    final openBtn = OutlinedButton.icon(
      onPressed: _busy ? null : () => openOrientationPdf(context, ref, plan.id),
      icon: const Icon(Icons.picture_as_pdf_outlined, size: 15, color: pdfRed),
      label: const Text('Open PDF', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        visualDensity: VisualDensity.compact,
      ),
    );
    final uploadBtn = widget.canEdit
        ? TextButton.icon(
            onPressed: _busy ? null : () => _upload(plan),
            icon: _busy
                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                : Icon(plan.hasPdf ? Icons.sync_rounded : Icons.upload_file_rounded, size: 16),
            label: Text(plan.hasPdf ? 'Replace PDF' : 'Upload PDF', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
          )
        : null;
    final removeBtn = widget.canEdit && plan.hasPdf
        ? IconButton(
            tooltip: 'Remove PDF',
            onPressed: _busy ? null : () => _remove(plan),
            icon: Icon(Icons.delete_outline, size: 17, color: crm.destructive),
            visualDensity: VisualDensity.compact,
          )
        : null;

    if (widget.compact) {
      if (!plan.hasPdf && uploadBtn == null) return const SizedBox.shrink();
      return Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (plan.hasPdf) openBtn else Text('No PDF yet', style: TextStyle(fontSize: 11.5, color: crm.textSecondary)),
          ?uploadBtn,
          ?removeBtn,
        ],
      );
    }

    final uploadedLine = [
      _fmtSize(plan.documentSize),
      if (plan.documentUploadedAt != null) 'uploaded ${_fmtDate(plan.documentUploadedAt)}',
      if (plan.documentUploadedBy.isNotEmpty) 'by ${plan.documentUploadedBy}',
    ].where((s) => s.isNotEmpty).join(' · ');

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: plan.hasPdf ? pdfRed.withValues(alpha: 0.05) : crm.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: plan.hasPdf ? pdfRed.withValues(alpha: 0.25) : crm.border),
      ),
      child: Wrap(
        spacing: 10,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(plan.hasPdf ? Icons.picture_as_pdf_rounded : Icons.picture_as_pdf_outlined,
                    color: plan.hasPdf ? pdfRed : crm.textSecondary, size: 26),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        plan.hasPdf ? plan.documentName : 'No department orientation PDF yet',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: crm.textPrimary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        plan.hasPdf
                            ? uploadedLine
                            : (widget.canEdit ? 'Upload the PDF for this department so trainees can open it.' : 'HR has not uploaded it yet.'),
                        style: TextStyle(fontSize: 11.5, color: crm.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Wrap(
            spacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [if (plan.hasPdf) openBtn, ?uploadBtn, ?removeBtn],
          ),
        ],
      ),
    );
  }
}
