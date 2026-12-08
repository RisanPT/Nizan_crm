import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/models/salary.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/accounts/utils/payslip_pdf.dart';
import 'package:nizan_crm/features/hr/files/service/employee_document_service.dart';
import 'package:nizan_crm/features/hr/letters/service/letter_service.dart';
import 'package:nizan_crm/features/hr/letters/utils/nizan_hr_document_pdf.dart';
import 'package:nizan_crm/features/hr/offboarding/data/offboarding_models.dart';
import 'package:nizan_crm/features/hr/offboarding/service/offboarding_service.dart';
import 'package:nizan_crm/services/employee_service.dart';

/// Exit documents on an offboarding (2026-12-03): final payslip, experience &
/// relieving certificate, salary certificate and full & final settlement.
/// Each one is saved to the employee's documents, recorded as issued, and ticks
/// its checklist item. [onExperience] runs the existing experience-letter flow.
class ExitDocumentsPanel extends ConsumerStatefulWidget {
  const ExitDocumentsPanel({super.key, required this.off, required this.onExperience});
  final Offboarding off;
  final VoidCallback onExperience;

  @override
  ConsumerState<ExitDocumentsPanel> createState() => _ExitDocumentsPanelState();
}

class _ExitDocumentsPanelState extends ConsumerState<ExitDocumentsPanel> {
  String? _busy; // the key being generated

  Offboarding get off => widget.off;

  String _safe(String s) => s.trim().replaceAll(RegExp(r'[^\w]+'), '_');
  String _fmt(DateTime d) {
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${d.day} ${m[d.month - 1]} ${d.year}';
  }

  /// Builds the PDF, saves it to the employee's documents, records it as issued,
  /// then opens it.
  Future<void> _issue({
    required String key,
    required String title,
    required String category,
    required String fileStem,
    required Future<Uint8List> Function() build,
    Future<void> Function()? alsoRecord,
  }) async {
    setState(() => _busy = key);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bytes = await build();
      await ref.read(employeeDocumentServiceProvider).upload(
            employeeId: off.employeeId,
            title: title,
            category: category,
            description: off.lastWorkingDay == null ? 'Issued at exit' : 'Issued at exit — last working day ${_fmt(off.lastWorkingDay!)}',
            bytes: bytes,
            filename: '$fileStem.pdf',
          );
      ref.invalidate(employeeDocumentsProvider(off.employeeId));
      if (alsoRecord != null) {
        try {
          await alsoRecord();
        } catch (_) {/* HR Letters record is a nice-to-have */}
      }
      await ref.read(offboardingServiceProvider).markDocumentIssued(off.id, key);
      ref.invalidate(offboardingsProvider);
      messenger.showSnackBar(SnackBar(
        content: Text('$title saved to ${off.employeeName}\'s documents'),
        action: SnackBarAction(
          label: 'Open PDF',
          onPressed: () => previewOrDownloadNizanHrDocument(filename: fileStem, documentBuilder: () async => bytes),
        ),
      ));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyErrorMessage(e))));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _finalPayslip(OffboardingSettlement s) async {
    final slip = Salary.fromJson(s.slipJson!);
    await _issue(
      key: 'final_payslip',
      title: 'Final Payslip',
      category: 'payslip',
      fileStem: '${_safe(off.employeeName)}_Final_Payslip',
      build: () => buildPayslipPdfBytes(slip),
    );
  }

  Future<void> _salaryCertificate() async {
    final emp = await ref.read(employeeServiceProvider).getEmployeeById(off.employeeId);
    final designation = (emp.role ?? '').trim();
    final department = (emp.department ?? off.department).trim();
    if (emp.baseSalary <= 0) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('${emp.name} has no base salary on their staff record — add it before issuing a salary certificate')));
      }
      return;
    }
    final body = salaryCertificateBody(
      employeeName: emp.name,
      designation: designation,
      department: department,
      joiningDate: emp.dateOfJoining,
      lastWorkingDay: off.lastWorkingDay,
      monthlyGross: emp.baseSalary + emp.allowances,
    );
    await _issue(
      key: 'salary_certificate',
      title: 'Salary Certificate',
      category: 'certificate',
      fileStem: '${_safe(emp.name)}_Salary_Certificate',
      build: () => generateSalaryCertificatePdf(
        employeeName: emp.name,
        designation: designation,
        department: department,
        email: emp.email,
        phone: emp.phone,
        joiningDate: emp.dateOfJoining,
        lastWorkingDay: off.lastWorkingDay,
        baseSalary: emp.baseSalary,
        allowances: emp.allowances,
        body: body,
      ),
      alsoRecord: () async {
        await ref.read(letterServiceProvider).generate(
              employeeId: off.employeeId,
              type: 'salary_certificate',
              subject: 'Salary Certificate - ${emp.name}',
              body: body,
            );
        ref.invalidate(generatedLettersProvider);
      },
    );
  }

  Future<void> _settlementStatement(OffboardingSettlement s) async {
    final body = settlementStatementBody(
      employeeName: off.employeeName,
      lastWorkingDay: off.lastWorkingDay!,
      daysWorked: s.daysWorked,
      daysInMonth: s.daysInMonth,
      proratedBase: s.proratedBase,
      proratedAllowances: s.proratedAllowances,
      amount: s.amount,
      paid: off.settlementPaid,
    );
    await _issue(
      key: 'settlement_statement',
      title: 'Full & Final Settlement Statement',
      category: 'other',
      fileStem: '${_safe(off.employeeName)}_Full_Final_Settlement',
      build: () => generateSettlementStatementPdf(employeeName: off.employeeName, department: off.department, body: body),
    );
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final settlementAsync = off.lastWorkingDay == null ? null : ref.watch(offboardingSettlementProvider(off.id));
    final s = settlementAsync?.asData?.value;

    Widget row({
      required String key,
      required IconData icon,
      required VoidCallback? onTap,
      String? blocked,
    }) {
      final issued = off.issued(key);
      final busy = _busy == key;
      final status = issued != null
          ? 'Issued${issued.issuedAt != null ? ' ${_fmt(issued.issuedAt!)}' : ''}${issued.issuedByName.isNotEmpty ? ' by ${issued.issuedByName}' : ''}'
          : (blocked ?? 'Not issued yet');
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Icon(issued != null ? Icons.check_circle : icon, size: 18, color: issued != null ? const Color(0xFF0D9488) : crm.textSecondary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(kExitDocs[key]!, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                  Text(status,
                      style: TextStyle(fontSize: 11, color: issued == null && blocked != null ? const Color(0xFFB45309) : crm.textSecondary)),
                ],
              ),
            ),
            if (busy)
              const Padding(
                padding: EdgeInsets.all(8),
                child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
              )
            else
              TextButton.icon(
                onPressed: _busy != null ? null : onTap,
                icon: Icon(issued != null ? Icons.refresh : Icons.picture_as_pdf_outlined, size: 15),
                label: Text(issued != null ? 'Issue again' : 'Generate', style: const TextStyle(fontSize: 12)),
              ),
          ],
        ),
      );
    }

    final noLwd = off.lastWorkingDay == null ? 'Set the last working day first' : null;
    final noSlip = noLwd ?? (s == null ? 'Loading the final settlement…' : (s.slipJson == null ? 'Create the final salary slip above first' : null));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('EXIT DOCUMENTS',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 0.8, color: Color(0xFF601A29))),
        const SizedBox(height: 4),
        row(
          key: 'final_payslip',
          icon: Icons.receipt_long_outlined,
          blocked: noSlip,
          onTap: noSlip == null ? () => _finalPayslip(s!) : null,
        ),
        row(key: 'experience_letter', icon: Icons.workspace_premium_outlined, onTap: widget.onExperience),
        row(key: 'salary_certificate', icon: Icons.request_quote_outlined, onTap: _salaryCertificate),
        row(
          key: 'settlement_statement',
          icon: Icons.account_balance_wallet_outlined,
          blocked: noLwd ?? (s == null ? 'Loading the final settlement…' : null),
          onTap: (noLwd == null && s != null) ? () => _settlementStatement(s) : null,
        ),
      ],
    );
  }
}
