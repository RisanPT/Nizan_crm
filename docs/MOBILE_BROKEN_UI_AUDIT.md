# Broken mobile UI — audit (Phase 0)

> Brief: `docs/MOBILE_FIXES_PORTFOLIO_BRIEF.md` (Part A). Measured 18 Dec 2026 on branch `feat/mobile-fixes-portfolio`,
> before any app code change. Status column: **open** until fixed (then the commit).

## How this was found

- **Screenshots**: `tool/shots.sh baseline all` against the local test backend (`tool/shots_backend.sh`, made-up data, one
  test user per role): 13 roles, 3–8 routes each, at 360×800, 390×844, 430×932, 560×900, 1024×768 and 1440×900; phone sizes
  also scrolled to the end (`…__bottom.png`). 522 sets in `.ux/baseline/<role>/` (open `.ux/baseline/index.html`); contact
  sheets in `.ux/baseline/_sheets/`. No page errors, semantics on everywhere.
  Release web builds draw no overflow stripes, so overflows show only as overlapping or cut text in the shots; the widget
  test below catches them directly.
- **Code sweep** (read-only agent) of the busiest phone screens, the shell, sheets, dialogs, theme and pull-to-refresh.
- **Overflow test** at 360×800 and 360×800 with text scale 1.3: see "Overflow test results" below.

Evidence: **✔** = seen in a baseline screenshot · **code** = found in the code, not yet seen on screen (confirmed or
dropped when its screen is fixed).

Severity: 4 blocks the task · 3 hard to use · 2 looks broken · 1 cosmetic. Use: **A** daily · **B** weekly · **C** rare.
Sorted by severity, then use.

Keys for files: AC = `lib/features/accounts/presentation/screens/accounts_collections_screen.dart` · AB =
`lib/features/bookings/presentation/screens/add_booking_screen.dart` · AF = `lib/presentation/screens/artist_finance_screen.dart` ·
AW = `lib/presentation/screens/artist_works_screen.dart` · BR = `lib/features/bookings/presentation/screens/booking_requests_screen.dart` ·
CAD = `lib/features/accounts/presentation/screens/combined_accounts_dashboard_screen.dart` · CAL =
`lib/features/bookings/presentation/screens/calendar_screen.dart` · CLI = `lib/presentation/screens/clients_directory_screen.dart` ·
DASH = `lib/presentation/screens/dashboard_screen.dart` · DD = `lib/features/fleet/presentation/screens/driver/driver_dashboard.dart` ·
DW = `lib/features/fleet/presentation/screens/driver/driver_works_screen.dart` · EOD =
`lib/features/sales/presentation/widgets/sales_eod_dialog.dart` · FA = `lib/features/fleet/presentation/screens/fleet_assignments_screen.dart` ·
HELP = `lib/features/help/presentation/help_assistant.dart` · HR = `lib/features/hr/home/presentation/screens/hr_home_screen.dart` ·
INV = `lib/features/inventory/presentation/screens/inventory_stock_screen.dart` · INVW =
`lib/features/inventory/presentation/widgets/inventory_widgets.dart` · LEADS =
`lib/features/sales/presentation/screens/sales_leads_screen.dart` · MB =
`lib/features/bookings/presentation/screens/manage_booking_screen.dart` · ML = `lib/presentation/common_widgets/main_layout.dart` ·
NOTIF = `lib/features/notifications/presentation/screens/notifications_screen.dart` · PTR = `lib/core/widgets/app_pull_to_refresh.dart` ·
SHOME = `lib/features/sales/presentation/screens/sales_person_dashboard_screen.dart` · SWS =
`lib/features/sales/presentation/screens/sales_workspace_screen.dart` · AHD = `lib/presentation/screens/artist_head_dashboard_screen.dart` ·
INVC = `lib/features/accounts/presentation/screens/accounts_invoices_screen.dart`. Screenshots: `.ux/baseline/<role>/<file>`.

## Problems

| # | Sev | Use | Role · screen | File:line | 5.1 item | Evidence · screenshot | Smallest fix | Status |
|---|---|---|---|---|---|---|---|---|
| 1 | 4 | A | artistHead · home `/artist-head` | AHD:157-215 | Layout: text cut / squeezed | ✔ The header Row gives the title column ~10 px next to Calendar + Artists + 2 icon buttons: "Artist Head Dashboard" and the welcome line wrap one letter per line at 360 and 430. `artistHead/artist-head__360x800.png`, `__430x932.png` | On phones put the buttons in a `Wrap` row under the title | fixed 47ac98b |
| 2 | 4 | A | crm, admin, sales · booking request approve dialog | BR:652-784, 1032-1060 | Dialog content can't scroll | code: Card + Column with 8 fixed-110-px label rows and a `Spacer()` above Accept/Reject; nothing scrolls, so wrapped values or 1.3× text push the buttons off | `SingleChildScrollView` for the body, drop the `Spacer`, keep the buttons below it | fixed e1fc17b |
| 3 | 3 | A | sales · leads list | LEADS:2906-2998 | Tap targets < 44; buttons in a Row | ✔ each lead card has up to 8 icon actions of 32×32 with no padding; Edit sits beside Delete. `sales/sales_leads__360x800__bottom.png` | 2–3 main actions at 44 px; the rest (Delete last) in a ⋯ menu, same icons and colours | fixed 685c084 |
| 4 | 3 | A | sales · record-outcome dialog | LEADS:3541, 3790-3812 | Buttons in a Row don't fit | code: Cancel + "Request Lost Approval" need ~290 px in a ~232 px dialog body, so the main button is clipped | `OverflowBar` (stacks when short of room) | fixed 4160f49 |
| 5 | 3 | A | admin, crm, manager · manage booking | MB:2373-2390 | FAB covers content | ✔ a floating "Save changes" sits over the form and, at the end, over the form's own SAVE CHANGES button. `admin/booking_manage_<id>__360x800__bottom.png` | Bottom padding under the form equal to the button height (keep both buttons) | fixed 9bd0758 |
| 6 | 3 | A | admin, crm, manager · manage booking | MB:1626-1635 | Fixed heights | code: 1-column `GridView` with `childAspectRatio: 5` → ~66 px tiles holding a label + 48 px dropdown; an error line or 1.3× text overflows · **test:** at 1.3× the field labels (MB:4052 ×7, 4631) overflow 12 px at the bottom | `mainAxisExtent` sized to content on phones (or a Column) | fixed 9bd0758 |
| 7 | 3 | A | admin, crm, sales · add booking | AB:1189-1322 | Keyboard covers fields | ✔ fixed summary bar (Total · Advance · Balance + Next) ~110 px above the nav; with the keyboard up ~170 px of form is visible. `admin/booking_add__360x800.png` | On phones one line (Balance + Next) while the keyboard is up | fixed e510681 |
| 8 | 3 | A | artist · My Works | AW:1336-1393, 1413-1453 | Tap targets < 44 | ✔ call / WhatsApp circles ~29 px, MAP chip ~20 px tall. `artist/works__360x800.png` | 44 px hit areas (padding), same look | fixed 810940d |
| 9 | 3 | A | all roles with Calendar · calendar week/day view | CAL:1552-1639 | Text cut | code: title gets ~100 px between prev / next / PDF / Today; "September 28 – October 4, 2026" overflows into the buttons · **test:** the phone toolbar title Row (CAL:1564) overflows 60 px at 360, 115 px at 1.3× | `Flexible` + ellipsis, short date format on phones | fixed 19e57c4 |
| 10 | 3 | A | all with Calendar · calendar | CAL:1422-1545 (Column → `Expanded(Card(Column(toolbar…)))`), 1415 | Header takes half the screen; FAB covers content | ✔ toolbar, view switch, "at a glance" KPIs and the colour key are fixed; only the month grid scrolls, in ~30 % of a 360×800 screen (scrolling the page does nothing: `admin/calendar__360x800__bottom.png` = the top shot); the ＋ FAB covers the Saturday column. `admin/calendar__360x800.png` · **test:** at 1.3× also the filter chip Row (CAL:2673, 29 px) and the colour key (`calendar_extras.dart:506`, 25–33 px ×3) | On phones put the toolbar, KPIs and key inside one scroll view with the grid (slivers, with #49); bottom padding for the FAB | fixed 19e57c4 |
| 11 | 3 | B | accounts · Invoices | INVC:1032-1090 | Text overlaps / cut | ✔ the "INVOICE PENDING" tag can't shrink, so in a ~70 px column it paints over the client name and hides the booking number; amounts and "Bal:" cut. `accounts/accounts_invoices__360x800.png` | On phones show the row in two lines (number + tag / client · amount) using the same widgets | fixed aa556cb |
| 12 | 3 | B | accounts · Artist Collections table | AC:1049-1063, 1121-1130 | Table off screen | ✔/code: `DataTable` min width 680 in a horizontal scroll; row actions (verify / reject / edit / delete) are the last, off-screen column; tapping a row only selects it | **Needs your choice** (table list below) | fixed 92ec637 |
| 13 | 3 | B | accounts · Invoice Balances table | AC:2526-2538, 2712-2741 | Table off screen | code: ~1225 px custom table, actions far right | **Needs your choice** | fixed 92ec637 |
| 14 | 3 | B | accounts · Artist Collections pager | AC:1370-1434 | Content off screen | code: Previous / Next inside the horizontal scroll, so off-screen on phones | Move the footer out of the scroll (the shared `PaginatedFooter` has a phone layout) | fixed 92ec637 |
| 15 | 3 | B | accounts · Artist Collections | AC:180-397 | Header takes half the screen; no side padding | ✔ breadcrumb + 24 px title + subtitle + Reports/Download + icon tab bar ≈ 260 px; title and cards touch the screen edge. `accounts/accounts_artist-collections__360x800.png` | On phones drop the breadcrumb line, pad 16 | fixed 92ec637 |
| 16 | 3 | B | admin, manager, crm · Clients | CLI:253-266, 871 | Header takes half the screen; no side padding | ✔ title, 6 stat cards, search, sort and filter chips ≈ 700 px before the first client; "Clients" title at x = 0. `admin/clients__360x800.png` · **test:** at 1.3× the 6 stat cards (CLI:908) overflow 7–8 px at the bottom | On phones 2 stat cards in one row, pad 16 | fixed 54bfd40 |
| 17 | 2 | A | driver · Jobs, Works | DD:97-166, DW:68-136, ML:27 | Double header | ✔ shell AppBar "Driver Dashboard"/"Driver Works" + the screen's own 120–160 px gradient header. `driver/driver_jobs__360x800.png`, `driver/driver_works__360x800.png` | Add `/driver/jobs`, `/driver/works` to `_mobileOwnAppBarRoutes` (as `/sales/home` already is) — check the screen's own header has the menu and bell | fixed 23f514e |
| 18 | 2 | A | every role · first screen after opening the app | HELP:36-101 | Overlay covers content | ✔ the "Need help? Ask Team N" nudge sits over content for 10 s once per app run — over the driver's **Start Trip**, KPI cards, "More channels". `driver/driver_works__360x800.png`, `sales/sales_home__360x800.png` | On phones place it beside the tab with no overlap of the content's buttons (e.g. above the bottom bar's top edge, left of the tab) or shorten to 5 s | fixed 671df32 |
| 19 | 2 | A | every role · every screen | HELP:49-56, 109-125 | Overlay covers content | ✔ the 32 px help tab sits on the right edge over cards' right side and next to FABs (calendar ＋, manage booking Save). Draggable, so the user can move it | Default position higher on phones, clear of FABs | fixed 671df32 |
| 20 | 2 | A | admin, crm, manager · manage booking | MB:5536-5565 | Buttons in a Row don't fit | ✔ header actions (Print, WhatsApp, Mail, Review, Consent, Photos, Delete) in a sideways row; at 430 px "WhatsApp" is cut with no hint. `admin/booking_manage_<id>__430x932.png` | 2 visible + ⋯ menu | fixed 4cdc0f4 |
| 21 | 2 | A | admin, crm, manager · manage booking | MB:3633-3700 | Text cut | code: artist name `Text` without flex in a spaceBetween Row with REMOVE · **test:** 14 px at 360, 71 and 92 px at 1.3× | `Expanded` + ellipsis | fixed 9bd0758 |
| 22 | 2 | A | admin, crm, manager · manage booking | MB:3166-3260 | Text cut; tap targets | code: package row leaves ~55 px for the service name; 3 compact icons | Icons in a menu on phones; price on a second line | fixed bb02636 |
| 23 | 2 | A | admin, crm, manager · manage booking | MB:2602-2612 | Ad-hoc breakpoint | code: logistics grid goes 1-column only below 400 px, so 412–599 px gets 2 cramped columns | `ResponsiveBuilder.isMobile` | fixed 09e9b1d |
| 24 | 2 | A | admin, crm, manager · manage booking | MB:6073-6077 | Tap target < 44 | code: look-card remove = 16 px icon, zero padding | Default constraints | not a bug: Material pads the ✕ to a 48 px tap area on phones (test 09e9b1d) |
| 25 | 2 | A | all with Calendar · calendar | CAL:1641-1697 | Buttons in a Row don't fit | code: staff filter squeezed to ~80 px next to geo + Day/Week/Month | Segmented button on its own row on phones | fixed 20b662c |
| 26 | 2 | A | sales · Sales Workspace | SWS:95-120 | Header too tall; tabs clipped | ✔ icon + text tab bar (~72 px) under the shell AppBar; "Invoice" cut at the edge. `sales/sales_leads__360x800.png` | Text-only tabs on phones | fixed ec9d393 |
| 27 | 2 | A | sales · leads list | LEADS:435, 524, 2523-2531 | Long list not lazy; header takes the screen | ✔ add-lead card + 8 stat cards + filters before the first lead (~900 px); all leads in one Column. `sales/sales_leads__360x800.png` | `CustomScrollView` + `SliverList`; stats unchanged | fixed 16a4caf |
| 28 | 2 | A | artist · My Works | AW:1195-1244 | Text cut | code: "POC: …" / "CAPTURE: …" chips: `Text` without `Flexible` in a ~150 px column | `Flexible` + ellipsis | fixed c853031 |
| 29 | 2 | A | artist · My Works | AW work card | Text cut | ✔ bride's name cut to ~12 letters ("Sreenanda Pr…") by the time box + status chip. `artist/works__360x800.png` | Name on its own line above service / status on phones | fixed c853031 |
| 30 | 2 | A | admin · Dashboard | DASH:724-731, 818-831 | Text cut | code: month dropdown ~145 px next to "Download Report"; item Row without `Flexible` · **test:** month dropdown item Row (DASH:725) 22 px at 360, 81 px at 1.3× | `Flexible` on the label; icon-only download on phones | fixed f331fc8 |
| 31 | 2 | A | stylist · Dashboard | consultation dashboard header | Text cut | ✔ "Good aftern…", "Whole t…" next to download + Schedule. `stylist/consultations_dashboard__360x800.png` | Buttons on a second row on phones | fixed 649f278 |
| 32 | 2 | A | every role · Notifications | NOTIF:253-286 | Text cut | ✔ "1 unr…" between Mark all read and Clear all. `artist/notifications__360x800.png` | Icon buttons with tooltips on phones | fixed 6cf8f1c |
| 33 | 2 | A | sales · Sales home | SHOME:827 | Text cut | **test:** "End of Day (EOD) Report" title Row overflows 62 px at 360, 130 px at 1.3× | `Expanded` + ellipsis on the title; button below on phones | fixed 6c9503f |
| 34 | 2 | A | sales · Bookings list (`lib/features/sales/presentation/screens/sales_invoices_screen.dart`) | :1066, :1249; `lib/features/bookings/utils/package_filter.dart:94` | Filter row doesn't fit | **test:** financial-year dropdown Row 106 px at 360 (195 at 1.3×), district dropdown 17 px (90), package dropdown 34 px | Filters wrap to a second row on phones; dropdown labels `Flexible` + ellipsis | fixed a444201 |
| 35 | 2 | A | driver · Works | DW:427 | Text cut | **test:** POC contact Row overflows 18 px at 360, 84 px at 1.3× (×2) | `Flexible` + ellipsis on the name | fixed 9f7e0a3 |
| 36 | 2 | B | accounts, admin · Accounts dashboard | CAD:180-260 | Header takes half the screen | ✔ breadcrumb, title, subtitle, month, download, 4 period chips, tabs: first figure at ~45 % of the screen. `accounts/accounts_dashboard__360x800.png` | Drop breadcrumb line; month + download in one row | fixed 085b4bf |
| 37 | 2 | B | inventoryManager · Dashboard, Stock List, Kits | INVW:114-160, INV:665-698 | Text cut / squeezed | ✔ title squeezed by 3 icon buttons + Add: "Stock / List" one word per line, subtitle in 4 lines. `inventoryManager/inventory_stock__360x800.png` | Actions on a second row on phones | fixed 01ff281 |
| 38 | 2 | B | manager · HR home | HR:176-189 | Ad-hoc breakpoint; fixed heights | code: 3 columns from 460 px, aspect 1.25 → ~113 px tiles with Spacer + 2-line title; overflows at 480–599 px with 1.3× text · **test:** tile Column (HR:149) 16 px at the bottom at 1.3× | 2 columns below 600; `mainAxisExtent` | fixed f1600c7 (phone cells grow with the text size; 480 and 560 px at 1.3× now tested) |
| 39 | 2 | B | crm, admin · booking requests | BR:275-487 | Header takes half the screen; no side padding | ✔ description + New Booking + always-shown "Bulk Accept (0)" ≈ 40 % of the screen. `sales/booking_requests__360x800.png` | Bulk Accept only when something is ticked; pad 16 | fixed 02336b8 |
| 40 | 2 | B | crm, admin · booking requests | BR:902-907 | Tap target < 44 | code: card checkbox compact + shrinkWrap (~24–32 px) | Default tap target | fixed 02336b8 |
| 41 | 2 | B | artist, accounts · Artist Finance | AF:2484-2807, 4080, 4241 | Tap targets < 44 | code: verify / reject 36 px; close and clear-date 16–20 px | 44–48 px | not a bug: Material pads every IconButton to 48 px on phones (test 984c49f) |
| 42 | 2 | B | sales · EOD dialog (from Sales home) | EOD:1602-1620 | Table off screen | code: team ledger `DataTable` in a sideways scroll in a dialog | **Needs your choice** | fixed 4a488d4 |
| 43 | 2 | B | accounts, admin · dashboards | CAD:493, 919; AC:727, 736, 2842 | Ad-hoc breakpoints | code: `w >= 520`, `>= 560`, `> 550` inside the phone range | `isMobile` | no change: content-width cut-offs (not screen size); 2 columns look right at 560, and changing them could move tablet / desktop layouts |
| 44 | 2 | B | fleetManager · Assignments, Vehicles, Drivers, Expenses; accounts · Cash In/Out; driver · Add Expense; inventory · all | screen headers | Double title | ✔ page repeats the AppBar title ("Fleet Assignments" / "Assignments", "Add Expense" twice). Fleet Expenses title wraps to 2 lines. `fleetManager/fleet_assignments__360x800.png` | Leave (cosmetic) or drop the page title on phones — list for your call | fixed fcc03e4 (decided: drop the page title on phones) |
| 45 | 2 | B | every role · Profile | `lib/presentation/screens/profile_screen.dart:255` | Text cut | **test:** role + specialty badge Row 33 px at 360, 118 px at 1.3× (long specialty) | `Wrap` for the badges | fixed 2113231 |
| 46 | 1 | A | admin · Dashboard | DASH:63-110, 228-229, 1880 | Tap target; padding | ✔ tabs clipped ("Fina…"), hit area only the label; 24 px padding and 320 px map on phones | `TabBar(isScrollable)`; 16 padding; map ~240 | fixed 7f47c81 |
| 47 | 1 | A | sales · leads | LEADS:2652, 3260 | Text cut; hard-coded colour | code: card date `Text` not flexible; call sheet `Colors.white` | `Flexible`; theme surface | not a bug, test a2e72bb (call sheet colour a2e72bb) |
| 48 | 1 | A | sales · home | SHOME:461 | Ad-hoc breakpoint | code: KPI grid 3 columns at 520–599 | `isMobile` | fixed dba35ca |
| 49 | 1 | A | all with Calendar · calendar | CAL:2017-2019, 2274-2280, 1347-1355 | shrinkWrap lists in a scroll view | code: month grid and day list built in full inside a `SingleChildScrollView` | Slivers (with #10) | fixed 70aecd8 (Week day list a sliver; month grid ≤ 42 cells and Day chips kept) |
| 50 | 1 | A | admin, crm, manager · manage booking | MB:1412 | Side padding | ✔ body touches the edges | Pad 16 | fixed 018372c |
| 51 | 1 | A | artist · My Works | AW:1502-1521, 3041-3077, 4047, 4101 | Text cut at 1.3× | code: date/time rows with Spacers and `Text.rich` without flex | `Flexible` | not reached, test ddc4a9c (the row is only built without an agenda row; My Works always has one) |
| 52 | 1 | A | admin, manager · Clients | CLI:1285-1293 | Tap target | code: compact contact IconButtons (~40 px) | Default density | fixed bfdbe2f |
| 53 | 1 | B | accounts · Collections dialogs | AC:1854, 2030, 2085-2090, 2400, 4121; AF:2883-2894; INV:241-248 | Dialog too wide | code: `SizedBox(width: 380–460)` dialogs clamp to 280 px (scrollable, just cramped) | Dialog inset 16 on phones (shared fix S4) | fixed 40a5188 (PhoneFrame 16 px) + f52494f (artist dropdowns ran past the dialog) |
| 54 | 1 | B | accounts · Collections | AC:870, 780, 2717 | Tap target; hard-coded colour | code: 38 px search box; `Colors.white` cards | 44 px; theme surface | fixed f863b21 |
| 55 | 1 | B | fleetManager · Assignments | FA:407-470, 768-778 | Tap target; ad-hoc breakpoint | code: month arrows 40×40 zero padding; grid `> 520 ? 2 : 1` | 48 px; `isMobile` | fixed e9ab744 (arrows; the 520 grid is tablet/desktop only — no change) |
| 56 | 1 | B | fleetManager · Vehicles, Drivers, Expenses | fleet screens | Text cut | ✔ "Under Service" chip touches the card edge; "Outsour…", "Pending ap…", "Highest-sp…" | Let the stat labels wrap to 2 lines | fixed 9b07ffd |
| 57 | 1 | B | inventoryManager · Stock | INV:70, 481 | Fixed heights; ad-hoc breakpoint | code: cards `mainAxisExtent: 262` (overflow at 1.3×); columns `<520 → 1` · **test:** product card Column (INV:1339) 18 px at the bottom at 1.3× (×6) | `isMobile`; extent from content | fixed 7b24f01 |
| 58 | 1 | B | accounts · Cash In/Out | cash in/out screen | FAB covers content | ✔ "New entry" covers the empty-state text. `accounts/accounts_transactions__360x800.png` | Bottom padding for the FAB | fixed fb7708c |
| 59 | 1 | B | marketingAdmin · Overview, Competitors, Portfolio Management | marketing screens | Header takes the screen | ✔ 5–6 KPI cards one per row before content | 2 per row on phones (same cards) | fixed 393af31 |
| 60 | 1 | B | accounts, admin · Accounts dashboard | CAD:677 | Fixed heights | **test:** KPI card Column 4 px at the bottom at 1.3× (×3) | Height from content on phones | fixed aad1368 |
| 61 | 1 | B | marketingAdmin · Marketing dashboard | `lib/features/marketing/presentation/screens/marketing_dashboard_screen.dart:297` | Fixed heights | **test:** quick-link card Column 4 px at the bottom at 1.3× (×16) | Height from content on phones | fixed 36f131e |
| 62 | 1 | C | marketingAdmin · several | AppBar titles | Text cut | ✔ "Marketing Intelligen…", "Weekly Growth Sco…", "Portfolio Managem…" | Shorter phone titles (copy) — your call | fixed f8312c6 (shrink to fit + 23 shorter phone titles) |
| 63 | 1 | C | admin, crm · add booking | AB:1583 | Ad-hoc breakpoint | code: rows stack below 560, 2 columns at 560–599 (fine) | `isMobile` | not a bug, test d6e91ce |
| 64 | 3 | A | fleetManager · Fleet Vehicles | `fleet_vehicles_screen.dart`:557-575 | Text cut / overflow | test: a vehicle card's tag row (RENTED / fuel / category / efficiency, then the status) runs 45 px past a 360 px screen; found 21 Dec 2026 while fixing #44 (the page wasn't in the phone set) | Tags wrap left of the status | fixed d2197f5 |
| 65 | 3 | A | admin / HR · Staff Details (`/staff/:id`) | `staff_details_screen.dart`:263, 917, 1053, 1109 | Text cut / overflow | test: at 390 px six rows run past the screen (31–635 px): the 5-Pillar Scorecard header, the salary-history header, the info rows and the amber notice; found 21 Dec 2026 while adding the big employee photo (the page wasn't in the phone set; the photo itself never overflows — `test/employee_photo_test.dart`) | Wrap / Expanded on phones only | fixed 0140b92 |
| 66 | 2 | A | accounts · Cash In / Out (`/accounts/transactions`) | `cash_transactions_screen.dart` `_Tile` | Fixed heights | test: the four total tiles (fixed grid height) overflow 7.8 px at the bottom at 1.3× text; found 22 Dec 2026 while fixing #58 (the page wasn't in the phone set) | Height from content on phones | fixed fb7708c |
| 67 | 2 | A | all with Calendar · Week view (phone) | `calendar_screen.dart` `_mobileDay` service chip | Content off screen | test: a work with a long service name ran the day card 83 px past a 360 px screen (the chip had no width limit); found 22 Dec 2026 while fixing #49 | Cap the chip on phones | fixed 70aecd8 |
| 68 | 2 | A | all with Clients · list (phone) | `clients_directory_screen.dart` `_ClientCard` status pill | Overflow at large text | test: at 320 px and 1.3× the status pill under a client's name ran 4.9–23 px over (Call, WhatsApp and the menu take 144 px of the row); found 22 Dec 2026 with the filter fold | Shrink to fit on phones (never cut) | fixed 6b3ff82 |
| 69 | 1 | A | all with Manage Booking · Today's Works (phone) | `manage_booking_screen.dart` today's works card | Text squeezed unreadable at large text | test: at 360 px, 1.3× the one row (time box, details, status pill, chevron) left the details 28–46 px — the client, package and place broke letter by letter; found 22 Dec 2026 (text-scale pass) | Phones: time and status on a top line, details full width | fixed d5815df |
| 70 | 2 | A | all with Manage Booking · bride record (phone) | `bride_record_card.dart` label column | Word broken at large text | test: the 72 px label column broke "Ornaments" / "Instagram" in two at 1.3× | Phones: the column grows with the text size | fixed d5815df |
| 71 | 1 | A | sales, accounts · Bookings (Sales & Invoices) stat cards (phone) | `sales_components.dart` `_StatCardWithIcon` | Amount cut, title broken at large text | test: at 360 px, 1.3× the amount showed "₹21…." and the title "Forecas / t Sa…" (icon beside it left 56 px) | Phones: icon above the title; amount shrinks to fit, never cut | fixed d5815df |
| 72 | 2 | A | admin · Dashboard (Lead growth, Enquiries by location) (phone) | `dashboard_screen.dart` card headers | Title squeezed at large text | test: the Monthly/Weekly/Daily switch (and the Live mark) beside the titles left them 62–95 px: "Lead grow / th" | Phones: the control goes under the titles | fixed d5815df |
| 73 | 3 | A | driver · My Works (phone) | `driver_works_screen.dart` card header | Booking number split | test: "#TNM-2026-12-10 / 40" at 1.3× beside the status chip | Phones: one line, scaled down a little if it must be | fixed d5815df |
| 74 | 2 | A | admin, manager, CRM, sales, artist head, marketing · bottom bar (phone 320 px) | `main_layout.dart` NavigationBar | Tab label broken in two | test: on a 320 px phone at 1.3× text "Booking / s" and "Competit / ors" (each tab gets 64 px); every role fits at 360 px | The bar's text only as much smaller as its widest label needs (`phone_nav_labels.dart`) | fixed d367992 |
| 75 | 2 | A | all · every screen on phones narrower than 360 px | `phone_frame.dart` text size cap | Words broken letter by letter at large text | test: on a 320 px phone at 1.3× text, 13 screens broke words in narrow columns (Sales & Invoices, client names, numbers, "Income vs Expense Trend") and 6 overflowed; the screens are checked at 360 px, 1.3× | Below 360 px the cap shrinks with the width (320 px: 1.16×, still larger than normal), so text never takes more of the screen than at 360 px | fixed 5f64f2d |
| 76 | 3 | A | HR · HR Home tiles (phone 320 px) | `hr_home_screen.dart` tile grid | Tile text 6 px over the bottom | test: on a 320 px phone at its largest text "Orientation & Training" wraps to two lines | Phones: a tile is never shorter than its content (same size as before wherever it fit) | fixed 5f64f2d |
| 77 | 3 | A | sales, accounts, driver · a few headers and names (phone 320 px) | Sales home quick action, Bookings header, Manage Booking date line, Accounts chart header, driver client name | Word breaks mid-word on the smallest phones | test: at 320 px (text 1.16×) "Quote & Invoice", "Sales & Invoices", "Muhurtham", "Income vs Expense Trend" and long client names break inside a word; all fine at 360 px, 1.3× | Readable; left as is. The guard allows only these, anything new fails | open (320 px only) |
| 78 | 2 | A | sales, fleet · Sales home hero, Bookings filters, Leads stat cards, Fleet assignments (phone 320 px) | `sales_person_dashboard_screen.dart`, `sales_invoices_screen.dart`, `sales_leads_screen.dart`, `fleet_assignments_screen.dart` | Overflow / number broken | test: at 320 px (text 1.16×) the hero date ran 6 px past the buttons, the Event/Booking Date dropdown 1.2 px, lead counts broke "12 / 84", booking numbers "#TNM-2026-12-10 / 44" | Phones: these lines shrink a little when they don't fit; elsewhere as before | fixed (this commit) |

## Shared fixes (one change, many screens) — Phase 1

| # | Where | What | Fixes | Desktop |
|---|---|---|---|---|
| S1 | `lib/core/theme/app_theme.dart:44-170` | Phone-only theme extras: `dialogTheme.insetPadding` 16 (dialogs 328 px wide instead of 280 on a 360 phone); minimum 44 px tap size for `IconButton` / `TextButton` / `Checkbox` (`materialTapTargetSize: padded`) so `VisualDensity.compact` stops shrinking hit areas | #24, #40, #41, #52, #53, #54, #55 and the ~417 compact uses | applied only when width < 600 → identical |
| S2 | new `showAppSheet` helper next to the existing sheet helpers | `useRootNavigator: true`, `isScrollControlled: true`, `useSafeArea: true`, keyboard padding, drag handle. Today 121 of 122 `showModalBottomSheet` calls open inside the shell body: the barrier doesn't cover the AppBar / nav bar and the keyboard inset is 0 there. Move phone sheets to it screen by screen | keyboard over sheet fields (5.1), sheet height | sheets are phone-only UI; desktop dialogs untouched |
| S3 | `lib/main.dart:124` (MaterialApp builder) | Clamp the system text scale to 1.0–1.3 on phones so very large settings can't break fixed tiles; then fix what still overflows at 1.3 (overflow test) | all fixed-height tiles at large text | desktop scale unaffected (clamp only < 600 px) |
| S4 | ML:27 `_mobileOwnAppBarRoutes` | Add `/driver/jobs`, `/driver/works` (screens with their own headers) | #17 | phone-only set |
| S5 | ML:336 phone body | A shared 16 px phone page padding that screens opt into (not forced: some already pad themselves) | #15, #16, #39, #50 | phone-only |
| S6 | HELP:36-125 | Phone default position of the help tab clear of FABs; nudge never over the content's primary button | #18, #19 | phone-only |
| S7 | PTR:210 | Pull-to-refresh refuses a list whose viewport is under 40 % of the shell — lower it on phones | screens with tall headers (#15, #39) | phone-only |
| S8 | `lib/core/utils/responsive_builder.dart` | One `context.isPhone` extension (brief rule 1) and use it instead of ad-hoc 400/420/460/520/550/560 checks | #23, #38, #43, #48, #55, #57, #63 | ≥ 600 unchanged by definition |
| S9 | wide tables | One phone fallback ("table on desktop, card list on phones") for the tables you choose below | #12, #13, #42 | desktop keeps the table |

## Tables reachable on a phone — please choose per table

For each: **cards** (2–3 key fields per row, tap for all + actions, existing styles) or **scroll** (keep the sideways scroll,
add a visible "swipe for more →" hint and pin the actions).

| Table | Where | Proposal |
|---|---|---|
| Artist Collections | AC:1049 | cards (the actions are off-screen today) |
| Invoice Balances | AC:2712 | cards |
| Sales EOD team ledger | EOD:1620 | scroll with a hint (it is a numbers grid read across) |
| Dashboard `DashTable` (CRM, CEO, marketing dashboards) | `lib/features/dashboard/presentation/widgets/dashboard_widgets.dart:868-883` | scroll with a hint |

The other ~19 `DataTable`s in `lib/` are on desktop-only or admin screens; I'll list any I meet on a phone route.

## Overflow test results

`flutter test test/layout_overflow_test.dart` pumps 24 main phone screens in a phone shell with long fake data (no network),
scrolled to the end, at 360×800 and at 360×800 with text scale 1.3 (Roboto stands in for Inter, which is a little narrower,
so real phones can overflow slightly more). **35 pass, 19 skipped as known overflows** (`_knownPhoneOverflows` in the test,
with file:line); `--dart-define=LAYOUT_RUN_KNOWN=true` runs those 19 and they fail, so the list is exact. When a fix lands,
its entry is deleted in the same commit.

| Screen | 360×800 | 1.3× | Audit row |
|---|---|---|---|
| Sales home | ✖ | ✖ | #33 |
| Bookings list (sales) | ✖ | ✖ | #34 |
| Manage booking | ✖ | ✖ | #21, #6 |
| Calendar | ✖ | ✖ | #9, #10 |
| Admin dashboard | ✖ | ✖ | #30 |
| Driver works | ✖ | ✖ | #35 |
| Profile | ✖ | ✖ | #45 |
| Clients list | ✔ | ✖ | #16 |
| Accounts dashboard | ✔ | ✖ | #60 |
| HR home | ✔ | ✖ | #38 |
| Inventory stock | ✔ | ✖ | #57 |
| Marketing dashboard | ✔ | ✖ | #61 |
| Sales leads, booking requests, add booking, artist works, artist finance, artist portfolio, accounts collections, driver jobs, fleet assignments, CEO home, stylist dashboard, notifications | ✔ | ✔ | — (problems there are tap targets, fixed bars, headers: see rows above) |

Not covered by the test: other tabs and opened dialogs/sheets of these screens (each fix adds its own case), and the real
`MainLayout` (the test uses a copy of the phone shell; Phase 1 shell changes get a case of their own).

## Corrected counts (lib/, comments stripped, 18 Dec 2026)

| Pattern | Brief §2 | Measured |
|---|---|---|
| Dart files | 1,197 | 1,197 |
| `width: [3-9][0-9][0-9]` | 242 | 242 (159 files); any width/height/min/max ≥ 300: 563 |
| `SingleChildScrollView(` | 430 | 430 |
| `shrinkWrap: true` | 90 | 90 |
| `NeverScrollableScrollPhysics` | 49 | 49 |
| non-builder `ListView(` | 520 | 514 (102 builder / separated) |
| `Row(` | 5,246 | 4,020 (comments stripped) |
| `Expanded(` + `Flexible(` | 3,764 | 3,748 |
| `showDialog` | 593 | 593 |
| `isScrollControlled` | 99 | 99 of 122 `showModalBottomSheet` |
| `viewInsets` | 51 | 51 |
| `DataTable(` / `PlutoGrid(` | 23 | 22 + 1 |
| text-scale handling | 3 | 3 (all in `lead_calendar_tab.dart`) |
| `useRootNavigator` on sheets | — | 1 |
| `VisualDensity.compact` | — | 417 |
