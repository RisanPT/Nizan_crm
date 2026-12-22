import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/employee.dart';
import '../../core/theme/crm_theme.dart';
import '../../services/employee_service.dart';
import '../../core/models/salary_increment.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:go_router/go_router.dart';
import 'package:nizan_crm/features/hr/data/evaluation_models.dart';
import 'package:nizan_crm/features/hr/service/evaluation_service.dart';
import 'package:nizan_crm/core/state/data_refresh.dart';
import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/features/hr/presentation/widgets/timebox_link_dialog.dart';
import 'package:nizan_crm/features/hr/presentation/screens/attendance_detail_screen.dart';
import 'package:nizan_crm/features/hr/onboarding/presentation/widgets/complete_onboarding_dialog.dart';
import 'package:nizan_crm/features/hr/audit/change_history_card.dart';
import 'package:nizan_crm/features/mail/presentation/mail_extras.dart' show MailRecordButton;
import 'package:nizan_crm/features/portfolio/presentation/skills_chips.dart';
import 'package:nizan_crm/features/hr/shared/employee_photo.dart';
import 'package:nizan_crm/core/utils/responsive_builder.dart';

final staffIncrementsProvider = FutureProvider.family.autoDispose<List<SalaryIncrement>, String>((ref, employeeId) {
  return ref.watch(employeeServiceProvider).getIncrements(employeeId);
});

class StaffDetailsPage extends ConsumerWidget {
  final String employeeId;
  final Employee? initialEmployee;

  const StaffDetailsPage({
    super.key,
    required this.employeeId,
    this.initialEmployee,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (initialEmployee != null) {
      return StaffDetailsScreen(employee: initialEmployee!);
    }
    final empAsync = ref.watch(employeeByIdProvider(employeeId));
    final crm = context.crmColors;
    return empAsync.when(
      loading: () => Scaffold(
        backgroundColor: crm.background,
        appBar: AppBar(
          title: const Text('Staff Profile'),
          backgroundColor: crm.sidebar,
          foregroundColor: Colors.white,
        ),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Scaffold(
        backgroundColor: crm.background,
        appBar: AppBar(
          title: const Text('Staff Profile'),
          backgroundColor: crm.sidebar,
          foregroundColor: Colors.white,
        ),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 48, color: crm.destructive),
              const SizedBox(height: 12),
              Text(
                'Could not load staff profile',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: crm.textPrimary),
              ),
              const SizedBox(height: 6),
              Text(
                friendlyErrorMessage(e),
                style: TextStyle(color: crm.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 16),
              FilledButton.tonal(
                onPressed: () => ref.invalidate(employeeByIdProvider(employeeId)),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
      data: (emp) => StaffDetailsScreen(employee: emp),
    );
  }
}

class StaffDetailsScreen extends ConsumerStatefulWidget {
  final Employee employee;

  const StaffDetailsScreen({super.key, required this.employee});

  @override
  ConsumerState<StaffDetailsScreen> createState() => _StaffDetailsScreenState();
}

class _StaffDetailsScreenState extends ConsumerState<StaffDetailsScreen> {
  late Employee _employee;
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    _employee = widget.employee;
  }

  /// A new photo for this employee: picked, sent to Cloudinary, saved as their photo.
  Future<void> _changePhoto() async {
    setState(() => _isUploading = true);
    try {
      final url = await pickAndUploadEmployeePhoto(ref);
      if (url != null) await _savePhoto(url, 'Photo updated');
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  /// Takes the photo off (asked first); their initial shows instead.
  Future<void> _removePhoto() async {
    if (!await confirmRemoveEmployeePhoto(context, _employee.name)) return;
    setState(() => _isUploading = true);
    try {
      await _savePhoto('', 'Photo removed');
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  /// Saves [url] as the employee's photo ('' = none) — the other fields go as they are.
  Future<void> _savePhoto(String url, String done) async {
    final updatedEmployee = await ref.read(employeeServiceProvider).saveEmployee(
      id: _employee.id,
      name: _employee.name,
      email: _employee.email,
      type: _employee.type,
      artistRole: _employee.artistRole,
      specialization: _employee.specialization,
      phone: _employee.phone,
      status: _employee.status,
      regionId: _employee.regionId,
      category: _employee.category,
      department: _employee.department,
      profileImage: url,
      zoneId: _employee.zoneId,
      stateId: _employee.stateId,
      districtId: _employee.districtId,
      pincodeId: _employee.pincodeId,
    );
    if (!mounted) return;
    setState(() => _employee = updatedEmployee);
    ref.refreshData.employees();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
  }

  Future<void> _showAddIncrementDialog() async {
    final amountCtrl = TextEditingController();
    final reasonCtrl = TextEditingController();
    
    var saving = false;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
        title: const Text('Add Salary Increment'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amountCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'New Base Salary', prefixText: '₹'),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: reasonCtrl,
              decoration: const InputDecoration(labelText: 'Reason (e.g. Annual Review)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: saving
                ? null
                : () async {
              final newSalary = double.tryParse(amountCtrl.text);
              if (newSalary == null || newSalary <= 0) {
                showWarningSnackBar(context, 'Invalid salary amount');
                return;
              }
              setDialogState(() => saving = true);
              try {
                await ref.read(employeeServiceProvider).addIncrement(
                  _employee.id,
                  newSalary: newSalary,
                  reason: reasonCtrl.text,
                );
              } catch (e) {
                if (ctx.mounted) {
                  setDialogState(() => saving = false);
                  showErrorSnackBar(ctx, e);
                }
                return;
              }

              // The increment is saved; refreshing the profile is best-effort
              // so a failed reload doesn't invite a duplicate increment.
              ref.refreshData.employees();
              ref.refreshData.hr(); // base salary drives the payroll preview
              ref.invalidate(staffIncrementsProvider(_employee.id));
              try {
                final updatedEmp = await ref
                    .read(employeeServiceProvider)
                    .getEmployeeById(_employee.id);
                if (mounted) setState(() => _employee = updatedEmp);
              } catch (_) {
                if (mounted) {
                  showWarningSnackBar(context,
                      'Increment saved, but the profile could not be refreshed.');
                }
              }

              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
      ),
    );
  }

  static const _mon = ['', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul',
      'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  Color _scoreColor(double v) {
    if (v >= 4) return const Color(0xFF16A34A);
    if (v >= 2.5) return const Color(0xFFF59E0B);
    if (v > 0) return const Color(0xFFDC2626);
    return const Color(0xFF6B7280);
  }

  /// A card's title with its button on the right. On phones (audit row 65) the button goes under the title when both don't fit.
  Widget _cardHeader(Widget title, Widget action) => context.isPhone
      ? Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [title, action],
        )
      : Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [title, action]);

  /// 5-Pillar Scorecard — latest evaluation's pillar bars + composite, with a
  /// link to the HR Evaluation screen to add/edit. Read-only here.
  Widget _scorecardCard(ThemeData theme, CrmTheme crmColors) {
    final async = ref.watch(employeeEvaluationsProvider(_employee.id));
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: crmColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _cardHeader(
                Text('5-Pillar Scorecard',
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold)),
                TextButton.icon(
                  onPressed: () => context.go('/hr/evaluation'),
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: const Text('Evaluate'),
                ),
            ),
            const SizedBox(height: 16),
            async.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => AppErrorView(
                error: e,
                compact: true,
                onRetry: () =>
                    ref.invalidate(employeeEvaluationsProvider(_employee.id)),
              ),
              data: (list) {
                if (list.isEmpty) {
                  return Text(
                      'No evaluations yet. Use the HR → 5-Pillar Evaluation screen.',
                      style: TextStyle(color: crmColors.textSecondary));
                }
                final latest = list.first; // sorted desc by backend
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(latest.composite.toStringAsFixed(1),
                            style: TextStyle(
                                fontSize: 34,
                                fontWeight: FontWeight.w900,
                                color: _scoreColor(latest.composite))),
                        const SizedBox(width: 8),
                        Flexible(
                          fit: FlexFit.loose,
                          child: Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                              'composite · ${_mon[latest.month]} ${latest.year}',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: crmColors.textSecondary)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    for (final p in kPillars)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 110,
                              child: Text(kPillarLabels[p]!,
                                  style: TextStyle(
                                      fontSize: 13,
                                      color: crmColors.textSecondary)),
                            ),
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(100),
                                child: LinearProgressIndicator(
                                  value: (latest.pillar(p) / 5).clamp(0, 1),
                                  minHeight: 8,
                                  backgroundColor: crmColors.border,
                                  valueColor: AlwaysStoppedAnimation(
                                      _scoreColor(latest.pillar(p))),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(latest.pillar(p).toStringAsFixed(1),
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w800)),
                          ],
                        ),
                      ),
                    if (list.length > 1) ...[
                      const SizedBox(height: 12),
                      Text('History',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: crmColors.textPrimary)),
                      const SizedBox(height: 6),
                      for (final ev in list.take(6))
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('${_mon[ev.month]} ${ev.year}',
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: crmColors.textSecondary)),
                              Text(ev.composite.toStringAsFixed(1),
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: _scoreColor(ev.composite))),
                            ],
                          ),
                        ),
                    ],
                    if (latest.notes.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text('"${latest.notes}"',
                          style: TextStyle(
                              fontSize: 12.5,
                              fontStyle: FontStyle.italic,
                              color: crmColors.textSecondary)),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final crmColors = context.crmColors;
    
    final isArtist = _employee.artistRole == 'artist';
    final isDriver = _employee.artistRole == 'driver';
    final isAssistant = _employee.artistRole == 'assistant';
    final isOps = isDriver || isArtist || isAssistant || _employee.category == 'operations' || _employee.category == 'creative';
    final isAdmin = !isOps;
    
    final levelLabel = isAdmin
        ? (_employee.department ?? 'Administrative')
        : (isArtist ? 'Artist' : (isDriver ? 'Fleet Driver' : 'Assistant'));
    final levelColor = isAdmin
        ? Colors.indigo
        : (isArtist 
            ? crmColors.accent 
            : (isDriver ? Colors.orange : crmColors.primary));
    final levelBackground = levelColor.withValues(alpha: 0.12);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Staff Details'),
        backgroundColor: crmColors.surface,
        foregroundColor: crmColors.textPrimary,
        elevation: 0,
        actions: [
          // Internal mail about this employee (only the signed-in person's own mails are listed)
          MailRecordButton(type: 'employee', id: _employee.id, label: _employee.name, compact: true),
        ],
      ),
      backgroundColor: crmColors.background,
      body: SingleChildScrollView(
        padding: EdgeInsets.all(context.isPhone ? kPhonePageGutter : 24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // the photo, big (tap: full screen); HR adds, changes or removes it from the button on its corner
            Center(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  EmployeePhoto(
                    key: const Key('staff_photo'),
                    url: _employee.profileImage,
                    name: _employee.name,
                    size: context.isPhone ? 200 : 240,
                    color: levelColor,
                    onTap: _employee.profileImage.isEmpty
                        ? null
                        : () => showEmployeePhotoViewer(context, url: _employee.profileImage, name: _employee.name),
                  ),
                  Positioned(
                    bottom: -8,
                    right: -8,
                    child: _isUploading
                        ? Container(
                            width: 44,
                            height: 44,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(color: crmColors.surface, shape: BoxShape.circle),
                            child: const CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Material(
                            color: crmColors.primary,
                            shape: const CircleBorder(),
                            elevation: 2,
                            child: _employee.profileImage.isEmpty
                                ? IconButton(
                                    key: const Key('staff_photo_edit'),
                                    tooltip: 'Add photo',
                                    icon: const Icon(Icons.camera_alt, color: Colors.white, size: 20),
                                    onPressed: _changePhoto,
                                  )
                                : PopupMenuButton<String>(
                                    key: const Key('staff_photo_edit'),
                                    tooltip: 'Photo',
                                    icon: const Icon(Icons.camera_alt, color: Colors.white, size: 20),
                                    onSelected: (v) => v == 'remove' ? _removePhoto() : _changePhoto(),
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(value: 'change', child: Text('Change photo')),
                                      PopupMenuItem(value: 'remove', child: Text('Remove photo')),
                                    ],
                                  ),
                          ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Text(
              _employee.name,
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: crmColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF601A29).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: const Color(0xFF601A29).withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    _employee.displayCode,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF601A29),
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: levelBackground,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    levelLabel,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: levelColor,
                    ),
                  ),
                ),
                // Lifecycle Status
                () {
                  final statusColor = _employee.isConfirmed
                      ? const Color(0xFF1E7E34)
                      : (_employee.isProbation
                          ? Colors.amber.shade800
                          : (_employee.isNoticePeriod
                              ? Colors.deepOrange
                              : Colors.grey));
                  final statusLabel = _employee.isConfirmed
                      ? 'Confirmed'
                      : (_employee.isProbation
                          ? 'Probation'
                          : (_employee.isNoticePeriod
                              ? 'Notice Period'
                              : 'Exited'));
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                          color: statusColor.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      statusLabel,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: statusColor,
                      ),
                    ),
                  );
                }(),
                // Grade Pill
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFC9A66B).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFC9A66B)),
                  ),
                  child: Text(
                    'Grade ${_employee.currentGrade}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF601A29),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: (isAdmin ? Colors.teal : crmColors.accent).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    isAdmin ? 'Administrative' : 'Operations',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: isAdmin ? Colors.teal : crmColors.accent,
                    ),
                  ),
                ),
                if (_employee.type == 'in-house') ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: crmColors.accent.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'In-House',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: crmColors.accent,
                      ),
                    ),
                  ),
                ],
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () async {
                    final updated = await showTimeboxLinkDialog(context, ref, _employee);
                    if (updated != null && mounted) {
                      setState(() => _employee = updated);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: _employee.isTimeboxLinked
                          ? Colors.teal.withValues(alpha: 0.12)
                          : Colors.grey.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _employee.isTimeboxLinked
                            ? Colors.teal.withValues(alpha: 0.4)
                            : Colors.grey.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _employee.isTimeboxLinked ? Icons.fingerprint : Icons.link_off,
                          size: 15,
                          color: _employee.isTimeboxLinked ? Colors.teal : Colors.grey.shade600,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _employee.isTimeboxLinked
                              ? 'Timebox #${_employee.timeboxEmployeeId}'
                              : 'No Timebox Link',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: _employee.isTimeboxLinked ? Colors.teal : Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final updated = await showCompleteOnboardingDialog(
                      context,
                      employee: _employee,
                      startOnboardingChecklist: false,
                    );
                    if (updated != null && mounted) {
                      setState(() => _employee = updated);
                    }
                  },
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Edit Profile'),
                ),
              ],
            ),
            const SizedBox(height: 32),
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: crmColors.border),
              ),
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Contact & Role Information',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Divider(height: 32),
                    if (isAdmin) ...[
                      _buildInfoRow(Icons.apartment_outlined, 'Department', _employee.department ?? 'General', crmColors),
                      const SizedBox(height: 16),
                      if (_employee.role?.isNotEmpty == true || _employee.specialization.isNotEmpty) ...[
                        _buildInfoRow(Icons.badge_outlined, 'Designation', _employee.role?.isNotEmpty == true ? _employee.role! : _employee.specialization, crmColors),
                        const SizedBox(height: 16),
                      ],
                    ] else ...[
                      _buildInfoRow(Icons.work_outline, 'Specialization', _employee.specialization.isEmpty ? 'General' : _employee.specialization, crmColors),
                      const SizedBox(height: 16),
                      // Makeup / Hair / Saree draping: the parts her portfolio is credited by
                      if (isArtist || isAssistant) ...[
                        PortfolioSkillsRow(
                          employeeId: _employee.id,
                          skills: _employee.skills,
                          onSaved: (s) => setState(() => _employee = _employee.copyWith(skills: s)),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ],
                    _buildInfoRow(Icons.phone_outlined, 'Phone', _employee.phone.isEmpty ? 'Not provided' : _employee.phone, crmColors),
                    const SizedBox(height: 16),
                    _buildInfoRow(Icons.email_outlined, 'Email', _employee.email.isEmpty ? 'Not provided' : _employee.email, crmColors),
                    const SizedBox(height: 16),
                    _buildInfoRow(
                      Icons.calendar_today_outlined,
                      'Date of Joining',
                      _employee.dateOfJoining != null
                          ? _formatDate(_employee.dateOfJoining!)
                          : 'Not recorded',
                      crmColors,
                    ),
                    if (_employee.dateOfBirth != null) ...[
                      const SizedBox(height: 16),
                      _buildInfoRow(
                        Icons.cake_outlined,
                        'Date of Birth',
                        _formatDate(_employee.dateOfBirth!),
                        crmColors,
                      ),
                    ],
                    if (_employee.emergencyContactPhone.isNotEmpty || _employee.emergencyContactName.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      _buildInfoRow(
                        Icons.contact_emergency_outlined,
                        'Emergency Contact',
                        '${_employee.emergencyContactName.isNotEmpty ? _employee.emergencyContactName : "Contact"} (${_employee.emergencyContactRelation.isNotEmpty ? _employee.emergencyContactRelation : "Relative"}) • ${_employee.emergencyContactPhone}',
                        crmColors,
                      ),
                    ],
                    if (!isAdmin) ...[
                      const SizedBox(height: 16),
                      _buildInfoRow(
                        Icons.location_on_outlined,
                        'Assigned Area',
                        [
                          if (_employee.zoneName.isNotEmpty) _employee.zoneName,
                          if (_employee.stateName.isNotEmpty) _employee.stateName,
                          if (_employee.regionName.isNotEmpty) _employee.regionName,
                          if (_employee.districtName.isNotEmpty) _employee.districtName,
                          if (_employee.pincodeCode.isNotEmpty) _employee.pincodeCode,
                        ].isEmpty
                            ? 'Not assigned'
                            : [
                                if (_employee.zoneName.isNotEmpty) _employee.zoneName,
                                if (_employee.stateName.isNotEmpty) _employee.stateName,
                                if (_employee.regionName.isNotEmpty) _employee.regionName,
                                if (_employee.districtName.isNotEmpty) _employee.districtName,
                                if (_employee.pincodeCode.isNotEmpty) _employee.pincodeCode,
                              ].join(' → '),
                        crmColors,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            // Statutory & Compliance Master Card
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: crmColors.border),
              ),
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Statutory & Compliance Master',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Divider(height: 32),
                    _buildInfoRow(
                      Icons.fingerprint,
                      'PAN Identifier',
                      _employee.panNumber.isNotEmpty ? _employee.panNumber : 'Not recorded',
                      crmColors,
                    ),
                    const SizedBox(height: 16),
                    _buildInfoRow(
                      Icons.security,
                      'EPF Status',
                      _employee.epfApplicable
                          ? 'Applicable (UAN: ${_employee.uan.isNotEmpty ? _employee.uan : "Pending"})'
                          : 'Not Applicable',
                      crmColors,
                    ),
                    const SizedBox(height: 16),
                    _buildInfoRow(
                      Icons.health_and_safety_outlined,
                      'ESI Status',
                      _employee.esiApplicable
                          ? 'Applicable (ESI No: ${_employee.esiNumber.isNotEmpty ? _employee.esiNumber : "Pending"})'
                          : 'Not Applicable',
                      crmColors,
                    ),
                    const SizedBox(height: 16),
                    _buildInfoRow(
                      Icons.schedule,
                      'Overtime Hourly Rate',
                      _employee.overtimeRate > 0
                          ? '₹${_employee.overtimeRate.toStringAsFixed(0)} / hr'
                          : 'Standard Base (No OT Override)',
                      crmColors,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),
            _timeboxCard(theme, crmColors),
            const SizedBox(height: 32),
            _scorecardCard(theme, crmColors),
            const SizedBox(height: 32),
            // Salary history + Add Increment: only for people who may see and
            // change pay (HR / payroll / finance). The server refuses others.
            if (isAdmin && ref.watch(effectiveAccessProvider).canManagePay)
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: crmColors.border),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _cardHeader(
                          Text(
                            'Salary History',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          TextButton.icon(
                            onPressed: _showAddIncrementDialog,
                            icon: const Icon(Icons.add),
                            label: const Text('Add Increment'),
                          ),
                      ),
                      const Divider(height: 32),
                      _buildInfoRow(Icons.payments_outlined, 'Current Base Salary', '₹${_employee.baseSalary.toStringAsFixed(0)}', crmColors),
                      const SizedBox(height: 24),
                      Consumer(
                        builder: (context, ref, child) {
                          final asyncIncrements = ref.watch(staffIncrementsProvider(_employee.id));
                          return asyncIncrements.when(
                            data: (increments) {
                              if (increments.isEmpty) {
                                return const Text('No salary increments recorded.');
                              }
                              return Column(
                                children: increments.map((inc) => ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text('Increment to ₹${inc.newSalary.toStringAsFixed(0)}'),
                                  subtitle: Text('Previous: ₹${inc.previousSalary.toStringAsFixed(0)} • ${inc.reason}'),
                                  trailing: Text(inc.effectiveDate.toLocal().toString().split(' ')[0]),
                                )).toList(),
                              );
                            },
                            loading: () => const CircularProgressIndicator(),
                            error: (err, stack) => AppErrorView(
                              error: err,
                              compact: true,
                              onRetry: () => ref.invalidate(
                                  staffIncrementsProvider(_employee.id)),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            // HR change log — only for company-wide pay access (self-hiding).
            const SizedBox(height: 32),
            ChangeHistoryCard(employeeId: _employee.id),
          ],
        ),
      ),
    );
  }

  Widget _timeboxCard(ThemeData theme, dynamic crmColors) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: crmColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _cardHeader(
                Row(
                  mainAxisSize: context.isPhone ? MainAxisSize.min : MainAxisSize.max,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.teal.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.fingerprint, color: Colors.teal, size: 22),
                    ),
                    const SizedBox(width: 12),
                    () {
                      final title = Text(
                        'Timebox Biometric Integration',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      );
                      return context.isPhone ? Flexible(child: title) : title;
                    }(),
                  ],
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final updated = await showTimeboxLinkDialog(context, ref, _employee);
                    if (updated != null && mounted) {
                      setState(() => _employee = updated);
                    }
                  },
                  icon: Icon(
                    _employee.isTimeboxLinked ? Icons.edit_outlined : Icons.link,
                    size: 16,
                  ),
                  label: Text(_employee.isTimeboxLinked ? 'Manage Binding' : 'Link Timebox'),
                ),
            ),
            const Divider(height: 32),
            if (_employee.isTimeboxLinked) ...[
              _buildInfoRow(
                Icons.fingerprint,
                'Biometric Device ID',
                'Timebox #${_employee.timeboxEmployeeId}',
                crmColors,
              ),
              const SizedBox(height: 16),
              _buildInfoRow(
                Icons.badge_outlined,
                'Timebox Profile Name',
                _employee.timeboxName.isNotEmpty ? _employee.timeboxName : _employee.name,
                crmColors,
              ),
              const SizedBox(height: 16),
              _buildInfoRow(
                Icons.verified_outlined,
                'Synchronization Status',
                'Live Biometric Clock-in Linked',
                crmColors,
              ),
              const SizedBox(height: 24),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.teal,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (ctx) => AttendanceDetailScreen(
                            employeeId: _employee.timeboxEmployeeId!,
                            employeeName: _employee.timeboxName.isNotEmpty ? _employee.timeboxName : _employee.name,
                            department: _employee.department ?? 'General',
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.schedule, size: 16),
                    label: const Text('View Biometric Attendance Logs'),
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red.shade700,
                    ),
                    onPressed: () async {
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Unlink Timebox Account'),
                          content: Text(
                              'Are you sure you want to unlink ${_employee.name} from Timebox #${_employee.timeboxEmployeeId}? Biometric attendance will no longer sync for this staff member.'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Cancel'),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(backgroundColor: Colors.red),
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Unlink'),
                            ),
                          ],
                        ),
                      );
                      if (confirm == true) {
                        try {
                          final updated = await ref
                              .read(employeeServiceProvider)
                              .linkTimebox(_employee.id, timeboxEmployeeId: null, timeboxName: '');
                          ref.invalidate(paginatedEmployeesProvider);
                          ref.invalidate(employeesProvider);
                          ref.invalidate(employeeByIdProvider(_employee.id));
                          if (mounted) setState(() => _employee = updated);
                        } catch (e) {
                          if (mounted) {
                            showErrorSnackBar(context, e, fallback: 'Could not unlink the Timebox account');
                          }
                        }
                      }
                    },
                    icon: const Icon(Icons.link_off, size: 16),
                    label: const Text('Unlink Biometrics'),
                  ),
                ],
              ),
            ] else ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
                ),
                child: () {
                  final icon = Icon(Icons.info_outline, color: Colors.amber.shade900, size: 24);
                  final texts = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'No Timebox Biometric Profile Linked',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: Colors.amber.shade900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'This staff member is not currently mapped to an employee in the Timebox attendance software. Biometric logs, punch-ins, and monthly attendance won\'t automatically associate with this profile.',
                            style: TextStyle(fontSize: 12, color: crmColors.textSecondary),
                          ),
                        ],
                  );
                  final button = FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.teal,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () async {
                        final updated = await showTimeboxLinkDialog(context, ref, _employee);
                        if (updated != null && mounted) {
                          setState(() => _employee = updated);
                        }
                      },
                      icon: const Icon(Icons.link, size: 16),
                      label: const Text('Link Account'),
                  );
                  // phones (audit row 65): the button goes under the text
                  if (context.isPhone) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [icon, const SizedBox(width: 14), Expanded(child: texts)],
                        ),
                        const SizedBox(height: 12),
                        button,
                      ],
                    );
                  }
                  return Row(
                    children: [icon, const SizedBox(width: 14), Expanded(child: texts), const SizedBox(width: 12), button],
                  );
                }(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime d) {
    const months = ['', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final local = d.toLocal();
    return '${local.day.toString().padLeft(2, '0')} ${months[local.month]} ${local.year}';
  }

  Widget _buildInfoRow(IconData icon, String label, String value, dynamic crmColors) {
    // phones (audit row 65): a long value (an e-mail, the department, the emergency contact) wraps instead of running off
    final text = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                color: crmColors.textSecondary,
                fontSize: 12,
              ),
            ),
            Text(
              value,
              style: TextStyle(
                color: crmColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
    );
    return Row(
      children: [
        Icon(icon, color: crmColors.textSecondary, size: 20),
        const SizedBox(width: 12),
        context.isPhone ? Flexible(child: text) : text,
      ],
    );
  }
}
