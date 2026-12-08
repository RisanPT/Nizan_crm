import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nizan_crm/features/bookings/data/my_works.dart';
import 'package:nizan_crm/features/bookings/services/booking_service.dart';

/// The signed-in artist's works, one row per work day, in date order — My Works (Upcoming / Completed) and Home's "Next work".
/// "Show more" asks again with a bigger [MyWorksQuery.limit]. Refreshed by `DataRefresh.bookings()`.
final myWorksProvider = FutureProvider.autoDispose.family<MyWorksPage, MyWorksQuery>((ref, q) {
  return ref.watch(bookingServiceProvider).getMyWorks(q);
});
