import 'package:flutter/material.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/utils/lead_priority.dart';
import 'package:nizan_crm/core/utils/phone_utils.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:dio/dio.dart';
import 'package:go_router/go_router.dart';
import 'package:nizan_crm/core/services/followup_alarm_service.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:nizan_crm/core/extensions/space_extension.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/core/utils/responsive_builder.dart';
import 'package:nizan_crm/core/utils/dashboard_report_service.dart';
import 'package:nizan_crm/core/utils/report_range.dart';
import 'package:nizan_crm/core/widgets/report_range_dialog.dart';
import 'package:nizan_crm/features/sales/controllers/lead_controller.dart';
import 'package:nizan_crm/features/sales/data/lead.dart';
import 'package:nizan_crm/features/sales/presentation/widgets/lead_cluster_popup.dart';
import 'package:nizan_crm/features/sales/presentation/widgets/lead_advanced_filters.dart';
import 'package:nizan_crm/features/sales/presentation/widgets/lead_demand_view.dart';
import 'package:nizan_crm/features/sales/utils/lead_excel_export.dart';
import 'package:nizan_crm/features/sales/utils/lead_conversion.dart';
import 'package:nizan_crm/features/sales/utils/lead_pincode.dart';
import 'package:nizan_crm/core/models/district.dart';
import 'package:nizan_crm/core/widgets/pincode_field.dart';
import 'package:nizan_crm/services/district_service.dart';
import 'package:nizan_crm/features/marketing/services/campaign_service.dart';
import 'package:nizan_crm/features/marketing/data/market_models.dart';
import 'package:nizan_crm/features/marketing/services/market_service.dart';
import 'package:nizan_crm/providers/dio_provider.dart';
import 'package:nizan_crm/services/user_service.dart';
import 'package:image_picker/image_picker.dart';

import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/state/data_refresh.dart';
import 'package:nizan_crm/features/booking_intel/presentation/widgets/level_style.dart' show DateLevelChip, leadDayQuery;

// ─────────────────────────────────────────────────────────
//  Smart-paste parser
// ─────────────────────────────────────────────────────────
class _ParsedLead {
  final String name;
  final String phone;
  final String location;
  final String source;
  final String leadType;
  final String remarks;
  final String pincode;
  final DateTime? enquiryDate;

  const _ParsedLead({
    this.name = '',
    this.phone = '',
    this.location = '',
    this.source = '',
    this.leadType = '',
    this.remarks = '',
    this.pincode = '',
    this.enquiryDate,
  });
}

_ParsedLead _parseClipboardText(String raw) {
  String name = '';
  String phone = '';
  String location = '';
  String source = '';
  String leadType = '';
  String remarks = '';
  String pincode = '';
  DateTime? enquiryDate;

  final lines = raw.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();

  for (final line in lines) {
    final phoneMatch = RegExp(r'[\+\d][\d\s\-]{7,14}').firstMatch(line);
    if (phoneMatch != null && phone.isEmpty) {
      phone = phoneMatch.group(0)!.replaceAll(RegExp(r'\s'), '');
    }

    if (enquiryDate == null) {
      final dateMatch = RegExp(
        r'(\d{1,2})[\/\-\.](\d{1,2})[\/\-\.](\d{2,4})',
      ).firstMatch(line);
      if (dateMatch != null) {
        try {
          final d = int.parse(dateMatch.group(1)!);
          final m = int.parse(dateMatch.group(2)!);
          var y = int.parse(dateMatch.group(3)!);
          if (y < 100) y += 2000;
          enquiryDate = DateTime(y, m, d);
        } catch (_) {}
      }
    }

    final kvMatch = RegExp(r'^([^:：]+)[：:]\s*(.+)$').firstMatch(line);
    if (kvMatch != null) {
      final key = kvMatch.group(1)!.toLowerCase().trim();
      final value = kvMatch.group(2)!.trim();
      if (_matchKey(key, ['name', 'client', 'bride', 'groom', 'customer', 'person'])) {
        name = value;
      } else if (_matchKey(key, ['phone', 'mobile', 'number', 'contact', 'whatsapp', 'ph'])) {
        phone = value.replaceAll(RegExp(r'\s'), '');
      } else if (isPincodeLabel(key)) {
        pincode = pincodeIn(value) ?? pincode;
      } else if (_matchKey(key, ['location', 'place', 'venue', 'address', 'area', 'city'])) {
        location = value;
        // an address often ends with its pincode
        if (pincode.isEmpty) pincode = pincodeIn(value) ?? '';
      } else if (_matchKey(key, ['source', 'via', 'referred', 'from', 'channel'])) {
        source = value;
      } else if (_matchKey(key, ['type', 'lead type', 'category', 'event type', 'service'])) {
        leadType = value;
      } else if (_matchKey(key, ['remark', 'note', 'comment', 'detail', 'info'])) {
        remarks = value;
      }
    } else if (name.isEmpty && line.length > 2 && line.length < 60) {
      if (!RegExp(r'\d').hasMatch(line) && !line.contains('@')) {
        name = line;
      }
    }
  }

  if (location.isEmpty) {
    for (final line in lines) {
      if (line != name && !line.contains(phone) && line.length < 40 && !RegExp(r'^\d').hasMatch(line)) {
        location = line;
        break;
      }
    }
  }

  return _ParsedLead(
    name: name,
    phone: phone,
    location: location,
    source: source,
    leadType: leadType,
    remarks: remarks,
    pincode: pincode,
    enquiryDate: enquiryDate,
  );
}

bool _matchKey(String key, List<String> options) =>
    options.any((o) => key.contains(o));

/// Statuses a user picks directly when creating/editing a lead. "Lost" is NOT
/// here — it goes through the lost-approval flow in the outcome dialog. So do
/// the system states "Pending Lost Approval" and "Converted".
const List<String> kLeadStatuses = ['New', 'Contacted', 'Follow-up'];

/// Outcome-dialog options: the pickers PLUS Lost (which triggers the approval).
const List<String> kOutcomeStatuses = [...kLeadStatuses, 'Lost'];

/// Every status a lead can be in (for filters, badges, colours).
const List<String> kAllLeadStatuses = [
  'New',
  'Contacted',
  'Follow-up',
  'Pending Lost Approval',
  'Lost',
  'Converted',
];
const List<String> kLeadStatusFilters = ['All', ...kAllLeadStatuses];

/// Event types (replaces the old free-text Lead Type).
const List<String> kEventTypes = [
  'Wedding',
  'Reception',
  'Engagement',
  'Haldi',
  'Mehendi',
  'Sangeet',
  'Baby Shower',
  'Birthday',
  'Corporate Event',
  'Photoshoot',
  'Fashion Show',
  'Celebrity Event',
  'Housewarming',
  'Other',
];

/// The four lead sources (the user, 2026-12-08) — the only ones a lead can be given. Default is WhatsApp.
/// Older leads keep the source they were saved with; it shows here (and in every report) as one of the four — the same rule as the
/// backend's utils/marketingLeadStages.js normalizeLeadSource.
const String kDefaultLeadSource = 'WhatsApp';

const List<String> kLeadSources = [
  'Instagram',
  'WhatsApp',
  'Profile Awareness',
  'Meta Ad',
];

const List<String> kLeadSourceFilters = ['All', ...kLeadSources];

/// Any source text (one of the four, an older spelling, or what a paste found) → one of the four:
/// both Instagram pages → Instagram · paid ads, trial campaigns, Meta / Facebook → Meta Ad · WhatsApp (and nothing) → WhatsApp ·
/// YouTube, reference, walk-in, the website form and anything else → Profile Awareness.
String coerceLeadSource(String? s) {
  if (s == null || s.trim().isEmpty) return kDefaultLeadSource;
  final trimmed = s.trim();
  if (kLeadSources.contains(trimmed)) return trimmed;
  final lower = trimmed.toLowerCase();
  if (lower.contains('whatsapp') || lower == 'wa') return 'WhatsApp';
  if (lower.contains('awareness')) return 'Profile Awareness';
  final instagram = RegExp(r'\b(ig|instagram)\b').hasMatch(lower) || lower.contains('ig leads');
  // Whole word "ad"/"ads" — a bare contains('ad') also matched "leads" (a legacy "Instagram Leads" became Paid Ads).
  final ad = lower.contains('paid') || RegExp(r'\bads?\b').hasMatch(lower);
  if (instagram && ad) return 'Meta Ad';
  if (instagram) return 'Instagram';
  if (ad || lower.contains('trial') || lower.contains('meta') || lower.contains('facebook')) return 'Meta Ad';
  return 'Profile Awareness';
}

/// Map a possibly-legacy status onto a selectable one so a status dropdown
/// never gets a `value` that isn't among its items (which would assert).
String coerceLeadStatus(String s) => kLeadStatuses.contains(s) ? s : 'Contacted';

/// Everyone on the sales team, for the "Assign Sales Executive" and
/// salesperson-filter dropdowns (not only the plain 'sales' role).
bool isSalesTeamRole(String? role) =>
    const {'sales', 'sales_executive', 'sales_manager'}.contains((role ?? '').trim().toLowerCase());

/// Roles allowed to approve/reject a lost-lead request. Mirrors the backend
/// `LOST_REVIEWER_ROLES` in leadController.js — keep the two in sync.
const Set<String> kLostReviewerRoles = {
  'admin',
  'manager',
  'sales_manager',
  'regional_manager',
};

bool isLostReviewer(String? role) =>
    role != null && kLostReviewerRoles.contains(role);

String _fmtDate(DateTime d) {
  const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
  return '${d.day.toString().padLeft(2, '0')}-${months[d.month - 1]}-${d.year}';
}

/// 120000 → "1,20,000" (the grouping the team reads); paise only when there are some.
String _fmtBudget(double v) {
  final whole = v.truncate().toString();
  final tail = whole.length > 3 ? whole.substring(whole.length - 3) : whole;
  var head = whole.length > 3 ? whole.substring(0, whole.length - 3) : '';
  final groups = <String>[];
  while (head.length > 2) {
    groups.insert(0, head.substring(head.length - 2));
    head = head.substring(0, head.length - 2);
  }
  if (head.isNotEmpty) groups.insert(0, head);
  final paise = ((v - v.truncate()) * 100).round();
  return [...groups, tail].join(',') + (paise == 0 ? '' : '.${paise.toString().padLeft(2, '0')}');
}

String _fmtDateTime(DateTime d) {
  const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
  final hour = d.hour > 12 ? d.hour - 12 : (d.hour == 0 ? 12 : d.hour);
  final amPm = d.hour >= 12 ? 'PM' : 'AM';
  final min = d.minute.toString().padLeft(2, '0');
  return '${d.day.toString().padLeft(2, '0')}-${months[d.month - 1]}-${d.year}  $hour:$min $amPm';
}

// Reads the "[Reminder set for N minutes prior]" tag that the Record-Outcome
// dialog writes into a lead's remarks, so reconcile() can re-arm the alarm with
// the same offset (0 if none). Uses the LAST tag if several ever accumulate.
int _reminderMinutesFromRemarks(String remarks) {
  final matches =
      RegExp(r'\[Reminder set for (\d+) minutes prior\]').allMatches(remarks);
  if (matches.isEmpty) return 0;
  return int.tryParse(matches.last.group(1) ?? '') ?? 0;
}

// ─────────────────────────────────────────────────────────
//  Status color helper (top-level so shared everywhere)
// ─────────────────────────────────────────────────────────
Color _statusColor(String status) {
  switch (status.toLowerCase()) {
    case 'converted': return const Color(0xFF22C55E);
    case 'lost':      return const Color(0xFFEF4444);
    case 'pending lost approval': return const Color(0xFFB45309); // amber-700
    case 'contacted': return const Color(0xFF3B82F6);
    case 'qualified': return const Color(0xFF14B8A6);
    case 'follow-up': return const Color(0xFFF97316);
    default:          return const Color(0xFFF97316);
  }
}

// ─────────────────────────────────────────────────────────
//  Call helper
// ─────────────────────────────────────────────────────────
Future<void> _launchCall(BuildContext context, String phone) async {
  final cleaned = phone.replaceAll(RegExp(r'[\s\-]'), '');
  if (cleaned.isEmpty) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No phone number available')),
      );
    }
    return;
  }
  final uri = Uri.parse('tel:$cleaned');
  if (await canLaunchUrl(uri)) {
    await launchUrl(uri);
  } else {
    if (context.mounted) {
      showErrorSnackBar(context, null, fallback: 'Cannot launch call to $cleaned');
    }
  }
}

// ─────────────────────────────────────────────────────────
//  Screen
// ─────────────────────────────────────────────────────────
// Header chip that reopens the demand-alert popup (25+ leads, same date + place).
Widget _clusterBadge(
    BuildContext context, WidgetRef ref, CrmTheme crm, List<LeadCluster> clusters) {
  return InkWell(
    borderRadius: BorderRadius.circular(100),
    onTap: () => showLeadClusterPopup(context, ref, clusters),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: crm.warning.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: crm.warning.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.groups_2_rounded, size: 15, color: crm.warning),
          const SizedBox(width: 5),
          Text(
            clusters.length == 1
                ? '1 demand alert'
                : '${clusters.length} demand alerts',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: crm.warning),
          ),
        ],
      ),
    ),
  );
}

class SalesLeadsScreen extends HookConsumerWidget {
  const SalesLeadsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final isMobile = ResponsiveBuilder.isMobile(context);
    final isDesktop = ResponsiveBuilder.isDesktop(context);

    final currentPage = useState(1);
    final searchQuery = useState('');
    final searchCtrl = useTextEditingController();
    final selectedStatus = useState('All');
    final selectedSource = useState('All');
    final selectedSalesperson = useState('All');
    final selectedMonth = useState('All');
    // event dates, priority, event type, place, campaign, budget, booked, follow-up (the Advanced filters dialog)
    final advanced = useState(const AdvancedLeadFilter());

    final monthOptions = useMemoized(() {
      final options = <Map<String, String>>[{'label': 'All Months', 'value': 'All'}];
      final now = DateTime.now();
      for (int i = 0; i < 12; i++) {
        final d = DateTime(now.year, now.month - i, 1);
        final label = '${['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'][d.month - 1]} ${d.year}';
        final value = '${d.year}-${d.month.toString().padLeft(2, '0')}';
        options.add({'label': label, 'value': value});
      }
      return options;
    });

    final session = ref.watch(authSessionProvider);
    // Who may filter leads by salesperson: admins, CRM, and ANY manager —
    // including a Sales Manager (role 'sales_manager') or regional manager, plus
    // a sales department head. Salespeople (role 'sales') are scoped to their own
    // leads server-side, so they don't get this filter.
    final canFilterBySalesperson = session != null &&
        (session.role == 'admin' ||
            session.role == 'crm' ||
            session.role.endsWith('manager') || // manager, sales_manager, regional_manager
            session.isDepartmentHead);
    final asyncUsers = ref.watch(crmUsersProvider);

    // Debounce search input
    useEffect(() {
      currentPage.value = 1; // Reset to page 1 on search change
      return null;
    }, [searchQuery.value]);

    // Arm on-device follow-up alarms once when the leads screen opens: request
    // the Android permissions, then (re)schedule a full-screen alarm for every
    // upcoming Follow-up lead. Reconcile clears stale ones first. Android-only;
    // a no-op elsewhere.
    useEffect(() {
      // Follow-up alarms are a personal salesperson tool. Only the 'sales' role
      // has its leads scoped to itself by the backend; for a manager/admin the
      // list is EVERYONE's leads, so arming an alarm per lead would be wrong.
      if (session?.role != 'sales') return null;
      Future.microtask(() async {
        try {
          await FollowUpAlarmService.instance.requestPermissions();
          final res = await ref
              .read(leadServiceProvider)
              .getLeads(LeadFilter(page: 1, limit: 2000, status: 'Follow-up'));
          final reminders = <FollowUpReminder>[
            for (final l in res.items)
              if (l.followUpDate != null)
                FollowUpReminder(
                  leadId: l.id,
                  name: l.name,
                  phone: l.phone,
                  followUpAt: l.followUpDate!,
                  reminderMinutes: _reminderMinutesFromRemarks(l.remarks),
                ),
          ];
          await FollowUpAlarmService.instance.reconcile(reminders);
        } catch (_) {
          // best-effort — alarms just won't be armed this session
        }
      });
      return null;
    }, const []);

    final filter = LeadFilter(
      page: currentPage.value,
      limit: 20,
      search: searchQuery.value,
      status: selectedStatus.value,
      source: selectedSource.value,
      salesperson: selectedSalesperson.value,
      month: selectedMonth.value,
      advanced: advanced.value,
    );

    final asyncPaginatedLeads = ref.watch(paginatedLeadsProvider(filter));

    // ── Demand alert: 25+ leads sharing the same event date + place ──
    // Auto-pop once per visit; the header badge reopens it on demand.
    final clustersAsync = ref.watch(leadClustersProvider);
    final clusters = clustersAsync.asData?.value ?? const <LeadCluster>[];
    final clusterPopupShown = useRef(false);
    if (clusters.isNotEmpty && !clusterPopupShown.value) {
      clusterPopupShown.value = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        showLeadClusterPopup(context, ref, clusters);
      });
    }

    /// Every filter on, in words — said on a downloaded file so it shows which leads it holds.
    List<String> filtersInWords(AdvancedLeadFilter adv) {
      final staff = selectedSalesperson.value;
      final staffName = staff == 'All' || staff == 'Unassigned'
          ? staff
          : (asyncUsers.value?.where((u) => u.id == staff).map((u) => u.name).firstOrNull ?? 'one salesperson');
      final month = monthOptions.where((o) => o['value'] == selectedMonth.value).map((o) => o['label']).firstOrNull;
      return [
        if (selectedStatus.value != 'All') 'Status: ${selectedStatus.value}',
        if (selectedSource.value != 'All') 'Source: ${selectedSource.value}',
        if (staff != 'All') 'Staff: $staffName',
        if (selectedMonth.value != 'All') 'Came in: ${month ?? selectedMonth.value}',
        if (searchQuery.value.isNotEmpty) 'Search: "${searchQuery.value}"',
        for (final (_, label) in adv.parts) label,
      ];
    }

    /// Download the leads the filters show (all of them, not one page): Excel with every column, or the PDF report.
    Future<void> downloadLeads(AdvancedLeadFilter adv, String format) => _runWithReportLoader(
          context: context,
          crmColors: crm,
          action: () async {
            final res = await ref.read(leadServiceProvider).getLeads(LeadFilter(
                  page: 1,
                  limit: 10000,
                  search: searchQuery.value,
                  status: selectedStatus.value,
                  source: selectedSource.value,
                  salesperson: selectedSalesperson.value,
                  month: selectedMonth.value,
                  advanced: adv,
                ));
            final users = asyncUsers.value ?? const [];
            final tag = 'filtered-${leadFileTag(DateTime.now())}';
            if (format == 'pdf') {
              await downloadLeadsReport(
                leads: res.items,
                statusFilter: selectedStatus.value,
                sourceFilter: selectedSource.value,
                searchQuery: searchQuery.value,
                users: users,
                fileTag: tag,
                filtersNote: pdfSafe(adv.parts.map((p) => p.$2).join(' · ')),
              );
            } else {
              final campaigns = ref.read(campaignOptionsProvider).value ?? const [];
              final bytes = leadsXlsx(
                res.items,
                userNames: {for (final u in users) u.id: u.name},
                campaignNames: {for (final c in campaigns) c.id: c.title},
                filters: filtersInWords(adv),
              );
              await ref.read(leadXlsxSaverProvider)('leads-$tag.xlsx', bytes);
            }
          },
        );

    void onFilterChange<T>(ValueNotifier<T> notifier, T newValue) {
      if (notifier.value != newValue) {
        notifier.value = newValue;
        currentPage.value = 1; // Reset to page 1 on any filter change
      }
    }

    // the top of the page, above the stats
    final head = <Widget>[
            const _AddLeadCard(),
            24.h,
            // On mobile the app bar already shows "Leads Management", so keep the
            // in-body header compact and drop the redundant subtitle.
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    'All Leads',
                    style: (isMobile
                            ? Theme.of(context).textTheme.titleLarge
                            : Theme.of(context).textTheme.headlineSmall)
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                if (clusters.isNotEmpty) _clusterBadge(context, ref, crm, clusters),
              ],
            ),
            if (!isMobile) ...[
              8.h,
              Text(
                'Track and manage all potential customer inquiries.',
                style: TextStyle(color: crm.textSecondary),
              ),
            ],
            20.h,
    ];
    // Phones (audit row 27): a sliver, so the lead cards are built as they scroll in.
    Widget asSliver(Widget box) => isMobile ? SliverToBoxAdapter(child: box) : box;
    final leadsPart = asyncPaginatedLeads.when(
              loading: () => asSliver(const Center(child: Padding(
                padding: EdgeInsets.all(32.0),
                child: CircularProgressIndicator(),
              ))),
              error: (err, stack) => asSliver(AppErrorView(
                error: err,
                compact: true,
                onRetry: () => ref.invalidate(paginatedLeadsProvider(filter)),
              )),
              data: (paginated) {
                final leads = paginated.items;

                Future<void> exportLeadsReport() async {
                  // which dates: the month on screen (or all time) to begin with, or any days
                  final monthOnScreen = selectedMonth.value;
                  final shownDays = monthOnScreen == 'All' ? ReportRange.all() : monthRange(DateTime.tryParse('$monthOnScreen-01') ?? DateTime.now());
                  final range = await showReportRangeDialog(
                    context,
                    title: 'Export leads for which dates?',
                    subtitle: 'By the date the lead came in, with the status, source, salesperson and search filters you have set.',
                    initial: shownDays,
                    allowAll: true,
                  );
                  if (range == null || !context.mounted) return;
                  await _runWithReportLoader(
                    context: context,
                    crmColors: crm,
                    action: () async {
                      // Fetch all matching leads for the report, ignoring pagination. The dates are applied here, to the day each lead
                      // came in, so any days can be asked for — not only a whole month.
                      final allLeadsResponse = await ref.read(leadServiceProvider).getLeads(
                        LeadFilter(
                          page: 1,
                          limit: 10000,
                          search: searchQuery.value,
                          status: selectedStatus.value,
                          source: selectedSource.value,
                          salesperson: selectedSalesperson.value,
                          month: 'All',
                          advanced: advanced.value,
                        )
                      );

                      await downloadLeadsReport(
                        leads: filterByRange(allLeadsResponse.items, (l) => l.leadDate, range),
                        statusFilter: selectedStatus.value,
                        sourceFilter: selectedSource.value,
                        searchQuery: searchQuery.value,
                        users: asyncUsers.value ?? [],
                        periodLabel: range.label,
                        fileTag: range.fileTag,
                      );
                    },
                  );
                }

                final above = <Widget>[
                    // Stats for all matching leads; each card doubles as a
                    // one-tap status filter.
                    _LeadStatsRow(
                      stats: paginated.stats ?? {},
                      activeStatus: selectedStatus.value,
                      onSelect: (v) {
                        selectedStatus.value = v;
                        currentPage.value = 1;
                      },
                    ),
                    16.h,
                    // Follow-up management widgets: Today's / Pending / Completed / Overdue.
                    _FollowUpStatsRow(stats: paginated.stats ?? {}),
                    24.h,
                    // Filter Bar
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: crm.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: crm.border),
                      ),
                      child: isMobile
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                TextFormField(
                                  controller: searchCtrl,
                                  onFieldSubmitted: (value) => onFilterChange(searchQuery, value.trim()),
                                  decoration: InputDecoration(
                                    hintText: 'Search leads...',
                                    hintStyle: TextStyle(color: crm.textSecondary, fontSize: 14),
                                    prefixIcon: const Icon(Icons.search, size: 20),
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    isDense: true,
                                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                                    suffixIcon: searchQuery.value.isEmpty
                                        ? IconButton(
                                            onPressed: () => onFilterChange(searchQuery, searchCtrl.text.trim()),
                                            icon: const Icon(Icons.search, size: 20),
                                          )
                                        : Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              IconButton(
                                                onPressed: () => onFilterChange(searchQuery, searchCtrl.text.trim()),
                                                icon: const Icon(Icons.search, size: 20),
                                              ),
                                              IconButton(
                                                onPressed: () {
                                                  searchCtrl.clear();
                                                  onFilterChange(searchQuery, '');
                                                },
                                                icon: const Icon(Icons.close, size: 20),
                                              ),
                                            ],
                                          ),
                                  ),
                                ),
                                const Divider(),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Flexible(
                                      child: DropdownButton<String>(
                                        value: selectedStatus.value,
                                        isExpanded: true,
                                        onChanged: (val) {
                                          if (val != null) onFilterChange(selectedStatus, val);
                                        },
                                        items: kLeadStatusFilters.map((s) {
                                          return DropdownMenuItem(
                                            value: s,
                                            child: Text(s == 'All' ? 'All Statuses' : s, style: const TextStyle(fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis),
                                          );
                                        }).toList(),
                                        style: TextStyle(color: crm.textPrimary, fontSize: 14, fontWeight: FontWeight.bold),
                                        underline: const SizedBox(),
                                        icon: const Icon(Icons.keyboard_arrow_down),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: DropdownButton<String>(
                                        value: selectedSource.value,
                                        isExpanded: true,
                                        onChanged: (val) {
                                          if (val != null) onFilterChange(selectedSource, val);
                                        },
                                        items: kLeadSourceFilters.map((s) {
                                          return DropdownMenuItem(
                                            value: s,
                                            child: Text(s == 'All' ? 'All Sources' : s, style: const TextStyle(fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis),
                                          );
                                        }).toList(),
                                        style: TextStyle(color: crm.textPrimary, fontSize: 14, fontWeight: FontWeight.bold),
                                        underline: const SizedBox(),
                                        icon: const Icon(Icons.keyboard_arrow_down),
                                      ),
                                    ),
                                  ],
                                ),
                                const Divider(),
                                DropdownButton<String>(
                                  value: selectedMonth.value,
                                  isExpanded: true,
                                  onChanged: (val) {
                                    if (val != null) onFilterChange(selectedMonth, val);
                                  },
                                  items: monthOptions.map((opt) {
                                    return DropdownMenuItem(
                                      value: opt['value'],
                                      child: Text(opt['label']!, style: const TextStyle(fontWeight: FontWeight.bold)),
                                    );
                                  }).toList(),
                                  style: TextStyle(color: crm.textPrimary, fontSize: 14, fontWeight: FontWeight.bold),
                                  underline: const SizedBox(),
                                  icon: const Icon(Icons.keyboard_arrow_down),
                                ),
                                if (canFilterBySalesperson) ...[
                                  const Divider(),
                                  DropdownButton<String>(
                                    value: selectedSalesperson.value,
                                    isExpanded: true,
                                    onChanged: (val) {
                                      if (val != null) onFilterChange(selectedSalesperson, val);
                                    },
                                    items: [
                                      const DropdownMenuItem(
                                        value: 'All',
                                        child: Text('All Staff', style: TextStyle(fontWeight: FontWeight.bold)),
                                      ),
                                      const DropdownMenuItem(
                                        value: 'Unassigned',
                                        child: Text('Unassigned', style: TextStyle(fontWeight: FontWeight.bold)),
                                      ),
                                      ...asyncUsers.value
                                              ?.where((u) => isSalesTeamRole(u.role))
                                              .map((u) => DropdownMenuItem(
                                                    value: u.id,
                                                    child: Text(u.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                                                  ))
                                              .toList() ??
                                          [],
                                    ],
                                    style: TextStyle(color: crm.textPrimary, fontSize: 14, fontWeight: FontWeight.bold),
                                    underline: const SizedBox(),
                                    icon: const Icon(Icons.keyboard_arrow_down),
                                  ),
                                ],
                                const SizedBox(height: 8),
                                ElevatedButton.icon(
                                  onPressed: exportLeadsReport,
                                  icon: const Icon(Icons.download_rounded, size: 18),
                                  label: const Text('Export Leads'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: crm.primary,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(vertical: 12),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    elevation: 0,
                                  ),
                                ),
                              ],
                            )
                          : Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: searchCtrl,
                                    onFieldSubmitted: (value) => onFilterChange(searchQuery, value.trim()),
                                    decoration: InputDecoration(
                                      hintText: 'Search leads (name, phone, location)...',
                                      hintStyle: TextStyle(color: crm.textSecondary, fontSize: 14),
                                      prefixIcon: const Icon(Icons.search, size: 20),
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none,
                                      isDense: true,
                                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                                      suffixIcon: searchQuery.value.isEmpty
                                          ? IconButton(
                                              onPressed: () => onFilterChange(searchQuery, searchCtrl.text.trim()),
                                              icon: const Icon(Icons.search, size: 20),
                                            )
                                          : Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                IconButton(
                                                  onPressed: () => onFilterChange(searchQuery, searchCtrl.text.trim()),
                                                  icon: const Icon(Icons.search, size: 20),
                                                ),
                                                IconButton(
                                                  onPressed: () {
                                                    searchCtrl.clear();
                                                    onFilterChange(searchQuery, '');
                                                  },
                                                  icon: const Icon(Icons.close, size: 20),
                                                ),
                                              ],
                                            ),
                                    ),
                                  ),
                                ),
                                Container(width: 1, height: 24, color: crm.border, margin: const EdgeInsets.symmetric(horizontal: 16)),
                                DropdownButton<String>(
                                  value: selectedStatus.value,
                                  onChanged: (val) {
                                    if (val != null) onFilterChange(selectedStatus, val);
                                  },
                                  items: kLeadStatusFilters.map((s) {
                                    return DropdownMenuItem(
                                      value: s,
                                      child: Text(s == 'All' ? 'All Statuses' : s, style: const TextStyle(fontWeight: FontWeight.bold)),
                                    );
                                  }).toList(),
                                  style: TextStyle(color: crm.textPrimary, fontSize: 14, fontWeight: FontWeight.bold),
                                  underline: const SizedBox(),
                                  icon: const Icon(Icons.keyboard_arrow_down),
                                ),
                                Container(width: 1, height: 24, color: crm.border, margin: const EdgeInsets.symmetric(horizontal: 16)),
                                DropdownButton<String>(
                                  value: selectedSource.value,
                                  onChanged: (val) {
                                    if (val != null) onFilterChange(selectedSource, val);
                                  },
                                  items: kLeadSourceFilters.map((s) {
                                    return DropdownMenuItem(
                                      value: s,
                                      child: Text(s == 'All' ? 'All Sources' : s, style: const TextStyle(fontWeight: FontWeight.bold)),
                                    );
                                  }).toList(),
                                  style: TextStyle(color: crm.textPrimary, fontSize: 14, fontWeight: FontWeight.bold),
                                  underline: const SizedBox(),
                                  icon: const Icon(Icons.keyboard_arrow_down),
                                ),
                                Container(width: 1, height: 24, color: crm.border, margin: const EdgeInsets.symmetric(horizontal: 16)),
                                DropdownButton<String>(
                                  value: selectedMonth.value,
                                  onChanged: (val) {
                                    if (val != null) onFilterChange(selectedMonth, val);
                                  },
                                  items: monthOptions.map((opt) {
                                    return DropdownMenuItem(
                                      value: opt['value'],
                                      child: Text(opt['label']!, style: const TextStyle(fontWeight: FontWeight.bold)),
                                    );
                                  }).toList(),
                                  style: TextStyle(color: crm.textPrimary, fontSize: 14, fontWeight: FontWeight.bold),
                                  underline: const SizedBox(),
                                  icon: const Icon(Icons.keyboard_arrow_down),
                                ),
                                if (canFilterBySalesperson) ...[
                                  Container(width: 1, height: 24, color: crm.border, margin: const EdgeInsets.symmetric(horizontal: 16)),
                                  DropdownButton<String>(
                                    value: selectedSalesperson.value,
                                    onChanged: (val) {
                                      if (val != null) onFilterChange(selectedSalesperson, val);
                                    },
                                    items: [
                                      const DropdownMenuItem(
                                        value: 'All',
                                        child: Text('All Staff', style: TextStyle(fontWeight: FontWeight.bold)),
                                      ),
                                      const DropdownMenuItem(
                                        value: 'Unassigned',
                                        child: Text('Unassigned', style: TextStyle(fontWeight: FontWeight.bold)),
                                      ),
                                      ...asyncUsers.value
                                              ?.where((u) => isSalesTeamRole(u.role))
                                              .map((u) => DropdownMenuItem(
                                                    value: u.id,
                                                    child: Text(u.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                                                  ))
                                              .toList() ??
                                          [],
                                    ],
                                    style: TextStyle(color: crm.textPrimary, fontSize: 14, fontWeight: FontWeight.bold),
                                    underline: const SizedBox(),
                                    icon: const Icon(Icons.keyboard_arrow_down),
                                  ),
                                ],
                                const SizedBox(width: 16),
                                ElevatedButton.icon(
                                  onPressed: exportLeadsReport,
                                  icon: const Icon(Icons.download_rounded, size: 18),
                                  label: const Text('Export Leads'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: crm.primary,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    elevation: 0,
                                  ),
                                ),
                              ],
                            ),
                    ),
                    12.h,
                    // Advanced filters + the most demanded event dates; one removable chip per filter on
                    LeadAdvancedBar(
                      advanced: advanced.value,
                      onOpen: () async {
                        final r = await showLeadAdvancedFilters(context, current: advanced.value, eventTypes: kEventTypes);
                        if (r == null) return;
                        onFilterChange<AdvancedLeadFilter>(advanced, r.filters);
                        if (r.download.isNotEmpty && context.mounted) await downloadLeads(r.filters, r.download);
                      },
                      onDemand: () async {
                        final pick = await showLeadDemand(
                          context,
                          listFiltersInWords: filtersInWords(const AdvancedLeadFilter()),
                          eventTypes: kEventTypes,
                          base: LeadFilter(
                            search: searchQuery.value,
                            status: selectedStatus.value,
                            source: selectedSource.value,
                            salesperson: selectedSalesperson.value,
                            month: selectedMonth.value,
                            advanced: advanced.value,
                          ),
                        );
                        if (pick == null) return;
                        // the Advanced filters changed in the popup come back to the list (its own event dates stay, unless a date was picked)
                        var adv = pick.filters?.withEventDates(advanced.value.eventFrom, advanced.value.eventTo) ?? advanced.value;
                        if (pick.from != null) adv = adv.withEventDates(pick.from, pick.to);
                        onFilterChange<AdvancedLeadFilter>(advanced, adv);
                        if (pick.place.isNotEmpty) {
                          searchCtrl.text = pick.place;
                          onFilterChange(searchQuery, pick.place);
                        }
                      },
                      onRemove: (k) => onFilterChange<AdvancedLeadFilter>(advanced, advanced.value.without(k)),
                      onClear: () => onFilterChange<AdvancedLeadFilter>(advanced, const AdvancedLeadFilter()),
                    ),
                    20.h,
                    // Lead count badge on mobile
                    if (isMobile) ...[  
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: crm.primary.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '${paginated.totalItems} total lead${paginated.totalItems == 1 ? '' : 's'}',
                                style: TextStyle(
                                  color: crm.primary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                ];
                    // Pagination Controls
                final pager = paginated.totalPages > 1
                    ? Padding(
                        padding: const EdgeInsets.only(top: 16.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.chevron_left),
                              onPressed: paginated.page > 1
                                  ? () => currentPage.value--
                                  : null,
                              color: crm.primary,
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16.0),
                              child: Text(
                                'Page ${paginated.page} of ${paginated.totalPages}',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: crm.textPrimary,
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.chevron_right),
                              onPressed: paginated.page < paginated.totalPages
                                  ? () => currentPage.value++
                                  : null,
                              color: crm.primary,
                            ),
                          ],
                        ),
                      )
                    : null;
                if (isMobile) {
                  return SliverMainAxisGroup(
                    slivers: [
                      SliverToBoxAdapter(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: above)),
                      _LeadsTable(leads: leads, isDesktop: isDesktop, sliver: true),
                      if (pager != null) SliverToBoxAdapter(child: pager),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ...above,
                    _LeadsTable(leads: leads, isDesktop: isDesktop),
                    ?pager,
                  ],
                );
              },
            );

    if (isMobile) {
      return Scaffold(
        body: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverMainAxisGroup(
                slivers: [
                  SliverToBoxAdapter(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: head)),
                  leadsPart,
                ],
              ),
            ),
          ],
        ),
      );
    }
    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [...head, leadsPart],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────
//  Add Lead Card  (with Smart Paste + responsive form)
// ─────────────────────────────────────────────────────────
class _AddLeadCard extends HookConsumerWidget {
  const _AddLeadCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isMobile = ResponsiveBuilder.isMobile(context);
    final isExpanded = useState(!isMobile); // collapsed by default on mobile
    final crm = context.crmColors;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: crm.border),
      ),
      child: Column(
        children: [
          // ── Header (always visible) ─────────────────────
          InkWell(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            onTap: isMobile ? () => isExpanded.value = !isExpanded.value : null,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isMobile ? 16 : 24,
                vertical: isMobile ? 14 : 20,
              ),
              child: Row(
                children: [
                  const Icon(Icons.person_add_alt_1_rounded, color: Color(0xFF6C63FF)),
                  12.w,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Add New Lead',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                        ),
                        if (!isMobile || isExpanded.value)
                          Text(
                            'Fill manually or paste from WhatsApp / clipboard',
                            style: TextStyle(color: crm.textSecondary, fontSize: 12),
                          ),
                      ],
                    ),
                  ),
                  if (isMobile)
                    Icon(
                      isExpanded.value
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      color: crm.textSecondary,
                    ),
                ],
              ),
            ),
          ),

          // ── Form (collapsible on mobile) ────────────────
          if (isExpanded.value)
            Padding(
              padding: EdgeInsets.fromLTRB(
                isMobile ? 16 : 24,
                0,
                isMobile ? 16 : 24,
                isMobile ? 20 : 24,
              ),
              child: const _LeadForm(),
            ),
        ],
      ),
    );
  }
}

/// Lays form fields into an aligned grid on desktop. Each field declares a
/// column span; a field that would overflow the current row starts a new one,
/// and the last row is padded so widths stay consistent.
class _FormGrid extends StatelessWidget {
  final List<(Widget, int)> fields;

  static const double gap = 16;

  const _FormGrid({required this.fields});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        // Four columns on a wide window, two on a narrow one, so fields never
        // squeeze below a usable width.
        final columns = c.maxWidth >= 1000 ? 4 : 2;
        return _buildGrid(columns);
      },
    );
  }

  Widget _buildGrid(int columns) {
    final rows = <List<(Widget, int)>>[];
    var current = <(Widget, int)>[];
    var used = 0;

    for (final f in fields) {
      final span = f.$2.clamp(1, columns);
      if (used + span > columns) {
        rows.add(current);
        current = [];
        used = 0;
      }
      current.add((f.$1, span));
      used += span;
    }
    if (current.isNotEmpty) rows.add(current);

    return Column(
      children: [
        for (final row in rows)
          Padding(
            padding: EdgeInsets.only(bottom: row == rows.last ? 0 : gap),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < row.length; i++) ...[
                  Expanded(flex: row[i].$2, child: row[i].$1),
                  if (i != row.length - 1) SizedBox(width: gap),
                ],
                // Pad the final row so a half-full row keeps column widths.
                if (row.fold<int>(0, (a, b) => a + b.$2) < columns) ...[
                  SizedBox(width: gap),
                  Spacer(
                      flex: columns - row.fold<int>(0, (a, b) => a + b.$2)),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────
//  Shared Lead Form (used in Add card and Edit dialog)
// ─────────────────────────────────────────────────────────
class _LeadForm extends HookConsumerWidget {
  final Lead? initialLead; // null = add new

  /// Starting values for a NEW lead (e.g. from a quote). Ignored when editing.
  final LeadPrefill? prefill;

  const _LeadForm({this.initialLead, this.prefill});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final isMobile = ResponsiveBuilder.isMobile(context);
    final isEditing = initialLead != null;
    final pre = isEditing ? null : prefill;
    // Shown in a dialog (edit, or add-from-quote): close it after saving.
    final closeOnSave = isEditing || pre != null;

    final nameCtrl      = useTextEditingController(text: initialLead?.name ?? pre?.name ?? '');
    final phoneCtrl     = useTextEditingController(text: initialLead?.phone ?? pre?.phone ?? '');
    final alternateCtrl = useTextEditingController(text: initialLead?.alternateNumber ?? '');
    // Marketing details: where the bride is (Country → City from the marketing list), how to reach her, what she can spend, and where
    // she came from. All optional; the server checks them and copies the country / city names from the list.
    final countryId     = useState<String?>((initialLead?.countryId ?? '').isEmpty ? null : initialLead!.countryId);
    final cityId        = useState<String?>((initialLead?.cityId ?? '').isEmpty ? null : initialLead!.cityId);
    final whatsappCtrl  = useTextEditingController(text: initialLead?.whatsapp ?? '');
    final emailCtrl     = useTextEditingController(text: initialLead?.email ?? '');
    final initialBudget = initialLead?.budget;
    final budgetCtrl    = useTextEditingController(
      text: initialBudget == null ? '' : (initialBudget % 1 == 0 ? initialBudget.toInt().toString() : initialBudget.toString()),
    );
    final languageCtrl  = useTextEditingController(text: initialLead?.language ?? '');
    final referralCtrl  = useTextEditingController(text: initialLead?.referralPartner ?? '');
    final creativeCtrl  = useTextEditingController(text: initialLead?.creative ?? '');
    final initialSrc = initialLead?.source;
    final coercedInitialSrc = initialSrc != null && initialSrc.isNotEmpty
        ? coerceLeadSource(initialSrc)
        : kDefaultLeadSource;
    final selectedSource   = useState(coercedInitialSrc);
    // Marketing campaign this lead is attributed to (drives campaign ROI).
    final selectedCampaignId = useState<String?>(initialLead?.campaignId);
    final locationCtrl  = useTextEditingController(text: initialLead?.location ?? pre?.location ?? '');
    // Where the event is, as the lead knows it: an optional pincode and district. A lead linked to
    // a booking takes its address and geography from that booking, so they are not edited here.
    final linkedToBooking = initialLead?.bookingId != null;
    final pincodeCtrl   = useTextEditingController(text: initialLead?.pincode ?? '');
    final districtId    = useState<String?>((initialLead?.districtId ?? '').isEmpty ? null : initialLead!.districtId);
    // True while the district shown was filled in from the pincode, so changing the pincode takes it
    // back — a district the user picked themselves is never touched.
    final districtAuto  = useState(false);
    final asyncDistricts = ref.watch(districtsProvider);
    final leadTypeCtrl  = useTextEditingController(text: initialLead?.leadType ?? 'Individual');
    // Event Type replaces Lead Type. Default to a valid option so the dropdown
    // never gets an unknown value.
    final eventType = useState(
      kEventTypes.contains(initialLead?.eventType)
          ? initialLead!.eventType
          : (initialLead?.eventType.isNotEmpty ?? false
              ? 'Other'
              : (pre?.eventType != null && kEventTypes.contains(pre!.eventType)
                  ? pre.eventType!
                  : 'Wedding')),
    );
    final remarksCtrl   = useTextEditingController(text: initialLead?.remarks ?? pre?.remarks ?? '');
    final enquiryDate   = useState(initialLead?.enquiryDate ?? pre?.eventDate ?? DateTime.now());
    final bookedDate    = useState<DateTime?>(initialLead?.bookedDate);

    final followUpDate  = useState<DateTime?>(initialLead?.followUpDate);
    // Keep the real status so a system state (Converted / Lost / Pending) isn't
    // silently downgraded on edit — the picker just can't SELECT those.
    final status        = useState(initialLead?.status ?? 'New');
    final priority      = useState(initialLead?.priority ?? 'Warm');
    final assignedTo    = useState<String?>(initialLead?.assignedTo);
    final asyncUsers    = ref.watch(crmUsersProvider);
    final session       = ref.watch(authSessionProvider);
    final isAdminOrManager = session != null && (session.role == 'admin' || session.role == 'manager');
    final isSaving      = useState(false);
    final isPasting     = useState(false);
    final sampleIndex   = useState(0);

    // ── smart paste ──────────────────────────────────────
    Future<void> smartPaste() async {
      isPasting.value = true;
      try {
        final data = await Clipboard.getData(Clipboard.kTextPlain);
        final text = data?.text ?? '';
        if (text.isEmpty) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Clipboard is empty.')),
            );
          }
          return;
        }
        final parsed = _parseClipboardText(text);
        if (parsed.name.isNotEmpty)     nameCtrl.text     = parsed.name;
        if (parsed.phone.isNotEmpty)    phoneCtrl.text    = parsed.phone;
        if (parsed.location.isNotEmpty) locationCtrl.text = parsed.location;
        if (parsed.pincode.isNotEmpty && !linkedToBooking) pincodeCtrl.text = parsed.pincode;
        if (parsed.source.isNotEmpty) {
          selectedSource.value = coerceLeadSource(parsed.source);
        }
        if (parsed.leadType.isNotEmpty) leadTypeCtrl.text = parsed.leadType;
        if (parsed.remarks.isNotEmpty)  remarksCtrl.text  = parsed.remarks;
        if (parsed.enquiryDate != null) enquiryDate.value = parsed.enquiryDate!;

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Pasted! Name: "${parsed.name}", Phone: "${parsed.phone}"'),
              backgroundColor: Colors.green[700],
            ),
          );
        }
      } finally {
        isPasting.value = false;
      }
    }

    // ── save / update ─────────────────────────────────────
    Future<void> save() async {
      if (nameCtrl.text.isEmpty || phoneCtrl.text.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Name and Phone are required')),
        );
        return;
      }
      // A pincode that was typed or changed must be 6 digits (an older lead's untouched value is left alone).
      final typedPin = pincodeCtrl.text.trim();
      if (!linkedToBooking &&
          typedPin.isNotEmpty &&
          typedPin != (initialLead?.pincode ?? '') &&
          !RegExp(r'^[1-9]\d{5}$').hasMatch(typedPin)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter a 6-digit pincode, or leave it empty.')),
        );
        return;
      }
      isSaving.value = true;
      try {
        final dio = ref.read(dioProvider);

        // Duplicate numbers are refused by the server (one mobile number = one
        // lead, checked across ALL leads); a 409 is explained in the catch below.

        // A budget is read in the chosen country's currency (else the lead's own); it is what the label beside the box shows.
        final pickedCurrency = ref.read(marketsProvider).asData?.value.country(countryId.value)?.currency ?? '';
        final budgetCurrency = pickedCurrency.isNotEmpty ? pickedCurrency : (initialLead?.budgetCurrency ?? '');
        final budgetText = budgetCtrl.text.trim().replaceAll(',', '');

        final payload = {
          'name': nameCtrl.text,
          'phone': normalizePhone(phoneCtrl.text),
          'priority': priority.value,
          // an older lead's own source, left as it was, is sent back unchanged (the server keeps it; reports read it as one of the four)
          'source': initialSrc != null && initialSrc.isNotEmpty && selectedSource.value == coercedInitialSrc
              ? initialSrc
              : selectedSource.value,
          'campaignId': selectedCampaignId.value,
          // Server keeps an existing tag unless removal is explicit.
          if (selectedCampaignId.value == null &&
              initialLead?.campaignId != null)
            'campaignCleared': true,
          'location': locationCtrl.text,
          // Geography is sent only when it changed (an older lead's untouched value stays as it is),
          // and never for a lead that belongs to a booking. The server works out the region.
          if (!linkedToBooking &&
              (pincodeCtrl.text.trim() != (initialLead?.pincode ?? '') ||
                  (districtId.value ?? '') != (initialLead?.districtId ?? ''))) ...{
            'pincode': pincodeCtrl.text.trim(),
            'districtId': districtId.value,
          },
          'leadType': leadTypeCtrl.text,
          'eventType': eventType.value,
          'alternateNumber': normalizePhone(alternateCtrl.text),
          // Marketing details. The server places the lead in the list, copies the names from it, and refuses anything that does not
          // look right in plain words (shown below). A blank box clears its field.
          'countryId': countryId.value,
          'cityId': cityId.value,
          'whatsapp': whatsappCtrl.text.trim(),
          'email': emailCtrl.text.trim(),
          'budget': budgetText.isEmpty ? null : budgetText,
          if (budgetText.isNotEmpty && budgetCurrency.isNotEmpty) 'budgetCurrency': budgetCurrency,
          'language': languageCtrl.text.trim(),
          'referralPartner': referralCtrl.text.trim(),
          'creative': creativeCtrl.text.trim(),
          'enquiryDate': enquiryDate.value.toUtc().toIso8601String(),
          'bookedDate': bookedDate.value?.toUtc().toIso8601String(),

          // Send the follow-up as a UTC instant (…Z). The picker gives a LOCAL
          // DateTime; plain toIso8601String() drops the zone, so the UTC server
          // misreads it as UTC and every later display is shifted by the local
          // offset (e.g. IST +5:30). toUtc() makes the round-trip correct.
          'followUpDate': followUpDate.value?.toUtc().toIso8601String(),
          // Only send an editable status. System states (Lost / Pending /
          // Converted) are managed by their own flows and preserved server-side.
          if (kLeadStatuses.contains(status.value)) 'status': status.value,
          // 'reason' is intentionally omitted — it belongs to the Lost-approval
          // flow. Sending it here would erase the reason on a normal edit.
          'remarks': remarksCtrl.text,
          'assignedTo': (session?.role == 'sales') ? session?.userId : assignedTo.value,
        };

        String leadIdStr = '';
        if (isEditing) {
          leadIdStr = initialLead!.id;
          await dio.put('/leads/$leadIdStr', data: payload);
        } else {
          final res = await dio.post('/leads', data: payload);
          if (res.data is Map) {
             leadIdStr = res.data['_id']?.toString() ?? res.data['id']?.toString() ?? '';
          }
          // Reset form after add
          nameCtrl.clear();
          phoneCtrl.clear();
          locationCtrl.clear();
          pincodeCtrl.clear();
          districtId.value = null;
          districtAuto.value = false;
          alternateCtrl.clear();
          countryId.value = null;
          cityId.value = null;
          whatsappCtrl.clear();
          emailCtrl.clear();
          budgetCtrl.clear();
          languageCtrl.clear();
          referralCtrl.clear();
          creativeCtrl.clear();
          remarksCtrl.clear();
          leadTypeCtrl.text = 'Individual';
          eventType.value = 'Wedding';
          selectedSource.value = 'Instagram';
          enquiryDate.value = DateTime.now();
          bookedDate.value = null;

          followUpDate.value = null;
          status.value = 'New';
          assignedTo.value = null;
        }

        // Schedule (or cancel) the full-screen follow-up ALARM for this lead.
        // Keyed by the lead id so reconcile()/cancelForLead find the same alarm.
        // Only the salesperson who owns the lead should get its alarm.
        if (leadIdStr.isNotEmpty && session?.role == 'sales') {
          if (payload['followUpDate'] != null) {
            final dt = DateTime.parse(payload['followUpDate'] as String).toLocal();
            await FollowUpAlarmService.instance.scheduleForLead(FollowUpReminder(
              leadId: leadIdStr,
              name: (payload['name'] ?? '').toString(),
              phone: (payload['phone'] ?? '').toString(),
              followUpAt: dt,
            ));
          } else {
            await FollowUpAlarmService.instance.cancelForLead(leadIdStr);
          }
        }

        // Refresh here (not via a caller callback) so it runs even if the row
        // that opened this dialog was rebuilt away meanwhile.
        ref.refreshData.leads();
        if (context.mounted) {
          if (closeOnSave) Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(isEditing ? 'Lead updated!' : 'Lead added successfully!'),
              backgroundColor: Colors.green[700],
            ),
          );
        }
      } catch (e) {
        if (!context.mounted) return;
        final dupe = _duplicateFrom(e);
        if (dupe != null) {
          await _showDuplicateLeadDialog(context, dupe);
        } else {
          showErrorSnackBar(context, e);
        }
      } finally {
        if (context.mounted) isSaving.value = false;
      }
    }

    // ── date picker helper (allows past dates) ─────────────────────────────────
    Future<void> pickDate({
      required DateTime initial,
      required void Function(DateTime) onPicked,
      DateTime? firstDate,
      DateTime? lastDate,
    }) async {
      final picked = await showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: firstDate ?? DateTime(2015), // allow past dates
        lastDate: lastDate ?? DateTime(2100),
      );
      if (picked != null) onPicked(picked);
    }

    // ── date + time picker helper ────────────────────────────────────────────
    Future<void> pickDateTime({
      required DateTime initial,
      required void Function(DateTime) onPicked,
    }) async {
      final pickedDate = await showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: DateTime(2015),
        lastDate: DateTime(2100),
      );
      if (pickedDate == null) return;
      if (!context.mounted) return;
      final pickedTime = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(hour: initial.hour, minute: initial.minute),
      );
      if (pickedTime == null) return;
      onPicked(DateTime(
        pickedDate.year, pickedDate.month, pickedDate.day,
        pickedTime.hour, pickedTime.minute,
      ));
    }

    // ── UI ────────────────────────────────────────────────
    Widget buildField(Widget child) => child;

    // Fields declare how many grid columns they occupy on desktop; on mobile
    // everything stacks full width. Using spans (rather than fixed pixel
    // widths in a Wrap) keeps every row aligned at any window size.
    (Widget, int) responsiveField(Widget field, {double desktopWidth = 220}) {
      final span = desktopWidth >= 340 ? 2 : 1;
      return (field, span);
    }

    final List<(Widget, int)> fields = [
      // Name
      responsiveField(
        TextFormField(
          controller: nameCtrl,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Name *',
            prefixIcon: Icon(Icons.person_outline),
          ),
        ),
        desktopWidth: 250,
      ),

      // Phone + Call button row (only on mobile form; desktop uses separate layout)
      responsiveField(
        isMobile
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Phone Number *',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Quick call button in the form
                  Container(
                    height: 56,
                    width: 52,
                    decoration: BoxDecoration(
                      color: const Color(0xFF22C55E).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF22C55E).withValues(alpha: 0.4)),
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.call_rounded, color: Color(0xFF22C55E), size: 22),
                      tooltip: 'Call',
                      onPressed: () => _launchCall(context, phoneCtrl.text),
                    ),
                  ),
                ],
              )
            : TextFormField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: 'Phone Number *',
                  prefixIcon: const Icon(Icons.phone_outlined),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.call_rounded, color: Color(0xFF22C55E), size: 20),
                    tooltip: 'Call',
                    onPressed: () => _launchCall(context, phoneCtrl.text),
                  ),
                ),
              ),
        desktopWidth: 230,
      ),

      // Enquiry Date — allows past dates
      responsiveField(
        InkWell(
          onTap: () => pickDate(
            initial: enquiryDate.value,
            onPicked: (d) => enquiryDate.value = d,
            firstDate: DateTime(2015), // past allowed
          ),
          child: InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Date Enquired For',
              prefixIcon: Icon(Icons.calendar_today_outlined),
              helperText: 'Past dates allowed',
              helperStyle: TextStyle(fontSize: 10),
            ),
            child: Text(_fmtDate(enquiryDate.value)),
          ),
        ),
        desktopWidth: 210,
      ),


      // Booked Date
      responsiveField(
        InkWell(
          onTap: () => pickDate(
            initial: bookedDate.value ?? DateTime.now(),
            onPicked: (d) => bookedDate.value = d,
          ),
          child: InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Booked On (date of booking)',
              prefixIcon: Icon(Icons.bookmark_added_outlined),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(bookedDate.value != null ? _fmtDate(bookedDate.value!) : 'Not Booked'),
                if (bookedDate.value != null)
                  GestureDetector(
                    onTap: () => bookedDate.value = null,
                    child: const Icon(Icons.close, size: 16),
                  ),
              ],
            ),
          ),
        ),
        desktopWidth: 200,
      ),

      // Source
      responsiveField(
        DropdownButtonFormField<String>(
          initialValue: selectedSource.value,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Source',
            prefixIcon: Icon(Icons.campaign_outlined),
          ),
          items: kLeadSources
              .map((s) => DropdownMenuItem(value: s, child: Text(s, overflow: TextOverflow.ellipsis)))
              .toList(),
          onChanged: (v) {
            if (v != null) selectedSource.value = v;
          },
        ),
        desktopWidth: 220,
      ),

      // Campaign attribution — revenue from this lead's booking rolls up to
      // the chosen campaign's ROI.
      responsiveField(
        Consumer(builder: (_, r, _) {
          final campaigns =
              r.watch(campaignOptionsProvider).asData?.value ?? const [];
          final current = selectedCampaignId.value;
          // A tag the list doesn't contain (campaign deleted, or the list
          // hasn't loaded) is kept as-is rather than silently dropped.
          final unknownCurrent =
              current != null && !campaigns.any((c) => c.id == current);
          return DropdownButtonFormField<String?>(
            key: ValueKey('campaign-${campaigns.length}'),
            initialValue: current,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Campaign (optional)',
              prefixIcon: Icon(Icons.ads_click_outlined),
            ),
            items: [
              const DropdownMenuItem<String?>(
                  value: null, child: Text('— No campaign —')),
              if (unknownCurrent)
                DropdownMenuItem<String?>(
                    value: current,
                    child: const Text('Current campaign',
                        overflow: TextOverflow.ellipsis)),
              for (final c in campaigns)
                DropdownMenuItem<String?>(
                    value: c.id,
                    child: Text(c.title, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => selectedCampaignId.value = v,
          );
        }),
        desktopWidth: 180,
      ),

      // The ad creative she came from (e.g. "Reel #17") — with the campaign, it lets revenue be traced back to the creative.
      responsiveField(
        TextFormField(
          key: const Key('lead_creative'),
          controller: creativeCtrl,
          decoration: const InputDecoration(
            labelText: 'Ad / creative (optional)',
            hintText: 'e.g. Reel #17',
            prefixIcon: Icon(Icons.movie_creation_outlined),
          ),
        ),
        desktopWidth: 180,
      ),

      // Who referred her (a person or a partner — free text until the Partner CRM exists)
      responsiveField(
        TextFormField(
          key: const Key('lead_referral'),
          controller: referralCtrl,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Referred by (optional)',
            prefixIcon: Icon(Icons.group_add_outlined),
          ),
        ),
        desktopWidth: 180,
      ),

      // Country → City (the marketing list). Picking a city brings its country; picking another country drops a city that is not in it.
      responsiveField(
        Consumer(builder: (_, r, _) {
          final markets = r.watch(marketsProvider).asData?.value ?? const MarketList();
          final current = countryId.value;
          // a country since switched off still shows on the lead that has it
          final known = current == null || markets.country(current) != null;
          return DropdownButtonFormField<String?>(
            key: ValueKey('lead-country-$current-${markets.countries.length}'),
            initialValue: current,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Country',
              prefixIcon: Icon(Icons.public_outlined),
            ),
            items: [
              const DropdownMenuItem<String?>(value: null, child: Text('Not set')),
              if (!known)
                DropdownMenuItem<String?>(
                  value: current,
                  child: Text(initialLead?.country.isNotEmpty == true ? initialLead!.country : 'Current country'),
                ),
              for (final c in markets.countries)
                DropdownMenuItem<String?>(value: c.id, child: Text(c.name, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) {
              countryId.value = v;
              if (markets.countryOfCity(cityId.value)?.id != v) cityId.value = null;
            },
          );
        }),
        desktopWidth: 180,
      ),

      responsiveField(
        Consumer(builder: (_, r, _) {
          final markets = r.watch(marketsProvider).asData?.value ?? const MarketList();
          final country = markets.country(countryId.value);
          // with a country chosen only its cities are offered; with none, every city (and picking one brings the country)
          final cities = [
            for (final c in (country == null ? markets.countries : [country]))
              for (final k in c.cities) (c, k),
          ];
          final current = cityId.value;
          final known = current == null || markets.city(current) != null;
          final offered = current == null || !known || cities.any((e) => e.$2.id == current);
          return DropdownButtonFormField<String?>(
            key: ValueKey('lead-city-$current-${countryId.value}-${cities.length}'),
            initialValue: offered ? current : null,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'City',
              prefixIcon: Icon(Icons.location_city_outlined),
            ),
            items: [
              const DropdownMenuItem<String?>(value: null, child: Text('Not set')),
              if (!known)
                DropdownMenuItem<String?>(
                  value: current,
                  child: Text(initialLead?.city.isNotEmpty == true ? initialLead!.city : 'Current city'),
                ),
              for (final e in cities)
                DropdownMenuItem<String?>(
                  value: e.$2.id,
                  child: Text(country == null ? '${e.$2.name} (${e.$1.name})' : e.$2.name, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (v) {
              cityId.value = v;
              if (v != null) countryId.value = markets.countryOfCity(v)?.id ?? countryId.value;
            },
          );
        }),
        desktopWidth: 180,
      ),

      // Location
      responsiveField(
        TextFormField(
          controller: locationCtrl,
          decoration: const InputDecoration(
            labelText: 'Location',
            prefixIcon: Icon(Icons.location_on_outlined),
          ),
        ),
        desktopWidth: 180,
      ),

      // Pincode (optional) — says where it is, and fills in the district when it is in our list.
      if (!linkedToBooking)
        responsiveField(
          PincodeField(
            controller: pincodeCtrl,
            decoration: const InputDecoration(
              labelText: 'Pincode',
              prefixIcon: Icon(Icons.pin_drop_outlined),
            ),
            // an older lead may hold free text from before; it then only says so
            strict: !isEditing || RegExp(r'^([1-9]\d{5})?$').hasMatch(initialLead?.pincode ?? ''),
            onResolved: (place) {
              final d = place?.district;
              if (place == null) {
                // the pincode changed or was cleared: take back a district we filled in
                if (districtAuto.value) {
                  districtId.value = null;
                  districtAuto.value = false;
                }
              } else if (place.inOurList && d != null && districtId.value == null) {
                districtId.value = d.id;
                districtAuto.value = true;
              }
            },
            // a pincode only the map could place is a suggestion — one tap to accept it
            actionBuilder: (context, place) {
              final d = place.district;
              final known = (asyncDistricts.value ?? const <District>[]).any((x) => x.id == d?.id);
              if (place.inOurList || d == null || !known || districtId.value == d.id) return null;
              return TextButton(
                key: const Key('leadUseSuggestedDistrict'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () {
                  districtId.value = d.id;
                  districtAuto.value = true;
                },
                child: Text('Use ${d.name}'),
              );
            },
          ),
          desktopWidth: 180,
        ),

      // District (optional)
      if (!linkedToBooking)
        responsiveField(
          () {
            final districts = (asyncDistricts.value ?? const <District>[]).where((d) => d.isActive).toList();
            final current = districtId.value;
            final known = current == null || districts.any((d) => d.id == current);
            return DropdownButtonFormField<String?>(
              // the value is read once, so a district filled in from the pincode needs a fresh box
              key: ValueKey('lead-district-$current-${districts.length}'),
              initialValue: current,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'District',
                prefixIcon: Icon(Icons.map_outlined),
              ),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('Not set')),
                // a district since switched off still shows on the lead that has it
                if (!known) DropdownMenuItem<String?>(value: current, child: Text(initialLead?.district.isNotEmpty == true ? initialLead!.district : 'Current district')),
                for (final d in districts)
                  DropdownMenuItem<String?>(
                    value: d.id,
                    child: Text(d.regionName.isEmpty ? d.name : '${d.name} (${d.regionName})', overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) {
                districtId.value = v;
                districtAuto.value = false; // their choice now
              },
            );
          }(),
          desktopWidth: 180,
        ),

      // Event Type (replaces Lead Type)
      responsiveField(
        DropdownButtonFormField<String>(
          initialValue: eventType.value,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Event Type',
            prefixIcon: Icon(Icons.celebration_outlined),
          ),
          items: kEventTypes
              .map((e) => DropdownMenuItem(
                  value: e, child: Text(e, overflow: TextOverflow.ellipsis)))
              .toList(),
          onChanged: (v) {
            if (v != null) eventType.value = v;
          },
        ),
        desktopWidth: 180,
      ),

      // Alternate Number (optional)
      responsiveField(
        TextFormField(
          controller: alternateCtrl,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'Alternate Number (Optional)',
            prefixIcon: Icon(Icons.phone_forwarded_outlined),
          ),
        ),
        desktopWidth: 180,
      ),

      // WhatsApp — only when it is not the phone number above
      responsiveField(
        TextFormField(
          key: const Key('lead_whatsapp'),
          controller: whatsappCtrl,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'WhatsApp (if different)',
            prefixIcon: Icon(Icons.chat_outlined),
          ),
        ),
        desktopWidth: 180,
      ),

      // Email
      responsiveField(
        TextFormField(
          key: const Key('lead_email'),
          controller: emailCtrl,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            labelText: 'Email (optional)',
            prefixIcon: Icon(Icons.email_outlined),
          ),
        ),
        desktopWidth: 200,
      ),

      // Budget — written in the chosen country's currency (the label shows which)
      responsiveField(
        Consumer(builder: (_, r, _) {
          final picked = r.watch(marketsProvider).asData?.value.country(countryId.value)?.currency ?? '';
          final code = picked.isNotEmpty ? picked : (initialLead?.budgetCurrency ?? '');
          return TextFormField(
            key: const Key('lead_budget'),
            controller: budgetCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
            decoration: InputDecoration(
              labelText: 'Budget (${currencySign(code).trim()})',
              prefixIcon: const Icon(Icons.payments_outlined),
            ),
          );
        }),
        desktopWidth: 180,
      ),

      // Language she speaks
      responsiveField(
        TextFormField(
          key: const Key('lead_language'),
          controller: languageCtrl,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Language (optional)',
            hintText: 'e.g. Malayalam',
            prefixIcon: Icon(Icons.translate_outlined),
          ),
        ),
        desktopWidth: 180,
      ),

      // Status
      responsiveField(
        DropdownButtonFormField<String>(
          initialValue: status.value,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Status',
            prefixIcon: Icon(Icons.info_outline),
          ),
          items: <String>{
            ...kLeadStatuses,
            // Show the current status even if it's a system state, so the
            // dropdown never gets a value that isn't among its items.
            status.value,
          }
              .map((s) => DropdownMenuItem(value: s, child: Text(s, overflow: TextOverflow.ellipsis)))
              .toList(),
          onChanged: (v) {
            status.value = v!;
            // Clear followUpDate if switching away from Follow-up
            if (v != 'Follow-up') followUpDate.value = null;
          },
        ),
        desktopWidth: 180,
      ),

      // Follow-up Date & Time — shown only when status is Follow-up
      if (status.value == 'Follow-up')
        responsiveField(
          InkWell(
            onTap: () => pickDateTime(
              initial: followUpDate.value ?? DateTime.now().add(const Duration(days: 1)),
              onPicked: (dt) => followUpDate.value = dt,
            ),
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: 'Follow-up Date & Time *',
                prefixIcon: const Icon(Icons.event_available_outlined, color: Color(0xFFF97316)),
                labelStyle: const TextStyle(color: Color(0xFFF97316)),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Color(0xFFF97316), width: 1.4),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Color(0xFFF97316), width: 2),
                ),
                suffixIcon: followUpDate.value != null
                    ? GestureDetector(
                        onTap: () => followUpDate.value = null,
                        child: const Icon(Icons.close, size: 16, color: Color(0xFFF97316)),
                      )
                    : null,
              ),
              child: Text(
                followUpDate.value != null
                    ? _fmtDateTime(followUpDate.value!)
                    : 'Tap to set follow-up time',
                style: TextStyle(
                  color: followUpDate.value != null
                      ? const Color(0xFFF97316)
                      : Colors.grey,
                ),
              ),
            ),
          ),
          desktopWidth: 240,
        ),

      // The lost reason is captured in the Lost-approval flow (Record Outcome),
      // not on the entry form — a lead can't be marked Lost from here.

      // Assign Sales Executive (Admin/Manager view only)
      if (isAdminOrManager)
        responsiveField(
          DropdownButtonFormField<String>(
            initialValue: assignedTo.value,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Assign Sales Executive',
              prefixIcon: Icon(Icons.assignment_ind_outlined),
            ),
            items: [
              const DropdownMenuItem<String>(
                value: null,
                child: Text('Unassigned (None)'),
              ),
              ...asyncUsers.value
                      ?.where((u) => isSalesTeamRole(u.role))
                      .map((u) => DropdownMenuItem<String>(
                            value: u.id,
                            child: Text(u.name, overflow: TextOverflow.ellipsis),
                          ))
                      .toList() ??
                  [],
            ],
            onChanged: (v) {
              assignedTo.value = v;
            },
          ),
          desktopWidth: 220,
        ),

      // Lead priority — how likely this lead is to close.
      responsiveField(
        InputDecorator(
          decoration: const InputDecoration(
            labelText: 'Priority',
            border: InputBorder.none,
            contentPadding: EdgeInsets.zero,
          ),
          child: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: LeadPrioritySelector(
              value: priority.value,
              onChanged: (v) => priority.value = v,
            ),
          ),
        ),
        desktopWidth: 340,
      ),
      // Remarks
      responsiveField(
        TextFormField(
          controller: remarksCtrl,
          maxLines: isMobile ? 3 : 1,
          decoration: const InputDecoration(
            labelText: 'Remarks',
            prefixIcon: Icon(Icons.notes),
            alignLabelWithHint: true,
          ),
        ),
        desktopWidth: 400,
      ),
    ];

    return buildField(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Action buttons row ──────────────────────────
          if (!isEditing) ...[
            Row(
              children: [
                Expanded(
                  child: Builder(builder: (ctx) {
                    const samples = [
                      (
                        label: 'Instagram',
                        text:
                            'Name: Fatima Noor\n'
                            'Phone: 9876543210\n'
                            'Location: Calicut\n'
                            'Source: Instagram\n'
                            'Date: 25/06/2026\n'
                            'Lead Type: Bridal\n'
                            'Remarks: Full bridal makeup + saree draping',
                      ),
                      (
                        label: 'YouTube',
                        text:
                            'Name: Rahul Menon\n'
                            'Phone: 9745123456\n'
                            'Location: Kochi\n'
                            'Source: YouTube\n'
                            'Date: 10/07/2026\n'
                            'Lead Type: Groom\n'
                            'Remarks: Saw tutorial video, wants groom package',
                      ),
                      (
                        label: 'Reference',
                        text:
                            'Name: Sana Fathima\n'
                            'Phone: 9812005678\n'
                            'Location: Thrissur\n'
                            'Source: Reference\n'
                            'Date: 05/08/2026\n'
                            'Lead Type: Individual\n'
                            'Remarks: Referred by Aisha Khan – birthday party makeup',
                      ),
                      (
                        label: 'Other (Google Ads)',
                        text:
                            'Name: Divya Krishnan\n'
                            'Phone: 9900112233\n'
                            'Location: Kozhikode\n'
                            'Source: Google Ads\n'
                            'Date: 20/09/2026\n'
                            'Lead Type: Bridal\n'
                            'Remarks: Enquiry from Google ad campaign',
                      ),
                    ];
                    final idx = sampleIndex.value % samples.length;
                    final current = samples[idx];
                    return OutlinedButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: current.text));
                        sampleIndex.value = (idx + 1) % samples.length;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              '📋 "${current.label}" sample copied! Tap Smart Paste →',
                            ),
                            backgroundColor: Colors.teal[700],
                            duration: const Duration(seconds: 3),
                          ),
                        );
                      },
                      icon: const Icon(Icons.copy_all_rounded, size: 16),
                      label: Text(
                        isMobile ? 'Copy: ${current.label}' : 'Copy: ${current.label}',
                        overflow: TextOverflow.ellipsis,
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.teal,
                        side: const BorderSide(color: Colors.teal),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    );
                  }),
                ),
                12.w,
                ElevatedButton.icon(
                  onPressed: isPasting.value ? null : smartPaste,
                  icon: isPasting.value
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.content_paste_rounded, size: 18),
                  label: const Text('Smart Paste'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF6C63FF),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    elevation: 0,
                  ),
                ),
              ],
            ),
            12.h,
            // ── Paste format hint ───────────────────────────
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF6C63FF).withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF6C63FF).withValues(alpha: 0.2)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.lightbulb_outline, size: 16, color: Color(0xFF6C63FF)),
                  8.w,
                  Expanded(
                    child: Text(
                      'WhatsApp format: Name: Aisha | Phone: 9876543210 | Location: Calicut | Date: 15/06/2026 | Remarks: Bridal makeup',
                      style: TextStyle(
                        fontSize: 12,
                        color: crm.textSecondary,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            16.h,
          ],

          // ── Form fields ─────────────────────────────────
          if (isMobile)
            // Stack fields vertically on mobile
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: fields
                  .map((f) => Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: f.$1,
                      ))
                  .toList(),
            )
          else
            _FormGrid(fields: fields),

          if (!isMobile) 24.h else 8.h,

          // ── Save button ─────────────────────────────────
          SizedBox(
            height: 52,
            width: isMobile ? double.infinity : 200,
            child: ElevatedButton.icon(
              onPressed: isSaving.value ? null : save,
              icon: isSaving.value
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(isEditing ? Icons.check_rounded : Icons.save_outlined),
              label: Text(isEditing ? 'Update Lead' : 'Save Lead'),
            ),
          ),
        ],
      ),
    );
  }
}


// ─────────────────────────────────────────────────────────
//  Edit Lead Dialog / Bottom Sheet
// ─────────────────────────────────────────────────────────
/// Opens the full Edit Lead form (sheet on mobile, dialog on desktop). Public so
/// the lead detail page reuses the exact same form.
Future<void> showLeadEditDialog(BuildContext context, WidgetRef ref, Lead lead) =>
    _showLeadFormSheet(context, title: 'Edit Lead', icon: Icons.edit_rounded, lead: lead);

/// Starting values for a new lead created from somewhere else (the Quote tab).
class LeadPrefill {
  final String name, phone, location, remarks;

  /// One of [kEventTypes]; anything else falls back to the form default.
  final String? eventType;

  /// The event date the customer is enquiring for ("Date Enquired For").
  final DateTime? eventDate;

  const LeadPrefill({
    this.name = '',
    this.phone = '',
    this.location = '',
    this.remarks = '',
    this.eventType,
    this.eventDate,
  });
}

/// Opens the normal, empty Add Lead form — the same form and checks as the Leads screen's (the Marketing Lead Report's "Add Lead" uses it).
Future<void> showAddLeadDialog(BuildContext context) =>
    _showLeadFormSheet(context, title: 'Add Lead', icon: Icons.person_add_alt_1_rounded);

/// Opens the normal Add Lead form, prefilled (e.g. from a quote). Saving goes
/// through the same checks as a manual lead, including the duplicate-number
/// guard, and closes the dialog.
Future<void> showCreateLeadDialog(BuildContext context, LeadPrefill prefill) =>
    _showLeadFormSheet(context,
        title: 'Create Lead from Quote', icon: Icons.person_add_alt_1_rounded, prefill: prefill);

Future<void> _showLeadFormSheet(
  BuildContext context, {
  required String title,
  required IconData icon,
  Lead? lead,
  LeadPrefill? prefill,
}) async {
  final isMobile = ResponsiveBuilder.isMobile(context);
  if (isMobile) {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.92,
        minChildSize: 0.5,
        maxChildSize: 0.97,
        builder: (_, scrollCtrl) => Container(
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              const _BottomSheetHandle(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    Icon(icon, color: const Color(0xFF6C63FF)),
                    12.w,
                    Text(
                      title,
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollCtrl,
                  padding: EdgeInsets.only(
                    left: 16,
                    right: 16,
                    top: 16,
                    bottom: MediaQuery.of(context).viewInsets.bottom + 24,
                  ),
                  child: Consumer(
                    builder: (ctx, ref, _) => _LeadForm(
                      initialLead: lead,
                      prefill: prefill,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  } else {
    await showDialog(
      context: context,
      builder: (dialogContext) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: SizedBox(
          width: 700,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, color: const Color(0xFF6C63FF)),
                    12.w,
                    Text(
                      title,
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                16.h,
                Consumer(
                  builder: (ctx, ref, _) => _LeadForm(
                    initialLead: lead,
                    prefill: prefill,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────
//  Delete confirmation
// ─────────────────────────────────────────────────────────
Future<void> _confirmDelete(BuildContext context, WidgetRef ref, Lead lead) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: const Text('Delete Lead'),
      content: Text('Delete lead for "${lead.name}"? This cannot be undone.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Colors.red),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );

  if (confirmed != true) return;
  try {
    await ref.read(leadServiceProvider).deleteLead(lead.id);
    ref.refreshData.leads();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lead deleted.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  } catch (e) {
    if (context.mounted) {
      showErrorSnackBar(context, e);
    }
  }
}

// ─────────────────────────────────────────────────────────
//  Leads table / mobile cards
// ─────────────────────────────────────────────────────────
class _LeadsTable extends ConsumerWidget {
  final List<Lead> leads;
  final bool isDesktop;

  /// Phones: build a sliver (the cards as they scroll in) for the page's CustomScrollView (audit row 27).
  final bool sliver;

  const _LeadsTable({required this.leads, required this.isDesktop, this.sliver = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final double width = MediaQuery.sizeOf(context).width;
    final session = ref.watch(authSessionProvider);
    final users = ref.watch(crmUsersProvider).value ?? [];
    final isSalesManager = session?.role == 'sales_manager';

    if (leads.isEmpty) {
      final none = Center(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Text('No leads found.', style: TextStyle(color: crm.textSecondary)),
        ),
      );
      return sliver ? SliverToBoxAdapter(child: none) : none;
    }

    final int crossAxisCount = width < 600
        ? 1
        : (width < 1000
            ? 2
            : (width < 1400 ? 3 : 4));

    _LeadCard buildCard(Lead lead, {bool flexible = false}) {
      String? assignedName;
      if (lead.assignedTo != null) {
        assignedName = users.where((u) => u.id == lead.assignedTo).firstOrNull?.name;
      }

      return _LeadCard(
        lead: lead,
        flexible: flexible,
        showAssignedTo: isSalesManager,
        assignedName: assignedName,
        canReviewLost: isLostReviewer(session?.role),
        onEdit: () => showLeadEditDialog(context, ref, lead),
        onDelete: () => _confirmDelete(context, ref, lead),
        onRecordOutcome: () => _showRecordOutcomeDialog(context, ref, lead),
        onConvert: () => convertLeadToBooking(context, lead),
        onViewDetails: () => context.go('/sales/leads/${lead.id}'),
      );
    }

    // Single column (phones): a plain list of content-sized cards. Avoids the
    // fixed 360px cell that clipped rich leads and left blank space on sparse
    // ones.
    if (crossAxisCount == 1 && sliver) {
      return SliverList.separated(
        itemCount: leads.length,
        separatorBuilder: (_, _) => const SizedBox(height: 16),
        itemBuilder: (_, i) => buildCard(leads[i], flexible: true),
      );
    }
    if (crossAxisCount == 1) {
      return Column(
        children: [
          for (var i = 0; i < leads.length; i++) ...[
            if (i > 0) const SizedBox(height: 16),
            buildCard(leads[i], flexible: true),
          ],
        ],
      );
    }

    // Multi-column: a content-sized masonry instead of a fixed-height grid.
    // The old GridView locked every cell to 360px, which clipped rich leads
    // (booked + follow-up + reminder note overflowed by ~26px) and left blank
    // space on sparse ones. Distributing leads round-robin across N columns of
    // content-sized cards keeps reading order (row-major) while letting each
    // card be exactly as tall as its content.
    final columns = List.generate(crossAxisCount, (_) => <Widget>[]);
    for (var i = 0; i < leads.length; i++) {
      final col = columns[i % crossAxisCount];
      if (col.isNotEmpty) col.add(const SizedBox(height: 16));
      col.add(buildCard(leads[i], flexible: true));
    }

    final grid = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var c = 0; c < crossAxisCount; c++) ...[
          if (c > 0) const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: columns[c],
            ),
          ),
        ],
      ],
    );
    return sliver ? SliverToBoxAdapter(child: grid) : grid;
  }
}

// ─────────────────────────────────────────────────────────
//  Lead Card (fully responsive grid card with hover animation & eye icon)
// ─────────────────────────────────────────────────────────
class _LeadCard extends StatefulWidget {
  final Lead lead;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onRecordOutcome;
  final VoidCallback onConvert;
  final VoidCallback onViewDetails;
  /// When true the card sizes to its content (used for the single-column mobile
  /// list) instead of filling a fixed-height grid cell.
  final bool flexible;
  final bool showAssignedTo;
  final String? assignedName;

  const _LeadCard({
    required this.lead,
    required this.onEdit,
    required this.onDelete,
    required this.onRecordOutcome,
    required this.onConvert,
    required this.onViewDetails,
    this.flexible = false,
    this.showAssignedTo = false,
    this.assignedName,
    this.canReviewLost = false,
  });

  /// Reviewer roles get a "Review Lost request" button on pending-lost leads.
  final bool canReviewLost;

  @override
  State<_LeadCard> createState() => _LeadCardState();
}

class _LeadCardState extends State<_LeadCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final lead = widget.lead;
    final crm = context.crmColors;
    final color = _statusColor(lead.status);

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        transform: _isHovered ? Matrix4.translationValues(0, -4, 0) : Matrix4.identity(),
        decoration: BoxDecoration(
          color: crm.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _isHovered ? crm.primary.withValues(alpha: 0.5) : crm.border,
            width: _isHovered ? 1.5 : 1.0,
          ),
          boxShadow: [
            if (_isHovered)
              BoxShadow(
                color: crm.primary.withValues(alpha: 0.08),
                blurRadius: 16,
                offset: const Offset(0, 8),
              )
            else
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: widget.onViewDetails,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: widget.flexible ? MainAxisSize.min : MainAxisSize.max,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.calendar_today_outlined, size: 12, color: crm.textSecondary),
                          const SizedBox(width: 4),
                          Text(
                            _fmtDate(lead.leadDate),
                            style: TextStyle(fontSize: 11, color: crm.textSecondary, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                      const SizedBox(width: 6),
                      // Flexible so a long status ("Pending Lost Approval")
                      // shrinks instead of overflowing the card.
                      Flexible(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            LeadPriorityChip(lead.priority, dense: true),
                            const SizedBox(width: 6),
                            Flexible(child: _StatusBadge(status: lead.status)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    lead.name,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () => _launchCall(context, lead.phone),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFF22C55E).withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFF22C55E).withValues(alpha: 0.2)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.call_rounded, size: 12, color: Color(0xFF22C55E)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              lead.phone.isNotEmpty ? lead.phone : 'No phone',
                              style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF22C55E),
                                  fontWeight: FontWeight.w600),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const Text(
                            'Tap to call',
                            style: TextStyle(fontSize: 10, color: Color(0xFF22C55E)),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Optional alternate contact — also tap-to-call.
                  if (lead.alternateNumber.trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    GestureDetector(
                      onTap: () => _launchCall(context, lead.alternateNumber),
                      child: Row(
                        children: [
                          const Icon(Icons.phone_forwarded_outlined,
                              size: 12, color: Color(0xFF6366F1)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Alt: ${lead.alternateNumber}',
                              style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF6366F1),
                                  fontWeight: FontWeight.w600),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  _InfoRow(icon: Icons.campaign_outlined, label: 'Source', value: lead.source),
                  const SizedBox(height: 6),
                  _InfoRow(
                    icon: Icons.celebration_outlined,
                    label: 'Event',
                    // Prefer the new Event Type; fall back to legacy Lead Type
                    // for leads created before the field existed.
                    value: lead.eventType.isNotEmpty ? lead.eventType : lead.leadType,
                  ),
                  const SizedBox(height: 6),
                  _InfoRow(icon: Icons.location_on_outlined, label: 'Location', value: lead.location.isNotEmpty ? lead.location : '-'),
                  const SizedBox(height: 6),
                  // Marketing details — only the ones that were filled in
                  if (lead.country.isNotEmpty || lead.city.isNotEmpty) ...[
                    _InfoRow(
                      icon: Icons.public_outlined,
                      label: 'Market',
                      value: [lead.city, lead.country].where((x) => x.isNotEmpty).join(', '),
                    ),
                    const SizedBox(height: 6),
                  ],
                  if (lead.whatsapp.isNotEmpty) ...[
                    _InfoRow(icon: Icons.chat_outlined, label: 'WhatsApp', value: lead.whatsapp),
                    const SizedBox(height: 6),
                  ],
                  if ((lead.email ?? '').isNotEmpty) ...[
                    _InfoRow(icon: Icons.email_outlined, label: 'Email', value: lead.email!),
                    const SizedBox(height: 6),
                  ],
                  if (lead.budget != null) ...[
                    _InfoRow(
                      icon: Icons.payments_outlined,
                      label: 'Budget',
                      value: '${currencySign(lead.budgetCurrency)}${_fmtBudget(lead.budget!)}',
                    ),
                    const SizedBox(height: 6),
                  ],
                  if (lead.language.isNotEmpty) ...[
                    _InfoRow(icon: Icons.translate_outlined, label: 'Language', value: lead.language),
                    const SizedBox(height: 6),
                  ],
                  if (lead.referralPartner.isNotEmpty) ...[
                    _InfoRow(icon: Icons.group_add_outlined, label: 'Referred by', value: lead.referralPartner),
                    const SizedBox(height: 6),
                  ],
                  if (lead.creative.isNotEmpty) ...[
                    _InfoRow(icon: Icons.movie_creation_outlined, label: 'Creative', value: lead.creative),
                    const SizedBox(height: 6),
                  ],
                  if (lead.pincode.isNotEmpty || lead.district.isNotEmpty) ...[
                    _InfoRow(
                      icon: Icons.pin_drop_outlined,
                      label: 'Area',
                      value: [lead.pincode, lead.district, if (lead.region.isNotEmpty && lead.region != lead.district) lead.region]
                          .where((x) => x.isNotEmpty)
                          .join(' · '),
                    ),
                    const SizedBox(height: 6),
                  ],
                  // Two separate dates once converted: the event itself (from
                  // the booking) and the day the booking was made.
                  _InfoRow(
                    icon: Icons.calendar_today_outlined,
                    label: 'Event Date',
                    value: _fmtDate(lead.eventDate ?? lead.enquiryDate),
                  ),
                  // how full her date is in her region (booking intelligence) — open leads with a real date only
                  if (leadDayQuery(lead) case final q?)
                    Padding(padding: const EdgeInsets.only(top: 4, left: 20), child: DateLevelChip(query: q)),

                  if (lead.bookedDate != null || lead.followUpDate != null) ...[
                    const SizedBox(height: 6),
                    if (lead.bookedDate != null)
                      _InfoRow(
                        icon: Icons.bookmark_added_outlined,
                        label: 'Booked On',
                        value: _fmtDate(lead.bookedDate!),
                        valueColor: const Color(0xFF22C55E),
                      ),
                    if (lead.followUpDate != null)
                      Row(
                        children: [
                          const Icon(Icons.event_available_outlined, size: 14, color: Color(0xFFF97316)),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'Follow-up: ${_fmtDateTime(lead.followUpDate!)}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFFF97316),
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                  ],
                  // How many times this lead has been followed up — shown even
                  // after it has moved off the Follow-up stage.
                  if (lead.followUpCount > 0) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.repeat_rounded, size: 14, color: Color(0xFFF97316)),
                        const SizedBox(width: 4),
                        Text(
                          '${lead.followUpCount} follow-up${lead.followUpCount == 1 ? '' : 's'}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFFF97316),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (lead.remarks.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: color.withValues(alpha: 0.15)),
                      ),
                      child: Text(
                        lead.remarks,
                        style: TextStyle(fontSize: 11, color: crm.textSecondary, height: 1.3),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                  if (widget.showAssignedTo) ...[
                    const SizedBox(height: 8),
                    _InfoRow(
                      icon: Icons.person_outline,
                      label: 'Assigned',
                      value: widget.assignedName ?? 'Unassigned',
                      valueColor: widget.assignedName == null ? Colors.red : crm.primary,
                    ),
                  ],
                  if (lead.createdByName.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _InfoRow(
                      icon: Icons.person_add_alt_outlined,
                      label: 'Added by',
                      value: lead.createdByName,
                    ),
                  ],
                  // Fixed-height grid cells push the actions to the bottom; the
                  // content-sized mobile card just leaves a small gap.
                  if (widget.flexible) const SizedBox(height: 12) else const Spacer(),
                  if (lead.status == 'Pending Lost Approval') ...[
                    _PendingLostStrip(
                      canReview: widget.canReviewLost,
                      onReview: widget.onRecordOutcome,
                    ),
                    const SizedBox(height: 6),
                  ],
                  const Divider(height: 12),
                  // phones: the 3 main actions at 44 px, the rest in a ⋯ menu (8 icons of 32 px, Edit beside Delete, were
                  // hard to hit); desktop: the row of icons as before
                  if (context.isPhone)
                    _PhoneLeadActions(
                      main: [
                        _LeadAction(Icons.call_rounded, 'Call (Cloud/SIM)', const Color(0xFF22C55E),
                            () => _initiateCallFlow(context, lead.phone)),
                        _LeadAction(Icons.chat_bubble_outline_rounded, 'WhatsApp Message', const Color(0xFF25D366),
                            () => _launchWhatsApp(context, lead.phone)),
                        _LeadAction(Icons.add_circle_outline_rounded, 'Record Outcome', Colors.orange,
                            widget.onRecordOutcome),
                      ],
                      more: [
                        _LeadAction(Icons.visibility_outlined, 'View Details', Colors.blue, widget.onViewDetails),
                        if (canConvertLead(lead))
                          _LeadAction(Icons.event_available_outlined, 'Convert to Booking', const Color(0xFFEAB308),
                              widget.onConvert),
                        if (canAddAnotherBooking(lead))
                          _LeadAction(Icons.add_task_outlined, 'Add Another Booking', const Color(0xFF10B981),
                              () => addAnotherBookingForLead(context, lead)),
                        _LeadAction(Icons.edit_outlined, 'Edit', const Color(0xFF6C63FF), widget.onEdit),
                        _LeadAction(Icons.delete_outline, 'Delete', Colors.red, widget.onDelete),
                      ],
                    )
                  else
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _ActionButton(
                        icon: Icons.visibility_outlined,
                        tooltip: 'View Details',
                        color: Colors.blue,
                        onPressed: widget.onViewDetails,
                      ),
                      _ActionButton(
                        icon: Icons.call_rounded,
                        tooltip: 'Call (Cloud/SIM)',
                        color: const Color(0xFF22C55E),
                        onPressed: () => _initiateCallFlow(context, lead.phone),
                      ),
                      _ActionButton(
                        icon: Icons.chat_bubble_outline_rounded,
                        tooltip: 'WhatsApp Message',
                        color: const Color(0xFF25D366),
                        onPressed: () => _launchWhatsApp(context, lead.phone),
                      ),
                      _ActionButton(
                        icon: Icons.add_circle_outline_rounded,
                        tooltip: 'Record Outcome',
                        color: Colors.orange,
                        onPressed: widget.onRecordOutcome,
                      ),
                      if (canConvertLead(lead))
                        _ActionButton(
                          icon: Icons.event_available_outlined,
                          tooltip: 'Convert to Booking',
                          color: const Color(0xFFEAB308),
                          onPressed: widget.onConvert,
                        ),
                      if (canAddAnotherBooking(lead))
                        _ActionButton(
                          icon: Icons.add_task_outlined,
                          tooltip: 'Add Another Booking',
                          color: const Color(0xFF10B981),
                          onPressed: () =>
                              addAnotherBookingForLead(context, lead),
                        ),
                      _ActionButton(
                        icon: Icons.edit_outlined,
                        tooltip: 'Edit',
                        color: const Color(0xFF6C63FF),
                        onPressed: widget.onEdit,
                      ),
                      _ActionButton(
                        icon: Icons.delete_outline,
                        tooltip: 'Delete',
                        color: Colors.red,
                        onPressed: widget.onDelete,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One lead action: its icon, name (tooltip / menu text), colour and what it does.
class _LeadAction {
  const _LeadAction(this.icon, this.label, this.color, this.onPressed);
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onPressed;
}

/// A lead card's actions on a phone: [main] as 44 px icon buttons, [more] in a ⋯ menu (same icons and colours).
class _PhoneLeadActions extends StatelessWidget {
  const _PhoneLeadActions({required this.main, required this.more});

  final List<_LeadAction> main;
  final List<_LeadAction> more;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final a in main)
          SizedBox(
            width: 44,
            height: 44,
            child: IconButton(
              padding: EdgeInsets.zero,
              icon: Icon(a.icon, size: 22),
              tooltip: a.label,
              color: a.color,
              onPressed: a.onPressed,
            ),
          ),
        const Spacer(),
        PopupMenuButton<_LeadAction>(
          tooltip: 'More actions',
          icon: const Icon(Icons.more_horiz),
          onSelected: (a) => a.onPressed(),
          itemBuilder: (_) => [
            for (final a in more)
              PopupMenuItem<_LeadAction>(
                value: a,
                child: Row(
                  children: [
                    Icon(a.icon, size: 20, color: a.color),
                    const SizedBox(width: 12),
                    Text(a.label, style: a.color == Colors.red ? const TextStyle(color: Colors.red) : null),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback onPressed;

  const _ActionButton({
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 32,
      height: 32,
      child: IconButton(
        padding: EdgeInsets.zero,
        icon: Icon(icon, size: 18),
        tooltip: tooltip,
        color: color,
        onPressed: onPressed,
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Row(
      children: [
        Icon(icon, size: 15, color: crm.textSecondary),
        6.w,
        Text(
          '$label: ',
          style: TextStyle(fontSize: 13, color: crm.textSecondary),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: valueColor,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _BottomSheetHandle extends StatelessWidget {
  const _BottomSheetHandle();
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 4),
        child: Center(
          child: Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
      );
}

// ─────────────────────────────────────────────────────────
//  Shared small widgets
// ─────────────────────────────────────────────────────────

/// Amber strip on a lead card awaiting lost approval: reviewers get a
/// "Review Lost request" button (opens the outcome dialog with Approve /
/// Reject); executives see that it is waiting on the manager.
class _PendingLostStrip extends StatelessWidget {
  final bool canReview;
  final VoidCallback onReview;
  const _PendingLostStrip({required this.canReview, required this.onReview});

  @override
  Widget build(BuildContext context) {
    const amber = Color(0xFFB45309);
    if (!canReview) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF3C7),
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Row(
          children: [
            Icon(Icons.hourglass_top_rounded, size: 14, color: amber),
            SizedBox(width: 6),
            Expanded(
              child: Text(
                'Waiting for sales manager approval',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: amber),
              ),
            ),
          ],
        ),
      );
    }
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        onPressed: onReview,
        icon: const Icon(Icons.gavel_rounded, size: 16),
        label: const Text('Review Lost request'),
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFFF59E0B),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 10),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;
  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(status);
    // Short label on cards; the full status is in the tooltip.
    final label = status == 'Pending Lost Approval' ? 'Lost · Pending' : status;
    return Tooltip(
      message: status,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.5)),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

Future<void> _runWithReportLoader({
  required BuildContext context,
  required CrmTheme crmColors,
  required Future<void> Function() action,
}) async {
  NavigatorState? dialogNavigator;
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext dialogContext) {
      dialogNavigator = Navigator.of(dialogContext);
      return Dialog(
        elevation: 0,
        backgroundColor: Colors.transparent,
        child: Center(
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: crmColors.surface,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.15),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(crmColors.primary),
                ),
                const SizedBox(height: 16),
                Text(
                  'Generating Report',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: crmColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Please wait while the PDF is prepared...',
                  style: TextStyle(
                    color: crmColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );

  // Yield frame to render loading dialog
  await Future.delayed(const Duration(milliseconds: 100));

  try {
    await action();
  } catch (e) {
    if (context.mounted) {
      showErrorSnackBar(context, e);
    }
  } finally {
    if (dialogNavigator != null && dialogNavigator!.mounted) {
      dialogNavigator!.pop();
    }
  }
}

// ─────────────────────────────────────────────────────────
//  WhatsApp helper
// ─────────────────────────────────────────────────────────
Future<void> _launchWhatsApp(BuildContext context, String phone) async {
  var cleaned = phone.replaceAll(RegExp(r'\D'), '');
  if (cleaned.startsWith('0')) {
    cleaned = cleaned.substring(1);
  }
  if (cleaned.length == 10) {
    cleaned = '91$cleaned';
  }
  if (cleaned.isEmpty) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No phone number available')),
      );
    }
    return;
  }
  final uri = Uri.parse('https://wa.me/$cleaned');
  if (await canLaunchUrl(uri)) {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } else {
    if (context.mounted) {
      showErrorSnackBar(context, null, fallback: 'Cannot open WhatsApp for $cleaned');
    }
  }
}

// ─────────────────────────────────────────────────────────
//  Initiate Call flow (Cloud vs Standard)
// ─────────────────────────────────────────────────────────
void _initiateCallFlow(BuildContext context, String phone) {
  if (phone.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No phone number available')),
    );
    return;
  }
  showModalBottomSheet(
    context: context,
    backgroundColor: context.crmColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (context) {
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _BottomSheetHandle(),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'Initiate Call to $phone',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.cloud_outlined, color: Colors.blue),
              title: const Text('Cloud Calling (Recorded)'),
              subtitle: const Text('Initiate call via cloud gateway with recording'),
              onTap: () {
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Initiating Cloud Call to $phone (Recording active)...'),
                    backgroundColor: Colors.blue[700],
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.phone_outlined, color: Colors.green),
              title: const Text('Standard Phone Calling'),
              subtitle: const Text('Dial directly using your device SIM card'),
              onTap: () {
                Navigator.of(context).pop();
                _launchCall(context, phone);
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      );
    },
  );
}

// ─────────────────────────────────────────────────────────
//  Record Outcome Dialog helpers
// ─────────────────────────────────────────────────────────
void _showRecordOutcomeDialog(BuildContext context, WidgetRef ref, Lead lead) {
  showDialog(
    context: context,
    builder: (context) {
      return _RecordOutcomeDialog(lead: lead);
    },
  );
}

class _RecordOutcomeDialog extends HookConsumerWidget {
  final Lead lead;

  const _RecordOutcomeDialog({required this.lead});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final session = ref.watch(authSessionProvider);
    final canReview = isLostReviewer(session?.role);
    final isPendingLost = lead.status == 'Pending Lost Approval';
    final status = useState(coerceLeadStatus(lead.status));
    final followUpDate = useState<DateTime?>(lead.followUpDate);
    final remarksCtrl = useTextEditingController(text: lead.remarks);
    final reasonCtrl = useTextEditingController(text: lead.reason);
    final competitorCtrl = useTextEditingController(text: lead.competitorName);
    final reviewNoteCtrl = useTextEditingController();
    final reminderMinutes = useState<int>(0); // 0 = None, 5 = 5m prior, 10 = 10m prior
    final lostAttachmentPath = useState<String?>(null);
    final isSaving = useState(false);

    Future<void> pickAttachment() async {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.gallery);
      if (picked != null) {
        lostAttachmentPath.value = picked.path;
      }
    }

    Future<void> pickDateTime() async {
      final pickedDate = await showDatePicker(
        context: context,
        initialDate: followUpDate.value ?? DateTime.now(),
        firstDate: DateTime(2015),
        lastDate: DateTime(2100),
      );
      if (pickedDate == null) return;
      if (!context.mounted) return;
      final pickedTime = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.now(),
      );
      if (pickedTime == null) return;
      followUpDate.value = DateTime(
        pickedDate.year, pickedDate.month, pickedDate.day,
        pickedTime.hour, pickedTime.minute,
      );
    }

    // Marking a lead Lost is a request that a Sales Manager / Regional Manager
    // (or Admin) must approve — it does NOT close the lead outright. Reason and
    // remarks are mandatory; competitor name is optional. Reviewers still go
    // through this call, but the server closes the lead for them immediately.
    Future<void> requestLost() async {
      if (reasonCtrl.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('A Lost reason is required')),
        );
        return;
      }
      if (remarksCtrl.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Remarks are required to mark a lead Lost')),
        );
        return;
      }
      isSaving.value = true;
      try {
        await ref.read(leadServiceProvider).requestLostApproval(
              lead.id,
              reason: reasonCtrl.text.trim(),
              remarks: remarksCtrl.text.trim(),
              competitorName: competitorCtrl.text.trim(),
              lostAttachment: lostAttachmentPath.value,
            );
        // Refresh here (not via a caller callback) so it runs even if the row
        // that opened this dialog was rebuilt away meanwhile.
        ref.refreshData.leads();
        if (context.mounted) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(canReview
                  ? 'Lead marked as Lost.'
                  : 'Lost request submitted for approval.'),
              backgroundColor: Colors.green[700],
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
    }

    // A reviewer approves (→ Lost) or rejects (→ back to the prior stage) a
    // pending lost request.
    Future<void> reviewLost(bool approve) async {
      isSaving.value = true;
      try {
        await ref.read(leadServiceProvider).reviewLostApproval(
              lead.id,
              approve: approve,
              note: reviewNoteCtrl.text.trim(),
            );
        // Refresh here (not via a caller callback) so it runs even if the row
        // that opened this dialog was rebuilt away meanwhile.
        ref.refreshData.leads();
        if (context.mounted) {
          Navigator.of(context).pop();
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
        if (context.mounted) {
          showErrorSnackBar(context, e);
        }
      } finally {
        if (context.mounted) isSaving.value = false;
      }
    }

    Future<void> saveOutcome() async {
      // Lost is not a plain status change — it routes through the approval flow.
      if (status.value == 'Lost') {
        await requestLost();
        return;
      }
      isSaving.value = true;
      try {
        final dio = ref.read(dioProvider);

        // Persist the reminder offset in remarks as a machine-readable tag so
        // reconcile() can restore it on later reloads. Strip any previous tag
        // first so repeated saves don't accumulate duplicates.
        var finalRemarks = remarksCtrl.text
            .replaceAll(RegExp(r'\n?\[Reminder set for \d+ minutes prior\]'), '')
            .trimRight();
        if (status.value == 'Follow-up' && reminderMinutes.value > 0) {
          finalRemarks += '\n[Reminder set for ${reminderMinutes.value} minutes prior]';
        }

        final payload = {
          'name': lead.name,
          'phone': lead.phone,
          'source': lead.source,
          'location': lead.location,
          'leadType': lead.leadType,
          'eventType': lead.eventType,
          'alternateNumber': lead.alternateNumber,
          'enquiryDate': lead.enquiryDate.toUtc().toIso8601String(),
          'bookedDate': lead.bookedDate?.toUtc().toIso8601String(),
          // Send the follow-up as a UTC instant (…Z). The picker gives a LOCAL
          // DateTime; plain toIso8601String() drops the zone, so the UTC server
          // misreads it as UTC and every later display is shifted by the local
          // offset (e.g. IST +5:30). toUtc() makes the round-trip correct.
          'followUpDate': followUpDate.value?.toUtc().toIso8601String(),
          'status': status.value,
          'reason': reasonCtrl.text,
          'remarks': finalRemarks,
        };

        await dio.put('/leads/${lead.id}', data: payload);

        // Arm (or clear) the on-device follow-up alarm immediately, so it's in
        // sync right away — not only after the next leads-screen reload. Uses
        // the LOCAL picker value (not the UTC-serialised one). Salesperson only.
        if (session?.role == 'sales') {
          if (status.value == 'Follow-up' && followUpDate.value != null) {
            await FollowUpAlarmService.instance.scheduleForLead(FollowUpReminder(
              leadId: lead.id,
              name: lead.name,
              phone: lead.phone,
              followUpAt: followUpDate.value!,
              reminderMinutes: reminderMinutes.value,
            ));
          } else {
            await FollowUpAlarmService.instance.cancelForLead(lead.id);
          }
        }

        // Refresh here (not via a caller callback) so it runs even if the row
        // that opened this dialog was rebuilt away meanwhile.
        ref.refreshData.leads();

        if (context.mounted) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(status.value == 'Follow-up' && followUpDate.value != null
                ? (reminderMinutes.value > 0
                    ? 'Outcome saved — alarm set ${reminderMinutes.value} min before the follow-up.'
                    : 'Outcome saved — alarm set for the follow-up time.')
                : 'Outcome updated successfully!'),
              backgroundColor: Colors.green[700],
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
    }

    // the phone layout of the Cancel / save buttons (desktop builds its own row below)
    final outcomeActions = <Widget>[
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      ElevatedButton(
        onPressed: isSaving.value ? null : saveOutcome,
        style: ElevatedButton.styleFrom(
          backgroundColor: status.value == 'Lost' ? const Color(0xFFB91C1C) : crm.primary,
          foregroundColor: Colors.white,
        ),
        child: isSaving.value
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : Text(status.value == 'Lost' ? (canReview ? 'Mark Lost' : 'Request Lost Approval') : 'Save Outcome'),
      ),
    ];

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 450),
        padding: const EdgeInsets.all(24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Record Outcome',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Divider(),
              const SizedBox(height: 12),

              // ── A lead awaiting lost approval: show the request + reviewer actions.
              if (isPendingLost) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFF59E0B)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: const [
                          Icon(Icons.hourglass_top, size: 18, color: Color(0xFFB45309)),
                          SizedBox(width: 8),
                          Text(
                            'Pending Lost Approval',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFB45309),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _pendingLostRow('Reason', lead.reason),
                      _pendingLostRow('Remarks', lead.remarks),
                      if (lead.competitorName.trim().isNotEmpty)
                        _pendingLostRow('Competitor', lead.competitorName),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (canReview) ...[
                  TextFormField(
                    controller: reviewNoteCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Review note (optional)',
                      prefixIcon: Icon(Icons.rate_review_outlined),
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: isSaving.value ? null : () => reviewLost(false),
                          icon: const Icon(Icons.close),
                          label: const Text('Reject'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFB91C1C),
                            side: const BorderSide(color: Color(0xFFB91C1C)),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: isSaving.value ? null : () => reviewLost(true),
                          icon: isSaving.value
                              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Icon(Icons.check),
                          label: const Text('Approve'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF15803D),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  const Text(
                    'This lead is awaiting a manager\'s approval before it can be '
                    'closed as Lost. You will be notified once it is reviewed.',
                    style: TextStyle(color: Colors.black54, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Close'),
                    ),
                  ),
                ],
              ] else ...[
                // ── Normal outcome editor.
                // Status Dropdown
                DropdownButtonFormField<String>(
                  initialValue: status.value,
                  decoration: const InputDecoration(
                    labelText: 'Select Status / Outcome *',
                    prefixIcon: Icon(Icons.info_outline),
                  ),
                  items: kOutcomeStatuses
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) {
                    status.value = v!;
                    if (v != 'Follow-up') followUpDate.value = null;
                  },
                ),
                const SizedBox(height: 16),

                // Follow-up Date/Time
                if (status.value == 'Follow-up') ...[
                  InkWell(
                    onTap: pickDateTime,
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Follow-up Date & Time *',
                        prefixIcon: Icon(Icons.event_available_outlined, color: Color(0xFFF97316)),
                      ),
                      child: Text(
                        followUpDate.value != null
                            ? _fmtDateTime(followUpDate.value!)
                            : 'Tap to schedule',
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Reminder Offset
                  DropdownButtonFormField<int>(
                    initialValue: reminderMinutes.value,
                    decoration: const InputDecoration(
                      labelText: 'Set Reminder',
                      prefixIcon: Icon(Icons.alarm_on_outlined),
                    ),
                    items: const [
                      DropdownMenuItem(value: 0, child: Text('No Reminder')),
                      DropdownMenuItem(value: 5, child: Text('5 minutes prior')),
                      DropdownMenuItem(value: 10, child: Text('10 minutes prior')),
                      DropdownMenuItem(value: 30, child: Text('30 minutes prior')),
                    ],
                    onChanged: (v) {
                      if (v != null) reminderMinutes.value = v;
                    },
                  ),
                  const SizedBox(height: 16),
                ],

                // Lost workflow fields: reason + competitor (remarks below is
                // reused as the mandatory remark for a lost request).
                if (status.value == 'Lost') ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF7ED),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFFED7AA)),
                    ),
                    child: Text(
                      canReview
                          ? 'This will close the lead as Lost and record the reason in the audit log.'
                          : 'Marking Lost sends a request to your manager for approval. '
                              'The lead stays open until it is approved.',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF9A3412)),
                    ),
                  ),
                  TextFormField(
                    controller: reasonCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Reason for Lost *',
                      prefixIcon: Icon(Icons.help_outline),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: competitorCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Competitor Name (optional)',
                      prefixIcon: Icon(Icons.groups_outlined),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      ElevatedButton.icon(
                        onPressed: pickAttachment,
                        icon: const Icon(Icons.attach_file, size: 18),
                        label: const Text('Add Attachment'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.grey[200],
                          foregroundColor: Colors.black87,
                          elevation: 0,
                        ),
                      ),
                      const SizedBox(width: 12),
                      if (lostAttachmentPath.value != null)
                        const Expanded(
                          child: Text('Attachment added',
                            style: TextStyle(color: Colors.green, fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],

                // Remarks
                TextFormField(
                  controller: remarksCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: status.value == 'Lost'
                        ? 'Remarks *'
                        : 'Remarks / Call Context',
                    prefixIcon: const Icon(Icons.notes),
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 24),

                // Actions. Phones: they stack (main one on top) when they don't fit side by side — "Request Lost Approval"
                // was cut off; desktop: one row as before.
                if (context.isPhone)
                  OverflowBar(
                    alignment: MainAxisAlignment.end,
                    overflowAlignment: OverflowBarAlignment.end,
                    overflowDirection: VerticalDirection.up,
                    spacing: 12,
                    overflowSpacing: 8,
                    children: outcomeActions,
                  )
                else
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton(
                      onPressed: isSaving.value ? null : saveOutcome,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: status.value == 'Lost'
                            ? const Color(0xFFB91C1C)
                            : crm.primary,
                        foregroundColor: Colors.white,
                      ),
                      child: isSaving.value
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Text(status.value == 'Lost'
                              ? (canReview ? 'Mark Lost' : 'Request Lost Approval')
                              : 'Save Outcome'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// One labelled row inside the pending-lost-approval summary panel.
Widget _pendingLostRow(String label, String value) {
  final text = value.trim().isEmpty ? '—' : value.trim();
  return Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 84,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF92400E),
            ),
          ),
        ),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 12, color: Color(0xFF78350F)),
          ),
        ),
      ],
    ),
  );
}

// ─────────────────────────────────────────────────────────
//  Lead Stats Dashboard Card
// ─────────────────────────────────────────────────────────
class _LeadStatsRow extends StatelessWidget {
  final Map<String, int> stats;
  /// Currently applied status filter, so the matching card reads as selected.
  final String activeStatus;
  /// Tapping a card filters the list to that status ('All' clears it).
  final ValueChanged<String>? onSelect;

  const _LeadStatsRow({
    required this.stats,
    this.activeStatus = 'All',
    this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final isMobile = ResponsiveBuilder.isMobile(context);

    final newCount = stats['New'] ?? 0;
    final followUpCount = stats['Follow-up'] ?? 0;
    final closedCount = stats['Closed'] ?? 0;
    final missedCount = stats['Missed'] ?? 0;

    Widget buildStatCard(String title, int count, IconData icon, Color color,
        {String? filterValue}) {
      final selected = filterValue != null && filterValue == activeStatus;
      final card = Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.07) : crm.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: selected ? color : crm.border,
              width: selected ? 1.6 : 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _phoneOneLine(
                    context,
                    Text(
                      count.toString(),
                      style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: crm.textPrimary,
                          height: 1.0),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    title,
                    style: TextStyle(
                        fontSize: 12,
                        color: crm.textSecondary,
                        fontWeight: FontWeight.w500),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (selected)
              Icon(Icons.close_rounded, size: 16, color: color),
          ],
        ),
      );

      if (filterValue == null || onSelect == null) return card;
      return InkWell(
        borderRadius: BorderRadius.circular(12),
        // Tapping the active card clears the filter.
        onTap: () => onSelect!(selected ? 'All' : filterValue),
        child: card,
      );
    }

    if (isMobile) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(
                  child: buildStatCard('New Leads', newCount,
                      Icons.auto_awesome_rounded, Colors.blue,
                      filterValue: 'New')),
              const SizedBox(width: 10),
              Expanded(
                  child: buildStatCard('Follow-up', followUpCount, Icons.autorenew_rounded,
                      Colors.orange,
                      filterValue: 'Follow-up')),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                  child: buildStatCard('Closed', closedCount,
                      Icons.verified_rounded, Colors.green,
                      filterValue: 'Converted')),
              const SizedBox(width: 10),
              Expanded(
                  child: buildStatCard('Missed', missedCount,
                      Icons.report_rounded, Colors.red)),
            ],
          ),
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = (constraints.maxWidth - 36) / 4;
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            SizedBox(
                width: itemWidth,
                child: buildStatCard('New Leads', newCount,
                    Icons.auto_awesome_rounded, Colors.blue,
                    filterValue: 'New')),
            SizedBox(
                width: itemWidth,
                child: buildStatCard(
                    'Follow-up', followUpCount, Icons.autorenew_rounded, Colors.orange,
                    filterValue: 'Follow-up')),
            SizedBox(
                width: itemWidth,
                child: buildStatCard('Closed Leads', closedCount,
                    Icons.verified_rounded, Colors.green,
                    filterValue: 'Converted')),
            SizedBox(
                width: itemWidth,
                child: buildStatCard('Missed Leads', missedCount,
                    Icons.report_rounded, Colors.red)),
          ],
        );
      },
    );
  }
}

/// Follow-up management widgets required by the enhancement spec:
/// Today's Follow-ups, Pending, Completed and Overdue.
class _FollowUpStatsRow extends StatelessWidget {
  final Map<String, int> stats;

  const _FollowUpStatsRow({required this.stats});

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final isMobile = ResponsiveBuilder.isMobile(context);

    final cards = <Widget>[
      _miniStat(crm, "Today's Follow-ups", stats['followUpsToday'] ?? 0,
          Icons.event_available_rounded, const Color(0xFFF59E0B)),
      _miniStat(crm, 'Pending', stats['followUpsPending'] ?? 0,
          Icons.hourglass_top_rounded, const Color(0xFF3B82F6)),
      _miniStat(crm, 'Completed', stats['followUpsCompleted'] ?? 0,
          Icons.task_alt_rounded, const Color(0xFF16A34A)),
      _miniStat(crm, 'Overdue', stats['followUpsOverdue'] ?? 0,
          Icons.notification_important_rounded, const Color(0xFFDC2626)),
    ];

    if (isMobile) {
      // 2×2 grid — four cards in one row is unreadable on a phone.
      return Column(
        children: [
          Row(children: [
            Expanded(child: cards[0]),
            const SizedBox(width: 8),
            Expanded(child: cards[1]),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: cards[2]),
            const SizedBox(width: 8),
            Expanded(child: cards[3]),
          ]),
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = (constraints.maxWidth - 36) / 4;
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final c in cards) SizedBox(width: itemWidth, child: c),
          ],
        );
      },
    );
  }

  Widget _miniStat(
      CrmTheme crm, String title, int count, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: crm.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: crm.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: color, size: 19),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  count.toString(),
                  style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: crm.textPrimary,
                      height: 1.0),
                ),
                const SizedBox(height: 2),
                Text(
                  title,
                  style: TextStyle(fontSize: 10.5, color: crm.textSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────
//  Duplicate mobile number
// ─────────────────────────────────────────────────────────

/// The existing lead from the server's "number already used" (409) reply.
Map<String, dynamic>? _duplicateFrom(Object error) {
  final cause = error is AppException ? error.cause : error;
  if (cause is! DioException || cause.response?.statusCode != 409) return null;
  final data = cause.response?.data;
  if (data is! Map) return null;
  final dupe = data['duplicate'];
  if (dupe is Map) return dupe.cast<String, dynamic>();
  // "Already being saved" (double tap) has no lead attached.
  return {'message': data['message']?.toString() ?? 'This number is already being saved.'};
}

/// Explains that the number already has a lead, and offers to open it.
Future<void> _showDuplicateLeadDialog(BuildContext context, Map<String, dynamic> dupe) {
  final id = dupe['id']?.toString() ?? '';
  final name = dupe['name']?.toString() ?? '';
  final owner = dupe['owner']?.toString() ?? '';
  final status = dupe['status']?.toString() ?? '';
  final phone = dupe['phone']?.toString() ?? '';
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.person_search_rounded, size: 32),
      title: Text(id.isEmpty ? 'Already saving' : 'This number already has a lead'),
      content: Text(
        id.isEmpty
            ? dupe['message']?.toString() ?? ''
            : [
                '$name${phone.isNotEmpty ? ' · $phone' : ''}',
                if (status.isNotEmpty) 'Status: $status',
                if (owner.isNotEmpty) 'Handled by: $owner',
                '',
                'One mobile number can have only one lead. Update the existing lead '
                    '(add a remark or follow-up) instead of adding it again.',
              ].join('\n'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        if (id.isNotEmpty)
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              context.go('/sales/leads/$id');
            },
            icon: const Icon(Icons.open_in_new_rounded, size: 18),
            label: const Text('Open existing lead'),
          ),
      ],
    ),
  );
}

/// Phones: a one-line text or control scales down a little when it doesn't fit its room, instead of breaking or
/// overflowing (the smallest phones at large text); where it fits, and on wider screens, it is as before.
Widget _phoneOneLine(BuildContext context, Widget child) => context.isPhone
    ? FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: child)
    : child;
