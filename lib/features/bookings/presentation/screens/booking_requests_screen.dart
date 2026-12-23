import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nizan_crm/core/extensions/space_extension.dart';
import 'package:nizan_crm/features/bookings/data/booking.dart';
import 'package:nizan_crm/features/bookings/controllers/booking_provider.dart';
import 'package:nizan_crm/features/bookings/presentation/widgets/add_booking_mode_sheet.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/core/utils/responsive_builder.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/auth/access_control.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/features/crm/data/crm_models.dart';
import 'package:nizan_crm/features/crm/presentation/widgets/crm_widgets.dart';
import 'package:nizan_crm/features/crm/services/crm_service.dart';
import 'package:nizan_crm/features/allocation/presentation/widgets/allocation_sheet.dart';
import 'package:nizan_crm/features/allocation/presentation/widgets/booking_allocation_result.dart';
import 'package:nizan_crm/features/allocation/services/allocation_service.dart';
import 'package:go_router/go_router.dart';

/// Confirms a booking request. With automatic allocation on, the status is saved and the server gives the work to the best team at once
/// when it is a clean match — the result (or why it waits for CRM) is shown, with "Allocate now" / "Change team". With the allocation
/// suggesting (not automatic) and a person who may allocate, "who takes it" opens first: Confirm & allocate (the status, then the team)
/// or Confirm without artist (it waits on the Allocation Board). Otherwise only the status, as before. → true when confirmed.
Future<bool> confirmBookingRequest(BuildContext context, WidgetRef ref, Booking booking) async {
  Future<void> confirm() => ref.read(bookingProvider.notifier).updateBooking(booking.withStatusForAllWorks('confirmed'));
  final access = Access.of(ref.read(authSessionProvider));
  var useSheet = false;
  var auto = false;
  if (access.canAllocateArtists) {
    try {
      final s = await ref.read(allocationSettingsProvider.future);
      useSheet = s.suggest && s.canAllocate;
      auto = s.autoOn;
    } catch (_) {
      useSheet = false; // the settings can't be read: confirm as before
    }
  }
  if (auto && context.mounted) {
    await confirm();
    if (context.mounted) await showBookingAllocationResult(context, ref, bookingId: booking.id);
    return true;
  }
  if (!useSheet || !context.mounted) {
    await confirm();
    return true;
  }
  var confirmed = false;
  await showAllocationSheet(
    context,
    bookingId: booking.id,
    source: 'requests',
    primaryLabel: 'Confirm & allocate',
    secondaryLabel: 'Confirm without artist',
    beforeConfirm: () async {
      await confirm();
      confirmed = true;
      return true;
    },
    onSecondary: () async {
      await confirm();
      confirmed = true;
    },
  );
  return confirmed;
}

class BookingRequestsScreen extends ConsumerStatefulWidget {
  const BookingRequestsScreen({super.key});

  @override
  ConsumerState<BookingRequestsScreen> createState() =>
      _BookingRequestsScreenState();
}

class _BookingRequestsScreenState extends ConsumerState<BookingRequestsScreen> {
  final Set<String> _selectedIds = <String>{};
  bool _bulkSaving = false;
  String? _activeBookingId;
  // CRM: whose requests to show — all | mine | unassigned
  String _ownerFilter = 'all';

  /// Is the smart allocation suggesting, for someone who may allocate (the confirmed works then go to the Allocation Board)? [auto] —
  /// clean matches were given their team automatically as they were confirmed.
  Future<({bool on, bool auto})> _allocationOn() async {
    if (!Access.of(ref.read(authSessionProvider)).canAllocateArtists) return (on: false, auto: false);
    try {
      final s = await ref.read(allocationSettingsProvider.future);
      return (on: s.suggest && s.canAllocate, auto: s.autoOn);
    } catch (_) {
      return (on: false, auto: false);
    }
  }

  Future<void> _updateStatus(Booking booking, String status) async {
    await ref
        .read(bookingProvider.notifier)
        .updateBooking(booking.withStatusForAllWorks(status));
  }

  // Accept a single request straight from its card (no dialog needed).
  Future<void> _acceptSingle(Booking booking) async {
    try {
      if (!await confirmBookingRequest(context, ref, booking)) return;
      if (mounted) {
        setState(() => _selectedIds.remove(booking.id));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Booking confirmed and moved to calendar.')),
        );
      }
    } catch (error) {
      if (mounted) {
        showErrorSnackBar(context, error);
      }
    }
  }

  // Reject a single request (with a confirmation, since it's destructive).
  Future<void> _rejectSingle(Booking booking) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reject booking request?'),
        content: Text(
            "This rejects ${booking.customerName}'s booking request."),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFB91C1C)),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _updateStatus(booking, 'rejected');
      if (mounted) {
        setState(() => _selectedIds.remove(booking.id));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Booking rejected.')),
        );
      }
    } catch (error) {
      if (mounted) {
        showErrorSnackBar(context, error);
      }
    }
  }

  Future<void> _bulkConfirm(List<Booking> pendingBookings) async {
    if (_selectedIds.isEmpty) return;

    setState(() => _bulkSaving = true);
    try {
      final toUpdate = pendingBookings
          .where((booking) => _selectedIds.contains(booking.id))
          .toList();

      for (final booking in toUpdate) {
        await _updateStatus(booking, 'confirmed');
      }

      if (mounted) {
        setState(() {
          _selectedIds.clear();
          _activeBookingId = null;
        });
        final allocating = await _allocationOn();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${toUpdate.length} booking(s) confirmed.${allocating.auto ? ' Artists were assigned automatically where the route fits — the rest wait on the Allocation Board.' : allocating.on ? ' Give them their artists on the Allocation Board.' : ''}'),
            action: allocating.on ? SnackBarAction(label: 'Open board', onPressed: () => context.go('/booking/allocation')) : null,
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        showErrorSnackBar(context, error);
      }
    } finally {
      if (mounted) setState(() => _bulkSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final crmColors = context.crmColors;
    final isMobile = ResponsiveBuilder.isMobile(context);
    final asyncBookings = ref.watch(bookingProvider);
    // The CRM team sees who owns each request (and the head hands them out). Other roles see the screen as before.
    final crmOn = Access.of(ref.watch(authSessionProvider)).canSeeCrmWork;
    final owners = crmOn ? ref.watch(crmBookingOwnersProvider).value : null;
    final crmMe = crmOn ? ref.watch(crmMeProvider).value : null;
    bool keepForOwner(Booking b) {
      if (owners == null || _ownerFilter == 'all') return true;
      final o = owners[b.id];
      if (_ownerFilter == 'unassigned') return o != null && !o.isAssigned;
      return o != null && o.ownerId == crmMe?.userId;
    }

    Widget? ownerTag(Booking b) {
      if (owners == null) return null;
      final o = owners[b.id];
      if (o == null) return (crmMe?.seesTeam ?? true) ? null : const CrmOwnerChip(name: 'Another member');
      if (o.isAssigned) return CrmOwnerChip(key: Key('crmOwner_${b.id}'), name: o.ownerName);
      return Wrap(
        spacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          CrmOwnerChip(key: Key('crmOwner_${b.id}'), name: '', assigned: false),
          if (crmMe != null && crmMe.canWrite && !crmMe.canAssign)
            TextButton(
              key: Key('crmTakeBooking_${b.id}'),
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              onPressed: () => crmAssign(context, ref, [o], crmMe.userId),
              child: const Text('Take it'),
            ),
        ],
      );
    }

    return SelectionArea(
      // phones: 16 px sides, like the other pages (audit row 39)
      child: _phoneSides(context, asyncBookings.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) => AppErrorView(
        error: error,
        onRetry: () => ref.invalidate(bookingProvider),
      ),
      data: (bookings) {
        final pendingBookings =
            bookings
                .where((booking) => booking.status.toLowerCase() == 'pending')
                .where(keepForOwner)
                .toList()
              ..sort((a, b) => a.serviceStart.compareTo(b.serviceStart));
        final pendingEntries = pendingBookings
            .expand(
              (booking) => booking.displayEntries.map(
                (entry) => _BookingRequestEntry(
                  id: entry.id,
                  booking: booking,
                  service: entry.service,
                  eventSlot: entry.eventSlot,
                  selectedDates: entry.selectedDates,
                  totalPrice: entry.totalPrice,
                  advanceAmount: entry.advanceAmount,
                  serviceStart: entry.serviceStart,
                  serviceEnd: entry.serviceEnd,
                ),
              ),
            )
            .toList()
          ..sort((a, b) => a.serviceStart.compareTo(b.serviceStart));

        final activeBooking = pendingEntries.cast<_BookingRequestEntry?>().firstWhere(
          (booking) => booking?.id == _activeBookingId,
          orElse: () =>
              pendingEntries.isNotEmpty ? pendingEntries.first : null,
        );

        if (pendingEntries.isNotEmpty && _activeBookingId == null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              setState(() => _activeBookingId = pendingEntries.first.id);
            }
          });
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Mobile: the app bar already shows "Booking Requests", so skip the
            // duplicate heading — give the description full width and a proper
            // full-width action button instead of cramming it beside the text.
            if (isMobile) ...[
              Text(
                'Review new bookings, accept or reject individually, and bulk confirm orders from one place.',
                style: TextStyle(color: crmColors.textSecondary, fontSize: 13),
              ),
              14.h,
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => showAddBookingModeChooser(context),
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: const Text('New Booking'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: crmColors.primary,
                    backgroundColor: crmColors.primary.withValues(alpha: 0.06),
                    side: BorderSide(
                        color: crmColors.primary.withValues(alpha: 0.30)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    textStyle: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                ),
              ),
            ] else
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Booking Requests',
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        8.h,
                        Text(
                          'Review new bookings, accept or reject individually, and bulk confirm orders from one place.',
                          style: TextStyle(color: crmColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  // Create a booking from here too — the Booking section grants
                  // 'bookings' access, but until now a new booking could only be
                  // started from the Calendar (which needs a separate permission).
                  OutlinedButton.icon(
                    onPressed: () => showAddBookingModeChooser(context),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('New Booking'),
                  ),
                  12.w,
                  FilledButton.icon(
                    onPressed: _bulkSaving || _selectedIds.isEmpty
                        ? null
                        : () => _bulkConfirm(pendingBookings),
                    icon: _bulkSaving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.done_all),
                    label: Text('Bulk Accept (${_selectedIds.length})'),
                  ),
                ],
              ),
            isMobile ? 16.h : 24.h,
            if (owners != null) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final (k, l) in const [('all', 'All requests'), ('mine', 'Mine'), ('unassigned', 'Not assigned')])
                    ChoiceChip(
                      key: Key('crmRequestsFilter_$k'),
                      label: Text(l),
                      selected: _ownerFilter == k,
                      onSelected: (_) => setState(() {
                        _ownerFilter = k;
                        _selectedIds.clear();
                      }),
                    ),
                  if ((crmMe?.canAssign ?? false) && _selectedIds.isNotEmpty)
                    FilledButton.tonalIcon(
                      key: const Key('crmAssignRequests'),
                      icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                      label: Text('Assign to… (${_selectedIds.length})'),
                      onPressed: () async {
                        final owner = await showCrmAssignDialog(context, count: _selectedIds.length);
                        if (owner == null || !context.mounted) return;
                        final ok = await crmAssign(context, ref, [for (final id in _selectedIds) CrmQueueItem(type: 'booking', id: id)], owner);
                        if (ok && mounted) setState(_selectedIds.clear);
                      },
                    ),
                ],
              ),
              14.h,
            ],
            // phones: only once something is ticked; "Bulk Accept (0)" took a full row (audit row 39)
            if (isMobile && pendingEntries.isNotEmpty && (_selectedIds.isNotEmpty || _bulkSaving))
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _bulkSaving || _selectedIds.isEmpty
                        ? null
                        : () => _bulkConfirm(pendingBookings),
                    icon: _bulkSaving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.done_all),
                    label: Text('Bulk Accept (${_selectedIds.length})'),
                  ),
                ),
              ),
            if (pendingEntries.isEmpty)
              Expanded(
                child: Center(
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 420),
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      color: crmColors.surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: crmColors.border),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 72,
                          height: 72,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: crmColors.primary.withValues(alpha: 0.08),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.mark_email_read_rounded,
                            size: 34,
                            color: crmColors.primary,
                          ),
                        ),
                        18.h,
                        Text(
                          'No pending booking requests',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        8.h,
                        Text(
                          'New client bookings will appear here for admin approval.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: crmColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else if (isMobile)
              Expanded(
                child: ListView.separated(
                  itemCount: pendingEntries.length,
                  separatorBuilder: (context, index) => 12.h,
                  itemBuilder: (context, index) {
                    final booking = pendingEntries[index];
                    return _MobileBookingRequestCard(
                      booking: booking,
                      ownerTag: ownerTag(booking.booking),
                      selected: _selectedIds.contains(booking.booking.id),
                      onSelected: (selected) {
                        setState(() {
                          if (selected == true) {
                            _selectedIds.add(booking.booking.id);
                          } else {
                            _selectedIds.remove(booking.booking.id);
                          }
                        });
                      },
                      onAccept: () => _acceptSingle(booking.booking),
                      onReject: () => _rejectSingle(booking.booking),
                      onReview: () async {
                        await showDialog<void>(
                          context: context,
                          builder: (_) =>
                              _BookingApprovalDialog(booking: booking),
                        );
                      },
                    );
                  },
                ),
              )
            else
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 5,
                      child: Card(
                        child: Padding(
                          padding: 20.p,
                          child: ListView.separated(
                            itemCount: pendingEntries.length,
                            separatorBuilder: (context, index) =>
                                const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final booking = pendingEntries[index];
                              final isSelected = _selectedIds.contains(
                                booking.booking.id,
                              );
                              final isActive = booking.id == activeBooking?.id;

                              return InkWell(
                                onTap: () => setState(
                                  () => _activeBookingId = booking.id,
                                ),
                                borderRadius: BorderRadius.circular(16),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isActive
                                        ? crmColors.secondary.withValues(
                                            alpha: 0.35,
                                          )
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Row(
                                    children: [
                                      Checkbox(
                                        value: isSelected,
                                        onChanged: (selected) {
                                          setState(() {
                                            if (selected == true) {
                                              _selectedIds.add(booking.booking.id);
                                            } else {
                                              _selectedIds.remove(booking.booking.id);
                                            }
                                          });
                                        },
                                      ),
                                      CircleAvatar(
                                        backgroundColor: crmColors.secondary,
                                        child: Text(
                                          booking.booking.initials,
                                          style: TextStyle(
                                            color: crmColors.primary,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      14.w,
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              booking.booking.customerName,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            4.h,
                                            Text(
                                              booking.summaryLabel,
                                              style: TextStyle(
                                                color: crmColors.textSecondary,
                                              ),
                                            ),
                                            if (ownerTag(booking.booking) case final tag?) ...[6.h, tag],
                                          ],
                                        ),
                                      ),
                                      SizedBox(
                                        width: 150,
                                        child: Text(
                                          _formatBookingDateSummary(booking),
                                          style: TextStyle(
                                            color: crmColors.textSecondary,
                                          ),
                                        ),
                                      ),
                                      14.w,
                                      OutlinedButton(
                                        onPressed: () => setState(
                                          () => _activeBookingId = booking.id,
                                        ),
                                        child: const Text('Open'),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                    24.w,
                    Expanded(
                      flex: 4,
                      child: _AdminReviewSlide(
                        booking: activeBooking,
                        onAccept: activeBooking == null
                            ? null
                            : () async {
                                final scaffoldMessenger = ScaffoldMessenger.of(
                                  context,
                                );
                                if (!await confirmBookingRequest(context, ref, activeBooking.booking)) return;
                                if (mounted) {
                                  scaffoldMessenger.showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Booking confirmed and moved to calendar.',
                                      ),
                                    ),
                                  );
                                }
                              },
                        onReject: activeBooking == null
                            ? null
                            : () async {
                                final scaffoldMessenger = ScaffoldMessenger.of(
                                  context,
                                );
                                await _updateStatus(
                                  activeBooking.booking,
                                  'rejected',
                                );
                                if (mounted) {
                                  scaffoldMessenger.showSnackBar(
                                    const SnackBar(
                                      content: Text('Booking rejected.'),
                                    ),
                                  );
                                }
                              },
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
      )),
    );
  }
}

class _AdminReviewSlide extends StatelessWidget {
  final _BookingRequestEntry? booking;
  final Future<void> Function()? onAccept;
  final Future<void> Function()? onReject;

  const _AdminReviewSlide({
    required this.booking,
    required this.onAccept,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final crmColors = context.crmColors;
    final phone = context.isPhone;
    final details = booking == null
        ? const <Widget>[]
        : <Widget>[
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: crmColors.secondary,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'NEW BOOKING SLIDE',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                  color: crmColors.primary,
                ),
              ),
            ),
            18.h,
            Text(
              'Accept Or Reject Booking',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            10.h,
            Text(
              'Confirm this booking to move it into the CRM calendar, or reject it to stop the request.',
              style: TextStyle(
                color: crmColors.textSecondary,
                height: 1.5,
              ),
            ),
            24.h,
            _ApprovalRow(
              label: 'Client',
              value: booking!.booking.customerName,
            ),
            if (booking!.eventSlot.trim().isNotEmpty)
              _ApprovalRow(label: 'Slot', value: booking!.eventSlot),
            _ApprovalRow(
              label: 'Phone',
              value: booking!.booking.phone,
            ),
            _ApprovalRow(
              label: 'Email',
              value: booking!.booking.email.isEmpty
                  ? 'Missing email'
                  : booking!.booking.email,
            ),
            _ApprovalRow(label: 'Package', value: booking!.service),
            _ApprovalRow(
              label: 'Region',
              value: booking!.booking.region.isEmpty
                  ? 'Default'
                  : booking!.booking.region,
            ),
            _ApprovalRow(
              label: 'Dates',
              value: _formatSelectedDatesLabel(booking!),
            ),
            _ApprovalRow(
              label: 'Advance',
              value: '₹ ${booking!.advanceAmount.toStringAsFixed(0)}',
            ),
        ];
    final buttons = Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: onReject == null
                ? null
                : () => onReject!.call(),
            style: OutlinedButton.styleFrom(
              foregroundColor: crmColors.destructive,
              side: BorderSide(color: crmColors.destructive),
              padding: const EdgeInsets.symmetric(vertical: 18),
            ),
            child: const Text('Reject'),
          ),
        ),
        14.w,
        Expanded(
          child: ElevatedButton(
            onPressed: onAccept == null
                ? null
                : () => onAccept!.call(),
            style: ElevatedButton.styleFrom(
              backgroundColor: crmColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 18),
            ),
            child: const Text('Accept & Confirm'),
          ),
        ),
      ],
    );

    return Card(
      child: Padding(
        padding: 24.p,
        child: booking == null
            ? Center(
                child: Text(
                  'Select a booking request to review.',
                  style: TextStyle(color: crmColors.textSecondary),
                ),
              )
            // phones: the details scroll and the buttons stay under them (a long package or 1.3x text pushed them off the
            // screen; the dialog also filled the screen with a blank gap); desktop: as before
            : phone
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: details,
                      ),
                    ),
                  ),
                  16.h,
                  buttons,
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [...details, const Spacer(), buttons],
              ),
      ),
    );
  }
}

class _MobileBookingRequestCard extends StatelessWidget {
  final _BookingRequestEntry booking;
  final bool selected;
  final ValueChanged<bool?> onSelected;
  final VoidCallback onReview;
  final VoidCallback onAccept;
  final VoidCallback onReject;

  /// Who on the CRM team owns the request (CRM logins only).
  final Widget? ownerTag;

  static const _pending = Color(0xFFB45309);
  static const _accept = Color(0xFF15803D);
  static const _reject = Color(0xFFB91C1C);

  const _MobileBookingRequestCard({
    required this.booking,
    required this.selected,
    required this.onSelected,
    required this.onReview,
    required this.onAccept,
    required this.onReject,
    this.ownerTag,
  });

  @override
  Widget build(BuildContext context) {
    final crmColors = context.crmColors;
    final b = booking.booking;

    return Container(
      decoration: BoxDecoration(
        color: crmColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: selected ? crmColors.primary : crmColors.border,
          width: selected ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onReview,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Header: avatar · name + Pending pill + summary · select ──
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: _pending.withValues(alpha: 0.12),
                      child: Text(
                        b.initials,
                        style: const TextStyle(
                            color: _pending, fontWeight: FontWeight.bold),
                      ),
                    ),
                    12.w,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  b.customerName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15),
                                ),
                              ),
                              8.w,
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: _pending.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Text(
                                  'Pending',
                                  style: TextStyle(
                                      color: _pending,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                          2.h,
                          Text(
                            booking.summaryLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: crmColors.textSecondary, fontSize: 12.5),
                          ),
                          if (ownerTag != null) ...[6.h, ownerTag!],
                        ],
                      ),
                    ),
                    // Bulk-select checkbox.
                    Checkbox(
                      value: selected,
                      onChanged: onSelected,
                      // phones: the usual 48 px tap area, not ~32 (audit row 40)
                      visualDensity: context.isPhone ? null : VisualDensity.compact,
                      materialTapTargetSize: context.isPhone ? null : MaterialTapTargetSize.shrinkWrap,
                    ),
                  ],
                ),
                8.h,
                // ── Event date row ──
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Row(
                    children: [
                      Icon(Icons.event_outlined,
                          size: 15, color: crmColors.textSecondary),
                      6.w,
                      Expanded(
                        child: Text(
                          _formatBookingDateSummary(booking),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: crmColors.textSecondary, fontSize: 12.5),
                        ),
                      ),
                      Text(
                        'Details',
                        style: TextStyle(
                            color: crmColors.primary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700),
                      ),
                      Icon(Icons.chevron_right,
                          size: 16, color: crmColors.primary),
                    ],
                  ),
                ),
                12.h,
                // ── Inline triage actions ──
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: onReject,
                          icon: const Icon(Icons.close, size: 18),
                          label: const Text('Reject'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _reject,
                            side: const BorderSide(color: _reject),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                          ),
                        ),
                      ),
                      10.w,
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: onAccept,
                          icon: const Icon(Icons.check, size: 18),
                          label: const Text('Accept'),
                          style: FilledButton.styleFrom(
                            backgroundColor: _accept,
                            padding: const EdgeInsets.symmetric(vertical: 10),
                          ),
                        ),
                      ),
                    ],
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

class _BookingApprovalDialog extends ConsumerStatefulWidget {
  final _BookingRequestEntry booking;

  const _BookingApprovalDialog({required this.booking});

  @override
  ConsumerState<_BookingApprovalDialog> createState() =>
      _BookingApprovalDialogState();
}

class _BookingApprovalDialogState
    extends ConsumerState<_BookingApprovalDialog> {
  bool _saving = false;

  Future<void> _changeStatus(String status) async {
    setState(() => _saving = true);
    try {
      if (status == 'confirmed') {
        if (!await confirmBookingRequest(context, ref, widget.booking.booking)) {
          if (mounted) setState(() => _saving = false);
          return;
        }
      } else {
        await ref
            .read(bookingProvider.notifier)
            .updateBooking(widget.booking.booking.withStatusForAllWorks(status));
      }
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              status == 'confirmed'
                  ? 'Booking confirmed and moved to calendar.'
                  : 'Booking rejected.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        showErrorSnackBar(context, error);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: _AdminReviewSlide(
          booking: widget.booking,
          onAccept: _saving ? null : () => _changeStatus('confirmed'),
          onReject: _saving ? null : () => _changeStatus('rejected'),
        ),
      ),
    );
  }
}

class _ApprovalRow extends StatelessWidget {
  final String label;
  final String value;

  const _ApprovalRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final crmColors = context.crmColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label.toUpperCase(),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
                color: crmColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: crmColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _formatDateShort(DateTime date) {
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

  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

String _formatSelectedDatesLabel(_BookingRequestEntry booking) {
  final dates = _bookingRequestDates(booking);
  return dates.map(_formatDateShort).join(', ');
}

String _formatBookingDateSummary(_BookingRequestEntry booking) {
  final dates = _bookingRequestDates(booking);
  if (dates.isEmpty) return '-';
  if (dates.length == 1) return _formatDateShort(dates.first);
  return '${_formatDateShort(dates.first)} +${dates.length - 1} more';
}

List<DateTime> _bookingRequestDates(_BookingRequestEntry booking) {
  if (booking.selectedDates.isNotEmpty) {
    return [...booking.selectedDates]..sort((a, b) => a.compareTo(b));
  }

  return [booking.serviceStart];
}

class _BookingRequestEntry {
  final String id;
  final Booking booking;
  final String service;
  final String eventSlot;
  final List<DateTime> selectedDates;
  final double totalPrice;
  final double advanceAmount;
  final DateTime serviceStart;
  final DateTime serviceEnd;

  const _BookingRequestEntry({
    required this.id,
    required this.booking,
    required this.service,
    required this.eventSlot,
    required this.selectedDates,
    required this.totalPrice,
    required this.advanceAmount,
    required this.serviceStart,
    required this.serviceEnd,
  });

  String get summaryLabel =>
      eventSlot.trim().isEmpty ? service : '$service • ${eventSlot.trim()}';
}

/// Phones: [child] with the 16 px page sides; wider screens: [child] as before.
Widget _phoneSides(BuildContext context, Widget child) => context.isPhone
    ? Padding(padding: const EdgeInsets.symmetric(horizontal: kPhonePageGutter), child: child)
    : child;
