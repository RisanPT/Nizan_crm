/// HR screens that are still mock-ups (hard-coded or made-up data, nothing
/// saved to the server). Hidden for the HR team handover so nobody acts on
/// fake numbers. Set to true to show them again while they're being built:
///  • Training: Syllabus, Mentor flow, Evaluation & Scoring, Quality Index,
///    GALP/AMO bundles and Skills Matrix tabs
///  • Evaluation: Grading (A–D) and Department Rankings & ROE tabs
///  • Department Scoring screen
///  • Policies & Handbook screen
const bool kShowHrPreviewScreens = false;

/// Training → "Courses & LMS" tab (course catalogue + enrolments). Hidden on
/// 2026-12-03: no real courses yet (the 17 sample ones were removed) and nothing
/// else uses it. Set to true to show it again when HR has courses to add.
const bool kShowLmsCourses = false;
