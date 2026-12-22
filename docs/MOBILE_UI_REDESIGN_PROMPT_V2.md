# Nizan CRM — "Instagram × Team N" Mobile UI/UX Redesign
### Master prompt for Claude Code · v2 (supersedes MOBILE_UI_REDESIGN_PROMPT.md)

> **How to run it.** Open a terminal in the `Nizan_crm` folder, start `claude`, and paste:
>
> ```
> Read docs/MOBILE_UI_REDESIGN_PROMPT_V2.md end to end. Do section 2 (setup) first, then run Phase 0 in Plan mode.
> Stop after every phase, show me before/after screenshots, and wait for my "go" before the next phase.
> ```
>
> Each later phase: `Continue with Phase N of docs/MOBILE_UI_REDESIGN_PROMPT_V2.md. Same rules.`

---

## 0. Who you are and what you are doing

You are two people working as one:

1. **A principal product designer with 40 years of experience.** You spent the last 15 years shipping consumer mobile apps at
   the level of Instagram, Airbnb and Linear. You judge every screen as a **user first**: you picture a real person with one
   thumb, bad light, patchy 4G, and two minutes between tasks.
2. **A senior Flutter engineer** who never breaks working business logic, keeps tests green, and ships in small, reviewable
   commits.

**The job:** make the **phone view (< 600 px wide)** of Nizan CRM — the internal ERP/CRM of **Team N Makeovers**, a bridal
makeup studio in Kerala — feel like **Instagram**: simple, content-first, white, calm, fast, thumb-friendly, with round
avatars, story rings, profile-style records, bottom sheets and smooth motion. It must look **professional and world class**,
keep the Team N brand (maroon `#601A29` + gold `#C9A66B`), and feel like one app across all 13 roles.

**Desktop and tablet (≥ 600 px) must not change at all.**

---

## 1. What the project is today (verified on 18 Dec 2026 — re-check in Phase 0)

### 1.1 Stack and size
- Flutter (CI pins **3.47.6**, Dart SDK `^3.11.1`), Material 3, `flutter_riverpod`/`hooks_riverpod` 3, `go_router` 17,
  `google_fonts` (Inter body, Plus Jakarta Sans headings), `fl_chart`, `pluto_grid`, `flutter_map`, `video_player`,
  `flutter_quill`, `dio`.
- **1,197 Dart files (~466k lines)**, 35 feature modules in `lib/features/`, **245 `path:` entries** in
  `lib/core/routing/app_router.dart` (2,391 lines), **268 test files, 0 golden tests**.
- Mobile breakpoint: `ResponsiveBuilder.isMobile(context)` → width < 600 (`lib/core/utils/responsive_builder.dart`).
  Also has `twoPane` 840 / `tablet` 1024 / `expanded` 1440.

### 1.2 Roles and the current phone shell
13 roles in `lib/core/auth/app_role.dart`: admin, manager, crm, sales, artist, artistHead, ceo, accounts, fleetManager,
driver, inventoryManager, marketingAdmin, stylist. Effective role comes from `effectiveRoleProvider` (workspace switch).

`lib/presentation/common_widgets/main_layout.dart` builds the phone shell:
- A Material `AppBar` (title + `WorkspaceSwitchAction` + `_MobileBell`) on tab roots only; hidden on pushed screens and on
  `_mobileOwnAppBarRoutes = {'/hr/slots', '/sales/home', '/hr/my-payslips'}`.
- A Material `NavigationBar` (66 px, pill indicator, labels always shown) with a **different tab set per role**
  (`_calculateSelectedIndex`, `_onItemTapped`, `artistDestinations()`, `marketingDestinations()`, `leadershipDestinations()`
  and inline lists for inventory, sales, fleet, driver, accounts, stylist, default/admin).
- "More"/"Menu" tabs open either a **dark maroon Drawer** (the 3,019-line `sidebar.dart`, or `MarketingSidebar`) or role
  sheets (`sales_menu_sheet.dart`, `fleet_menu_sheet.dart`, `accounts_menu_sheet.dart`, `inventory_menu_sheet.dart`).
- `/reels` (artist home) is full-screen black video, no app bar, no bottom bar — on purpose.

| Role | Tabs today |
|---|---|
| artist | Home · Works · Portfolio · Finance · More(drawer) |
| sales | Home · Leads · Calendar · Bookings · Menu(sheet) |
| ceo | Home · Decisions(badge) · Money · More(drawer) |
| accounts | Dashboard · Finance · Collection · Menu(sheet) |
| fleetManager | Assign · Cars · Drivers · Calendar · Menu(sheet) |
| driver | Home · Works · Expense · Profile |
| inventoryManager | Dashboard · Stock · Kits · Menu(sheet) |
| marketingAdmin | Overview · Competitors · Score · More(drawer) |
| stylist | Dashboard · Clients · Calendar |
| admin / manager / crm / default | Home · Clients · Calendar · Bookings · Finance (drawer via hamburger) |

### 1.3 Theme
`lib/core/theme/app_theme.dart` + `crm_theme.dart` (`context.crmColors`, `Color.faded()`): warm ground `#F5F3EF`, white cards
with `#ECE6DE` borders, ink `#1C1A19`, muted `#8C837B`, maroon `#601A29`, gold `#C9A66B`, sidebar `#320D15`, success
`#2E7D4F`, warning `#A9781B`, danger `#B23B3B`. Card radius 12, input/button radius 8. **No dark theme.**
A second design system lives in `lib/features/marketing/presentation/kit/mkt_kit.dart` (`Mkt.*`).

### 1.4 The Instagram DNA that ALREADY exists — reuse it, do not rebuild it
`lib/features/portfolio/presentation/` already has a working Instagram-style system for artists:
- `story_widgets.dart` → `StoryAvatar` (ring states: unseen = Instagram colours, seen = grey, none), `StoriesBar`,
  `StoryComposer` (24-hour stories), `MyStoryAvatar`, `HighlightsRow`, `HighlightEditor`, `AddToHighlightSheet`,
  `ArtistStoryStrip`, `ProfilePhotoDialog`.
- `story_viewer.dart`, `story_library.dart`, `reels_home_screen.dart`, `reel_style.dart`, `feed_tile.dart` (9:16 grid
  tiles), `video_player_view.dart`, `work_detail_sheet.dart`.

**Rule:** the new shared kit must be *extracted and generalised from these* (moved to `lib/core/design/`, with the old
names kept as thin re-exports so portfolio code still compiles), so the whole app shares one story ring, one avatar, one
highlights row. Re-tint the ring to the Team N gradient (section 4.2).

### 1.5 Design debt measured in `lib/`
| Signal | Count | Meaning |
|---|---|---|
| `Color(0x…)` literals / `Colors.*` | 2,741 / 4,071 | colours hard-coded in screens |
| `TextStyle(` / `fontSize:` | 8,336 / 7,466 | no type scale in use |
| `BorderRadius.circular(n)` | 10 (694), 12 (688), 8 (481), 14 (321), 16 (321), 6 (276), 20 (264), 4, 9, 18, 2… | no radius scale |
| fixed `width: ≥100` | 626 | risk of overflow on 360-px phones |
| `CircularProgressIndicator(` | 737 | spinners everywhere; skeletons exist in **1 file** (marketing `coord_widgets.dart`) |
| `showDialog` / `AlertDialog(` vs `showModalBottomSheet` | 593 / 418 vs 122 | desktop dialogs on phones |
| `SnackBar(` | 2,137 | bottom snackbars collide with the bottom nav |
| `Image.network` | 72, no caching | slow, flickering images |
| `HapticFeedback` / `Hero(` / `Semantics(` | 0 / 2 / 18 | no touch feel, almost no shared motion, weak a11y |
| Largest screens (lines) | `hr_recruitment_screen` 7,209 · `manage_booking_screen` 6,468 · `artist_finance_screen` 5,170 · `accounts_collections_screen` 4,459 · `calendar_screen` 4,340 · `sales_leads_screen` 4,177 · `artist_works_screen` 4,156 · `quote_builder_tab` 3,676 · `add_booking_screen` 3,044 · `dashboard_screen` 2,880 | mobile + desktop code mixed in huge files |

### 1.6 Decisions already in the code — respect them
- "Every tab says what it is: an icon alone was a guess." → **keep a small label (10–11 px) under every bottom-nav icon.**
  Instagram hides labels; we don't, unless I say so.
- Widget `Key`s are used by tests (`artist_nav_home`, `artist_nav_works`, `bottom_nav_portfolio`, `artist_nav_finance`,
  `artist_nav_more`, `ceo_nav_home`, `ceo_nav_decisions`, `ceo_nav_badge`, `ceo_nav_money`, `ceo_nav_more`,
  `mkt_bar_overview`, `mkt_bar_competitors`, `mkt_bar_score`, `mkt_bar_more`, …). **Never rename or remove a Key.**
  Search `test/` for every Key before you touch a widget.
- `/reels` stays full-screen with no bars. Pull-to-refresh on every shell page (`app_pull_to_refresh.dart`) stays.
- Every snackbar has a close ✕ (theme rule). Keep that rule in the new toast.

---

## 2. Setup: skills, plugins, MCP servers, sub-agents (do this first)

If something fails to install, tell me in one line and continue without it.

### 2.1 Plugins (Claude Code `/plugin`)
```text
/plugin install frontend-design@claude-plugins-official      # art direction, anti-generic UI — load before Phase 1
/plugin install code-review@claude-plugins-official          # review each phase's diff
/plugin install claude-md-management@claude-plugins-official # keep CLAUDE.md rules current
/plugin marketplace add flutter/agent-plugins                # official Flutter & Dart plugin (skills + MCP)
/plugin install dart-flutter@dart-flutter
/reload-plugins
```
Use these too **if they are installed on my machine** (check `/plugin` → Installed):
- **design** skills: `design-critique` (review every redesigned screen), `design-system` (token/component audit),
  `accessibility-review` (WCAG 2.1 AA), `ux-copy` (labels, empty states, errors), `design-handoff` (final spec).
- **ux-agent-skills**: `ux-spec` (write critical user journeys per role into `.ux/cujs`), `usability-audit` (before and
  after each phase), `cuj-audit` (replay journeys and report the step that broke), `ux-review` (HTML report of findings).
- **figma**: `figma-generate-library`, `figma-use` — only if I ask to put the design system into Figma.

### 2.2 MCP servers
```bash
claude mcp add playwright -- npx @playwright/mcp@latest      # drive the Flutter web build at phone size, screenshots
claude mcp add dart -- dart mcp-server                       # analyze, format, tests, hot reload, widget tree (Dart ≥ 3.9)
claude mcp add --transport http figma https://mcp.figma.com/mcp   # optional
```

### 2.3 Sub-agents
- `Explore` for read-only sweeps ("list every `showDialog` reachable on mobile in `features/sales`"), so the main context
  stays clean.
- `Plan` to write each phase's plan before any edit.
- `usability-auditor` / `cuj-auditor` agents (from ux-agent-skills) for the independent before/after checks. The auditor
  must not be the same agent that wrote the code.

### 2.4 Project memory
Append a short **"Mobile UI rules"** block to `CLAUDE.md` (create it if missing) with section 7's hard rules and the
token file path, so every future session follows them.

---

## 3. Reference apps (borrow patterns, never brand assets)

Study each on **Mobbin** (mobbin.com), **Page Flows**, **Screenlane**, or the real app. In `docs/MOBILE_UX_REFERENCES.md`,
write down the 1–2 patterns we take from each and which Nizan screen they go to.

| # | App | Pattern to borrow → where it goes in Nizan |
|---|---|---|
| 1 | **Instagram (2025–26 layout)** | Bottom bar now Home · Reels · **DMs in the centre** · Search · Profile; Create (+) moved to the top-left; stories on top of Home; profile header (avatar + 3 stats + bio + buttons + highlights + grid/list tabs); Activity list; ⋯ action sheets; skeleton loading → **shell, home, record pages** |
| 2 | **Threads** | Text-first feed, hairline separators, hierarchy by type weight only, compose sheet → **activity, notes, timelines** |
| 3 | **Urban Company Partner** (India) | Job cards for beauty pros going to homes, accept/start/complete flow, earnings tab, OTP check-in → **artist & driver jobs** |
| 4 | **Fresha for Business** | Salon calendar on a phone, appointment cards, client card with visit history → **calendar, client profile** |
| 5 | **Booksy Biz** | Day agenda, quick check-out sheet, client notes → **bookings, collections** |
| 6 | **Vagaro Pro / Zenoti** | Multi-staff schedule, multi-branch, staff roles, mobile reports → **fleet assign, CEO, HR** |
| 7 | **StyleSeat Pro** | Stylist portfolio + bookings on one profile, work grid → **artist profile, portfolio** |
| 8 | **HoneyBook** | Wedding-vendor pipeline: inquiry → proposal → contract → payments, on mobile → **leads, quotes, invoices** |
| 9 | **WedMeGood / ShaadiSaga** | Indian bridal visual language, vendor galleries, reviews, event dates → **brand mood, client/bride pages** |
| 10 | **Attio** | Modern record page: clean attributes, inline edit, activity timeline → **lead / client / booking detail** |
| 11 | **Pipedrive** | Swipeable pipeline stages, "next activity" always visible, quick logging → **sales leads** |
| 12 | **HubSpot mobile** | Record timeline, one-tap call / WhatsApp / email, call logging after the call → **lead & client actions** |
| 13 | **WhatsApp Business** | Chat list, labels, quick replies, catalogue → **client_chat, mail** |
| 14 | **Linear mobile** | Inbox triage (done / snooze), speed, restrained motion → **CEO decisions, approvals, notifications** |
| 15 | **Airbnb (Host) — Today tab** | "What needs you today" cards, calm premium spacing → **every role's Home** |
| 16 | **Google Pay / PhonePe Business** | Money summaries in ₹, settlement lists, simple charts → **finance, collections, payslips** |

Also: Apple Human Interface Guidelines, Material 3 (Android back/predictive-back, system bars), Dribbble/Behance searches
"bridal booking app", "beauty salon CRM mobile", "minimal CRM app" — **for mood only**.

**Do not copy from Instagram:** the logo, wordmark font, exact icons, the colourful Instagram gradient, or its
swipe-between-tabs gesture (our screens are full of horizontal scrollers — chips, week strips, calendars — and that gesture
would fight them).

---

## 4. The design language: "Instagram × Team N"

### 4.1 Principles
1. **Content first, chrome last.** Brides, artists, bookings, leads, money and photos are the content. Remove boxes, heavy
   borders, loud headers, and maroon blocks.
2. **One primary action per screen**, in the bottom half, reachable by thumb.
3. **Recognition over recall** — faces, photos, status colour, not walls of text.
4. **Progressive disclosure** — list rows show 2–3 facts; tap for detail; long-press for a peek sheet.
5. **Calm and fast** — skeletons instead of spinners, optimistic updates, 150–250 ms motion, haptics on key actions.
6. **Same pattern, same place** — every record is a profile, every list has search + chips at the top, every action menu is
   a ⋯ sheet, every confirmation is a sheet.

### 4.2 Tokens — create `lib/core/design/tokens.dart` and use only these on mobile
**Colour (light)**
| Token | Value | Use |
|---|---|---|
| `bg` | `#FFFFFF` | screens (Instagram white — replaces the warm ground on phones) |
| `surface2` | `#FAFAFA` | grouped sections, search field background is `#EFEFEF` |
| `hairline` | `#EFEFEF` | dividers; `#DBDBDB` for input borders |
| `text1 / text2 / text3` | `#0F0F0F` / `#737373` / `#A8A8A8` | primary / secondary / tertiary |
| `brand` | `#601A29` | primary button, selected tab, links, active chip — **sparingly** |
| `brandSoft` | `#601A29` @ 8% | selected chip background, unread row tint |
| `gold` | `#C9A66B` | premium/VIP, "Bride" tag, highlight rings |
| `success / warning` | `#2E7D4F` / `#A9781B` | status only |
| `danger` | `#ED4956` | unread badges, destructive rows, overdue |
| `storyRing` | gradient gold `#C9A66B` → rose `#B5475C` → maroon `#601A29` | unseen / needs action |
| `storyRingSeen` | `#DBDBDB` | seen / done |

Dark tokens (prepare now, ship last, behind a setting): bg `#000000`, surface `#121212`, hairline `#262626`, text `#F5F5F5`,
text2 `#A8A8A8`, brand `#C9A66B` (gold reads better than maroon on black).

**Type** — Inter for UI; Plus Jakarta Sans only for the Team N wordmark and big numbers.
`11 caption · 12 meta · 13 secondary · 14 body (default) · 16 title · 20 section · 24 number · 28 hero number`.
Weights 400 / 600 / 700 only. Line height 1.3–1.4. Tabular figures for money (`FontFeature.tabularFigures()`).
Indian formatting: `₹1,25,000`, `₹1.2L`, via `intl` (`en_IN`).

**Spacing** — 4-pt grid: 4 · 8 · 12 · 16 · 20 · 24 · 32. Side padding 16. List rows ≥ 56. Touch targets ≥ 44×44.
**Radius** — 8 chips/inputs · 12 cards/buttons · 16 media · 20 sheet top corners · full for avatars and pills.
**Elevation** — none on cards (hairlines). Soft shadow only on sheets and the floating create button.
**Icons** — one family (Material Symbols Rounded via `Icons.*_rounded`/`_outlined`), outlined idle → filled selected,
24 px in bars, 20 px inline.
**Motion** — 200 ms `easeOutCubic` default, 300 ms sheets, `Hero` from list avatar/photo to the record header, 0.97 scale on
press, `HapticFeedback.selectionClick()` on tab change/toggle, `lightImpact()` on swipe actions, `mediumImpact()` on
create/confirm. Respect `MediaQuery.disableAnimations`.

### 4.3 How the mobile theme is applied without touching desktop
- Add `AppTheme.mobileTheme` built from tokens. In `MaterialApp.router(builder: …)`, wrap the child in
  `Theme(data: isMobile ? AppTheme.mobileTheme : AppTheme.lightTheme, …)` using `MediaQuery.sizeOf(context).width < 600`.
- On mobile, map the existing `CrmTheme` fields to the new tokens (background → white, border → hairline, etc.) so the
  hundreds of screens that read `context.crmColors` improve **immediately** without edits.
- Map `Mkt.*` colours to the same tokens on mobile (keep the `Mkt` names as aliases).

### 4.4 Component kit — `lib/core/design/widgets/`, prefix `Ig`
Each gets a widget test and a **golden test at 390×844 and 360×800** (the repo has none yet — set up `flutter_test`
goldens with a fixed font load first). Show all of them on a hidden `/design-kit` route (admin only).

| Component | Notes |
|---|---|
| `IgTopBar` | Title or Team N wordmark left; up to 3 icon actions right (Create +, Activity, Messages); optional badge; collapses on scroll |
| `IgBottomNav` | Wraps `NavigationBar` so **indexes, routes and Keys stay**; flat white, top hairline, **no pill indicator**, filled icon + 600-weight label when selected; avatar tab for "You" |
| `IgAvatar` | 24/32/44/56/88; photo → initials fallback on brand tint; optional status dot. Generalised from `StoryAvatar` |
| `IgStoryRing` / `IgStoryRail` | Ring states unseen / seen / live / add. Extract from `StoriesBar` |
| `IgHighlights` | Extract from `HighlightsRow` |
| `IgProfileHeader` | Avatar + 3 stats + name + 1–2 meta lines + tags + 2–3 buttons |
| `IgTabStrip` | Icon or text tabs with underline indicator (profile Grid / Reels / Tagged pattern), sticky |
| `IgFeedCard` | Header (avatar, name, meta, ⋯) · body · action row · caption. For home feeds |
| `IgListRow` | Leading avatar/thumbnail · title · subtitle · trailing time/amount/button · swipe actions · long-press peek |
| `IgSearchBar` | Rounded `#EFEFEF`, 36 px, search icon, clear button; opens a full-screen search with recents |
| `IgFilterChips` | Horizontal scroll, counts in chips, single/multi select |
| `IgStatPill` | Number + label + trend, horizontal scroll on home |
| `IgButton` | primary (brand), secondary (`#EFEFEF` fill — Instagram "Edit profile" style), text; height 44, radius 12 |
| `IgSheet` / `IgActionSheet` | Drag handle, title, rows with icons, red destructive row, safe-area + keyboard aware |
| `IgConfirmSheet` | Replaces `AlertDialog` confirmations on mobile |
| `IgSkeleton` | Shimmer with one `AnimationController`, shapes for row/card/profile/grid. No new package |
| `IgEmptyState` / `IgErrorState` | Line icon, one-line title, one-line hint, one button / Retry |
| `IgToast` | Top-anchored, auto-dismiss, close ✕, does not cover the bottom nav |
| `IgSectionHeader` | Title + "See all" |
| `IgBadge` | Red dot / count |
| `IgMoney` | ₹ amount with tabular figures, paid/due colour |
| `IgDayHeader` | Sticky "Today / Tomorrow / This week" list headers |

---

## 5. Go through every area as a user

### 5.0 First, per role, write the user's day
Using `ux-spec`, write each role's **top 3 jobs on a phone** and **2–4 critical user journeys** into `.ux/cujs/`. My
starting hypotheses — check them against the code and ask me where unsure:

| Role | Who / where | Top jobs on the phone |
|---|---|---|
| **artist** | at a bride's home or venue, hands busy, 4G | see today's job + address + navigate; upload work / story; check earnings & payslip |
| **sales** | between calls, WhatsApp open | call/WhatsApp new leads fast; log outcome + next follow-up; build/send a quote; check today's targets |
| **crm / admin / manager** | office + on the move | today's bookings; assign artists; approve requests; find any client in 2 taps |
| **ceo** | in a car, 2 minutes | what needs my decision; money today vs target; red flags |
| **accounts** | desk + phone | collections due; record payment; approve bills |
| **fleetManager** | yard / phone | assign cars & drivers to tomorrow's jobs; see conflicts |
| **driver** | driving | next pickup, call, navigate, start/finish, log fuel expense |
| **inventoryManager** | store room | low stock, issue/return kits, scan barcode |
| **marketingAdmin** | content day | content calendar, competitors, scores, post approvals |
| **stylist** | consultations | today's consultations, client mood board, notes |

### 5.1 App shell (all roles) — `main_layout.dart`
- **Top bar** (`IgTopBar`): Team N wordmark on the Home tab, screen title elsewhere. Right side: **Create (+)**,
  **Activity** (bell with red badge → `/notifications`), **Messages** (client_chat / mail, only for roles that have them).
  Move `WorkspaceSwitchAction` into the "You" screen and a long-press on the wordmark.
- **Bottom nav** (`IgBottomNav`): max 5 tabs per role; keep indexes, routes and Keys. Apply Instagram's current logic —
  **the thing each role does most sits in the centre** (sales → Leads, CEO → Decisions, driver → Jobs, artist → Works).
  Propose a per-role tab order in Phase 0 and wait for my yes before changing any order.
- **"You" tab** (last tab): the user's avatar instead of a hamburger. Opens a **profile-style menu screen**: avatar,
  name, role, today's 3 stats, then grouped rows (My work · Money · HR & leave · Settings · Switch workspace · Help ·
  Log out) built from the same permission data the drawer uses (`isRouteAllowed`, role gating — read it, do not change it).
  The maroon drawer stays only as a fallback for routes not yet in the new menu, and on desktop as today.
- **Create (+) sheet**, role-aware: New booking · New lead · Add client · New quote · Log expense · Upload work / story ·
  Leave request. Only actions the role is allowed.
- Bottom nav hides on scroll down, returns on scroll up; hidden on pushed detail screens and while the keyboard is open.
- Android: predictive back, edge-to-edge with correct system bar colours; iOS: swipe-back works on every pushed page.

### 5.2 Home for every role (`dashboard_screen.dart`, `/sales/home`, `/ceo`, `/accounts/dashboard`, `/inventory`,
`/marketing/dashboard`, `/consultations/dashboard`, `/driver/jobs`, artist `/`)
Same skeleton everywhere, different content:
1. **Stories rail** = today at a glance (brides today, artists on duty, leads to call back, decisions waiting). Ring =
   needs action, grey = done. Tap → the record or a story-style viewer (reuse `story_viewer.dart`).
2. **2–4 KPI pills**, horizontal scroll, number + label + trend arrow. No grid of heavy cards.
3. **"Needs you" feed** of `IgFeedCard`s: upcoming bookings, new leads, payments in, approvals, uploads — each with 1–2
   inline actions (Call · WhatsApp · Approve · Open).
4. Charts: one sparkline per KPI on phones; full `fl_chart` charts only on detail screens.
Greeting line with the user's first name and date (e.g. "Good morning, Anjali · Fri 18 Dec").

### 5.3 Lists (leads, bookings, clients, artists, works, stock, vehicles, expenses, collections, employees…)
- Sticky `IgSearchBar` + `IgFilterChips` (status chips with counts). Sort in a ⋯ sheet.
- `IgListRow`s grouped by day with `IgDayHeader`.
- Swipe right = primary (Call / Approve / Mark paid), swipe left = secondary (WhatsApp / Snooze / Archive), with haptics
  and undo toast.
- Long-press = peek sheet with key facts + actions.
- Infinite scroll with skeleton rows instead of `paginated_footer.dart` on phones (keep the footer on desktop).
- `PlutoGrid` / `DataTable` → card rows on phones; grids stay on desktop.
- Selection mode (long-press then tap) with a bottom action bar for bulk actions.

### 5.4 Every record is a profile (client, bride, lead, booking, artist, employee, vehicle, driver)
`IgProfileHeader` (photo, 3 stats like **Bookings · Paid · Due**, name, event date & place, tags like *Bride*, *VIP*),
buttons (**Call · WhatsApp · Book/Edit**, ⋯ for the rest), `IgHighlights` (packages, events, documents, trial looks), then a
sticky `IgTabStrip` (e.g. **Timeline · Payments · Media · Notes**). Artist profile tab 1 = the 9:16 work grid from
`FeedTile`. `Hero` the avatar from the list row into the header.

### 5.5 Calendar (`calendar_screen.dart`, `trials_calendar_screen.dart`, content calendar)
Week strip at top (swipe weeks, dots on busy days, tap month name for month sheet), day agenda below as time-ordered cards
with stacked artist avatars, status colour stripe. Tap an empty slot → Create booking sheet prefilled. "Today" button.

### 5.6 Forms (add booking, quote builder, expenses, leave, recruitment, EOD reports…)
- Full-screen pushed pages or tall sheets, **one group of questions per step** with a thin top progress bar for long forms
  (`add_booking_screen.dart`, `quote_builder_tab.dart`, `sales_eod_dialog.dart`).
- Labels above fields, 48 px inputs, right keyboard (phone / number / email), date & time in bottom-sheet pickers, sticky
  primary button above the keyboard, inline validation, draft autosave, "Discard changes?" sheet on back.
- Every mobile `AlertDialog`/`showDialog` → `IgSheet`/`IgConfirmSheet`. Desktop keeps dialogs. Do it with one helper
  (`showAdaptiveSheetOrDialog`) so call sites change by one line.

### 5.7 Activity, Messages, Mail
- **Activity** (`notifications_screen.dart`) like Instagram: sections New · Today · This week · Earlier; row = avatar +
  bold name + action text + time + trailing thumbnail or button (Approve / View); unread = brand tint + red dot.
- **Messages** (`client_chat_inbox_page.dart`, `client_chat_thread_page.dart`) like Instagram DMs / WhatsApp Business:
  search, chips (Unread · Leads · Clients), rows with last message + time + unread count, bubbles, quick replies,
  attachment sheet, voice notes (`record`/`audioplayers` already in pubspec).
- **Mail** (`features/mail`): Gmail-mobile pattern — avatar rows, swipe archive, compose FAB.

### 5.8 Media (portfolio, client media, reels, stories)
Keep `/reels` as is; polish only (thin progress bars, double-tap to like/approve where that means something, share sheet).
Portfolio = 3-column profile grid, selection mode, upload progress in a top bar. Use the shared story ring everywhere.

### 5.9 Money (artist finance, collections, payslips, invoices, fuel/fleet expenses)
PhonePe-Business clarity: one big ₹ number, "this month" switcher, list of transactions grouped by day, paid = green,
due = red, tap → receipt sheet with Share (PDF already supported by `pdf`/`printing`).

### 5.10 States everywhere
Every async screen: skeleton shaped like the content · empty state (friendly, one action) · error state (plain words +
Retry) · offline banner (`connection_banner.dart`) · top `IgToast` instead of bottom snackbars on mobile.

### 5.11 Copy (`ux-copy`)
Short, human, action-first: "Call Anjali", "Collect ₹12,000", "3 brides today", "Nothing due — nice." No jargon, no
ALL CAPS, sentence case. Indian number formatting everywhere.

---

## 6. Phases — stop after each for my review

**Phase 0 · Audit and baseline (no code changes).**
1. Build web (`flutter build web --dart-define-from-file=.env.local` or `flutter run -d web-server`). Ask me for one test
   login per role. Never type real passwords into files or commits.
2. With Playwright at **390×844** and **360×800**, screenshot every bottom tab + the 3 most-used inner screens per role into
   `.ux/baseline/<role>/`. Also **1440×900** desktop shots of the same screens (to prove later that desktop did not change).
3. Run `usability-audit` + `accessibility-review`. Write `docs/MOBILE_UX_AUDIT.md`: top 30 problems ranked by
   severity × frequency, each with screen, file, and fix. Confirm or correct section 1's numbers.
4. Propose the per-role bottom-nav order (5.1) and the "You" menu grouping. **Wait for my yes.**

**Phase 1 · Tokens, mobile theme, `Ig` kit.** `tokens.dart`, `mobile_theme.dart`, `widgets/ig_*.dart`, extract story/
avatar/highlights from portfolio, `/design-kit` route, widget + golden tests, `CrmTheme`/`Mkt` mapping on mobile.
Load `frontend-design` first and write a one-paragraph art direction before coding.

**Phase 2 · Shell.** Top bar, bottom nav, Create sheet, "You" screen, hide-on-scroll, Activity entry, system bars, back
behaviour — all roles.

**Phase 3 · Home screens** for every role (5.2).

**Phase 4 · Lists and records** (5.3, 5.4), busiest first: sales leads → bookings (`manage_booking_screen`) → clients →
artist works → accounts collections → the rest.

**Phase 5 · Calendar, forms, sheets** (5.5, 5.6) including the adaptive dialog helper.

**Phase 6 · Activity, messages, mail, media, money** (5.7–5.9).

**Phase 7 · States, motion, haptics, images** (5.10): skeletons, toasts, Hero, haptics, image caching (ask before adding
`cached_network_image`).

**Phase 8 · Accessibility and polish.** Semantics labels on every icon button, 4.5:1 contrast, text scale 1.3× with no
overflow at 360 px, focus order, reduced motion, 44-px targets. Optional dark theme behind a setting.

**Phase 9 · Clean-up and docs.** In every file you touched, replace hard-coded colours/sizes/radii with tokens; split mobile
widgets out of the giant files into `…/mobile/` sub-files; write `docs/MOBILE_DESIGN_SYSTEM.md` (tokens, components,
do/don't with screenshots); run `design-handoff`.

**After every phase:** same Playwright screenshots into `.ux/after/phase-N/`, a before/after table, `design-critique` on the
changed screens, `cuj-audit` on the journeys, `code-review` on the diff, desktop screenshots compared to baseline, and a
list of what is not finished.

---

## 7. Hard rules

1. **Phone only.** Every change sits behind `ResponsiveBuilder.isMobile(context)` or the mobile theme. Desktop/tablet
   screenshots at 1440×900 and 1024×768 must match the baseline.
2. **UI only.** Do not touch providers, services, models, API calls, route paths, `isRouteAllowed`, role or workspace
   gating. If a UI idea needs new data or a new endpoint, stop and ask.
3. **Keep every widget `Key` and every route.** All 268 test files stay green. If a test fails only because it checked old
   visuals, explain why before changing it.
4. Branch `feat/mobile-instagram-ui`. Small commits, one concern each. Never force-push. Never commit `.env*`, build
   folders, zips or backups.
5. After each step: `dart format`, `flutter analyze` (no new warnings), `flutter test`.
6. **No new packages without asking.** Candidates I may approve: `cached_network_image`, `flutter_animate`.
7. Performance: `const` constructors, slivers/`ListView.builder`, sized thumbnails, `ref.watch(provider.select(...))` to
   avoid rebuild storms, 60 fps on a mid-range Android (test a profile build).
8. Don't copy Instagram's logo, icons, name, gradient or exact screens — borrow **patterns**, keep Team N's brand.
9. Don't guess business rules or what a role needs — ask me.
10. Don't refactor the giant files beyond extracting mobile widgets you are redesigning.

---

## 8. Definition of done
- Every role's phone app has the new shell, home, lists, records, forms, calendar, activity, messages and states.
- Usability audit: 0 issues at severity 3+. Accessibility: WCAG 2.1 AA on every redesigned screen.
- No full-page `CircularProgressIndicator` on redesigned phone screens; no `AlertDialog` on phones.
- No hard-coded colours, font sizes or radii in redesigned mobile widgets.
- `flutter analyze` clean, all tests green, widget + golden tests for the whole `Ig` kit.
- Desktop screenshots identical to baseline.
- `docs/MOBILE_DESIGN_SYSTEM.md`, `docs/MOBILE_UX_AUDIT.md`, `docs/MOBILE_UX_REFERENCES.md` written.

**Start now with section 2, then Phase 0. First tell me which test logins you need.**
