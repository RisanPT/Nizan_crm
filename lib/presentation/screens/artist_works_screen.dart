import 'package:nizan_crm/features/marketing/presentation/footage/work_footage_card.dart';
import 'package:nizan_crm/features/portfolio/presentation/work_detail_sheet.dart' show PortfolioWorkButton;
import 'package:nizan_crm/core/auth/workspace.dart' show effectiveAccessProvider;
import 'dart:async';
import '../common_widgets/reference_images.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/extensions/space_extension.dart';
import 'package:nizan_crm/features/crm/presentation/widgets/crm_booking_care_card.dart';
import 'package:nizan_crm/features/bookings/controllers/booking_provider.dart';
import 'package:nizan_crm/features/bookings/controllers/next_work_provider.dart';
import 'package:nizan_crm/features/bookings/data/next_work_hint.dart';
import 'package:nizan_crm/features/bookings/presentation/widgets/next_work_strip.dart';
import '../../core/providers/auth_provider.dart';
import '../../features/accounts/controllers/collection_controller.dart';
import '../../core/theme/crm_theme.dart';
import 'package:nizan_crm/features/bookings/data/booking.dart';
import '../../core/models/trial.dart';
import '../../core/providers/trial_provider.dart';
import '../../core/utils/booking_print_service.dart';
import '../../services/addon_service_service.dart';
import '../../core/models/addon_service.dart';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import '../../services/upload_service.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/state/data_refresh.dart';

Future<void> _openMapUrl(String url, BuildContext context) async {
  final uri = Uri.tryParse(url.trim());
  if (uri == null) return;
  try {
    if (kIsWeb) {
      await launchUrl(uri);
    } else {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched) {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open Google Maps link.')),
      );
    }
  }
}

// Opens a phone call in the default phone app.
Future<void> _makePhoneCall(String phoneNumber, BuildContext context) async {
  final cleanPhone = phoneNumber.replaceAll(RegExp(r'\s+'), '');
  final uri = Uri.tryParse('tel:$cleanPhone');
  if (uri == null) return;
  var ok = false;
  try {
    if (await canLaunchUrl(uri)) ok = await launchUrl(uri);
  } catch (_) {
    ok = false; // reported below
  }
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Could not launch phone call for $phoneNumber.')),
    );
  }
}

// Opens a WhatsApp chat.
Future<void> _openWhatsApp(String phoneNumber, BuildContext context) async {
  var cleanPhone = phoneNumber.replaceAll(RegExp(r'\D'), '');
  if (cleanPhone.startsWith('0')) {
    cleanPhone = cleanPhone.substring(1);
  }
  if (cleanPhone.length == 10) {
    cleanPhone = '91$cleanPhone';
  }
  final uri = Uri.tryParse('https://wa.me/$cleanPhone');
  if (uri == null) return;
  var ok = false;
  try {
    if (await canLaunchUrl(uri)) {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  } catch (_) {
    ok = false; // reported below
  }
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Could not launch WhatsApp for $phoneNumber.')),
    );
  }
}

// Shows a selection sheet for opening WhatsApp for primary or alternative number.
void _showWhatsAppSelectionBottomSheet(BuildContext context, Booking booking, String primary, String secondary) {
  final crm = context.crmColors;
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (context) {
      return Container(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
        decoration: BoxDecoration(
          color: crm.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: const [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 10,
              offset: Offset(0, -4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Select Number for WhatsApp',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: crm.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      booking.customerName,
                      style: TextStyle(
                        fontSize: 13,
                        color: crm.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _PhoneOptionTile(
              number: primary,
              label: 'Primary Number',
              icon: Icons.chat_rounded,
              color: const Color(0xFF25D366),
              onTap: () {
                Navigator.pop(context);
                _openWhatsApp(primary, context);
              },
            ),
            const SizedBox(height: 12),
            _PhoneOptionTile(
              number: secondary,
              label: 'Alternative Number',
              icon: Icons.chat_bubble_outline_rounded,
              color: const Color(0xFF25D366),
              onTap: () {
                Navigator.pop(context);
                _openWhatsApp(secondary, context);
              },
            ),
          ],
        ),
      );
    },
  );
}

void _showCallSelectionBottomSheet(BuildContext context, Booking booking, String primary, String secondary) {
  final crm = context.crmColors;
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (context) {
      return Container(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
        decoration: BoxDecoration(
          color: crm.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: const [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 10,
              offset: Offset(0, -4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Select Number to Call',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: crm.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      booking.customerName,
                      style: TextStyle(
                        fontSize: 13,
                        color: crm.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _PhoneOptionTile(
              number: primary,
              label: 'Primary Number',
              icon: Icons.phone_rounded,
              color: crm.primary,
              onTap: () {
                Navigator.pop(context);
                _makePhoneCall(primary, context);
              },
            ),
            const SizedBox(height: 12),
            _PhoneOptionTile(
              number: secondary,
              label: 'Alternative Number',
              icon: Icons.phone_android_rounded,
              color: const Color(0xFF22C55E),
              onTap: () {
                Navigator.pop(context);
                _makePhoneCall(secondary, context);
              },
            ),
          ],
        ),
      );
    },
  );
}

void _showMapSelectionBottomSheet(BuildContext context, Booking booking, List<OutfitLook> mapLooks) {
  final crm = context.crmColors;
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (context) {
      return Container(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
        decoration: BoxDecoration(
          color: crm.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: const [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 10,
              offset: Offset(0, -4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Select Location',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: crm.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      booking.customerName,
                      style: TextStyle(
                        fontSize: 13,
                        color: crm.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 20),
            ...mapLooks.map((look) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _PhoneOptionTile(
                number: 'Open Map',
                label: look.lookLabel,
                icon: Icons.location_on_rounded,
                color: const Color(0xFF34A853),
                onTap: () {
                  Navigator.pop(context);
                  _openMapUrl(look.mapUrl, context);
                },
              ),
            )),
          ],
        ),
      );
    },
  );
}

class _PhoneOptionTile extends StatelessWidget {
  final String number;
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _PhoneOptionTile({
    required this.number,
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: crm.background,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: crm.border),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: crm.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    number,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: crm.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: crm.textSecondary,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Colour helpers
// ─────────────────────────────────────────────────────────────────────────────


Color _statusColor(String status) {
  switch (status.toLowerCase()) {
    case 'confirmed':
      return const Color(0xFF3B82F6);
    case 'completed':
      return const Color(0xFF22C55E);
    case 'pending':
      return const Color(0xFFF97316);
    case 'cancelled':
      return const Color(0xFFEF4444);
    case 'postponed':
      return const Color(0xFFF97316); // Orange
    default:
      return const Color(0xFF8B5CF6);
  }
}

IconData _statusIcon(String status) {
  switch (status.toLowerCase()) {
    case 'confirmed':
      return Icons.check_circle_rounded;
    case 'completed':
      return Icons.task_alt_rounded;
    case 'pending':
      return Icons.hourglass_top_rounded;
    case 'cancelled':
      return Icons.cancel_rounded;
    case 'postponed':
      return Icons.schedule_rounded;
    default:
      return Icons.info_rounded;
  }
}

String _fmt(DateTime d) {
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
  return '${d.day.toString().padLeft(2, '0')} ${months[d.month - 1]} ${d.year}';
}

String _fmtTime(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final m = d.minute.toString().padLeft(2, '0');
  final ap = d.hour >= 12 ? 'PM' : 'AM';
  return '$h:$m $ap';
}

// ─────────────────────────────────────────────────────────────────────────────
//  Main Screen
// ─────────────────────────────────────────────────────────────────────────────

class ArtistWorksScreen extends HookConsumerWidget {
  const ArtistWorksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authSessionProvider);
    final employeeId = session?.employeeId ?? '';

    final tabController = useTabController(initialLength: 3);

    final selectedMonth = useState<DateTime>(DateTime(DateTime.now().year, DateTime.now().month, 1));
    final upcomingPage = useState<int>(1);
    final completedPage = useState<int>(1);

    // The month picker only scopes the Completed tab now; track the active tab
    // so we can hide it on Upcoming / Trials where it no longer applies.
    final tabIndex = useState(0);
    useEffect(() {
      void listener() => tabIndex.value = tabController.index;
      tabController.addListener(listener);
      return () => tabController.removeListener(listener);
    }, [tabController]);

    final formattedMonth = '${selectedMonth.value.year}-${selectedMonth.value.month.toString().padLeft(2, '0')}';

    useEffect(() {
      upcomingPage.value = 1;
      completedPage.value = 1;
      return null;
    }, [selectedMonth.value]);

    final upcomingParams = PaginatedBookingsParams(
      page: upcomingPage.value,
      limit: 10,
      employeeId: employeeId,
      // Upcoming = ALL future works, not just the picked month. Month-scoping
      // here hid works dated in a later month (the reported bug).
      month: '',
      status: 'upcoming',
    );

    final completedParams = PaginatedBookingsParams(
      page: completedPage.value,
      limit: 10,
      employeeId: employeeId,
      month: formattedMonth,
      status: 'completed',
    );

    final asyncUpcoming = ref.watch(paginatedBookingsProvider(upcomingParams));
    final asyncCompleted = ref.watch(paginatedBookingsProvider(completedParams));
    final asyncTrials = ref.watch(artistTrialsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Works', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: context.crmColors.surface,
        elevation: 0,
        actions: [
          // Month picker is only relevant to the Completed tab.
          if (tabIndex.value == 1) _buildAppBarMonthChip(context, selectedMonth),
          const SizedBox(width: 16),
        ],
        bottom: TabBar(
          controller: tabController,
          labelColor: context.crmColors.primary,
          unselectedLabelColor: context.crmColors.textSecondary,
          indicatorColor: context.crmColors.primary,
          tabs: const [
            Tab(text: 'UPCOMING'),
            Tab(text: 'COMPLETED'),
            Tab(text: 'TRIALS'),
          ],
        ),
      ),
      backgroundColor: context.crmColors.background,
      body: SelectionArea(
        child: TabBarView(
          controller: tabController,
          children: [
            asyncUpcoming.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => _ErrorView(
                error: friendlyErrorMessage(error),
                onRetry: () => ref.invalidate(paginatedBookingsProvider(upcomingParams)),
              ),
              data: (upcomingResponse) {
                if (upcomingResponse.items.isEmpty) {
                  return const _EmptyState(
                    title: 'No Upcoming Works',
                    message: 'You have no upcoming works assigned yet.',
                  );
                }
                return _BookingCardStack(
                  bookings: upcomingResponse.items,
                  summary: upcomingResponse.summary,
                  isCompletedTab: false,
                  totalItems: upcomingResponse.totalItems,
                  page: upcomingResponse.page,
                  limit: upcomingResponse.limit,
                  totalPages: upcomingResponse.totalPages,
                  onPageChanged: (newPage) {
                    upcomingPage.value = newPage;
                  },
                );
              },
            ),
            asyncCompleted.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => _ErrorView(
                error: friendlyErrorMessage(error),
                onRetry: () => ref.invalidate(paginatedBookingsProvider(completedParams)),
              ),
              data: (completedResponse) {
                if (completedResponse.items.isEmpty) {
                  return const _EmptyState(
                    title: 'No Completed Works',
                    message: 'You have no completed works for this month.',
                  );
                }
                return _BookingCardStack(
                  bookings: completedResponse.items,
                  summary: completedResponse.summary,
                  isCompletedTab: true,
                  totalItems: completedResponse.totalItems,
                  page: completedResponse.page,
                  limit: completedResponse.limit,
                  totalPages: completedResponse.totalPages,
                  onPageChanged: (newPage) {
                    completedPage.value = newPage;
                  },
                );
              },
            ),
            // ── Trials assigned to this artist ──
            asyncTrials.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => _ErrorView(
                error: friendlyErrorMessage(error),
                onRetry: () => ref.invalidate(artistTrialsProvider),
              ),
              data: (trials) {
                // Show ALL trials assigned to this artist, not just the selected
                // month — the Trials tab has no month picker, so month-scoping
                // here hid trials dated in other months.
                final sorted = [...trials]
                  ..sort((a, b) => a.trialDate.compareTo(b.trialDate));
                if (sorted.isEmpty) {
                  return const _EmptyState(
                    title: 'No Trials',
                    message: 'No trials assigned to you yet.',
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  itemCount: sorted.length,
                  separatorBuilder: (_, _) => 12.h,
                  itemBuilder: (_, i) => _ArtistTrialCard(trial: sorted[i]),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// A trial card in the artist's TRIALS tab.
class _ArtistTrialCard extends ConsumerWidget {
  final Trial trial;
  const _ArtistTrialCard({required this.trial});

  Color _statusColor() {
    switch (trial.status.toLowerCase()) {
      case 'completed':
        return const Color(0xFF2E7D32);
      case 'cancelled':
        return const Color(0xFFD32F2F);
      case 'postponed':
        return const Color(0xFFE65100);
      default:
        return const Color(0xFF6699CC);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final c = _statusColor();
    final total = trial.trialItems.fold<double>(0, (s, i) => s + i.price);
    final canCollect = trial.status.toLowerCase() != 'cancelled';
    final looks = trial.trialItems
        .map((i) => i.lookLabel.trim().isNotEmpty
            ? i.lookLabel.trim()
            : i.packageName.trim())
        .where((s) => s.isNotEmpty)
        .join(', ');
    final time = [trial.startTime, trial.endTime]
        .where((s) => s.trim().isNotEmpty)
        .join(' – ');
    return Container(
      decoration: BoxDecoration(
        color: crm.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: crm.border),
      ),
      clipBehavior: Clip.antiAlias,
      // IntrinsicHeight bounds the Row height so the full-height accent bar
      // doesn't force infinite height inside a scrolling list.
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: c),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(trial.clientName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                color: crm.textPrimary)),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: c.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(trial.status,
                            style: TextStyle(
                                color: c,
                                fontSize: 11,
                                fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                  6.h,
                  Text(
                    [
                      '${trial.trialDate.day}/${trial.trialDate.month}/${trial.trialDate.year}',
                      if (time.isNotEmpty) time,
                      if (looks.isNotEmpty) looks,
                    ].join('  ·  '),
                    style: TextStyle(fontSize: 12.5, color: crm.textSecondary),
                  ),
                  if (total > 0 || canCollect) ...[
                    10.h,
                    Row(
                      children: [
                        if (total > 0)
                          Text('Amount: ₹${total.toStringAsFixed(0)}',
                              style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: crm.textPrimary)),
                        const Spacer(),
                        if (canCollect)
                          OutlinedButton.icon(
                            onPressed: () =>
                                _collect(context, ref, total),
                            icon: const Icon(Icons.payments_outlined, size: 16),
                            label: const Text('Collect'),
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              foregroundColor: const Color(0xFF15803D),
                              side: const BorderSide(color: Color(0xFF15803D)),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }

  Future<void> _collect(
      BuildContext context, WidgetRef ref, double total) async {
    final session = ref.read(authSessionProvider);
    final empId = session?.employeeId ?? '';
    if (empId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text(
                'Your login isn\'t linked to a staff profile — contact admin.')),
      );
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _TrialCollectSheet(
        trial: trial,
        employeeId: empId,
        defaultAmount: total,
      ),
    );
  }
}

/// Bottom sheet for an artist to record a trial payment collection.
class _TrialCollectSheet extends ConsumerStatefulWidget {
  final Trial trial;
  final String employeeId;
  final double defaultAmount;

  const _TrialCollectSheet({
    required this.trial,
    required this.employeeId,
    required this.defaultAmount,
  });

  @override
  ConsumerState<_TrialCollectSheet> createState() => _TrialCollectSheetState();
}

class _TrialCollectSheetState extends ConsumerState<_TrialCollectSheet> {
  late final TextEditingController _amountCtrl = TextEditingController(
      text: widget.defaultAmount > 0
          ? widget.defaultAmount.toStringAsFixed(0)
          : '');
  final _notesCtrl = TextEditingController();
  String _mode = 'cash';
  bool _saving = false;
  XFile? _attachmentFile;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid amount')),
      );
      return;
    }
    if (_mode == 'upi' && _attachmentFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please upload the UPI payment screenshot')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      String? uploadedUrl;
      if (_attachmentFile != null) {
        uploadedUrl = await ref.read(uploadServiceProvider).uploadImage(_attachmentFile!);
      }
      await ref.read(collectionServiceProvider).createCollection(
            trialId: widget.trial.id,
            employeeId: widget.employeeId,
            amount: amount,
            date: DateTime.now(),
            paymentMode: _mode,
            notes: _notesCtrl.text.trim(),
            attachmentUrl: uploadedUrl,
          );
      ref.refreshData.collections();
      ref.refreshData.trials(); // trial paid / balance
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Collected ₹${amount.toStringAsFixed(0)} for ${widget.trial.clientName}.'),
            backgroundColor: Colors.green[700],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        showErrorSnackBar(context, e);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: BoxDecoration(
          color: crm.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Collect Trial Payment',
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: crm.textPrimary)),
            const SizedBox(height: 2),
            Text('${widget.trial.clientName} · Trial',
                style: TextStyle(color: crm.textSecondary, fontSize: 13)),
            const SizedBox(height: 16),
            TextField(
              controller: _amountCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Amount collected (₹) *',
                prefixIcon: Icon(Icons.currency_rupee),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _mode,
              decoration: const InputDecoration(
                labelText: 'Payment mode',
                prefixIcon: Icon(Icons.account_balance_wallet_outlined),
              ),
              items: const [
                DropdownMenuItem(value: 'cash', child: Text('Cash')),
                DropdownMenuItem(value: 'upi', child: Text('UPI')),
                DropdownMenuItem(
                    value: 'bank_transfer', child: Text('Bank transfer')),
                DropdownMenuItem(value: 'other', child: Text('Other')),
              ],
              onChanged: (v) => setState(() => _mode = v ?? 'cash'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notesCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Notes (optional)',
                prefixIcon: Icon(Icons.notes_outlined),
                alignLabelWithHint: true,
              ),
            ),
            if (_mode == 'upi') ...[
              const SizedBox(height: 12),
              const Text('UPI Payment Screenshot *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 8),
              InkWell(
                onTap: () async {
                  final picker = ImagePicker();
                  final picked = await picker.pickImage(
                    source: ImageSource.gallery,
                    imageQuality: 50,
                    maxWidth: 1080,
                  );
                  if (picked != null) setState(() => _attachmentFile = picked);
                },
                child: Container(
                  height: 120,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    border: Border.all(color: _attachmentFile == null ? Colors.grey.shade300 : crm.success),
                    borderRadius: BorderRadius.circular(12),
                    color: Colors.grey.shade50,
                  ),
                  child: _attachmentFile == null
                      ? const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [Icon(Icons.add_a_photo_outlined, color: Colors.grey), Text('Tap to add screenshot', style: TextStyle(color: Colors.grey, fontSize: 12))],
                        )
                      : ClipRRect(
                          borderRadius: BorderRadius.circular(11),
                          child: kIsWeb ? Image.network(_attachmentFile!.path, fit: BoxFit.cover) : Image.file(File(_attachmentFile!.path), fit: BoxFit.cover),
                        ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _saving ? null : _submit,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.check),
                label: Text(_saving ? 'Recording…' : 'Record Collection'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF15803D),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BookingCardStack extends HookConsumerWidget {
  final List<Booking> bookings;
  final BookingPageSummary summary;
  final bool isCompletedTab;
  final int totalItems;
  final int page;
  final int limit;
  final int totalPages;
  final ValueChanged<int>? onPageChanged;

  const _BookingCardStack({
    required this.bookings,
    required this.summary,
    this.isCompletedTab = false,
    required this.totalItems,
    required this.page,
    required this.limit,
    required this.totalPages,
    this.onPageChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final expandedIndex = useState<int?>(null);
    final now = DateTime.now();

    if (isCompletedTab) {
      return Column(
        children: [
          _SummaryStrip(summary: summary, total: totalItems),
          Expanded(
            child: ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                if (bookings.isEmpty)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32.0),
                      child: Text('No completed works found.'),
                    ),
                  )
                else ...[
                  _SectionLabel(
                    label: "Completed Works",
                    icon: Icons.task_alt_rounded,
                    color: const Color(0xFF22C55E),
                  ),
                  8.h,
                  ...bookings.asMap().entries.map(
                    (e) => _AnimatedWorkCard(
                      booking: e.value,
                      index: e.key,
                      isExpanded: expandedIndex.value == e.value.id.hashCode,
                      onTap: () {
                        expandedIndex.value =
                            expandedIndex.value == e.value.id.hashCode
                            ? null
                            : e.value.id.hashCode;
                      },
                      isToday: false,
                      isPast: true,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (totalPages > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: _PaginationBar(
                page: page,
                limit: limit,
                totalPages: totalPages,
                totalItems: totalItems,
                currentItemCount: bookings.length,
                onPrevious: page > 1 ? () => onPageChanged?.call(page - 1) : null,
                onNext: page < totalPages ? () => onPageChanged?.call(page + 1) : null,
              ),
            ),
        ],
      );
    }

    final todayBookings = bookings
        .where(
          (b) =>
              b.bookingDate.year == now.year &&
              b.bookingDate.month == now.month &&
              b.bookingDate.day == now.day,
        )
        .toList();

    final upcomingBookings = bookings
        .where(
          (b) =>
              b.bookingDate.isAfter(DateTime(now.year, now.month, now.day)) &&
              !(b.bookingDate.year == now.year &&
                  b.bookingDate.month == now.month &&
                  b.bookingDate.day == now.day),
        )
        .toList();

    final pastBookings = bookings
        .where(
          (b) =>
              b.bookingDate.isBefore(DateTime(now.year, now.month, now.day)),
        )
        .toList();

    // With several works in a day, each card says which one is next and how far it is.
    // A failure (or a slow map service) just leaves the strip out — never the list.
    final hints = ref
        .watch(nextWorkHintsProvider(nextWorkKey([...todayBookings, ...upcomingBookings].map((b) => b.id))))
        .value;
    NextWorkHint? hintFor(Booking b) => hints?.byBooking[b.id];

    return Column(
      children: [
        _SummaryStrip(summary: summary, total: totalItems),
        Expanded(
          child: ListView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              if (todayBookings.isEmpty && upcomingBookings.isEmpty && pastBookings.isEmpty)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32.0),
                    child: Text('No upcoming works found.'),
                  ),
                ),

              if (todayBookings.isNotEmpty) ...[
                _SectionLabel(
                  label: "Today's Work",
                  icon: Icons.wb_sunny_rounded,
                  color: Colors.orange,
                ),
                8.h,
                ...todayBookings.asMap().entries.map(
                  (e) => _AnimatedWorkCard(
                    booking: e.value,
                    index: e.key,
                    isExpanded: expandedIndex.value == e.value.id.hashCode,
                    onTap: () {
                      expandedIndex.value =
                          expandedIndex.value == e.value.id.hashCode
                          ? null
                          : e.value.id.hashCode;
                    },
                    isToday: true,
                    nextHint: hintFor(e.value),
                    distanceReady: hints?.distanceReady ?? true,
                  ),
                ),
                20.h,
              ],

              if (upcomingBookings.isNotEmpty) ...[
                _SectionLabel(
                  label: 'Upcoming',
                  icon: Icons.upcoming_rounded,
                  color: const Color(0xFF3B82F6),
                ),
                8.h,
                ...upcomingBookings.asMap().entries.map(
                  (e) => _AnimatedWorkCard(
                    booking: e.value,
                    index: e.key,
                    isExpanded: expandedIndex.value == e.value.id.hashCode,
                    onTap: () {
                      expandedIndex.value =
                          expandedIndex.value == e.value.id.hashCode
                          ? null
                          : e.value.id.hashCode;
                    },
                    isToday: false,
                    nextHint: hintFor(e.value),
                    distanceReady: hints?.distanceReady ?? true,
                  ),
                ),
                20.h,
              ],

              if (pastBookings.isNotEmpty) ...[
                _SectionLabel(
                  label: 'Past Works',
                  icon: Icons.history_rounded,
                  color: crm.textSecondary,
                ),
                8.h,
                ...pastBookings.asMap().entries.map(
                  (e) => _AnimatedWorkCard(
                    booking: e.value,
                    index: e.key,
                    isExpanded: expandedIndex.value == e.value.id.hashCode,
                    onTap: () {
                      expandedIndex.value =
                          expandedIndex.value == e.value.id.hashCode
                          ? null
                          : e.value.id.hashCode;
                    },
                    isToday: false,
                    isPast: true,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (totalPages > 1)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: _PaginationBar(
              page: page,
              limit: limit,
              totalPages: totalPages,
              totalItems: totalItems,
              currentItemCount: bookings.length,
              onPrevious: page > 1 ? () => onPageChanged?.call(page - 1) : null,
              onNext: page < totalPages ? () => onPageChanged?.call(page + 1) : null,
            ),
          ),
      ],
    );
  }
}

class _PaginationBar extends StatelessWidget {
  final int page;
  final int limit;
  final int totalPages;
  final int totalItems;
  final int currentItemCount;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  const _PaginationBar({
    required this.page,
    required this.limit,
    required this.totalPages,
    required this.totalItems,
    required this.currentItemCount,
    required this.onPrevious,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: crm.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: crm.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              'Page $page of $totalPages ($totalItems total)',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: crm.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                onPressed: onPrevious,
                icon: const Icon(Icons.chevron_left_rounded),
                style: IconButton.styleFrom(
                  backgroundColor: onPrevious != null ? crm.primary.withValues(alpha: 0.1) : Colors.transparent,
                  foregroundColor: crm.primary,
                  disabledForegroundColor: crm.textSecondary.withValues(alpha: 0.3),
                  padding: const EdgeInsets.all(8),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: onNext,
                icon: const Icon(Icons.chevron_right_rounded),
                style: IconButton.styleFrom(
                  backgroundColor: onNext != null ? crm.primary.withValues(alpha: 0.1) : Colors.transparent,
                  foregroundColor: crm.primary,
                  disabledForegroundColor: crm.textSecondary.withValues(alpha: 0.3),
                  padding: const EdgeInsets.all(8),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Summary Strip
// ─────────────────────────────────────────────────────────────────────────────
class _SummaryStrip extends StatelessWidget {
  final BookingPageSummary summary;
  final int total;

  const _SummaryStrip({required this.summary, required this.total});

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Container(
      color: crm.surface,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        children: [
          _StripStat(
            label: 'Total',
            value: '$total',
            color: crm.primary,
            icon: Icons.assignment_rounded,
          ),
          const _Divider(),
          _StripStat(
            label: 'Done',
            value: '${summary.completedCount}',
            color: const Color(0xFF22C55E),
            icon: Icons.task_alt_rounded,
          ),
          const _Divider(),
          _StripStat(
            label: 'Earnings',
            value: '₹${summary.totalSales.toStringAsFixed(0)}',
            color: const Color(0xFF8B5CF6),
            icon: Icons.account_balance_wallet_rounded,
          ),
        ],
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();
  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(height: 28, width: 1, color: context.crmColors.border),
  );
}

class _StripStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final IconData icon;

  const _StripStat({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) => Expanded(
    flex: 3,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 16, color: color),
        6.w,
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                color: context.crmColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              value,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
//  Section Label
// ─────────────────────────────────────────────────────────────────────────────
class _SectionLabel extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;

  const _SectionLabel({
    required this.label,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, size: 14, color: color),
      ),
      10.w,
      Text(
        label,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w800,
          color: color,
          letterSpacing: 0.3,
        ),
      ),
    ],
  );
}

// ─────────────────────────────────────────────────────────────────────────────
//  Animated Work Card  (boarding-pass / stacked style)
// ─────────────────────────────────────────────────────────────────────────────
class _AnimatedWorkCard extends ConsumerWidget {
  final Booking booking;
  final int index;
  final bool isExpanded;
  final VoidCallback onTap;
  final bool isToday;
  final bool isPast;

  /// Where this work falls in the artist's day and the road to the next one.
  final NextWorkHint? nextHint;
  final bool distanceReady;

  const _AnimatedWorkCard({
    required this.booking,
    required this.index,
    required this.isExpanded,
    required this.onTap,
    required this.isToday,
    this.isPast = false,
    this.nextHint,
    this.distanceReady = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final statusColor = _statusColor(booking.status);
    final balance =
        (booking.totalPrice - booking.advanceAmount - booking.discountAmount)
            .clamp(0, double.infinity)
            .toDouble();

    // Get the logged in artist's employeeId to only show their assigned works
    final authSession = ref.watch(authSessionProvider);
    final employeeId = authSession?.employeeId ?? '';
    final allStaff = booking.allAssignedStaff;

    // My assigned works for this booking
    final myWorks = allStaff
        .where((s) => (employeeId.isEmpty || s.employeeId == employeeId) && s.works.isNotEmpty)
        .expand((s) => s.works)
        .toSet()
        .toList();

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: isPast ? crm.surface.withValues(alpha: 0.7) : crm.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: crm.border),
          boxShadow: isToday
              ? [
                  BoxShadow(
                    color: statusColor.withValues(alpha: 0.15),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                  ),
                ]
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
        ),
        child: Column(
          children: [
            // ── Card Header ─────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Column(
                children: [
                  Row(
                    children: [
                      // Avatar
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              statusColor.withValues(alpha: 0.9),
                              statusColor,
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          booking.initials,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                      ),
                      14.w,

                      // Name + service + quick actions
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              booking.customerName,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                color: isPast
                                    ? crm.textSecondary
                                    : crm.textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            4.h,
                            Text(
                              booking.service,
                              style: TextStyle(
                                fontSize: 12,
                                color: crm.textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (booking.pocName.trim().isNotEmpty ||
                                booking.captureStaffDetails.trim().isNotEmpty ||
                                (booking.artistTripOtp != null &&
                                    booking.artistTripOtp!.isNotEmpty)) ...[
                              6.h,
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  if (booking.pocName.trim().isNotEmpty)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: crm.primary.withValues(alpha: 0.08),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: crm.primary.withValues(alpha: 0.2),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.person_pin_rounded,
                                            size: 10,
                                            color: crm.primary,
                                          ),
                                          4.w,
                                          Text(
                                            'POC: ${booking.pocName}',
                                            style: TextStyle(
                                              fontSize: 9,
                                              fontWeight: FontWeight.w700,
                                              color: crm.primary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  if (booking.captureStaffDetails.trim().isNotEmpty)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.orange.withValues(alpha: 0.08),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: Colors.orange.withValues(alpha: 0.2),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.camera_enhance_rounded,
                                            size: 10,
                                            color: Colors.orange,
                                          ),
                                          4.w,
                                          Text(
                                            'CAPTURE: ${booking.captureStaffDetails}',
                                            style: const TextStyle(
                                              fontSize: 9,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.orange,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  if (allStaff.isNotEmpty)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF6366F1).withValues(alpha: 0.08),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: const Color(0xFF6366F1).withValues(alpha: 0.25),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.groups_2_rounded,
                                            size: 11,
                                            color: Color(0xFF6366F1),
                                          ),
                                          4.w,
                                          Text(
                                            'TEAM: ${allStaff.length}',
                                            style: const TextStyle(
                                              fontSize: 9,
                                              fontWeight: FontWeight.w800,
                                              color: Color(0xFF6366F1),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  if (booking.artistTripOtp != null &&
                                      booking.artistTripOtp!.isNotEmpty)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: booking.artistOtpVerifiedAt != null
                                            ? const Color(0xFF22C55E)
                                                .withValues(alpha: 0.08)
                                            : const Color(0xFF6B1A5F)
                                                .withValues(alpha: 0.08),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: booking.artistOtpVerifiedAt != null
                                              ? const Color(0xFF22C55E)
                                                  .withValues(alpha: 0.25)
                                              : const Color(0xFF6B1A5F)
                                                  .withValues(alpha: 0.25),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            booking.artistOtpVerifiedAt != null
                                                ? Icons.check_circle_rounded
                                                : Icons.key_rounded,
                                            size: 10,
                                            color: booking.artistOtpVerifiedAt != null
                                                ? const Color(0xFF22C55E)
                                                : const Color(0xFF6B1A5F),
                                          ),
                                          4.w,
                                          Text(
                                            booking.artistOtpVerifiedAt != null
                                                ? 'TRIP STARTED'
                                                : 'TRIP OTP: ${booking.artistTripOtp}',
                                            style: TextStyle(
                                              fontSize: 9,
                                              fontWeight: FontWeight.w800,
                                              color: booking.artistOtpVerifiedAt != null
                                                  ? const Color(0xFF22C55E)
                                                  : const Color(0xFF6B1A5F),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ],
                            if (booking.phone.trim().isNotEmpty || booking.mapUrl.isNotEmpty || booking.outfitLooks.any((l) => l.mapUrl.isNotEmpty)) ...[
                              8.h,
                              Row(
                                children: [
                                  if (booking.phone.trim().isNotEmpty) ...[
                                    Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(24),
                                        onTap: () {
                                          final primary = booking.phone.trim();
                                          final secondary = booking.secondaryContact.trim();
                                          if (secondary.isNotEmpty) {
                                            _showCallSelectionBottomSheet(context, booking, primary, secondary);
                                          } else {
                                            _makePhoneCall(primary, context);
                                          }
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.all(7),
                                          decoration: BoxDecoration(
                                            color: crm.primary.withValues(alpha: 0.1),
                                            shape: BoxShape.circle,
                                          ),
                                          child: Icon(
                                            Icons.call_rounded,
                                            size: 15,
                                            color: crm.primary,
                                          ),
                                        ),
                                      ),
                                    ),
                                    6.w,
                                    Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(24),
                                        onTap: () {
                                          final primary = booking.phone.trim();
                                          final secondary = booking.secondaryContact.trim();
                                          if (secondary.isNotEmpty) {
                                            _showWhatsAppSelectionBottomSheet(context, booking, primary, secondary);
                                          } else {
                                            _openWhatsApp(primary, context);
                                          }
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.all(7),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF25D366).withValues(alpha: 0.1),
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.chat_outlined,
                                            size: 15,
                                            color: Color(0xFF25D366),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                  ...() {
                                    final mapLooks = <OutfitLook>[];
                                    if (booking.mapUrl.trim().isNotEmpty) {
                                      mapLooks.add(OutfitLook(lookLabel: 'Primary Location', mapUrl: booking.mapUrl.trim()));
                                    }
                                    for (int i = 0; i < booking.outfitLooks.length; i++) {
                                      final look = booking.outfitLooks[i];
                                      if (look.mapUrl.trim().isNotEmpty && look.mapUrl.trim() != booking.mapUrl.trim()) {
                                        mapLooks.add(OutfitLook(
                                          lookLabel: look.lookLabel.isNotEmpty ? look.lookLabel : 'Look ${i + 1} Location',
                                          mapUrl: look.mapUrl.trim()
                                        ));
                                      }
                                    }
                                    if (mapLooks.isEmpty) return <Widget>[];

                                    return <Widget>[
                                      if (booking.phone.trim().isNotEmpty) 8.w,
                                      GestureDetector(
                                        onTap: () {
                                          if (mapLooks.length == 1) {
                                            _openMapUrl(mapLooks.first.mapUrl, context);
                                          } else {
                                            _showMapSelectionBottomSheet(context, booking, mapLooks);
                                          }
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF34A853).withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(20),
                                            border: Border.all(
                                              color: const Color(0xFF34A853).withValues(alpha: 0.4),
                                            ),
                                          ),
                                          child: const Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.location_on_rounded,
                                                size: 10,
                                                color: Color(0xFF34A853),
                                              ),
                                              SizedBox(width: 3),
                                              Text(
                                                'MAP',
                                                style: TextStyle(
                                                  fontSize: 8,
                                                  fontWeight: FontWeight.w800,
                                                  color: Color(0xFF34A853),
                                                  letterSpacing: 0.5,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ];
                                  }(),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      12.w,

                      // Status + expand arrow
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          _StatusChip(status: booking.status),
                          12.h,
                          Icon(
                            isExpanded
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            size: 18,
                            color: crm.textSecondary,
                          ),
                        ],
                      ),
                    ],
                  ),

                  14.h,
                  // ── Date / Time Row ──────────────────────
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: isToday
                          ? statusColor.withValues(alpha: 0.06)
                          : crm.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isToday
                            ? statusColor.withValues(alpha: 0.2)
                            : crm.border,
                      ),
                    ),
                    child: Row(
                      children: [
                        // Date block
                        _IconInfo(
                          icon: Icons.calendar_today_rounded,
                          text: _fmt(booking.bookingDate),
                          color: isToday ? statusColor : crm.textSecondary,
                        ),
                        const Spacer(),
                        Container(width: 1, height: 28, color: crm.border),
                        const Spacer(),
                        // Time block
                        _IconInfo(
                          icon: Icons.access_time_rounded,
                          text:
                              '${_fmtTime(booking.serviceStart)} – ${_fmtTime(booking.serviceEnd)}',
                          color: isToday ? statusColor : crm.textSecondary,
                        ),
                      ],
                    ),
                  ),
                  // ── Next work (only on a day with several works) ──
                  if (nextHint != null && nextHint!.isMultiWorkDay) ...[
                    10.h,
                    NextWorkStrip(
                      hint: nextHint!,
                      distanceReady: distanceReady,
                      dayLabel: isToday ? 'today' : 'on ${_fmt(booking.serviceStart)}',
                      onOpenMap: (url) => _openMapUrl(url, context),
                    ),
                  ],
                ],
              ),
            ),

            // ── Expanded Details ─────────────────────────
            if (isExpanded)
              _ExpandedDetails(
                booking: booking,
                balance: balance,
                myWorks: myWorks,
              ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Expanded Details (shown when card is tapped)
// ─────────────────────────────────────────────────────────────────────────────
class _ExpandedDetails extends ConsumerWidget {
  final Booking booking;
  final double balance;
  final List<String> myWorks;

  const _ExpandedDetails({
    required this.booking,
    required this.balance,
    required this.myWorks,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final isPostponed = booking.status.toLowerCase() == 'postponed';
    final authSession = ref.watch(authSessionProvider);
    final employeeId = authSession?.employeeId ?? '';
    final team = booking.allAssignedStaff;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Dashed separator (like a boarding pass tear line) ──
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final dashCount = (constraints.constrainWidth() / 8).floor();
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(
                  dashCount,
                  (_) => Container(width: 4, height: 1, color: crm.border),
                ),
              );
            },
          ),
        ),

        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // the client's health notes from the CRM (allergies, pregnancy …) — shown only when there are some
              CrmClientHealthNote(bookingId: booking.id),
              // the work's footage: once it is done, the artist puts the videos in Dropbox (folder named after the work) and adds the link
              WorkFootageCard(bookingId: booking.id),
              // her portfolio for this work: its posts, the raw files ("Add photos" from the phone) and the reviews
              if (ref.watch(effectiveAccessProvider).canSeePortfolio && !isPostponed && (booking.selectedDates.isEmpty || booking.selectedDates.any((d) => !d.isAfter(DateTime.now()))))
                Padding(padding: const EdgeInsets.only(bottom: 10), child: PortfolioWorkButton(bookingId: booking.id)),
              if (!isPostponed) WorkTimerWidget(booking: booking),
              if (isPostponed) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.warning_amber_rounded, color: Colors.orange.shade800),
                      12.w,
                      Expanded(
                        child: Text(
                          'This booking has been postponed. Timer is unavailable.',
                          style: TextStyle(
                            color: Colors.orange.shade900,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                12.h,
              ],
              12.h,
              // Contact details
              if (booking.phone.trim().isNotEmpty || booking.secondaryContact.trim().isNotEmpty) ...[
                _DetailLabel('Contact Information'),
                6.h,
                Row(
                  children: [
                    if (booking.phone.trim().isNotEmpty)
                      Expanded(
                        child: InkWell(
                          onTap: () => _makePhoneCall(booking.phone.trim(), context),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: crm.background,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: crm.border),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.phone_rounded, size: 14, color: crm.primary),
                                8.w,
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Primary Mobile',
                                        style: TextStyle(fontSize: 10, color: crm.textSecondary),
                                      ),
                                      const SizedBox(height: 1),
                                      Text(
                                        booking.phone,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: crm.textPrimary,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                InkWell(
                                  onTap: () => _openWhatsApp(booking.phone.trim(), context),
                                  borderRadius: BorderRadius.circular(16),
                                  child: Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF25D366).withValues(alpha: 0.1),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.chat_outlined,
                                      size: 14,
                                      color: Color(0xFF25D366),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    if (booking.phone.trim().isNotEmpty && booking.secondaryContact.trim().isNotEmpty)
                      8.w,
                    if (booking.secondaryContact.trim().isNotEmpty)
                      Expanded(
                        child: InkWell(
                          onTap: () => _makePhoneCall(booking.secondaryContact.trim(), context),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: crm.background,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: crm.border),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.phone_android_rounded, size: 14, color: const Color(0xFF22C55E)),
                                8.w,
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Alternative Mobile',
                                        style: TextStyle(fontSize: 10, color: crm.textSecondary),
                                      ),
                                      const SizedBox(height: 1),
                                      Text(
                                        booking.secondaryContact,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: crm.textPrimary,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                InkWell(
                                  onTap: () => _openWhatsApp(booking.secondaryContact.trim(), context),
                                  borderRadius: BorderRadius.circular(16),
                                  child: Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF25D366).withValues(alpha: 0.1),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.chat_outlined,
                                      size: 14,
                                      color: Color(0xFF25D366),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                14.h,
              ],
              // My assigned tasks
              if (myWorks.isNotEmpty) ...[
                _DetailLabel('My Assigned Tasks'),
                8.h,
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: myWorks.map((w) => _WorkTag(text: w)).toList(),
                ),
                16.h,
              ],

              // Assigned Team
              if (team.isNotEmpty) ...[
                _DetailLabel('Assigned Team (${team.length})'),
                8.h,
                _AssignedTeamSection(
                  assignedStaff: team,
                  currentEmployeeId: employeeId,
                  onCall: (phone) => _makePhoneCall(phone, context),
                  onWhatsApp: (phone) => _openWhatsApp(phone, context),
                ),
                16.h,
              ],

              // Location
              if (booking.region.isNotEmpty || booking.district.isNotEmpty) ...[
                _DetailLabel('Location'),
                6.h,
                _IconInfo(
                  icon: Icons.location_on_rounded,
                  text: [
                    booking.district,
                    booking.region,
                  ].where((s) => s.isNotEmpty).join(', '),
                  color: crm.textSecondary,
                  fontSize: 13,
                ),
                14.h,
              ],

              // POC & Capture Staff
              if (booking.pocName.trim().isNotEmpty || booking.captureStaffDetails.trim().isNotEmpty) ...[
                _DetailLabel('Coordination & Logistics'),
                6.h,
                Row(
                  children: [
                    if (booking.pocName.trim().isNotEmpty)
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: crm.background,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: crm.border),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.person_pin_rounded, size: 16, color: crm.primary),
                              8.w,
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Point of Contact (POC)',
                                      style: TextStyle(fontSize: 10, color: crm.textSecondary),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      booking.pocName,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: crm.textPrimary,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    if (booking.pocPhone.trim().isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      InkWell(
                                        onTap: () => _makePhoneCall(booking.pocPhone.trim(), context),
                                        child: Text(
                                          booking.pocPhone,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: crm.primary,
                                            fontWeight: FontWeight.w600,
                                            decoration: TextDecoration.underline,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (booking.pocName.trim().isNotEmpty && booking.captureStaffDetails.trim().isNotEmpty)
                      8.w,
                    if (booking.captureStaffDetails.trim().isNotEmpty)
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: crm.background,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: crm.border),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.camera_enhance_rounded, size: 16, color: Colors.orange),
                              8.w,
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Capture Staff',
                                      style: TextStyle(fontSize: 10, color: crm.textSecondary),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      booking.captureStaffDetails,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: crm.textPrimary,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                14.h,
              ],

              // Driver & Trip Start OTP verification
              if (booking.artistTripOtp != null &&
                  booking.artistTripOtp!.isNotEmpty) ...[
                _DetailLabel('Driver & Trip Verification'),
                6.h,
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: booking.artistOtpVerifiedAt != null
                        ? const Color(0xFF22C55E).withValues(alpha: 0.06)
                        : const Color(0xFF4A1942).withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: booking.artistOtpVerifiedAt != null
                          ? const Color(0xFF22C55E).withValues(alpha: 0.3)
                          : const Color(0xFF4A1942).withValues(alpha: 0.2),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(
                                booking.artistOtpVerifiedAt != null
                                    ? Icons.verified_rounded
                                    : Icons.vpn_key_rounded,
                                size: 16,
                                color: booking.artistOtpVerifiedAt != null
                                    ? const Color(0xFF22C55E)
                                    : const Color(0xFF4A1942),
                              ),
                              8.w,
                              Text(
                                'Trip OTP',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: crm.textPrimary,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: booking.artistOtpVerifiedAt != null
                                  ? const Color(0xFF22C55E)
                                      .withValues(alpha: 0.12)
                                  : const Color(0xFF4A1942)
                                      .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              booking.artistOtpVerifiedAt != null
                                  ? '✓ VERIFIED'
                                  : 'SHARE WITH DRIVER',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: booking.artistOtpVerifiedAt != null
                                    ? const Color(0xFF22C55E)
                                    : const Color(0xFF4A1942),
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                      10.h,
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: booking.artistOtpVerifiedAt != null
                                    ? const Color(0xFF22C55E)
                                        .withValues(alpha: 0.4)
                                    : const Color(0xFF4A1942)
                                        .withValues(alpha: 0.3),
                                width: 1.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.04),
                                  blurRadius: 4,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Text(
                              booking.artistTripOtp!,
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 6,
                                color: booking.artistOtpVerifiedAt != null
                                    ? const Color(0xFF22C55E)
                                    : const Color(0xFF4A1942),
                              ),
                            ),
                          ),
                          10.w,
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (booking.driverName.trim().isNotEmpty)
                                  Text(
                                    'Driver: ${booking.driverName}',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: crm.textPrimary,
                                    ),
                                  ),
                                Text(
                                  booking.artistOtpVerifiedAt != null
                                      ? 'Trip started & verified'
                                      : 'Provide this code to driver to start trip',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: crm.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                14.h,
              ],

              // Travel info
              if (booking.travelMode.isNotEmpty) ...[
                _DetailLabel('Travel'),
                6.h,
                _IconInfo(
                  icon: Icons.directions_car_rounded,
                  text:
                      '${booking.travelMode}'
                      '${booking.travelTime.isNotEmpty ? ' • ${booking.travelTime}' : ''}'
                      '${booking.travelDistanceKm > 0 ? ' • ${booking.travelDistanceKm.toStringAsFixed(1)} km' : ''}',
                  color: Colors.black,
                  fontSize: 13,
                ),
                14.h,
              ],

              // Bride / client reference looks uploaded by CRM. Read-only
              // here — the artist views them, CRM manages them.
              if (booking.referenceImages.isNotEmpty) ...[
                ReferenceImagesPanel(
                  images: booking.referenceImages,
                  title: 'Reference Looks',
                ),
                14.h,
              ],

              // Outfit looks (multi-look support)
              if (booking.outfitLooks.isNotEmpty || booking.outfitDetails.isNotEmpty) ...[
                _DetailLabel('Outfit'),
                6.h,
                ...() {
                  // Use structured looks if available, otherwise fall back to legacy
                  final looks = booking.outfitLooks.isNotEmpty
                      ? booking.outfitLooks
                      : [OutfitLook(outfitDetails: booking.outfitDetails)];
                  return looks.asMap().entries.map((entry) {
                    final i = entry.key;
                    final look = entry.value;
                    final title = look.lookLabel.isNotEmpty
                        ? look.lookLabel
                        : (looks.length > 1 ? 'Look ${i + 1}' : 'Outfit');
                    return Padding(
                      padding: EdgeInsets.only(bottom: i < looks.length - 1 ? 8 : 0),
                      child: Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5F3FF),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(0xFF8B5CF6).withValues(alpha: 0.3),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Look header
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF8B5CF6).withValues(alpha: 0.1),
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(10),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.checkroom_rounded,
                                    size: 13,
                                    color: Color(0xFF8B5CF6),
                                  ),
                                  6.w,
                                  Text(
                                    title,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF5B21B6),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // Look body
                            if (look.outfitDetails.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                                child: Text(
                                  look.outfitDetails,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: Color(0xFF4C1D95),
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            // Map URL button
                            if (look.mapUrl.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                                child: GestureDetector(
                                  onTap: () => _openMapUrl(look.mapUrl, context),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF10B981).withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: const Color(0xFF10B981).withValues(alpha: 0.4),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.location_on_rounded,
                                          size: 13,
                                          color: Color(0xFF059669),
                                        ),
                                        6.w,
                                        const Text(
                                          'Open Location in Maps',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFF059669),
                                          ),
                                        ),
                                        6.w,
                                        const Icon(
                                          Icons.open_in_new_rounded,
                                          size: 11,
                                          color: Color(0xFF059669),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  }).toList();
                }(),
                14.h,
              ],


              if (booking.staffInstructions.isNotEmpty) ...[
                _DetailLabel('Instructions'),
                6.h,
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF7ED),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: const Color(0xFFF97316).withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        size: 16,
                        color: Color(0xFFF97316),
                      ),
                      8.w,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              booking.staffInstructions,
                              style: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFF92400E),
                                height: 1.4,
                              ),
                            ),
                            ...() {
                              final urlRegExp = RegExp(r'(https?:\/\/[^\s]+)');
                              final matches = urlRegExp.allMatches(booking.staffInstructions);
                              if (matches.isEmpty) return <Widget>[];
                              return <Widget>[
                                8.h,
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: matches.map((m) {
                                    final url = m.group(0)!;
                                    final isMap = url.contains('maps') || url.contains('goo.gl');
                                    return ActionChip(
                                      avatar: Icon(isMap ? Icons.location_on : Icons.link, size: 14, color: const Color(0xFFF97316)),
                                      label: Text(isMap ? 'Open Map' : 'Open Link', style: const TextStyle(fontSize: 10, color: Color(0xFF92400E))),
                                      backgroundColor: const Color(0xFFFFF7ED),
                                      side: BorderSide(color: const Color(0xFFF97316).withValues(alpha: 0.3)),
                                      onPressed: () => _openMapUrl(url, context),
                                    );
                                  }).toList(),
                                )
                              ];
                            }(),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                14.h,
              ],

              // Add-ons list
              _DetailLabel('Add-ons'),
              8.h,
              if (booking.addons.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8.0),
                  child: Text(
                    'No add-ons added yet',
                    style: TextStyle(
                      fontSize: 12,
                      color: crm.textSecondary,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                )
              else
                Column(
                  children: booking.addons.map((addon) {
                    final itemTotal = addon.amount * addon.persons;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: crm.background,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: crm.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  addon.service,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                ),
                                2.h,
                                Text(
                                  '${addon.persons} person(s) • ₹${addon.amount.toStringAsFixed(0)} each',
                                  style: TextStyle(color: crm.textSecondary, fontSize: 11),
                                ),
                                if (addon.description.isNotEmpty) ...[
                                  2.h,
                                  Text(
                                    addon.description,
                                    style: TextStyle(color: crm.textSecondary, fontSize: 11, fontStyle: FontStyle.italic),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          Text(
                            '₹${itemTotal.toStringAsFixed(0)}',
                            style: TextStyle(fontWeight: FontWeight.w900, color: crm.primary, fontSize: 13),
                          ),
                          12.w,
                          // Edit Button
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () => _showEditAddonModal(context, ref, booking, addon),
                              child: Container(
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  color: Colors.blue.withValues(alpha: 0.1),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.edit_rounded,
                                  size: 14,
                                  color: Colors.blue,
                                ),
                              ),
                            ),
                          ),
                          6.w,
                          // Delete Button
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () => _confirmDeleteAddon(context, ref, booking, addon),
                              child: Container(
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  color: booking.status.toLowerCase() == 'cancelled'
                                      ? Colors.red.withValues(alpha: 0.1)
                                      : booking.status.toLowerCase() == 'postponed'
                                      ? Colors.orange.withValues(alpha: 0.1)
                                      : Colors.red.withValues(alpha: 0.1),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 14,
                                  color: Colors.red,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              8.h,
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _showAddAddonModal(context, ref, booking),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add Add-on'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: crm.primary,
                    side: BorderSide(color: crm.primary.withValues(alpha: 0.5)),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              // Per-package add-ons (read-only). Booking-level add-ons above
              // stay editable; these belong to specific packages. Only for a
              // genuine multi-package booking — a single-package booking keeps
              // its add-ons at the booking level (shown above), so showing the
              // item copy too would duplicate them.
              if (booking.bookingItems.length > 1 &&
                  booking.bookingItems.any((it) => it.addons.isNotEmpty)) ...[
                12.h,
                _DetailLabel('Package add-ons'),
                8.h,
                for (final item in booking.bookingItems)
                  if (item.addons.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.service.trim().isEmpty
                                ? 'Package'
                                : item.service.trim(),
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: crm.textSecondary),
                          ),
                          4.h,
                          for (final addon in item.addons)
                            Container(
                              margin: const EdgeInsets.only(bottom: 6),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: crm.background,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: crm.border),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${addon.service}${addon.persons > 1 ? ' × ${addon.persons}' : ''}',
                                      style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: crm.textPrimary),
                                    ),
                                  ),
                                  Text(
                                    '₹${(addon.amount * addon.persons).toStringAsFixed(0)}',
                                    style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: crm.primary),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
              ],
              14.h,

              // Payment breakdown
              _DetailLabel('Payment'),
              12.h,
              Row(
                children: [
                  _PayCard(
                    label: 'Total',
                    value: '₹${booking.totalPrice.toStringAsFixed(0)}',
                    color: crm.primary,
                    icon: Icons.receipt_rounded,
                  ),
                  8.w,
                  _PayCard(
                    label: 'Advance',
                    value: '₹${booking.advanceAmount.toStringAsFixed(0)}',
                    color: const Color(0xFF22C55E),
                    icon: Icons.check_circle_rounded,
                  ),
                  8.w,
                  _PayCard(
                    label: 'Balance',
                    value: '₹${balance.toStringAsFixed(0)}',
                    color: balance > 0
                        ? const Color(0xFFEF4444)
                        : const Color(0xFF22C55E),
                    icon: balance > 0
                        ? Icons.pending_rounded
                        : Icons.done_all_rounded,
                  ),
                ],
              ),

              // PDF client details download option
              14.h,
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    try {
                      await printBookingDetails(
                        booking,
                        variant: BookingPrintVariant.clientConfirmation,
                      );
                    } catch (e) {
                      if (context.mounted) {
                        showErrorSnackBar(context, e);
                      }
                    }
                  },
                  icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
                  label: const Text('Download Client Details (PDF)'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: crm.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),

              // Google Maps link
              if (booking.mapUrl.isNotEmpty) ...[
                14.h,
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _openMapUrl(booking.mapUrl, context),
                    icon: const Icon(Icons.location_on_rounded, size: 16),
                    label: const Text('Open in Google Maps'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF34A853),
                      side: const BorderSide(color: Color(0xFF34A853)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  void _showAddAddonModal(BuildContext context, WidgetRef ref, Booking booking) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _AddAddonSheet(booking: booking),
    );
  }

  void _showEditAddonModal(BuildContext context, WidgetRef ref, Booking booking, BookingAddon addon) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _AddAddonSheet(booking: booking, existingAddon: addon),
    );
  }

  Future<void> _confirmDeleteAddon(BuildContext context, WidgetRef ref, Booking booking, BookingAddon addon) async {
    final crm = context.crmColors;
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Add-on'),
        content: Text('Are you sure you want to delete "${addon.service}" from this booking?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (shouldDelete != true) return;

    try {
      final updatedAddons = booking.addons.where((a) => a != addon).toList();
      final newTotalPrice = booking.totalPrice - (addon.amount * addon.persons);

      final updatedBooking = booking.copyWith(
        addons: updatedAddons,
        totalPrice: newTotalPrice,
      );

      await ref.read(bookingProvider.notifier).updateBooking(updatedBooking);

      // Invalidate the cache to reload
      ref.refreshData.bookings();

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Successfully removed "${addon.service}" from the booking.'),
            backgroundColor: crm.success,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        showErrorSnackBar(context, e);
      }
    }
  }
}

class _AddAddonSheet extends ConsumerStatefulWidget {
  final Booking booking;
  final BookingAddon? existingAddon;
  const _AddAddonSheet({required this.booking, this.existingAddon});

  @override
  ConsumerState<_AddAddonSheet> createState() => _AddAddonSheetState();
}

class _AddAddonSheetState extends ConsumerState<_AddAddonSheet> {
  AddonService? _selectedService;
  int _persons = 1;
  String _description = '';
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    if (widget.existingAddon != null) {
      _persons = widget.existingAddon!.persons;
      _description = widget.existingAddon!.description;
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final theme = Theme.of(context);
    final asyncAddons = ref.watch(addonServicesProvider);
    final isEditing = widget.existingAddon != null;

    return Container(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: BoxDecoration(
        color: crm.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 10,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isEditing ? 'Edit Service Add-on' : 'Add Service Add-on',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w900,
                  color: crm.textPrimary,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          16.h,
          asyncAddons.when(
            data: (services) {
              final activeServices = services.where((s) => s.status.toLowerCase() == 'active' && s.status.toLowerCase() != 'postponed').toList();
              if (activeServices.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20.0),
                  child: Text('No active add-on services available.'),
                );
              }

              // Set default selected if not set
              if (_selectedService == null) {
                if (isEditing) {
                  _selectedService = activeServices.firstWhere(
                    (s) => s.id == widget.existingAddon!.addonServiceId || s.name == widget.existingAddon!.service,
                    orElse: () => activeServices.first,
                  );
                } else {
                  _selectedService = activeServices.first;
                }
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<AddonService>(
                    initialValue: _selectedService,
                    decoration: InputDecoration(
                      labelText: 'Select Service',
                      labelStyle: TextStyle(color: crm.textSecondary),
                      fillColor: crm.background,
                    ),
                    items: activeServices.map((service) {
                      return DropdownMenuItem<AddonService>(
                        value: service,
                        child: Text('${service.name} (₹${service.price.toStringAsFixed(0)})'),
                      );
                    }).toList(),
                    onChanged: (val) {
                      setState(() {
                        _selectedService = val;
                        if (val != null && _description.trim().isEmpty) {
                          _description = val.description;
                        }
                      });
                    },
                  ),
                  16.h,
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Number of Persons',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: crm.textPrimary,
                          fontSize: 14,
                        ),
                      ),
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.remove_circle_outline_rounded),
                            color: crm.primary,
                            onPressed: _persons > 1
                                ? () => setState(() => _persons--)
                                : null,
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              '$_persons',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.add_circle_outline_rounded),
                            color: crm.primary,
                            onPressed: () => setState(() => _persons++),
                          ),
                        ],
                      ),
                    ],
                  ),
                  16.h,
                  Text(
                    'Description / Notes',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: crm.textSecondary,
                    ),
                  ),
                  4.h,
                  TextFormField(
                    initialValue: _description,
                    maxLines: 2,
                    decoration: InputDecoration(
                      hintText: 'e.g., Saree draping for sister',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                    onChanged: (val) => setState(() => _description = val),
                  ),
                  20.h,
                  const Divider(),
                  12.h,
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total Add-on Cost:',
                        style: TextStyle(color: crm.textSecondary, fontSize: 13),
                      ),
                      Text(
                        '₹${((_selectedService?.price ?? 0) * _persons).toStringAsFixed(0)}',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: crm.primary,
                        ),
                      ),
                    ],
                  ),
                  20.h,
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : () => _confirmAddon(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: crm.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation(Colors.white),
                              ),
                            )
                          : Text(
                              isEditing ? 'Confirm & Update Booking' : 'Confirm & Add to Booking',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                    ),
                  ),
                ],
              );
            },
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(),
              ),
            ),
            error: (err, _) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 20.0),
              child: AppErrorView(
                error: err,
                compact: true,
                onRetry: () => ref.invalidate(addonServicesProvider),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmAddon(BuildContext context) async {
    if (_selectedService == null) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final isEditing = widget.existingAddon != null;
      final newAddon = BookingAddon(
        addonServiceId: _selectedService!.id,
        service: _selectedService!.name,
        amount: _selectedService!.price,
        persons: _persons,
        description: _description,
      );

      final currentBooking = widget.booking;
      List<BookingAddon> updatedAddons;
      double newTotalPrice;

      if (isEditing) {
        // Find the index of the existing addon and replace it
        final index = currentBooking.addons.indexOf(widget.existingAddon!);
        updatedAddons = [...currentBooking.addons];
        if (index != -1) {
          updatedAddons[index] = newAddon;
        } else {
          updatedAddons.add(newAddon);
        }
        
        // Recalculate price: subtract old addon price, add new addon price
        final oldAddonTotal = widget.existingAddon!.amount * widget.existingAddon!.persons;
        final newAddonTotal = newAddon.amount * newAddon.persons;
        newTotalPrice = currentBooking.totalPrice - oldAddonTotal + newAddonTotal;
      } else {
        updatedAddons = [...currentBooking.addons, newAddon];
        newTotalPrice = currentBooking.totalPrice + (newAddon.amount * newAddon.persons);
      }

      final updatedBooking = currentBooking.copyWith(
        addons: updatedAddons,
        totalPrice: newTotalPrice,
      );

      await ref.read(bookingProvider.notifier).updateBooking(updatedBooking);

      // Invalidate the cache to reload
      ref.refreshData.bookings();

      if (context.mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isEditing 
                  ? 'Successfully updated "${_selectedService!.name}" x$_persons in the booking.'
                  : 'Successfully added "${_selectedService!.name}" x$_persons to the booking.'
            ),
            backgroundColor: context.crmColors.success,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        showErrorSnackBar(context, e);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Small Reusable Widgets
// ─────────────────────────────────────────────────────────────────────────────
class _StatusChip extends StatelessWidget {
  final String status;
  const _StatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_statusIcon(status), size: 11, color: color),
          4.w,
          Text(
            status.toUpperCase(),
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              color: color,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _IconInfo extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  final double fontSize;

  const _IconInfo({
    required this.icon,
    required this.text,
    required this.color,
    this.fontSize = 12,
  });

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Padding(
            padding: const EdgeInsets.only(right: 5),
            child: Icon(icon, size: 14, color: color),
          ),
        ),
        TextSpan(
          text: text,
          style: TextStyle(
            fontSize: fontSize,
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
    overflow: TextOverflow.ellipsis,
  );
}

class _DetailLabel extends StatelessWidget {
  final String text;
  const _DetailLabel(this.text);
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      color: context.crmColors.textSecondary,
      letterSpacing: 0.8,
    ),
  );
}

class _WorkTag extends StatelessWidget {
  final String text;
  const _WorkTag({required this.text});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: const Color(0xFF8B5CF6).withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.3)),
    ),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: Color(0xFF8B5CF6),
      ),
    ),
  );
}

class _AssignedTeamSection extends StatelessWidget {
  final List<BookingAssignment> assignedStaff;
  final String currentEmployeeId;
  final ValueChanged<String> onCall;
  final ValueChanged<String> onWhatsApp;

  const _AssignedTeamSection({
    required this.assignedStaff,
    required this.currentEmployeeId,
    required this.onCall,
    required this.onWhatsApp,
  });

  Color _roleColor(String roleType) {
    switch (roleType.toLowerCase()) {
      case 'lead':
        return const Color(0xFFD97706); // Amber / Gold
      case 'artist':
        return const Color(0xFF6366F1); // Indigo
      case 'assistant':
        return const Color(0xFF0D9488); // Teal
      case 'driver':
        return const Color(0xFF16A34A); // Green
      default:
        return const Color(0xFF8B5CF6); // Purple
    }
  }

  String _roleLabel(BookingAssignment a) {
    if (a.role.trim().isNotEmpty) return a.role.trim();
    if (a.roleType.trim().isNotEmpty) {
      final rt = a.roleType.trim().toLowerCase();
      if (rt == 'lead') return 'Lead Artist';
      if (rt == 'artist') return 'Artist';
      if (rt == 'assistant') return 'Assistant';
      if (rt == 'driver') return 'Driver';
      return rt.toUpperCase();
    }
    return 'Team Member';
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;

    return Column(
      children: assignedStaff.map((member) {
        final isMe = currentEmployeeId.isNotEmpty && member.employeeId == currentEmployeeId;
        final roleColor = _roleColor(member.roleType);
        final roleLabel = _roleLabel(member);
        final phone = member.phone.trim();

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: isMe
                ? roleColor.withValues(alpha: 0.05)
                : crm.background,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isMe
                  ? roleColor.withValues(alpha: 0.3)
                  : crm.border,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  // Avatar
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: roleColor.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: roleColor.withValues(alpha: 0.4),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      _initials(member.artistName),
                      style: TextStyle(
                        color: roleColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  10.w,
                  // Name + Role Badge
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                member.artistName,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: crm.textPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (isMe) ...[
                              6.w,
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF22C55E).withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  'YOU',
                                  style: TextStyle(
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF16A34A),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        3.h,
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: roleColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            roleLabel.toUpperCase(),
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: roleColor,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Contact actions
                  if (phone.isNotEmpty && !isMe) ...[
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => onCall(phone),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: crm.primary.withValues(alpha: 0.08),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.call_rounded,
                            size: 14,
                            color: crm.primary,
                          ),
                        ),
                      ),
                    ),
                    6.w,
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => onWhatsApp(phone),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: const Color(0xFF25D366).withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.chat_outlined,
                            size: 14,
                            color: Color(0xFF25D366),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              // Member's specific works/tasks
              if (member.works.isNotEmpty) ...[
                8.h,
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: member.works.map((w) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: roleColor.withValues(alpha: 0.07),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        w,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                          color: roleColor,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _PayCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final IconData icon;

  const _PayCard({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(
          children: [
            Icon(icon, size: 16, color: color),
            6.h,
            Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: color,
              ),
              textAlign: TextAlign.center,
            ),
            3.h,
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                color: crm.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}


// ─────────────────────────────────────────────────────────────────────────────
//  Empty State
// ─────────────────────────────────────────────────────────────────────────────
class _EmptyState extends StatelessWidget {
  final String title;
  final String message;
  const _EmptyState({
    this.title = 'All Clear! 🎉',
    this.message = 'You have no assigned works right now.\nEnjoy your free time!',
  });

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: crm.primary.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.celebration_rounded,
                size: 48,
                color: crm.primary.withValues(alpha: 0.5),
              ),
            ),
            24.h,
            Text(
              title,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w900,
                color: crm.textPrimary,
              ),
            ),
            12.h,
            Text(
              message,
              style: TextStyle(
                color: crm.textSecondary,
                fontSize: 14,
                height: 1.6,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Error State
// ─────────────────────────────────────────────────────────────────────────────
class _ErrorView extends StatelessWidget {
  final String error;
  final VoidCallback onRetry;

  const _ErrorView({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.cloud_off_rounded,
              size: 56,
              color: crm.destructive.withValues(alpha: 0.6),
            ),
            20.h,
            Text(
              'Could not load works',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            10.h,
            Text(
              error,
              style: TextStyle(color: crm.textSecondary, fontSize: 12),
              textAlign: TextAlign.center,
              maxLines: 3,
            ),
            20.h,
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Work Timer Widget
// ─────────────────────────────────────────────────────────────────────────────
class WorkTimerWidget extends ConsumerStatefulWidget {
  final Booking booking;

  const WorkTimerWidget({
    super.key,
    required this.booking,
  });

  @override
  ConsumerState<WorkTimerWidget> createState() => _WorkTimerWidgetState();
}

class _WorkTimerWidgetState extends ConsumerState<WorkTimerWidget> {
  static const int _threeHoursSeconds = 3 * 3600; // 10800 seconds
  
  String get _stateKey => 'work_timer_state_${widget.booking.id}';
  String get _dataKey => 'work_timer_data_${widget.booking.id}';

  String _timerState = 'idle'; // 'idle', 'running', 'paused', 'completed'
  bool _completing = false;
  int _remainingSeconds = _threeHoursSeconds;
  DateTime? _startTime;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _loadTimerState();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadTimerState() async {
    final prefs = await SharedPreferences.getInstance();
    final savedState = prefs.getString(_stateKey) ?? 'idle';
    
    // If the booking is already completed in backend, make sure we reflect that
    if (widget.booking.status.toLowerCase() == 'completed') {
      if (mounted) {
        setState(() {
          _timerState = 'completed';
        });
      }
      return;
    }

    if (savedState == 'running') {
      final savedStartStr = prefs.getString(_dataKey);
      if (savedStartStr != null) {
        final savedStart = DateTime.tryParse(savedStartStr);
        if (savedStart != null) {
          final elapsed = DateTime.now().difference(savedStart).inSeconds;
          final remaining = _threeHoursSeconds - elapsed;
          if (remaining > 0) {
            _timerState = 'running';
            _startTime = savedStart;
            _remainingSeconds = remaining;
            _startTicker();
          } else {
            // Timer expired while app was closed/minimized
            _timerState = 'running';
            _startTime = savedStart;
            _remainingSeconds = 0;
            _startTicker();
          }
        }
      }
    } else if (savedState == 'paused') {
      final savedRemaining = prefs.getInt(_dataKey) ?? _threeHoursSeconds;
      _timerState = 'paused';
      _remainingSeconds = savedRemaining;
    } else if (savedState == 'completed') {
      _timerState = 'completed';
    }

    if (mounted) {
      setState(() {});
    }
  }

  void _startTicker() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_startTime == null) return;
      final elapsed = DateTime.now().difference(_startTime!).inSeconds;
      final remaining = _threeHoursSeconds - elapsed;
      if (remaining <= 0) {
        if (mounted) {
          setState(() {
            _remainingSeconds = 0;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _remainingSeconds = remaining;
          });
        }
      }
    });
  }

  Future<void> _startTimer() async {
    final now = DateTime.now();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_stateKey, 'running');
    await prefs.setString(_dataKey, now.toIso8601String());

    if (mounted) {
      setState(() {
        _timerState = 'running';
        _startTime = now;
        _remainingSeconds = _threeHoursSeconds;
      });
      _startTicker();
    }
  }

  Future<void> _pauseTimer() async {
    _timer?.cancel();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_stateKey, 'paused');
    await prefs.setInt(_dataKey, _remainingSeconds);

    if (mounted) {
      setState(() {
        _timerState = 'paused';
      });
    }
  }

  Future<void> _resumeTimer() async {
    final elapsed = _threeHoursSeconds - _remainingSeconds;
    final effectiveStart = DateTime.now().subtract(Duration(seconds: elapsed));

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_stateKey, 'running');
    await prefs.setString(_dataKey, effectiveStart.toIso8601String());

    if (mounted) {
      setState(() {
        _timerState = 'running';
        _startTime = effectiveStart;
      });
      _startTicker();
    }
  }

  Future<void> _completeTimer() async {
    if (_completing) return;
    _completing = true;
    try {
      // Save to the server FIRST. Previously the timer was marked completed
      // locally before the request, so a failed request (e.g. no internet)
      // left the work looking finished here while the booking was never
      // updated, with no way to retry.
      try {
        await ref.read(bookingProvider.notifier).updateBooking(
          widget.booking.copyWith(status: 'completed'),
        );
      } catch (e) {
        if (mounted) showErrorSnackBar(context, e);
        return;
      }

      _timer?.cancel();
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_stateKey, 'completed');
      } catch (_) {
        // Local timer persistence is best-effort; the booking is saved.
      }

      if (mounted) {
        setState(() {
          _timerState = 'completed';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✓ Work Marked as Completed')),
        );
      }
      // Kit usage is derived on the server from completed lead works, so
      // completing a work needs no inventory call.
      ref.refreshData.inventory();
    } finally {
      _completing = false;
    }
  }

  String _formatDuration(int totalSeconds) {
    final h = totalSeconds ~/ 3600;
    final m = (totalSeconds % 3600) ~/ 60;
    final s = totalSeconds % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    
    if (widget.booking.status.toLowerCase() == 'cancelled' || widget.booking.status.toLowerCase() == 'postponed') {
      return const SizedBox.shrink();
    }

    if (_timerState == 'idle') {
      return Container(
        margin: const EdgeInsets.only(top: 8, bottom: 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: crm.primary.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: crm.primary.withValues(alpha: 0.15)),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Icon(Icons.timer_outlined, color: crm.primary, size: 20),
                8.w,
                Expanded(
                  child: Text(
                    'Standard duration: 3 Hours',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: crm.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            12.h,
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _startTimer,
                icon: const Icon(Icons.play_arrow_rounded, size: 18),
                label: const Text('START WORK'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (_timerState == 'completed' || widget.booking.status.toLowerCase() == 'completed') {
      return Container(
        margin: const EdgeInsets.only(top: 8, bottom: 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.green.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.green.withValues(alpha: 0.2)),
        ),
        child: Row(
          children: [
            const Icon(Icons.task_alt_rounded, color: Colors.green, size: 22),
            10.w,
            const Text(
              'Work Completed Successfully',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Colors.green,
              ),
            ),
          ],
        ),
      );
    }

    final progress = (_threeHoursSeconds - _remainingSeconds) / _threeHoursSeconds;
    final isRunning = _timerState == 'running';

    return Container(
      margin: const EdgeInsets.only(top: 8, bottom: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isRunning 
            ? crm.primary.withValues(alpha: 0.05)
            : Colors.orange.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isRunning 
              ? crm.primary.withValues(alpha: 0.2)
              : Colors.orange.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  _PulsingDot(color: isRunning ? Colors.green : Colors.orange),
                  8.w,
                  Text(
                    isRunning ? 'WORK IN PROGRESS' : 'WORK PAUSED',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: isRunning ? Colors.green : Colors.orange,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
              Text(
                _remainingSeconds > 0 ? 'Remaining' : 'Time Over limit',
                style: TextStyle(
                  fontSize: 11,
                  color: crm.textSecondary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          10.h,
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                _formatDuration(_remainingSeconds),
                style: TextStyle(
                  fontSize: 26,
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.w900,
                  color: isRunning ? crm.textPrimary : Colors.orange,
                ),
              ),
              Text(
                'Goal: 03:00:00',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: crm.textSecondary,
                ),
              ),
            ],
          ),
          12.h,
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress.clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: crm.border,
              valueColor: AlwaysStoppedAnimation<Color>(
                _remainingSeconds > 0 
                    ? (isRunning ? crm.primary : Colors.orange) 
                    : Colors.red,
              ),
            ),
          ),
          16.h,
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: isRunning ? _pauseTimer : _resumeTimer,
                  icon: Icon(
                    isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: 16,
                  ),
                  label: Text(isRunning ? 'PAUSE' : 'RESUME'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: isRunning ? Colors.orange : Colors.green,
                    side: BorderSide(
                      color: isRunning ? Colors.orange : Colors.green,
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
              12.w,
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _completeTimer,
                  icon: const Icon(Icons.check_rounded, size: 16),
                  label: const Text('FINISH WORK'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Pulsing Dot Component
// ─────────────────────────────────────────────────────────────────────────────
class _PulsingDot extends HookWidget {
  final Color color;

  const _PulsingDot({required this.color});

  @override
  Widget build(BuildContext context) {
    final controller = useAnimationController(
      duration: const Duration(milliseconds: 1000),
    );

    useEffect(() {
      controller.repeat(reverse: true);
      return null;
    }, []);

    final animation = useAnimation(
      ColorTween(
        begin: color.withValues(alpha: 0.3),
        end: color,
      ).animate(controller),
    );

    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        color: animation,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.4),
            blurRadius: 4,
            spreadRadius: 1,
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Month Selection Helpers
// ─────────────────────────────────────────────────────────────────────────────

Widget _buildAppBarMonthChip(
  BuildContext context,
  ValueNotifier<DateTime> selectedMonth,
) {
  final crm = context.crmColors;
  final label = _getMonthYearFullLabel(selectedMonth.value);

  return InkWell(
    onTap: () => _openMonthPickerDialog(context, selectedMonth),
    borderRadius: BorderRadius.circular(20),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      margin: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: crm.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: crm.primary.withValues(alpha: 0.15)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.calendar_today_rounded,
            size: 14,
            color: crm.primary,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: crm.primary,
            ),
          ),
        ],
      ),
    ),
  );
}

String _getMonthYearFullLabel(DateTime date) {
  const months = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];
  return '${months[date.month - 1]} ${date.year}';
}

Future<void> _openMonthPickerDialog(
  BuildContext context,
  ValueNotifier<DateTime> selectedMonth,
) async {
  final theme = Theme.of(context);
  final crmColors = context.crmColors;

  final pickedMonth = await showDialog<DateTime>(
    context: context,
    builder: (dialogContext) {
      var selectedYear = selectedMonth.value.year;
      const monthLabels = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
      ];

      return StatefulBuilder(
        builder: (context, dialogSetState) {
          return Dialog(
            insetPadding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Jump To Month',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    16.h,
                    Row(
                      children: [
                        IconButton(
                          onPressed: () =>
                              dialogSetState(() => selectedYear -= 1),
                          icon: const Icon(Icons.chevron_left),
                        ),
                        Expanded(
                          child: Center(
                            child: Text(
                              '$selectedYear',
                              style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () =>
                              dialogSetState(() => selectedYear += 1),
                          icon: const Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
                    16.h,
                    GridView.builder(
                      shrinkWrap: true,
                      itemCount: monthLabels.length,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 2.2,
                      ),
                      itemBuilder: (context, index) {
                        final monthNumber = index + 1;
                        final isActive =
                            selectedYear == selectedMonth.value.year &&
                            monthNumber == selectedMonth.value.month;
                        return InkWell(
                          onTap: () => Navigator.of(dialogContext).pop(
                            DateTime(selectedYear, monthNumber, 1),
                          ),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isActive
                                  ? crmColors.primary
                                  : crmColors.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: crmColors.border),
                            ),
                            child: Text(
                              monthLabels[index],
                              style: TextStyle(
                                color: isActive
                                    ? Colors.white
                                    : crmColors.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );

  if (pickedMonth != null) {
    selectedMonth.value = pickedMonth;
  }
}
