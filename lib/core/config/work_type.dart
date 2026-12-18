// What kind of work a booking is (2026-12-17) — mirrors the backend's utils/workType.js.
//   client           a sale (every booking before this existed)
//   influencer       an influencer collaboration — makeup given free for their posts
//   marketing_shoot  a shoot for Team N's own portfolio / ads
//   complimentary    given free for any other reason
// A no-income work is booked like any work (artists, slot, vehicle) but charged nothing: no price, advance, discount, dues or
// invoice. Its package price is kept as the value given, it is left out of every sales figure, and its costs count as marketing
// cost. A work that pays a reduced price is a client work with a discount.

const kWorkTypes = ['client', 'influencer', 'marketing_shoot', 'complimentary'];
const kNonPayingWorkTypes = ['influencer', 'marketing_shoot', 'complimentary'];

/// The work types picked on Add / Manage Booking. A Marketing shoot is one shoot run from Marketing → Shoot Planner: its Makeup part
/// makes its booking (backend services/shootMakeup.js), so no booking is made, or turned into, one here.
const kBookableWorkTypes = ['client', 'influencer', 'complimentary'];

const kWorkTypeLabels = <String, String>{
  'client': 'Client (paid)',
  'influencer': 'Influencer collaboration',
  'marketing_shoot': 'Marketing shoot',
  'complimentary': 'Complimentary',
};

/// A known work type, else 'client' (an old booking has none).
String workTypeOf(String? value) {
  final v = (value ?? '').trim().toLowerCase();
  return kWorkTypes.contains(v) ? v : 'client';
}

/// True for a work that brings no income.
bool isNonPayingWorkType(String? workType) => kNonPayingWorkTypes.contains(workTypeOf(workType));

String workTypeLabel(String? workType) => kWorkTypeLabels[workTypeOf(workType)]!;

/// The short tag shown on a free work ("Influencer · free").
String workTypeTag(String? workType) => switch (workTypeOf(workType)) {
  'influencer' => 'Influencer · free',
  'marketing_shoot' => 'Marketing shoot · free',
  'complimentary' => 'Complimentary · free',
  _ => '',
};
