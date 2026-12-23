# Mobile fix-up + Portfolio — progress

Read this first in every new session. Update it at the end of every step.
Brief: `docs/MOBILE_FIXES_PORTFOLIO_BRIEF.md` (replaces the older `MOBILE_UI_REDESIGN_PROMPT*.md`). Rules: `CLAUDE.md` →
"Mobile UI rules". Branch: `feat/mobile-fixes-portfolio` (from `main` f18bd04). Desktop and tablet (≥ 600 px) must not change.

## Done

**Phase 0 · Audit (18 Dec 2026), no app code changed**
- Test data: `tool/shots_backend.sh start|reseed|stop` runs a copy of the backend on a throwaway local database
  (mongod 127.0.0.1:27099 `nizan_shots`, API :5099) with made-up data and one test user per role (13 roles). Outside connections
  are blocked. Passwords stay in `.ux/.auth/test-users.json` (git-ignored).
- Screenshots: `SHOTS_ENV_FILE=.ux/shots.env tool/shots.sh <folder> all` signs in as each role and shoots its bottom tabs + 3
  busiest inner screens (`tool/shots_routes/<role>.txt`) at 360/390/430/560 px (top and end of page) and 1024/1440.
  Baseline: `.ux/baseline/` (522 sets, 0 failures), contact sheets in `.ux/baseline/_sheets/` (29). Re-shot 18 Dec in the
  Android look (see Phase 1); the first, macOS-look set is kept in `.ux/baseline_macUA/`.
- `docs/MOBILE_BROKEN_UI_AUDIT.md`: 63 problems (2 × severity 4, 14 × 3, 29 × 2, 18 × 1) from screenshots, a code sweep
  and the overflow test + 9 shared fixes + the table question.
- Overflow test: `test/layout_overflow_test.dart` now pumps 24 main phone screens at 360×800 and at 1.3× text. 35 pass,
  19 known overflows skipped (`_knownPhoneOverflows`, delete an entry when its fix lands;
  `--dart-define=LAYOUT_RUN_KNOWN=true` runs them).
- Desktop goldens: `test/goldens/` locks 13 key screens (15 PNGs) at 1440×900 before any change (macOS only; text in the
  test font). Every phone fix must leave them unchanged: `flutter test test/goldens/`.
- `docs/MOBILE_PORTFOLIO_PLAN.md`: before shots, 7 problems, target → existing widgets/providers, the 3 numbers, keys.

**Phase 1 · Shared fixes (18 Dec 2026)**, all phone-only (< 600 px); desktop goldens unchanged (13/13)
- `context.isPhone` + `kPhonePageGutter` (16) in `lib/core/utils/responsive_builder.dart` (S8, S5). Ad-hoc breakpoints are
  replaced per screen as each is touched; the gutter is applied per screen.
- `PhoneFrame` (`lib/core/widgets/phone_frame.dart`, wraps the app in `main.dart`'s builder) (S1, S3): default dialog side
  margin 40 → 16 px (a 360 phone gets 328 px dialogs, not 280) and text size capped at 1.3×. Dialogs that set their own
  `insetPadding` (56 files) keep it; they are looked at per screen. Test: `test/phone_frame_test.dart`.
- `showAppSheet` (`lib/core/widgets/app_sheet.dart`) (S2): on phones a sheet opens over the whole app (covers the bottom tabs,
  dims the app bar), sizes to its content up to 90% of the screen, keeps clear of the notch and moves above the keyboard.
  Desktop: exactly `showModalBottomSheet`. Nothing uses it yet: sheets move to it screen by screen in Phase 2, each with a
  phone look (content that relied on the old 9/16 cap gets more room). Test: `test/app_sheet_test.dart`.
- Help tab (S6), phones only: its lowest place is 176 px above the bottom (was 104, over the calendar's ＋ and manage booking's
  Save); the "Need help?" bubble shows 5 s (was 10) and goes at the first touch on the page (the touch still works).
  `test/help/help_tab_test.dart` "slimmer (20 wide)…" now expects 176 instead of 104, for this reason. New:
  `test/help/help_nudge_phone_test.dart`, `help_nudge_phone_timing_test.dart`. 600–699 px tablets keep today's place.
- `SideScrollHint` (`lib/core/widgets/side_scroll_hint.dart`) (S9): on phones, a table wider than the screen fades at its right
  edge and says "Swipe for more →" until scrolled to the end. Used by the dashboards' shared `DashTable` (Finance "Monthly
  summary", Marketing tables). Cards for Artist Collections / Invoice Balances and the hint for the Sales EOD ledger come with
  those screens. Test: `test/side_scroll_hint_test.dart`.
- Shot tool: phones now report Android (`navigator.platform`), so shots show the phone look (on a Mac host Chrome kept
  "MacIntel" and Flutter drew macOS scrollbars and small tap areas); the mouse leaves the page so no hover tooltip shows.
- Not done in Phase 1, by decision: **S4** (driver double header) moves to Phase 2 as a driver-screen fix, because the driver's
  own header has no menu or bell, so hiding the shell bar would lose the drawer and notifications. **S7** (pull-to-refresh
  40% rule) stays: the tall fixed headers are fixed per screen in Phase 2 (calendar first), which lets pull work; checked
  after the calendar fix. **S1 tap targets**: Android/iOS already use 48 px tap areas by default; small targets are fixed
  per screen.
- Checks: `flutter analyze` 2 info notes, both from before (no new); goldens 13/13; overflow test 35 pass / 19 known skipped
  (unchanged: Phase 1 fixes none of those rows); new tests 24 pass; full `flutter test`: see "Things to know".

**Phase 2 · Severity 4 and 3 rows (18–21 Dec 2026)**: rows 1–17 and 21, all phone-only; desktop unchanged
- Every fix: a desktop golden first (made from the code before the change), a `test/mobile/` test that fails without the
  fix, `flutter analyze` no new notes, and the row leaves `_knownPhoneOverflows` when it was there.
- Fixed: #1 Artist Head header · #2 booking request dialog · #3 lead card actions (3 + ⋯ menu) · #4 Record Outcome buttons ·
  #5 #6 #21 manage booking · #7 Add Booking bar with the keyboard up · #8 My Works tap areas · #9 #10 + S7 calendar (short
  title, the card scrolls as one, pull-to-refresh works) · #11 Invoices rows · #12–#15 Collections and Invoice Balances as
  cards, pager, margin · #16 Clients · #17 + S4 driver Home and Works (one header, with the menu and bell).
- New shared bits: `KeyboardVisibilityBuilder` (`lib/core/widgets/keyboard_visibility.dart`), `ShellMenuButton` /
  `ShellBellButton` (`lib/core/widgets/shell_header_buttons.dart`) for phone screens that draw their own header.
- Pull-to-refresh fix (3b1f22c): it read sizes while another widget was laying out (a list whose length changes during
  layout); now it uses the page's constraints and places the spinner after the frame.
- Tests changed, and why: `test/finance_invoices_list_test.dart` `_openInvoices` now scrolls the tab bar to "Invoice
  Balances" before tapping it. The new 16 px phone margin pushed that tab partly past the edge of the sideways-scrolling
  tab bar (the test font is wider than the app's), so the tap missed. A person scrolls the tabs the same way.
- Desktop bugs seen and left as they are (desktop must not change): the Artist Head title is squeezed at 1024 px; the
  Collections pager's Next button is cut off at the card edge; the desktop Invoices list hides its ripple and selected
  colour (Flutter's debug check for a ListTile on a coloured box).

- Checks: `flutter analyze` 2 info notes, both from before; goldens 17 + 3 same-day, all unchanged; full `flutter test` 5,074
  pass, 17 skipped (14 known phone overflows, 3 same-day goldens), 4 fail (the 4 from before, see "Things to know"). After-shots at
  360 px for the 7 roles touched: `.ux/p2_after/` (48 sets, open `index.html`; before: `.ux/baseline/`).
- Seen in the after-shots, for Phase 4: Clients' filter block (status, event date, date added) still fills most of the first
  screen before the first client.

### Phase 3 — Portfolio on phones (21 Dec 2026, 5864f6f; pull test and docs after it)
- `/portfolio` on a phone is an Instagram-style profile; tablets and desktop are as before (golden 'artist portfolio' unchanged,
  700 px test unchanged). Built as decided (see "Decisions"):
  - top bar: her name; search (opens today's view as "Explore"), ＋ (only with Dropbox), the bell, a menu (Saved works, Filter,
    Autoplay, Instagram handle, Full menu). The shell's own bar steps aside on `/portfolio` (`_mobileOwnAppBarRoutes`).
  - header: photo with her story ring, Works · Posts · Rating, name, role and skills, Instagram handle (tap to change); buttons
    Add work (maroon, only with Dropbox), Edit profile (photo + handle), Share (`instagram.com/<handle>`, only with a handle);
    then her Highlights.
  - a tab strip that stays when the header scrolls away (one `NestedScrollView`): her works, her videos, To add (sent back,
    rejected, still to add, with a red count), Reviews. A light tap feel on change.
- How: `lib/features/portfolio/presentation/mobile/phone_portfolio.dart` is a `part` of `portfolio_screen.dart`, so it reuses
  that screen's grid, lists, sheets and dialogs unchanged. `_Feed` gains `nested` and `videosOnly`, `ReviewsList` gains
  `nested` (all off by default, so the wide screen builds exactly what it did). Colours and sizes: `mobile/tokens.dart`;
  `tool/check_mobile_tokens.sh` is clean. No new package (`share_plus` was already in).
- Tests changed, and why (each only checked the old phone look; their wide-screen halves are untouched):
  - `artist_portfolio_test` 'no overflow at 390 px: two video tiles and the "Still to add" list': "Still to add" is in the To
    add tab now, not a pill.
  - `artist_portfolio_test` 'no overflow at 390 px: every view, the profile and a work': on a phone it walks the profile's tabs,
    then checks the pills in Explore; the profile sheet is the page itself now.
  - `portfolio_rejection_test` 'her grid at 390: … the pill lists it with why': opens the To add tab first; the "Rejected (1)"
    row has the same key.
  - `portfolio_submission_test` '"Add raw + edited" is the first pill…': now "the first button of her profile", above the tabs;
    the same key, the same sheet.
- New test: `test/mobile/portfolio_profile_phone_test.dart` (360 at 1.0 and 1.3 text: top bar, header, 44 px tabs in one row,
  the strip stays when scrolled, each tab, the menu, Edit profile, Explore; no handle / no Dropbox; the shell's pull spinner
  shows; a 700 px tablet keeps today's layout). It fails without the change. A reviews answer was added to the phone fixtures.
- After-shots: `.ux/p3_after/artist/portfolio__{360x800,390x844,430x932,560x900,1440x900}.png` (+ `__bottom` = scrolled: the
  strip pinned under the top bar).
- For Phase 4: the grid still builds every tile at once (today's `FeedGrid`, a `Wrap`), as the desktop does; a lazy
  `SliverGrid` would be faster for artists with many posts.

### Phase 4 — part 1: every overflow the phone test finds (21 Dec 2026)
- `_knownPhoneOverflows` in `test/layout_overflow_test.dart` is now **empty**: every screen in the phone set lays out at
  360 px with normal and 1.3× text.
- Fixed (each with a `test/mobile/` test that fails without it): #35 driver Works POC name · #45 Profile badges (also its 1.3×
  entry) · #30 admin Dashboard month label · #33 Sales home EOD title · #34 sales Bookings filters (FY + date basis wrap;
  district and package dropdowns fill the row) · #60 Accounts dashboard headline cards · #57 Inventory Stock cards (a list on
  phones) · #61 Marketing dashboard quick links · HR Home tiles (not an audit row; found by the 1.3× run).
- New same-day goldens (desktop locked before each change): driver Works with jobs, Profile, admin Dashboard (its map gets a
  temporary cache folder in the test), Sales home, sales Bookings. Same-day set: 8, all unchanged after the fixes.
- `PackageFilterDropdown` gains `expand` (off by default): only the sales Bookings filters turn it on, on phones. Accounts
  Invoices puts it in a sideways-scrolling row, where filling the width can't work, so it is unchanged.
- Sales home: the EOD card is below the 900 px desktop golden; its change is phone-only by construction.

### Phase 4 — part 2: severity 2 rows from the screenshots (21 Dec 2026)
- Fixed, each with a `test/mobile/` test that fails without it and the desktop golden locked first:
  - #42 Sales EOD Team Ledger: on phones the header and table scroll down together; the table swipes sideways with a hint.
  - Manage booking: #20 header actions swipe with a hint · #22 package rows put the price under the name and edit / PDF /
    remove in a ⋮ menu · #23 Logistics fields one per row · #50 16 px page sides.
  - #25 Calendar: the artist filter gets its own row (the large-text layout) on phones.
  - #28 #29 artist My Works cards: names up to 2 lines; the status chip moves under the service; POC / capture lines cut
    with "…".
  - #32 Notifications: "Mark all read" / "Clear all" become icons, so "4 unread" fits.
  - #31 Stylist dashboard: the report and add buttons sit under the greeting.
  - #39 #40 Booking Requests: 16 px sides; the floating Bulk Accept shows only once something is ticked; checkboxes get 48 px.
  - #26 Sales Workspace: text-only tabs on phones.
  - #37 Inventory header: actions on their own row. #36 Accounts dashboard header: no breadcrumb; month and "Report" share
    one row.
  - #44 (decided): pages no longer repeat the app bar's title on phones (fleet pages, Fleet Expenses, Cash In / Out, every
    inventory page; the driver's Add Expense tab drops its second app bar).
  - #64 (new; found while doing #44): Fleet Vehicles card tags wrap left of the status (they ran 45 px off a 360 px screen).
- Not bugs, guarded by tests: #24 and #41 (Material already pads those icon buttons to a 48 px tap area on phones); #38 (fixed
  by part 1's HR tiles change, now also tested at 480 and 560 px).
- No change: #43 (2-column content cut-offs follow the content width, not the screen; they look right at 560 and changing them
  could move tablet / desktop layouts).
- #18 #19 were fixed in Phase 2 (671df32); now marked.
- New same-day goldens: Sales EOD ledger (own file), Notifications, Stylist dashboard (greeting changes with the time of day:
  record and compare in the same part of the day). Same-day set: 11, all unchanged after the fixes.
- Full `flutter test` (after #26): 5,121 pass, 11 skipped, only the 4 known failures.

### Phase 4 — part 3: severity 3 row 65 (22 Dec 2026)
- #65 Staff Details (`/staff/:id`, new to the phone set): the 5-Pillar Scorecard, Salary History and Timebox headers put
  their button under the title when both don't fit; long values (e-mail, department, emergency contact) wrap; the amber
  "No Timebox Biometric Profile Linked" notice puts Link Account under its text; 16 px page sides. Test:
  `test/mobile/staff_details_phone_test.dart` (360 and 390 px, normal and 1.3× text, an office employee and an artist:
  10 tests, all fail without the fix). `test/employee_photo_test.dart` no longer tolerates other overflows at 390 px.
- New desktop goldens, the whole page a screen at a time: `staff_details_office` (+ `_1`…`_3`) and `staff_details_artist`
  (+ `_1`, `_2`). Fixed data, so ordinary goldens, not same-day.
- #46 was fixed in part 2 (7f47c81); now marked.

### Phase 4 — part 4: row 27 and severity 1 rows (22 Dec 2026)
- Fixed, each with a `test/mobile/` test that fails without it, desktop locked first:
  - #27 sales leads: one `CustomScrollView`; the lead cards are a `SliverList`, built as they scroll in (header, stats,
    filters and pager unchanged). The two Phase 2 lead-card tests now scroll to the first card.
  - #48 Sales home KPI cards 2 a row on every phone (the 520 px rule stays for wider screens).
  - #52 Clients Call / WhatsApp: default density on phones → 48 px tap area (was 40, drawn 34).
  - #54 Collections search box 44 px on phones (was 38); card `Colors.white` → theme surface (same white).
  - #55 Fleet Assignments phone month bar: arrows 48×48 (bar 50 px with its border).
  - #56 fleet stats: a pill's one-word label shrinks to show whole, pills share one height; KPI tiles' label up to 3
    lines, caption 2, a row's tiles share one height. The "Under Service" edge was #64 — now checked too.
  - #58 Cash In / Out: with no entries, phones show "New entry" in the empty state and no floating button over it; with
    entries the floating button is back and the last entry scrolls above it. #66 (new, found there): its total tiles
    overflowed 7.8 px at 1.3× — now as tall as their text on phones.
- Not bugs, guarded by tests: #47 (the card date: priority + status shrink first, even at 320 px @1.3× or 360 px @2×;
  the call sheet's white became the theme surface, same colour) · #63 (Add Booking's 560 px rule measures the row, which
  is under 560 px on every phone after padding).
- New desktop goldens: Cash In / Out (empty, with entries). Same-day set: 11, all unchanged.

### Phase 4 — part 5: the last severity 1 rows (22 Dec 2026)
- #59 marketing KPI cards: on phones, where only one fitted a row, two a row (icon and sparkline on top, the numbers
  under them, a row's cards one height; an odd last card full width). Overview, Competitors, Portfolio Management,
  Creative Director and every tab using `MktKpiRow`; rows of other widgets (Lead Reports picker) unchanged.
- #62 phone app bar titles: measured on the real bar (menu, workspace switch, bell) at 360 px, 50 of the router's titles
  were cut at normal text and 99 at 1.3×. The title now shrinks to fit (never "…") and 23 titles that would shrink
  below 85 % have a shorter phone version (`phone_titles.dart`). The test reads every title from `app_router.dart`.
- #53 Accounts dialogs: covered by PhoneFrame's 16 px phone margin (40a5188), now checked on the real Collections and
  Finance report dialogs (328 px). Their Artist dropdowns ran past the dialog (up to 133 px at 1.3×): fixed.
- #49 calendar: the Week view's day list is a sliver of the card's scroll view — a 30-work day built 30 cards at once,
  now 1–3. #67 (new): a long service name ran the day card 83 px off screen — the chip is capped on phones.
- #51 My Works: the flagged row is never built (every card has its agenda row); guard test at 320/360 px, 1.3×.
- Test note: dio decodes responses over ~50 KB on a background isolate, which a widget test's clock never finishes —
  big fixtures must stay under it (`calendar_week_lazy_list_test.dart` asserts it).
- Flaky, not ours: `marketing_coordinations_test` "32 mins ago" fails when the run is slow (the time is fixed at file
  load); passes alone.

- Clients filter fold (seen in the Phase 2 after-shots): on phones Status, Event date and Date added fold under one
  "Filters" row (closed at first; "1 on" when filters are set; Clear all filters stays visible). Folded, they free
  290–425 px: on a 360 px phone the first client now starts on the first screen (627 px of 800). Tablets and desktop
  unchanged. #68 (new): the status pill under a client's name ran 23 px over at 320 px, 1.3× — it shrinks to fit on phones.

- Performance pass. Measured on every phone screen in the harness (text laid out past twice the screen height): only
  four screens build far below the screen. Manage Booking (one long form) and the Admin and Accounts dashboards hold a
  fixed set of cards, so they are left as they are. The Clients list grows: a page of up to 100 clients was laid out
  in full as one card. It is now a sliver of the page (built as it scrolls in), same look: screens compared at 360 px
  are identical, and at 1.3× under 25 anti-aliased pixels differ. With #10 (Leads) and #49 (Calendar Week), the
  growing lists phones open are now lazy.
  Images were left as they are: the server already caps what phones load. Portfolio thumbnails are at most 720 px
  wide (`videoThumbs.js`) and profile photos are capped on upload (`profilePhotos.js` `MAX_SIDE`). Decode sizes on all
  74 `Image.network` calls would touch dozens of files for little gain; `FeedTile` is also shared with /artist-gallery.
- Test note: `matchesGoldenFile` inside the harness's `inspect` callback does not fail the test on a mismatch; look
  for a `failures/` folder (or compare outside `inspect`).

- Text-scale pass, part 1 (360 px, 1.3×). The overflow sweep only sees widgets running past their box; text squeezed
  into a narrow column breaks words letter by letter instead, and an ellipsis can cut an amount. New guard
  `test/mobile/text_scale_squeeze_test.dart` reads every phone screen and fails on a word broken inside text narrower
  than 40 % of the screen, or a ₹ amount cut short. It found #69–#73 (Manage Booking's Today's Works card at 28 px,
  the bride record labels, the Bookings stat cards "₹21….", the admin chart headers, the driver's booking number); all
  fixed, phones only.

- Text-scale pass, part 2 (the smallest phones, 22 Dec 2026). At 360 px and 1.3× everything was already clean; at
  320 px and 1.3× many screens broke words and 6 overflowed. Three changes:
  - **PhoneFrame's text cap shrinks with the width below 360 px** (#75): a 320 px phone gets at most 1.16× (still larger
    than normal), so text never takes more of the screen than on the 360 px phone every screen is checked on. 360 px
    and wider: 1.3× as before; tablet and desktop untouched.
  - **Bottom bar labels on one line** (#74, `phone_nav_labels.dart`): "Booking / s", "Competit / ors" at 320 px. The
    bar's text is made only as much smaller as its widest label needs; where the labels fit it is untouched.
  - What was left at 320 px: HR Home tiles (#76: a tile is never shorter than its content), and the Sales home date,
    Bookings filter dropdowns, lead counts and fleet booking numbers (#78: shrink a little instead of overflowing or
    breaking "12 / 84").
  - Still open, recorded as #77 (severity 3, 320 px only): 6 headers and names whose words break but stay readable.
    `text_scale_squeeze_test.dart` now reads every screen at 320 px too and allows only these.

## In progress
- Phase 5 (final check): full screenshot set vs baseline, desktop goldens, overflow test at 360 px and 1.3×, usability
  audit, code review of the branch, final audit and progress docs.

## Things to know
- Full `flutter test`: 4 tests already fail on `main` (unrelated, `lib/` untouched): `test/quote_advance_test.dart` ×2 (advance
  ₹9,000 text) and `test/marketing_socials_test.dart` ×2 (Content Calendar posts, date-dependent). Each phase checks that no
  other test fails.
- Goldens skip Artist Finance (forces its phone layout in tests), admin Dashboard and CEO Home (show today's date).
- Same-day goldens (Clients, driver Home and Works) show the real date, so they can't keep a stored PNG. Before a phone change:
  `flutter test --update-goldens --dart-define=SAME_DAY_GOLDENS=<folder outside the repo> test/goldens/desktop_goldens_test.dart
  --plain-name "same day"`; after it, the same without `--update-goldens`, on the same day. Without the define they are skipped.
- The goldens' real-clock check matches whole dates only (60bd536): "Dec 20" inside a fixed "6 Dec 2025" no longer counts.

## Next
- **Phase 5** final check.

## Decisions (you, 18 Dec 2026: "all your proposals are fine")
1. Portfolio profile shows only her works; a search icon in the top bar opens today's view (search, All, Other Artists,
   filters) unchanged.
2. The 3 numbers: Works · Posts · Rating (`totalWorks`, `totalPosts`, `avgClientScore` with the `clientReviews` count).
3. Edit profile = a sheet with photo + Instagram handle. Share shares `instagram.com/<handle>` (`share_plus`); hidden without a
   handle.
4. The Videos tab shows her own videos only.
5. Tables: cards for Artist Collections and Invoice Balances; sideways scroll with "Swipe for more" for the Sales EOD ledger and
   `DashTable`.
6. Audit rows 44 and 62: the audit's fixes, in Phase 4 (drop the repeated page title on phones; shorter phone app bar titles).

## Open questions
- None.

## Before / after

| Phase | Screen | Before | After | Commit |
|---|---|---|---|---|
| 0 | all | `.ux/baseline/` | — | 9413e00…8a8ba61 |
| 1 | Dashboard → Download Report dialog (360) | 280 px wide, 40 px margins, 9 rows of chips | 328 px wide, 16 px margins, chips 2 a row, shorter | 40a5188 |
| 1 | Dashboard → Finance "Monthly summary" table (360) | right columns cut at "Col…", no sign there is more | right edge fades, "Swipe for more →" under the table | cfdf522 |
| 1 | Help tab (all phone pages) | rests 104 px above the bottom, over ＋/Save; bubble 10 s over the page | rests 176 px above the bottom; bubble 5 s, gone at first touch | 671df32 |
| 1 | Bottom sheets | — (helper only, no screen uses it yet) | — | 38a3bfc |
| 2 | Artist Head home (#1) | title squeezed to one letter a line beside 4 buttons | title full width, buttons wrap under it | 47ac98b |
| 2 | Booking request Accept/Reject (#2) | stretched full height; at 1.3× overflowed 175 px, buttons off screen | fits its content, details scroll, buttons under them | e1fc17b |
| 2 | Sales leads card (#3) | 8 small icons in a row | Call, WhatsApp, Record Outcome at 44 px + ⋯ menu for the rest | 685c084 |
| 2 | Record Outcome dialog (#4) | "Request Lost Approval" cut off (18–39 px) | buttons stack when they don't fit | 4160f49 |
| 2 | Manage booking (#5 #6 #21) | 66 px tiles overflowed 8× at 1.3×; floating Save over SAVE CHANGES; long artist name pushed REMOVE off | fields at their own height, room for Save, names end in "…" | 9bd0758 |
| 2 | Add Booking, keyboard up (#7) | ~110 px bar left ~170 px of form | one short line (balance + main button) | e510681 |
| 2 | Artist My Works (#8) | call/WhatsApp ~29 px, MAP ~20 px tap areas; MAP row overflowed | 44 px tap areas; MAP wraps | 810940d |
| 2 | Calendar (#9 #10, S7) | title overflowed 60 px; toolbar + KPIs kept ~30% of the screen; pull didn't refresh | short title; one scroll; pull refreshes | 19e57c4 |
| 2 | Accounts → Invoices (#11) | tag painted over the client name, amounts cut; summary stats overflowed 131 px | 3-line rows; stats on their own line | aa556cb |
| 2 | Collections, Invoice Balances (#12–#15) | wide tables, pager buttons in the sideways scroll, no side margin | cards + TOTAL card, pager under the count at 44 px, 16 px margin | 92ec637 |
| 2 | Clients (#16) | no side margin; 6 stat cards in 3 rows (~350 px); 7–8 px overflow at 1.3× | 16 px margin; one swiped row of cards; cards grow with text | 54bfd40 |
| 2 | Driver Home, Works (#17, S4) | shell bar above the screen's own 120–160 px header | one header with the menu and bell | 23f514e |
| 3 | Portfolio (360–560) | search bar + 8 pills + stories above the grid; profile in a sheet behind the avatar | Instagram-style profile: name bar, photo + 3 numbers, buttons, Highlights, pinned 4-tab strip; search opens Explore (today's view) | 5864f6f |
| 4 | Staff Details (#65, 390) | six rows ran 31–635 px past the screen: card headers, info rows, the amber notice | buttons under the titles, values wrap, Link Account under the notice text | 0140b92 |
| 4 | Sales leads (#27) | all 20 cards of a page built at once, in one Column | cards built as they scroll in (`SliverList`) | 16a4caf |
| 4 | Cash In / Out, no entries (#58, 360×800) | "No entries for this period." 10 px under the floating New entry | the empty state carries New entry; nothing floats over it | fb7708c |
| 4 | Competitors / Portfolio KPI cards (#59, 360) | 4–6 cards one a row, a screen before any content | two a row, the same cards | 393af31 |
| 4 | App bar titles (#62, 360) | "Portfolio Managem…", "Marketing Intelligen…" (50 titles cut) | whole: "Portfolio", "Marketing Intel" | f8312c6 |
| 4 | Calendar Week, busy day (#49, #67) | every work's card built at once; a long service ran 83 px off screen | built as they scroll in; chip capped | 70aecd8 |
| 4 | Clients list (filter fold, #68, 360) | status, event date and date added chips fill the first screen | one "Filters" row; first client on screen | 6b3ff82 |
| 4 | Clients list, 60-client page (perf) | all 60 cards built on load | only the cards on screen | 55ad7c5 |
| 4 | Bookings stat cards, Manage Booking works (1.3×, #69–#73) | "₹21….", "Forecas / t Sa…", place text 28 px wide | amounts whole, words whole | d5815df |
| 4 | Bottom bar and screens on a 320 px phone (#74–#78) | "Booking / s", words broken, 6 overflows, "12 / 84" | labels on one line, text capped by width, no overflow | d367992, 5f64f2d, d7f1b92 |

Phase 1 shots: `.ux/p1_before/`, `.ux/p1_after/`, side by side in `.ux/p1_compare.png`.
