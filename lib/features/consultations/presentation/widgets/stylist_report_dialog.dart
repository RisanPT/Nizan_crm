import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/utils/file_saver.dart';

import '../../controllers/consultation_provider.dart';
import '../../services/consultation_service.dart';
import '../../utils/stylist_work_report.dart';

const _xlsxMime = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

/// "Download report": daily / weekly / monthly, any date, Excel or PDF.
/// [team] (a stylist lead) adds a stylist picker; a stylist gets their own
/// calls only (the server scopes the list either way).
Future<void> showStylistReportDialog(BuildContext context, {required bool team}) =>
    showDialog<void>(context: context, builder: (_) => _StylistReportDialog(team: team));

class _StylistReportDialog extends ConsumerStatefulWidget {
  const _StylistReportDialog({required this.team});

  final bool team;

  @override
  ConsumerState<_StylistReportDialog> createState() => _StylistReportDialogState();
}

class _StylistReportDialogState extends ConsumerState<_StylistReportDialog> {
  StylistReportPeriod _period = StylistReportPeriod.daily;
  DateTime _day = DateTime.now();
  String _stylistId = '';
  String? _busy; // 'xlsx' | 'pdf' while building

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
    );
    if (picked != null) setState(() => _day = picked);
  }

  Future<void> _download(String format) async {
    final range = stylistReportRange(_period, _day);
    setState(() => _busy = format);
    try {
      final calls = await ref.read(consultationServiceProvider).list(
            from: range.fromIso,
            to: range.toIso,
            stylistId: widget.team && _stylistId.isNotEmpty ? _stylistId : null,
            limit: kStylistReportMaxCalls,
          );
      final stylists = ref.read(consultationStylistsProvider).value ?? const [];
      final scope = !widget.team
          ? 'Your calls'
          : _stylistId.isEmpty
              ? 'All stylists'
              : stylists.where((s) => s.id == _stylistId).map((s) => s.name).firstOrNull ?? 'One stylist';
      final report = StylistWorkReport.build(calls: calls, range: range, period: _period, scopeLabel: scope);
      if (format == 'xlsx') {
        await saveFileBytes('${report.fileBase}.xlsx', buildStylistReportExcel(report), mime: _xlsxMime);
      } else {
        await saveFileBytes('${report.fileBase}.pdf', await buildStylistReportPdf(report), mime: 'application/pdf');
      }
      if (!mounted) return;
      if (calls.length >= kStylistReportMaxCalls) {
        showWarningSnackBar(context,
            'Only the first $kStylistReportMaxCalls calls fit in one report. Pick one stylist or a shorter period for the rest.');
      } else {
        showSuccessSnackBar(context, 'Report downloaded');
      }
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e, fallback: 'Could not build the report');
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final range = stylistReportRange(_period, _day);
    final dayLabel = switch (_period) {
      StylistReportPeriod.daily => DateFormat('EEE, d MMM yyyy').format(_day),
      StylistReportPeriod.weekly => 'Week of ${range.label}',
      StylistReportPeriod.monthly => DateFormat('MMMM yyyy').format(_day),
    };
    final stylists = widget.team ? ref.watch(consultationStylistsProvider) : null;
    final busy = _busy != null;

    return AlertDialog(
      title: const Text('Download stylist report'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SegmentedButton<StylistReportPeriod>(
              key: const Key('stylist_report_period'),
              segments: [
                for (final p in StylistReportPeriod.values) ButtonSegment(value: p, label: Text(p.label)),
              ],
              selected: {_period},
              onSelectionChanged: busy ? null : (s) => setState(() => _period = s.first),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              key: const Key('stylist_report_date'),
              onPressed: busy ? null : _pickDay,
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Text(dayLabel),
            ),
            if (_period != StylistReportPeriod.daily) ...[
              const SizedBox(height: 6),
              Text('Covers ${range.label}', style: Theme.of(context).textTheme.bodySmall),
            ],
            if (stylists != null) ...[
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                key: const Key('stylist_report_stylist'),
                initialValue: _stylistId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Stylist', border: OutlineInputBorder()),
                items: [
                  const DropdownMenuItem(value: '', child: Text('All stylists')),
                  for (final s in stylists.value ?? const []) DropdownMenuItem(value: s.id, child: Text(s.name)),
                ],
                onChanged: busy ? null : (v) => setState(() => _stylistId = v ?? ''),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: busy ? null : () => Navigator.of(context).pop(), child: const Text('Close')),
        OutlinedButton.icon(
          key: const Key('stylist_report_pdf'),
          onPressed: busy ? null : () => _download('pdf'),
          icon: _busy == 'pdf' ? const _Spinner() : const Icon(Icons.picture_as_pdf_outlined, size: 18),
          label: const Text('PDF'),
        ),
        FilledButton.icon(
          key: const Key('stylist_report_excel'),
          onPressed: busy ? null : () => _download('xlsx'),
          icon: _busy == 'xlsx' ? const _Spinner() : const Icon(Icons.table_chart_outlined, size: 18),
          label: const Text('Excel'),
        ),
      ],
    );
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) =>
      const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2));
}
