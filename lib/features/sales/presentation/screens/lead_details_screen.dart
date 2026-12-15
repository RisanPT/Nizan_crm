import 'package:flutter/material.dart';
import 'package:nizan_crm/features/sales/presentation/screens/sales_leads_screen.dart' show showLeadEditDialog, isLostReviewer;
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:nizan_crm/core/extensions/space_extension.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/core/utils/responsive_builder.dart';
import 'package:nizan_crm/features/sales/data/lead.dart';
import 'package:nizan_crm/features/sales/utils/lead_conversion.dart';
import 'package:nizan_crm/core/models/lead_activity.dart';
import 'package:nizan_crm/features/sales/controllers/lead_controller.dart';
import 'package:nizan_crm/services/lead_activity_service.dart';
import 'package:nizan_crm/services/user_service.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/providers/dio_provider.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/state/data_refresh.dart';
import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/features/consultations/presentation/widgets/lead_consultations_card.dart';
import 'package:nizan_crm/features/booking_intel/presentation/widgets/lead_date_card.dart';
import 'package:nizan_crm/features/mail/presentation/mail_extras.dart' show MailRecordButton;

// Formatting helpers
String _fmtDate(DateTime d) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${d.day.toString().padLeft(2, '0')}-${months[d.month - 1]}-${d.year}';
}

String _fmtDateTime(DateTime d) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final hour = d.hour > 12 ? d.hour - 12 : (d.hour == 0 ? 12 : d.hour);
  final amPm = d.hour >= 12 ? 'PM' : 'AM';
  final min = d.minute.toString().padLeft(2, '0');
  return '${d.day.toString().padLeft(2, '0')}-${months[d.month - 1]}-${d.year}  $hour:$min $amPm';
}

Color _statusColor(String status) {
  switch (status.toLowerCase()) {
    case 'converted':
      return const Color(0xFF22C55E);
    case 'lost':
      return const Color(0xFFEF4444);
    case 'contacted':
      return const Color(0xFF3B82F6);
    case 'qualified':
      return const Color(0xFF14B8A6);
    case 'follow-up':
      return const Color(0xFFF97316);
    default:
      return const Color(0xFF6B7280); // New / Grey
  }
}

class LeadDetailsScreen extends HookConsumerWidget {
  final String leadId;

  const LeadDetailsScreen({super.key, required this.leadId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final isMobile = ResponsiveBuilder.isMobile(context);
    final selectedTab = useState(
      'followup',
    ); // 'followup' | 'call' | 'activity'

    final asyncLeads = ref.watch(leadsProvider);
    final asyncActivities = ref.watch(leadActivitiesProvider(leadId));
    final session = ref.watch(authSessionProvider);
    // Same rule as the leads list: admins, CRM, ANY manager (manager,
    // sales_manager, regional_manager) and department heads.
    final isAdminOrManager = session != null &&
        (session.role == 'admin' ||
            session.role == 'crm' ||
            session.role.endsWith('manager') ||
            session.isDepartmentHead);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/sales/leads'),
        ),
        title: const Text('Lead Details'),
        actions: [
          // Internal mail about this lead (only the signed-in person's own mails are listed)
          MailRecordButton(
            type: 'lead',
            id: leadId,
            label: 'Lead · ${asyncLeads.asData?.value.where((l) => l.id == leadId).firstOrNull?.name ?? ''}',
            compact: true,
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              ref.invalidate(leadsProvider);
              ref.invalidate(leadActivitiesProvider(leadId));
            },
          ),
        ],
      ),
      body: asyncLeads.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => AppErrorView(
          error: err,
          onRetry: () => ref.invalidate(leadsProvider),
        ),
        data: (leads) {
          final leadIndex = leads.indexWhere((l) => l.id == leadId);
          if (leadIndex == -1) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Lead not found.'),
                  16.h,
                  ElevatedButton(
                    onPressed: () => context.go('/sales/leads'),
                    child: const Text('Back to Leads'),
                  ),
                ],
              ),
            );
          }

          final lead = leads[leadIndex];
          final users = ref.watch(crmUsersProvider).value ?? [];
          String? assignedName;
          if (lead.assignedTo != null) {
            assignedName = users.where((u) => u.id == lead.assignedTo).firstOrNull?.name;
          }

          return SingleChildScrollView(
            padding: EdgeInsets.all(isMobile ? 16 : 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Lead Header Details Card
                _buildHeaderCard(context, ref, lead, crm, isAdminOrManager, assignedName),
                // how full her date is, free dates near it, the waitlist (booking intelligence)
                LeadDateCard(lead: lead),
                if (lead.status == 'Pending Lost Approval') ...[
                  16.h,
                  _PendingLostPanel(lead: lead),
                ],
                if (ref.watch(effectiveAccessProvider).canSeeConsultations) ...[
                  16.h,
                  LeadConsultationsCard(leadId: leadId),
                ],
                24.h,

                // 2. Tab Bar Selector
                _buildTabBar(context, selectedTab, crm),
                20.h,

                // 3. Timeline / Vertical Logs list
                asyncActivities.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (err, stack) => AppErrorView(
                    error: err,
                    compact: true,
                    onRetry: () =>
                        ref.invalidate(leadActivitiesProvider(leadId)),
                  ),
                  data: (activities) {
                    final filtered = activities
                        .where((act) => act.type == selectedTab.value)
                        .toList();
                    return _buildTimelineList(
                      context,
                      ref,
                      filtered,
                      crm,
                      leadId,
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          FloatingActionButton.small(
            heroTag: 'upload_btn',
            onPressed: () => _showUploadDialog(context, ref, leadId),
            backgroundColor: const Color(0xFF8B5CF6),
            child: const Icon(Icons.cloud_upload_outlined, color: Colors.white),
          ),
          8.h,
          FloatingActionButton(
            heroTag: 'add_followup_btn',
            onPressed: () =>
                _showAddLogDialog(context, ref, leadId, selectedTab.value),
            backgroundColor: const Color(0xFF22C55E),
            child: const Icon(Icons.add, color: Colors.white),
          ),
        ],
      ),
    );
  }

  // ── Header Card widget ──────────────────────────────────────────────────────
  Widget _buildHeaderCard(
    BuildContext context,
    WidgetRef ref,
    Lead lead,
    CrmTheme crm,
    bool isAdminOrManager,
    String? assignedName,
  ) {
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: crm.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: _statusColor(lead.status),
                    shape: BoxShape.circle,
                  ),
                ),
                10.w,
                Expanded(
                  child: Text(
                    lead.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 19,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: _statusColor(lead.status).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _statusColor(lead.status).withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    lead.status,
                    style: TextStyle(
                      color: _statusColor(lead.status),
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            12.h,
            Text(
              lead.phone,
              style: TextStyle(
                fontSize: 15,
                color: crm.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
            12.h,
            Wrap(
              spacing: 20,
              runSpacing: 8,
              children: [
                _buildHeaderMeta(
                  Icons.assignment_ind_outlined,
                  'Assigned',
                  lead.assignedTo != null ? (assignedName ?? 'Sales Staff') : 'Unassigned',
                ),
                _buildHeaderMeta(
                  Icons.calendar_today_outlined,
                  'Created Date',
                  _fmtDate(lead.leadDate),
                ),
                _buildHeaderMeta(
                  Icons.campaign_outlined,
                  'Source',
                  lead.source,
                ),
                _buildHeaderMeta(
                  Icons.celebration_outlined,
                  'Event',
                  lead.eventType.isNotEmpty ? lead.eventType : lead.leadType,
                ),
                if (lead.alternateNumber.trim().isNotEmpty)
                  _buildHeaderMeta(
                    Icons.phone_forwarded_outlined,
                    'Alternate No.',
                    lead.alternateNumber,
                  ),
              ],
            ),
            16.h,
            const Divider(),
            12.h,
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _launchCall(context, lead.phone),
                  icon: const Icon(
                    Icons.call,
                    size: 16,
                    color: Color(0xFF22C55E),
                  ),
                  label: const Text(
                    'Call',
                    style: TextStyle(color: Color(0xFF22C55E)),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFF22C55E)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => _launchWhatsApp(context, lead.phone),
                  icon: const Icon(
                    Icons.chat_bubble_outline_rounded,
                    size: 16,
                    color: Color(0xFF25D366),
                  ),
                  label: const Text(
                    'WhatsApp',
                    style: TextStyle(color: Color(0xFF25D366)),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFF25D366)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                // Alternate contact — call or message the second number too.
                if (lead.alternateNumber.trim().isNotEmpty) ...[
                  OutlinedButton.icon(
                    onPressed: () => _launchCall(context, lead.alternateNumber),
                    icon: const Icon(
                      Icons.phone_forwarded_outlined,
                      size: 16,
                      color: Color(0xFF6366F1),
                    ),
                    label: const Text(
                      'Call Alt',
                      style: TextStyle(color: Color(0xFF6366F1)),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFF6366F1)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _launchWhatsApp(context, lead.alternateNumber),
                    icon: const Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 16,
                      color: Color(0xFF6366F1),
                    ),
                    label: const Text(
                      'Msg Alt',
                      style: TextStyle(color: Color(0xFF6366F1)),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFF6366F1)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ],
                OutlinedButton.icon(
                  onPressed: () => _showEditDialog(context, ref, lead),
                  icon: const Icon(
                    Icons.edit_outlined,
                    size: 16,
                    color: Color(0xFF6C63FF),
                  ),
                  label: const Text(
                    'Edit',
                    style: TextStyle(color: Color(0xFF6C63FF)),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFF6C63FF)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                if (isAdminOrManager)
                  OutlinedButton.icon(
                    onPressed: () => _showTransferDialog(context, ref, lead),
                    icon: const Icon(
                      Icons.swap_horiz_rounded,
                      size: 16,
                      color: Color(0xFFF97316),
                    ),
                    label: const Text(
                      'Transfer',
                      style: TextStyle(color: Color(0xFFF97316)),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFFF97316)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                if (canConvertLead(lead))
                  OutlinedButton.icon(
                    onPressed: () => convertLeadToBooking(context, lead),
                    icon: const Icon(
                      Icons.event_available_outlined,
                      size: 16,
                      color: Color(0xFFEAB308),
                    ),
                    label: const Text(
                      'Convert to Booking',
                      style: TextStyle(color: Color(0xFFEAB308)),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFFEAB308)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                // Converted customer booking us again for another event.
                if (canAddAnotherBooking(lead))
                  OutlinedButton.icon(
                    onPressed: () => addAnotherBookingForLead(context, lead),
                    icon: const Icon(
                      Icons.add_task_outlined,
                      size: 16,
                      color: Color(0xFF10B981),
                    ),
                    label: const Text(
                      'Add Another Booking',
                      style: TextStyle(color: Color(0xFF10B981)),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFF10B981)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderMeta(IconData icon, String label, String value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: Colors.grey),
        6.w,
        Text(
          '$label: ',
          style: const TextStyle(fontSize: 13, color: Colors.grey),
        ),
        Text(
          value,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  // ── Tab Bar selector ────────────────────────────────────────────────────────
  Widget _buildTabBar(
    BuildContext context,
    ValueNotifier<String> selectedTab,
    CrmTheme crm,
  ) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _buildTabChip('Followup', 'followup', selectedTab, crm),
          10.w,
          _buildTabChip('Call History', 'call', selectedTab, crm),
          10.w,
          _buildTabChip('Activities', 'activity', selectedTab, crm),
        ],
      ),
    );
  }

  Widget _buildTabChip(
    String label,
    String value,
    ValueNotifier<String> selectedTab,
    CrmTheme crm,
  ) {
    final isSelected = selectedTab.value == value;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (val) {
        if (val) selectedTab.value = value;
      },
      selectedColor: crm.primary.withValues(alpha: 0.12),
      checkmarkColor: crm.primary,
      labelStyle: TextStyle(
        fontWeight: FontWeight.bold,
        color: isSelected ? crm.primary : crm.textSecondary,
      ),
      side: BorderSide(color: isSelected ? crm.primary : crm.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }

  // ── Timeline list widget ────────────────────────────────────────────────────
  Widget _buildTimelineList(
    BuildContext context,
    WidgetRef ref,
    List<LeadActivity> activities,
    CrmTheme crm,
    String leadId,
  ) {
    if (activities.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Text(
            'No records found for this category.',
            style: TextStyle(color: crm.textSecondary),
          ),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: activities.length,
      itemBuilder: (context, index) {
        final activity = activities[index];
        return _buildTimelineItem(context, ref, activity, crm, leadId);
      },
    );
  }

  Widget _buildTimelineItem(
    BuildContext context,
    WidgetRef ref,
    LeadActivity activity,
    CrmTheme crm,
    String leadId,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Left Column: Date Bubble + Vertical Line
        Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: crm.background,
                border: Border.all(color: crm.border),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                _fmtDate(activity.scheduledDate),
                style: TextStyle(
                  fontSize: 10,
                  color: crm.textSecondary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Container(
              width: 2,
              height: 100,
              color: crm.primary.withValues(alpha: 0.3),
            ),
          ],
        ),
        16.w,
        // Right Column: Timeline Log Card
        Expanded(
          child: Card(
            elevation: 0,
            margin: const EdgeInsets.only(bottom: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: crm.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const CircleAvatar(
                        radius: 12,
                        child: Icon(Icons.person, size: 12),
                      ),
                      8.w,
                      Expanded(
                        child: Text(
                          activity.createdByName,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: const Icon(
                          Icons.delete_outline,
                          size: 16,
                          color: Colors.red,
                        ),
                        onPressed: () => _confirmDeleteActivity(
                          context,
                          ref,
                          leadId,
                          activity.id,
                        ),
                      ),
                    ],
                  ),
                  8.h,
                  if (activity.type == 'followup' && followUpChannelName(activity.channel).isNotEmpty) ...[
                    Text(
                      'Follow-up by: ${followUpChannelName(activity.channel)}',
                      key: Key('activity_channel_${activity.id}'),
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                    4.h,
                  ],
                  Text(
                    'Scheduled: ${_fmtDateTime(activity.scheduledDate)}',
                    style: TextStyle(
                      fontSize: 12,
                      color: crm.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (activity.remark.isNotEmpty) ...[
                    6.h,
                    Text(
                      'Remark: ${activity.remark}',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ],
                  if (activity.type == 'call' &&
                      activity.callResponse != 'N/A') ...[
                    6.h,
                    Text(
                      'Response: ${activity.callResponse}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF22C55E),
                      ),
                    ),
                  ],
                  8.h,
                  Row(
                    children: [
                      const Text(
                        'Status: ',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: _getActivityStatusColor(
                            activity.status,
                          ).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          activity.status,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: _getActivityStatusColor(activity.status),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Color _getActivityStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
        return const Color(0xFF22C55E);
      case 'cancelled':
        return const Color(0xFFEF4444);
      default:
        return const Color(0xFFF97316); // Pending / Orange
    }
  }

  // ── Action Handlers ─────────────────────────────────────────────────────────
  Future<void> _launchCall(BuildContext context, String phone) async {
    final Uri url = Uri.parse('tel:$phone');
    if (await canLaunchUrl(url)) {
      await launchUrl(url);
    } else {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not launch dialer.')),
        );
      }
    }
  }

  Future<void> _launchWhatsApp(BuildContext context, String phone) async {
    final cleanPhone = phone.replaceAll(RegExp(r'\D'), '');
    final Uri url = Uri.parse('https://wa.me/$cleanPhone');
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not launch WhatsApp.')),
        );
      }
    }
  }

  /// Opens the same Edit Lead form the leads list uses. It saves and refreshes
  /// every lead view itself, so this page updates as soon as it closes.
  void _showEditDialog(BuildContext context, WidgetRef ref, Lead lead) {
    showLeadEditDialog(context, ref, lead);
  }

  void _showTransferDialog(BuildContext context, WidgetRef ref, Lead lead) {
    showDialog(
      context: context,
      builder: (ctx) {
        return _TransferLeadDialog(
          lead: lead,
          onSaved: () => ref.refreshData.leads(),
        );
      },
    );
  }

  void _confirmDeleteActivity(
    BuildContext context,
    WidgetRef ref,
    String leadId,
    String activityId,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Log?'),
        content: const Text('Are you sure you want to remove this log entry?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              try {
                await ref
                    .read(leadActivityServiceProvider)
                    .deleteActivity(leadId, activityId);
                ref.refreshData.leads(); // timeline + lead lists
              } catch (e) {
                if (context.mounted) {
                  showErrorSnackBar(context, e);
                }
              }
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showUploadDialog(BuildContext context, WidgetRef ref, String leadId) {
    // Placeholder upload screenshots dialog
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Upload Screenshots'),
        content: const Text(
          'Cloudinary upload capability is running on backend. Select document or screenshot to attach to this lead.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showAddLogDialog(
    BuildContext context,
    WidgetRef ref,
    String leadId,
    String initialType,
  ) {
    showDialog(
      context: context,
      builder: (ctx) {
        return _AddActivityLogDialog(
          leadId: leadId,
          initialType: initialType,
          // Lead status (all lead lists) + this lead's timeline.
          onSaved: () => ref.refreshData.leads(),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────
//  Transfer Lead Dialog
// ─────────────────────────────────────────────────────────
/// Shown on a lead awaiting lost approval: the request details, and for
/// reviewer roles (sales manager / manager / admin) Approve / Reject buttons.
/// Executives see that it is waiting on the manager.
class _PendingLostPanel extends HookConsumerWidget {
  final Lead lead;
  const _PendingLostPanel({required this.lead});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const amber = Color(0xFFB45309);
    final canReview = isLostReviewer(ref.watch(authSessionProvider)?.role);
    final noteCtrl = useTextEditingController();
    final saving = useState(false);

    Future<void> review(bool approve) async {
      saving.value = true;
      try {
        await ref.read(leadServiceProvider).reviewLostApproval(
              lead.id,
              approve: approve,
              note: noteCtrl.text.trim(),
            );
        ref.refreshData.leads();
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(approve
                  ? 'Lost request approved — lead closed.'
                  : 'Lost request rejected — lead reopened.'),
              backgroundColor: approve ? Colors.green[700] : Colors.orange[800],
            ),
          );
        }
      } catch (e) {
        if (context.mounted) showErrorSnackBar(context, e);
      } finally {
        if (context.mounted) saving.value = false;
      }
    }

    Widget row(String label, String value) => value.trim().isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text.rich(
              TextSpan(children: [
                TextSpan(
                  text: '$label: ',
                  style: const TextStyle(fontWeight: FontWeight.w700, color: amber),
                ),
                TextSpan(text: value.trim()),
              ]),
              style: const TextStyle(fontSize: 13.5, color: Color(0xFF78350F)),
            ),
          );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFF59E0B)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.hourglass_top_rounded, color: amber, size: 20),
              8.w,
              Expanded(
                child: Text(
                  canReview
                      ? 'Lost approval requested — please review'
                      : 'Waiting for sales manager approval',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: amber,
                  ),
                ),
              ),
            ],
          ),
          6.h,
          row('Reason', lead.reason),
          if (lead.remarks.trim() != lead.reason.trim())
            row('Remarks', lead.remarks),
          row('Competitor', lead.competitorName),
          if (canReview) ...[
            14.h,
            TextField(
              controller: noteCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Review note (optional)',
                prefixIcon: Icon(Icons.rate_review_outlined),
                filled: true,
                fillColor: Colors.white,
              ),
            ),
            12.h,
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: saving.value ? null : () => review(false),
                    icon: const Icon(Icons.close_rounded),
                    label: const Text('Reject — reopen lead'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFB91C1C),
                      side: const BorderSide(color: Color(0xFFB91C1C)),
                      backgroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
                12.w,
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: saving.value ? null : () => review(true),
                    icon: saving.value
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.check_rounded),
                    label: const Text('Approve — mark Lost'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF15803D),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _TransferLeadDialog extends HookConsumerWidget {
  final Lead lead;
  final VoidCallback onSaved;

  const _TransferLeadDialog({required this.lead, required this.onSaved});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncUsers = ref.watch(crmUsersProvider);
    final selectedUser = useState<String?>(lead.assignedTo);
    final isSaving = useState(false);

    return AlertDialog(
      title: const Text('Transfer Lead'),
      content: asyncUsers.when(
        loading: () => const SizedBox(
          height: 100,
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (err, stack) => AppErrorView(
          error: err,
          compact: true,
          onRetry: () => ref.invalidate(crmUsersProvider),
        ),
        data: (users) {
          final salesStaff = users.where((u) => u.role == 'sales').toList();
          return DropdownButtonFormField<String?>(
            initialValue: selectedUser.value,
            decoration: const InputDecoration(
              labelText: 'Select Sales Executive',
            ),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('Unassigned'),
              ),
              ...salesStaff.map(
                (u) =>
                    DropdownMenuItem<String?>(value: u.id, child: Text(u.name)),
              ),
            ],
            onChanged: (val) => selectedUser.value = val,
          );
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: isSaving.value
              ? null
              : () async {
                  isSaving.value = true;
                  try {
                    final dio = ref.read(dioProvider);
                    await dio.put(
                      '/leads/${lead.id}',
                      data: {'assignedTo': selectedUser.value},
                    );
                    onSaved();
                    if (context.mounted) {
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Lead reassigned successfully!'),
                        ),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      showErrorSnackBar(context, e);
                    }
                  } finally {
                    if (context.mounted) isSaving.value = false;
                  }
                },
          child: const Text('Transfer'),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────
//  Add Activity Log Dialog
// ─────────────────────────────────────────────────────────
class _AddActivityLogDialog extends HookConsumerWidget {
  final String leadId;
  final String initialType;
  final VoidCallback onSaved;

  const _AddActivityLogDialog({
    required this.leadId,
    required this.initialType,
    required this.onSaved,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = useState(initialType);
    final remarkCtrl = useTextEditingController();
    final callResponse = useState('Connected');
    // How the follow-up is done (call / WhatsApp / visit / meeting / other) — shown on the Marketing Lead Report's Follow-ups.
    final channel = useState('call');
    final status = useState('Pending');
    final scheduledDate = useState(DateTime.now());
    final leadStatus = useState<String?>('Follow-up');
    final isSaving = useState(false);
    // Executives' "Lost" goes to the sales manager for approval (server-side
    // workflow); reviewers close it directly. Mirrors the Leads outcome dialog.
    final canReviewLost = isLostReviewer(ref.watch(authSessionProvider)?.role);

    Future<void> pickDateTime() async {
      final pickedDate = await showDatePicker(
        context: context,
        initialDate: scheduledDate.value,
        firstDate: DateTime(2015),
        lastDate: DateTime(2100),
      );
      if (pickedDate == null) return;
      if (!context.mounted) return;
      final pickedTime = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(scheduledDate.value),
      );
      if (pickedTime == null) return;
      scheduledDate.value = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime.hour,
        pickedTime.minute,
      );
    }

    return AlertDialog(
      title: const Text('Add Activity Log'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: type.value,
              decoration: const InputDecoration(labelText: 'Log Type'),
              items: const [
                DropdownMenuItem(value: 'followup', child: Text('Followup')),
                DropdownMenuItem(value: 'call', child: Text('Call History')),
                DropdownMenuItem(
                  value: 'activity',
                  child: Text('Activities/Remarks'),
                ),
              ],
              onChanged: (val) {
                if (val != null) {
                  type.value = val;
                  // Auto defaults
                  if (val == 'followup') {
                    status.value = 'Pending';
                    leadStatus.value = 'Follow-up';
                  } else {
                    status.value = 'Completed';
                    leadStatus.value = null;
                  }
                }
              },
            ),
            12.h,
            InkWell(
              onTap: pickDateTime,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Scheduled Time',
                  prefixIcon: Icon(Icons.calendar_today_outlined),
                ),
                child: Text(_fmtDateTime(scheduledDate.value)),
              ),
            ),
            if (type.value == 'followup') ...[
              12.h,
              DropdownButtonFormField<String>(
                key: const Key('followup_channel'),
                initialValue: channel.value,
                decoration: const InputDecoration(labelText: 'Follow-up By'),
                items: [
                  for (final c in kFollowUpChannels)
                    DropdownMenuItem(value: c.$1, child: Text(c.$2)),
                ],
                onChanged: (val) => channel.value = val ?? channel.value,
              ),
            ],
            if (type.value == 'call') ...[
              12.h,
              DropdownButtonFormField<String>(
                initialValue: callResponse.value,
                decoration: const InputDecoration(labelText: 'Call Response'),
                items: const [
                  DropdownMenuItem(
                    value: 'Connected',
                    child: Text('Connected'),
                  ),
                  DropdownMenuItem(
                    value: 'No Answer',
                    child: Text('No Answer'),
                  ),
                  DropdownMenuItem(value: 'Busy', child: Text('Busy')),
                  DropdownMenuItem(
                    value: 'Switched Off',
                    child: Text('Switched Off'),
                  ),
                ],
                onChanged: (val) => callResponse.value = val!,
              ),
            ],
            12.h,
            DropdownButtonFormField<String>(
              initialValue: status.value,
              decoration: const InputDecoration(labelText: 'Log Status'),
              items: const [
                DropdownMenuItem(value: 'Pending', child: Text('Pending')),
                DropdownMenuItem(value: 'Completed', child: Text('Completed')),
                DropdownMenuItem(value: 'Cancelled', child: Text('Cancelled')),
              ],
              onChanged: (val) => status.value = val!,
            ),
            12.h,
            DropdownButtonFormField<String?>(
              initialValue: leadStatus.value,
              decoration: const InputDecoration(
                labelText: 'Change Lead Status To',
                helperText: 'Select to update current lead status',
              ),
              items: [
                const DropdownMenuItem(value: null, child: Text('Do Not Change')),
                const DropdownMenuItem(value: 'New', child: Text('New')),
                const DropdownMenuItem(value: 'Contacted', child: Text('Contacted')),
                const DropdownMenuItem(value: 'Follow-up', child: Text('Follow-up')),
                const DropdownMenuItem(value: 'Converted', child: Text('Converted')),
                DropdownMenuItem(
                  value: 'Lost',
                  child: Text(canReviewLost
                      ? 'Lost'
                      : 'Lost (needs manager approval)'),
                ),
              ],
              onChanged: (val) => leadStatus.value = val,
            ),
            12.h,
            TextFormField(
              controller: remarkCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Remark / Notes',
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: isSaving.value
              ? null
              : () async {
                  if (remarkCtrl.text.trim().isEmpty &&
                      type.value == 'activity') {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Remark is required for activities.'),
                      ),
                    );
                    return;
                  }
                  // Marking a lead Lost must record why — the remark is used as
                  // the reason, so it can't be blank.
                  if (leadStatus.value == 'Lost' &&
                      remarkCtrl.text.trim().isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Enter a remark/reason before marking this lead as Lost',
                        ),
                      ),
                    );
                    return;
                  }
                  isSaving.value = true;
                  try {
                    await ref.read(leadActivityServiceProvider).createActivity(
                      leadId,
                      {
                        'type': type.value,
                        'scheduledDate': scheduledDate.value.toIso8601String(),
                        'remark': remarkCtrl.text.trim(),
                        'status': status.value,
                        'callResponse': type.value == 'call'
                            ? callResponse.value
                            : 'N/A',
                        if (type.value == 'followup') 'channel': channel.value,
                        'leadStatus': leadStatus.value,
                        if (leadStatus.value == 'Lost')
                          'reason': remarkCtrl.text.trim(),
                      },
                    );
                    onSaved();
                    if (context.mounted) {
                      final sentForApproval =
                          leadStatus.value == 'Lost' && !canReviewLost;
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(sentForApproval
                              ? 'Log saved — Lost request sent to the sales manager for approval'
                              : 'Log entry saved successfully!'),
                        ),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      showErrorSnackBar(context, e);
                    }
                  } finally {
                    if (context.mounted) isSaving.value = false;
                  }
                },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
