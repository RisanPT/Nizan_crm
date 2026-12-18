// A marketing shoot (or influencer collaboration) booked as a WORK ↔ its SHOOT PLAN in Marketing's Shoot Planner (2026-12-17 — backend
// services/shootWork.js). The work holds the day, time, place and artists; the plan the content. A "Marketing shoot" is linked to the
// plan picked here, else the server makes a draft plan for Marketing to finish; an "Influencer collaboration" only when a plan is picked
// or made ("No shoot plan" by default).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

/// "Make a new shoot plan" — the server drafts one from the work.
const kNewShootPlan = 'new';

/// "No shoot plan" — an influencer collaboration's default (many are makeup the influencer posts on their own account); on a linked one
/// it lets the plan go. A marketing shoot always has its plan.
const kNoShootPlan = 'none';

/// The work types a shoot plan can follow: a marketing shoot (always has one) and an influencer collaboration (when one is picked/made).
const kShootWorkTypes = ['marketing_shoot', 'influencer'];
bool isShootWorkType(String t) => kShootWorkTypes.contains(t);

/// A Marketing shoot's makeup booking (made by its shoot's Makeup part): on the Calendar it is the SHOOT — the shoot's pill carries its
/// makeup time, packages and artists — not a work of its own.
bool isShootMakeupBooking(String workType, String? shootId) => workType == 'marketing_shoot' && (shootId ?? '').isNotEmpty;

/// The plan a work of [workType] starts with, or moves to when its type changes ([current] = the choice so far).
String shootPlanFor(String workType, String current) {
  if (workType == 'influencer') return current == kNewShootPlan ? kNoShootPlan : current;
  return current == kNoShootPlan ? kNewShootPlan : current;
}

/// A shoot plan as the booking screens name it.
class ShootPlanOption {
  const ShootPlanOption({required this.id, this.code = '', this.title = '', this.shootDate = '', this.startTime = '', this.status = ''});

  final String id;
  final String code;
  final String title;
  final String shootDate;
  final String startTime;
  final String status;

  factory ShootPlanOption.fromJson(Map<String, dynamic> j) => ShootPlanOption(
        id: (j['id'] ?? '').toString(),
        code: (j['code'] ?? '').toString(),
        title: (j['title'] ?? '').toString(),
        shootDate: (j['shootDate'] ?? '').toString(),
        startTime: (j['startTime'] ?? '').toString(),
        status: (j['status'] ?? '').toString(),
      );

  /// "SH-0042 · Saree editorial"
  String get label => [code, title].where((s) => s.trim().isNotEmpty).join(' · ');
}

/// The plans a marketing-shoot work could be linked to, and the one it has.
class ShootPlanChoices {
  const ShootPlanChoices({this.linked, this.options = const []});

  final ShootPlanOption? linked;
  final List<ShootPlanOption> options;

  factory ShootPlanChoices.fromJson(Map<String, dynamic> j) => ShootPlanChoices(
        linked: j['linked'] is Map ? ShootPlanOption.fromJson(Map<String, dynamic>.from(j['linked'] as Map)) : null,
        options: [for (final o in (j['options'] as List? ?? const [])) if (o is Map) ShootPlanOption.fromJson(Map<String, dynamic>.from(o))],
      );

  /// Every plan to choose from: the linked one first, then the day's others (each once).
  List<ShootPlanOption> get all => [?linked, ...options.where((o) => o.id != linked?.id)];
}

/// The key of [shootPlanChoicesProvider]: the work's days (YYYY-MM-DD, comma-joined) and, on an existing booking, its id.
typedef ShootPlanQuery = ({String dates, String bookingId});

final shootPlanChoicesProvider = FutureProvider.autoDispose.family<ShootPlanChoices, ShootPlanQuery>((ref, q) async {
  if (q.dates.isEmpty && q.bookingId.isEmpty) return const ShootPlanChoices();
  final res = await ref.watch(dioProvider).get('/bookings/shoot-options', queryParameters: {
    'dates': q.dates,
    if (q.bookingId.isNotEmpty) 'bookingId': q.bookingId,
  });
  return ShootPlanChoices.fromJson(Map<String, dynamic>.from(res.data as Map));
});

/// The Shoot Planner, opened on a plan.
String shootPlanLink(String shootId) => '/marketing/portfolio?tab=planner&shoot=$shootId';
