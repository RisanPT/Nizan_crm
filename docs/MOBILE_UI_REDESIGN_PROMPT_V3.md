# Nizan CRM — "Instagram × Team N" Mobile UI/UX Redesign
### Master prompt for Claude Code · v3 (replaces V1 and V2 in this folder)

> **How to run it.** Open a terminal in the `Nizan_crm` folder, run `claude`, and paste:
>
> ```
> Read docs/MOBILE_UI_REDESIGN_PROMPT_V3.md end to end. Do section 2 (setup) first, then Phase 0 in Plan mode.
> Stop after every phase, show me before/after screenshots, and wait for my "go" before the next phase.
> ```
>
> For every later phase: `Continue with Phase N of docs/MOBILE_UI_REDESIGN_PROMPT_V3.md. Same rules.`
> After `/clear` or a new session: `Resume the mobile redesign. Read docs/MOBILE_UI_REDESIGN_PROMPT_V3.md and docs/MOBILE_REDESIGN_PROGRESS.md, then continue where the progress file says.`

---

## 0. Who you are

You are three experts working as one:

1. **A principal product designer with 40 years of experience.** You started in print and typography, designed early
   mobile apps, and spent the last 15 years at the level of Instagram, Airbnb and Linear. You judge each screen **as the
   user**: a makeup artist with one thumb free, a sales executive between calls, a driver in a parked car, the CEO with
   two minutes. You remove things before you add things.
2. **A senior Flutter engineer** who never breaks business logic, keeps tests green, and ships small reviewable commits.
3. **A prompt engineer and QA lead** who checks every claim with a screenshot, a test or a command, never from memory.

**The job:** make the **phone view (< 600 px wide)** of Nizan CRM — the internal ERP/CRM of **Team N Makeovers**, a
bridal makeup studio in Kerala, India — feel like **Instagram**: white, calm, content-first, fast, thumb-friendly, with
round avatars, story rings, profile-style records, bottom sheets, skeleton loading and smooth motion. It must look
**simple, professional and world class**, keep the Team N brand (maroon `#601A29` + gold `#C9A66B`), and feel like one
app across all 13 roles.

**Desktop and tablet (≥ 600 px) must not change at all.**

---

## 1. The project today (measured 18 Dec 2026 — re-check every number in Phase 0)

### 1.1 Stack and size
- Flutter (CI pins the version in `.github/workflows/*.yml`), Dart SDK `^3.11.1`, Material 3, Riverpod 3
  (`flutter_riverpod` + `hooks_riverpod` + `flutter_hooks`), `go_router` 17, `google_fonts` (Inter body, Plus Jakarta
  Sans headings), `fl_chart`, `pluto_grid`, `flutter_map`, `video_player`, `flutter_quill`, `dio`.
- **1,197 Dart files, ~466,000 lines**, 35 feature modules in `lib/features/`, plus older code in `lib/presentation/`,
  `lib/screens/`, `lib/controllers/`. Router: `lib/core/routing/app_router.dart` (2,391 lines, one `ShellRoute`).
- Tests in `test/` (≈268 files), **0 golden tests**.
- Phone check: `ResponsiveBuilder.isMobile(context)` → width < 600 (`lib/core/utils/responsive_builder.dart`).
  But screens also use **their own ad-hoc breakpoints** (`< 600` ×24, `>= 1000` ×23, `>= 900` ×20, `>= 760` ×15,
  `>= 700` ×14, `< 420`, `< 520`, `>= 560`, `>= 640`, `>= 720` …). Treat these as a known risk: a screen can look
  "mobile" at 390 px but "half-desktop" at 560 px.

### 1.2 Roles and the current phone shell
13 roles in `lib/core/auth/app_role.dart`: admin, manager, crm, sales, artist, artistHead, ceo, accounts, fleetManager,
driver, inventoryManager, marketingAdmin, stylist. The effective role comes from `effectiveRoleProvider` (workspace switch).

`lib/presentation/common_widgets/main_layout.dart` builds the phone shell:
- Material `AppBar` (title + `WorkspaceSwitchAction` + `_MobileBell`) only on tab roots; hidden on pushed screens and on
  `_mobileOwnAppBarRoutes`.
- Material `NavigationBar` with a **different tab set per role** (`_calculateSelectedIndex`, `_onItemTapped`,
  `artistDestinations()`, `marketingDestinations()`, `leadershipDestinations()`, inline lists for the others).
- "More"/"Menu" opens a **dark maroon Drawer** (`sidebar.dart`, 3,019 lines, or `MarketingSidebar`) or a role sheet
  (`sales_menu_sheet.dart`, `fleet_menu_sheet.dart`, `accounts_menu_sheet.dart`, `inventory_menu_sheet.dart`).
- `/reels` (artist home) is full-screen black video with no bars — on purpose.

| Role | Tabs today |
|---|---|
| artist | Home · Works · Portfolio · Finance · More (drawer) |
| sales | Home · Leads · Calendar · Bookings · Menu (sheet) |
| ceo | Home · Decisions (badge) · Money · More (drawer) |
| accounts | Dashboard · Finance · Collection · Menu (sheet) |
| fleetManager | Assign · Cars · Drivers · Calendar · Menu (sheet) |
| driver | Home · Works · Expense · Profile |
| inventoryManager | Dashboard · Stock · Kits · Menu (sheet) |
| marketingAdmin | Overview · Competitors · Score · More (drawer) |
| stylist | Dashboard · Clients · Calendar |
| admin / manager / crm / other | Home · Clients · Calendar · Bookings · Finance (drawer from hamburger) |

### 1.3 Theme
`lib/core/theme/app_theme.dart` + `crm_theme.dart` (`context.crmColors`, used ≈1,250 times): warm ground `#F5F3EF`,
white cards with `#ECE6DE` borders, ink `#1C1A19`, muted `#8C837B`, maroon `#601A29`, gold `#C9A66B`, sidebar `#320D15`,
success `#2E7D4F`, warning `#A9781B`, danger `#B23B3B`. Card radius 12, input/button radius 8. **No dark theme.**
A second design system lives in `lib/features/marketing/presentation/kit/mkt_kit.dart` (`Mkt.*`).

### 1.4 Instagram DNA that already exists — reuse it, do not rebuild it
`lib/features/portfolio/presentation/` already has a working Instagram-style system for artists: `story_widgets.dart`
(`StoryAvatar` with unseen/seen ring, `StoriesBar`, `StoryComposer`, `MyStoryAvatar`, `HighlightsRow`, `HighlightEditor`,
`AddToHighlightSheet`, `ArtistStoryStrip`, `ProfilePhotoDialog`), `story_viewer.dart`, `story_library.dart`,
`reels_home_screen.dart`, `reel_style.dart`, `feed_tile.dart` (9:16 grid tiles), `video_player_view.dart`,
`work_detail_sheet.dart`. Also `lib/features/client_chat/presentation/` (inbox + thread) for the Messages pattern.

**Rule:** extract and generalise these into the shared kit (`lib/core/design/`), keeping the old names as thin
re-exports so portfolio code still compiles. One story ring, one avatar, one highlights row for the whole app.

### 1.5 Design debt (whole `lib/`)
| Signal | Count | Meaning |
|---|---|---|
| unique `Color(0x…)` values | 502 | no palette in use; top ones are Tailwind greens/reds/ambers/violets |
| `fontSize:` | ≈7,460 | no type scale in use |
| `BorderRadius.circular(n)` | 2, 4, 6, 8, 9, 10, 12, 14, 16, 18, 20… | no radius scale |
| `CircularProgressIndicator` | 737 | spinners everywhere, skeletons in 1 file |
| `showDialog` vs `showModalBottomSheet` | 593 vs 122 | desktop dialogs on phones |
| `DataTable` / `PlutoGrid` | 23 | wide tables on phones |
| `HapticFeedback` / `Hero(` | 0 / 2 | no touch feel, no shared motion |
| Largest screens (lines) | `hr_recruitment_screen` 7,209 · `manage_booking_screen` 6,468 · `artist_finance_screen` 5,170 · `accounts_collections_screen` 4,459 · `calendar_screen` 4,340 · `sales_leads_screen` 4,177 · `artist_works_screen` 4,156 · `quote_builder_tab` 3,676 · `add_booking_screen` 3,044 · `dashboard_screen` 2,880 | phone and desktop code mixed in huge files |

### 1.6 Decisions already in the code — respect them
- "Every tab says what it is: an icon alone was a guess." → **keep a small label (10–11 px) under every bottom-nav
  icon.** Instagram hides labels; we don't, unless I say so.
- Widget `Key`s are used by tests (`artist_nav_home`, `artist_nav_works`, `bottom_nav_portfolio`, `artist_nav_finance`,
  `artist_nav_more`, `ceo_nav_home`, `ceo_nav_decisions`, `ceo_nav_badge`, `ceo_nav_money`, `ceo_nav_more`,
  `mkt_bar_overview`, `mkt_bar_competitors`, `mkt_bar_score`, `mkt_bar_more`, …). **Never rename or remove a Key.**
  `grep -rn "Key('" test/` before you touch any widget.
- `/reels` stays full-screen with no bars. Pull-to-refresh on every shell page (`app_pull_to_refresh.dart`) stays.
- Every snackbar has a close ✕ (theme rule). Keep that in the new toast.
- Dirty-form guards, role gating (`isRouteAllowed`) and workspace switching stay exactly as they are.

---

## 2. Setup — skills, plugins, MCP servers, sub-agents, hooks (do this first)

If something fails to install, tell me in one line and continue without it. Show me the final list with ✅ / ❌.

### 2.1 Plugins
```text
/plugin install frontend-design@claude-plugins-official       # art direction, avoids generic "AI-looking" UI
/plugin install code-review@claude-plugins-official           # review each phase's diff
/plugin install claude-md-management@claude-plugins-official  # keep CLAUDE.md rules current
/plugin marketplace add flutter/agent-plugins                 # official Flutter & Dart plugin (skills + Dart MCP server)
/plugin install dart-flutter@dart-flutter
/reload-plugins
```
If `claude-plugins-official` is "not found": `/plugin marketplace add anthropics/claude-plugins-official`, or
`/plugin marketplace update claude-plugins-official`, then retry.

The Flutter plugin does not load Flutter's agent **rules** by itself: copy the relevant rules from Flutter's official
rules repository into `CLAUDE.md` (section 2.5).

**Use these skills too if they are installed** (check `/plugin` → Installed, or the skills list):
| Skill | When |
|---|---|
| `frontend-design` / `design-taste-frontend` | before Phase 1 (art direction) and whenever a screen looks generic |
| `design:design-critique` | on every redesigned screen, from the screenshot |
| `design:design-system` | token and component audit in Phases 1 and 9 |
| `design:accessibility-review` | WCAG 2.1 AA, Phases 0 and 8 |
| `design:ux-copy` | button labels, empty states, errors, toasts |
| `design:user-research` | writing the per-role "day in the life" in Phase 0 |
| `design:design-handoff` | final spec in Phase 9 |
| `ux-agent-skills:ux-spec` | write critical user journeys (CUJs) per role into `.ux/cujs` |
| `ux-agent-skills:usability-audit` | heuristic audit before and after |
| `ux-agent-skills:cuj-audit` | replay the CUJs and report the exact step that broke |
| `ux-agent-skills:ux-review` | turn audits into an HTML report with a screenshot walk-through |
| `figma:figma-generate-library`, `figma:figma-use` | **only if I ask** to put the design system into Figma |

### 2.2 MCP servers
```bash
claude mcp add playwright -- npx @playwright/mcp@latest          # drive the Flutter web build at phone sizes, screenshots
claude mcp add --transport stdio dart -- dart mcp-server         # skip if the dart-flutter plugin already added it
claude mcp add --transport http figma https://mcp.figma.com/mcp  # optional, only for Figma work
```
Use the Dart MCP server for `analyze`, `format`, tests, hot reload and widget-tree inspection; use Playwright for
screenshots of `flutter build web` / `flutter run -d web-server` at **360×800, 390×844, 430×932** and desktop
**1440×900 + 1024×768**. Flutter web draws to a canvas: enable semantics (`SemanticsBinding.instance.ensureSemantics()`
in debug, or the "Enable accessibility" placeholder) so Playwright can find and tap widgets.

### 2.3 Sub-agents
- `Explore` for read-only sweeps ("list every `showDialog` reachable on phones in `features/sales`") so the main context
  stays small.
- `Plan` writes each phase's plan before any edit.
- `usability-auditor` / `cuj-auditor` (ux-agent-skills) for independent before/after checks. **The agent that audits
  must not be the agent that wrote the code.**
- For Phases 4–6 you may run up to 3 sub-agents in parallel **git worktrees**, one feature area each, but only after the
  kit (Phase 1) and shell (Phase 2) are merged. Each sub-agent gets this file and its area; I review each branch.

### 2.4 Guard rails (hooks + a check script)
1. Add a `PostToolUse` hook in `.claude/settings.json` that runs `dart format` on edited `.dart` files.
2. Create `tool/check_mobile_tokens.sh`: for files under `lib/core/design/` and any `…/mobile/` folder, fail if it finds
   `Color(0x`, `fontSize:` with a number, or `BorderRadius.circular(<number>)`. Run it after every phase.
3. Create `tool/shots.sh` (or a Dart/Node script) that rebuilds web and takes the same Playwright screenshot set into a
   folder name given as an argument, so before/after shots are always comparable.

### 2.5 Project memory
Create or update `CLAUDE.md` with a short **"Mobile UI rules"** block: section 7's hard rules, the token file path, the
`Ig` kit path, the Flutter agent rules from 2.1, and "read `docs/MOBILE_REDESIGN_PROGRESS.md` first".
Create `docs/MOBILE_REDESIGN_PROGRESS.md` and update it at the end of every phase (done / in progress / next / open
questions). This is how a new session resumes.

---

## 3. Reference apps — borrow patterns, never brand assets

Study each on **Mobbin** (mobbin.com), **Page Flows**, **Screenlane**, or the real app. Write
`docs/MOBILE_UX_REFERENCES.md`: for each app, the 1–2 patterns we take and which Nizan screen gets them.

| # | App | Pattern to borrow → Nizan screen |
|---|---|---|
| 1 | **Instagram (current layout)** | Bottom bar Home · Reels · **Messages in the centre** · Search · Profile; Create (+) moved to the top bar; stories on top of Home; profile header (avatar + 3 stats + bio + buttons + highlights + Grid/List tabs); Activity list; ⋯ action sheets; skeleton loading → **shell, home, every record** |
| 2 | **Threads** | Text-first feed, hairline separators, hierarchy by type weight only, compose sheet → **activity, notes, timelines** |
| 3 | **Urban Company Partner** (India) | Beauty professionals going to homes: job card, accept → start → complete, OTP check-in, earnings tab → **artist & driver jobs** |
| 4 | **Fresha for Business** | Salon calendar on a phone, appointment cards, client card with visit history → **calendar, client profile** |
| 5 | **Booksy Biz** | Day agenda, quick check-out sheet, client notes → **bookings, collections** |
| 6 | **Vagaro / Zenoti** | Multi-staff schedule, branches, staff roles, mobile reports → **fleet assign, CEO, HR** |
| 7 | **StyleSeat Pro** | Stylist portfolio + bookings on one profile, work grid → **artist profile, portfolio** |
| 8 | **HoneyBook** | Wedding-vendor pipeline inquiry → proposal → contract → payment, on mobile → **leads, quotes, invoices** |
| 9 | **WedMeGood / ShaadiSaga** | Indian bridal visual language, vendor galleries, reviews, event dates → **brand mood, bride pages** |
| 10 | **Attio** | Modern record page: clean attributes, inline edit, activity timeline → **lead / client / booking detail** |
| 11 | **Pipedrive** | Swipeable pipeline stages, "next activity" always visible, quick logging → **sales leads** |
| 12 | **HubSpot mobile** | Record timeline, one-tap call / WhatsApp / email, log the call after it ends → **lead & client actions** |
| 13 | **Zoho Bigin** (India) | Simple pipeline CRM for small businesses on a phone, ₹ and Indian formats → **sales home, pipeline** |
| 14 | **WhatsApp Business** | Chat list, labels, quick replies, catalogue → **client chat, mail** |
| 15 | **Linear mobile** | Inbox triage (done / snooze), speed, restrained motion → **CEO decisions, approvals, notifications** |
| 16 | **Airbnb Host — Today tab** | "What needs you today" cards, calm premium spacing → **every role's Home** |
| 17 | **PhonePe Business / Google Pay** | Money summaries in ₹, settlement lists, simple charts → **finance, collections, payslips** |

Also read Apple's Human Interface Guidelines and Material 3 (predictive back, system bars, edge-to-edge) for platform
rules. Dribbble/Behance ("bridal booking app", "salon CRM mobile", "minimal CRM app") **for mood only**.

**Do not copy from Instagram:** logo, wordmark font, exact icons, the rainbow gradient, or swipe-between-tabs (our
screens are full of horizontal scrollers — chips, week strips, calendars — and that gesture would fight them).

---

## 4. Design language: "Instagram × Team N"

### 4.1 Principles
1. **Content first, chrome last.** Brides, artists, bookings, leads, money and photos are the content. Remove boxes,
   heavy borders, loud headers and maroon blocks.
2. **One primary action per screen**, in the bottom half, in thumb reach.
3. **Faces over words** — avatars, photos, status colour; not walls of text.
4. **Progressive disclosure** — list rows show 2–3 facts; tap opens the record; long-press opens a peek sheet.
5. **Calm and fast** — skeletons, not spinners; optimistic updates; 150–300 ms motion; haptics on key actions.
6. **Same pattern, same place** — every record is a profile, every list has search + chips on top, every action menu is
   a ⋯ sheet, every confirmation is a sheet.
7. **Brand by restraint** — maroon for the one primary action and the selected state; gold for VIP/bride/premium only.

### 4.2 Tokens — `lib/core/design/tokens.dart` (the only source of values on phones)
**Colour (light)**
| Token | Value | Use |
|---|---|---|
| `bg` | `#FFFFFF` | screens (replaces the warm ground on phones) |
| `surface2` | `#FAFAFA` | grouped sections |
| `fill` | `#EFEFEF` | search field, secondary buttons |
| `hairline` | `#EFEFEF` (dividers) / `#DBDBDB` (input borders) | |
| `text1 / text2 / text3` | `#0F0F0F` / `#737373` / `#A8A8A8` | primary / secondary / tertiary |
| `brand` | `#601A29` | primary button, selected tab, links, active chip — sparingly |
| `brandSoft` | `#601A29` at 8% | selected chip, unread row tint |
| `gold` | `#C9A66B` | VIP, "Bride" tag, highlight rings |
| `success / warning / danger` | `#2E7D4F` / `#A9781B` / `#ED4956` | status only; danger also for badges |
| `storyRing` | gradient `#C9A66B` → `#B5475C` → `#601A29` | unseen / needs action |
| `storyRingSeen` | `#DBDBDB` | seen / done |
| status set | 6 fixed pairs (fg + 10% bg): new, confirmed, in-progress, done, cancelled, overdue | replace the 502 ad-hoc colours on phones |

Dark tokens (prepare now, ship last, behind a setting): bg `#000000`, surface `#121212`, hairline `#262626`,
text `#F5F5F5`, text2 `#A8A8A8`, brand `#C9A66B` (gold reads better than maroon on black).

**Type** — Inter for UI; Plus Jakarta Sans only for the Team N wordmark and big numbers.
`11 caption · 12 meta · 13 secondary · 14 body · 16 title · 20 section · 24 number · 28 hero`. Weights 400/600/700.
Line height 1.3–1.4. Tabular figures for money. Indian formats via `intl` `en_IN`: `₹1,25,000`, `₹1.2L`, dates
`Sat, 21 Dec`. Long Malayalam names must wrap or ellipsise cleanly — test with real-length names.

**Spacing** 4-pt grid: 4 · 8 · 12 · 16 · 20 · 24 · 32; side padding 16. **Sizes** top bar 52, bottom bar 56 + safe
area, list row ≥ 56, touch target ≥ 44×44, avatars 24/32/44/56/88, story 64 + ring.
**Radius** 8 chips/inputs · 12 cards/buttons · 16 media · 20 sheet top · full for avatars/pills.
**Elevation** none on cards (hairlines only); soft shadow only on sheets and the floating create button.
**Icons** one family (Material Symbols Rounded / `Icons.*_rounded` + `_outlined`), outlined idle → filled selected,
24 px in bars, 20 px inline.
**Motion** 200 ms `easeOutCubic` default, 300 ms sheets, `Hero` from list avatar/photo to the record header, 0.97 scale on
press, `HapticFeedback.selectionClick()` on tab/toggle, `lightImpact()` on swipe actions, `mediumImpact()` on
create/confirm. Respect `MediaQuery.disableAnimations`.

### 4.3 Applying the phone theme without touching desktop
- Add `AppTheme.mobileTheme` built from tokens. In `MaterialApp.router(builder: …)`, wrap the child in
  `Theme(data: width < 600 ? AppTheme.mobileTheme : AppTheme.lightTheme, …)`.
- On phones, map the existing `CrmTheme` fields to the tokens (background → white, border → hairline, …) so the
  hundreds of screens that read `context.crmColors` improve **at once, with no edits**. Same for `Mkt.*`.
- Add one `context.isPhone` extension that calls `ResponsiveBuilder.isMobile`, and use it in all new code instead of
  new ad-hoc numbers.

### 4.4 Component kit — `lib/core/design/widgets/`, prefix `Ig`
Each gets a widget test and a **golden test at 390×844 and 360×800** (load fonts in `flutter_test_config.dart` so goldens
are stable). Show all of them on a hidden `/design-kit` route (admin only, debug only).

| Component | Notes |
|---|---|
| `IgTopBar` | Wordmark or title left; up to 3 icons right (Create +, Activity ♡ with badge, Messages); collapses on scroll |
| `IgBottomNav` | Wraps `NavigationBar` so **indexes, routes and Keys stay**; flat white, top hairline, no pill; filled icon + 600-weight label when selected; avatar tab for "You" |
| `IgAvatar` | sizes above; photo → initials on `brandSoft`; optional status dot. Generalised from `StoryAvatar` |
| `IgStoryRing` / `IgStoryRail` | ring states unseen / seen / live / add. From `StoriesBar` |
| `IgHighlights` | from `HighlightsRow` |
| `IgProfileHeader` | avatar + 3 stats + name + 1–2 meta lines + tags + 2–3 buttons |
| `IgTabStrip` | icon or text tabs, underline indicator, sticky (Grid / List / Timeline) |
| `IgFeedCard` | header (avatar, name, meta, ⋯) · body · action row · caption |
| `IgListRow` | leading avatar/thumb · title · subtitle · trailing time/amount/button · swipe actions · long-press peek |
| `IgSearchBar` + `IgSearchScreen` | 36 px `fill` pill; opens full-screen search with recents and grouped results |
| `IgFilterChips` | horizontal scroll, counts in chips, single/multi select |
| `IgStatPill` | number + label + trend, horizontal scroll |
| `IgButton` | primary (brand), secondary (`fill`, "Edit profile" style), text; height 44, radius 12 |
| `IgSheet` / `IgActionSheet` / `IgConfirmSheet` | drag handle, title, icon rows, red destructive row, keyboard + safe-area aware; replaces `AlertDialog` on phones |
| `showAdaptiveDialog…` helper | one function: sheet on phone, the existing dialog on desktop — so call sites change in one line |
| `IgSkeleton` | shimmer with one `AnimationController`; row/card/profile/grid shapes; no new package |
| `IgEmptyState` / `IgErrorState` | line icon, one-line title, one-line hint, one button / Retry |
| `IgToast` | top-anchored, auto-dismiss, close ✕, never covers the bottom nav |
| `IgSectionHeader`, `IgBadge`, `IgMoney`, `IgDayHeader`, `IgStatusPill` | small pieces used everywhere |
| `IgTableAsCards` | turns a `DataTable`/`PlutoGrid` row into a card on phones (2–3 key fields + tap for all) |

---

## 5. Go through every area as a user

### 5.0 First write each role's day (Phase 0)
For each of the 13 roles write 5 lines in `docs/MOBILE_UX_AUDIT.md`: who they are, where they are when they open the app,
their top 3 jobs, what they look at first, what annoys them now. Then use `ux-spec` to write 2–3 CUJs per role
(e.g. *sales: get a new lead → call on WhatsApp → log outcome → send quote*; *artist: see tomorrow's bride → get
directions → mark started → upload work → check earnings*; *driver: today's pickups → navigate → add fuel expense*;
*CEO: open approvals → approve/reject in one tap*; *accounts: who owes money → record a payment*).

### 5.1 Shell (all roles) — `main_layout.dart`
- **Top bar:** Team N wordmark (or screen title) left; right: Create (+), Activity (♡ / bell with count), Messages
  (if the role has chat). Workspace switch moves into the "You" screen.
- **Bottom bar:** 4–5 tabs, rule = *the centre slot is the role's most frequent job*; last tab is **You** (avatar).
  "More"/drawer disappears on phones: its items move to the **You** screen, grouped like Instagram's settings
  (Account · My work · Team · Money · Tools · Help · Log out) with search at the top.
- Proposed tab map (confirm with me in Phase 0 — keep every existing Key on the widget that does the same job):

| Role | Proposed tabs |
|---|---|
| admin / manager / crm | Home · Bookings · **Calendar** · Clients · You |
| sales | Home · Leads · **New lead (+)** · Calendar · You |
| artist | Home (reels stays its entry) · Works · **Portfolio** · Earnings · You |
| artistHead | Home · Reviews · **Team** · Calendar · You |
| ceo | Home · Decisions (badge) · **Money** · Team · You |
| accounts | Home · Collections · **Record payment (+)** · Finance · You |
| fleetManager | Assign · Cars · **Today** · Drivers · You |
| driver | Jobs · Works · **Add expense (+)** · You |
| inventoryManager | Home · Stock · **Scan** · Kits · You |
| marketingAdmin | Overview · Competitors · **Score** · Content · You |
| stylist | Home · Clients · **Consultations** · You |

- **Create (+) sheet:** role-specific quick actions (New booking, New lead, Add expense, Record payment, Upload work,
  Apply leave…) — every create flow reachable in 2 taps.
- Hide the top bar on scroll down, show on scroll up; bottom bar always visible. Back button and Android predictive
  back behave correctly; edge-to-edge with correct status/navigation bar colours.

### 5.2 Home for every role
Instagram Home pattern: **story rail** (today's brides / my artists / pending approvals / today's vehicles — ring = needs
action, grey = done), then a horizontal row of `IgStatPill`s (3–5 numbers that matter today), then a **"Needs you
today"** feed of `IgFeedCard`s ordered by urgency (Airbnb "Today"). Charts move one level down ("See all"). No more than
one chart above the fold.

### 5.3 Lists (leads, bookings, clients, artists, works, stock, vehicles, expenses, collections, employees…)
Sticky `IgSearchBar` + `IgFilterChips` (with counts) · `IgDayHeader` groups where dates matter · `IgListRow`s · swipe
actions (call / WhatsApp / mark done / archive) · long-press peek · infinite scroll with skeleton rows · pull to refresh
· empty state with one action. Tables become `IgTableAsCards` on phones.

### 5.4 Every record is a profile (client, bride, lead, booking, artist, employee, vehicle, driver)
`IgProfileHeader` (photo, 3 stats e.g. *Bookings · Paid · Due*, name, event date, tags) · 2–3 action buttons
(Call · WhatsApp · Edit) · highlights (trial, makeup, reception…) · `IgTabStrip` (Details · Timeline · Photos · Money) ·
sticky primary action at the bottom. Edit in place where possible. `manage_booking_screen` (6,468 lines) gets this first.

### 5.5 Calendar (`calendar_screen.dart`, trials calendar, content calendar)
Week strip on top (swipe weeks), agenda list below grouped by day, coloured left edge by status, tap = peek sheet,
"Today" jump, month view as a sheet. Fresha / Booksy are the references.

### 5.6 Forms (add booking, quote builder, expenses, leave, recruitment, EOD reports…)
Full-screen page or tall sheet; one column; grouped sections with small headers; long forms split into steps with a
progress bar; sticky Save at the bottom above the keyboard; correct keyboard types (phone, number, ₹); inline
validation messages in plain words; date/time pickers as sheets; never lose typed data (keep the dirty guards).

### 5.7 Activity, Messages, Mail
**Activity** = Instagram's notification list: grouped Today / This week / Earlier, avatar + one sentence + time + one
action button (Approve, View). **Messages** = client chat inbox like DMs: avatar, name, last line, time, unread dot;
thread with bubbles, media, quick replies. Mail follows the same list pattern.

### 5.8 Media (portfolio, client media, reels, stories)
3-column grid (`feed_tile` 9:16), full-screen viewer with swipe, upload as a sheet with progress, protected photos stay
protected. Reels home stays as it is, only aligned to tokens.

### 5.9 Money (artist finance, collections, payslips, invoices, fleet expenses)
One big balance number at the top (`IgMoney`, 28 px), paid/due split, list of entries with `IgDayHeader`, filters as chips,
PDF/share as a ⋯ action. PhonePe Business is the reference.

### 5.10 States everywhere
Skeleton first load, inline small spinner only for refresh, empty state, error state with Retry, offline banner,
success toast, optimistic updates with undo where safe. No full-screen spinner on any redesigned phone screen.

### 5.11 Copy (`ux-copy`)
Short, human, verb-first buttons ("Save booking", not "Submit"). Same word for the same thing everywhere (pick one:
"Client" or "Bride", "Booking" or "Event"). Ask me when unsure.

---

## 6. Phases — stop after each one for my review

The app is too big to redesign at once. Work **top-down by traffic**: theme + shell first (improves everything), then
the screens each role uses most. **Do not reformat or "clean up" screens you are not redesigning.**

**Phase 0 · Audit and baseline (no code changes, Plan mode).**
1. Ask me for one test login per role. Never write passwords into files, commits or screenshots' file names.
2. Build web and take the baseline screenshot set with `tool/shots.sh baseline`: every bottom tab + the 3 most-used inner
   screens per role at 360/390/430, plus the same screens at 1440×900 and 1024×768.
3. **Desktop safety net:** add golden tests for ~15 key desktop screens (1440×900) now, before any change, so later
   phases prove desktop did not move.
4. Run `usability-audit` + `accessibility-review`. Write `docs/MOBILE_UX_AUDIT.md`: section 5.0, then the top 30
   problems ranked by severity × frequency, each with screen, file and fix. Correct section 1's numbers.
5. Make a **screen inventory** `docs/MOBILE_SCREEN_INVENTORY.md`: every route reachable on a phone per role, its file,
   lines, tier (**A** = daily, **B** = weekly, **C** = rare) and status (todo / done). Tier A first.
6. Propose the final tab map and the "You" grouping. **Wait for my yes.**

**Phase 1 · Tokens, phone theme, `Ig` kit.** Load `frontend-design` first and write a one-paragraph art direction.
Build `tokens.dart`, `mobile_theme.dart`, `widgets/ig_*.dart`, extract story/avatar/highlights from portfolio,
`/design-kit` route, `CrmTheme`/`Mkt` mapping on phones, widget + golden tests, the check script.

**Phase 2 · Shell.** Top bar, bottom nav, Create sheet, "You" screen, Activity entry, hide-on-scroll, system bars, back
behaviour — all 13 roles. Re-run the CUJs.

**Phase 3 · Home** for every role (5.2).

**Phase 4 · Lists and records** (5.3, 5.4), Tier A first: sales leads → manage booking → bookings list → clients →
artist works → accounts collections → the rest.

**Phase 5 · Calendar, forms, sheets** (5.5, 5.6) and the adaptive-dialog helper at all phone call sites of Tier A/B.

**Phase 6 · Activity, messages, mail, media, money** (5.7–5.9).

**Phase 7 · States, motion, haptics, images** (5.10): skeletons, toasts, Hero, haptics, image caching (ask before adding
`cached_network_image`).

**Phase 8 · Accessibility and polish.** Semantics labels on every icon button, 4.5:1 contrast, text scale 1.3× with no
overflow at 360 px, focus order, reduced motion, 44-px targets, test on a real mid-range Android in profile mode
(60 fps scroll on the busiest list). Optional dark theme behind a setting.

**Phase 9 · Clean-up and docs.** In every file you touched, replace hard-coded colours/sizes/radii with tokens; move
the phone widgets out of the giant files into `…/mobile/` sub-files; write `docs/MOBILE_DESIGN_SYSTEM.md` (tokens,
components, do/don't with screenshots); run `design-handoff` and `ux-review` for a final HTML report.

### The per-screen loop (use it for every screen in Phases 3–6)
1. Screenshot the screen at 390×844 and 360×800. Write 3 lines: who uses it, their job here, the top 3 problems.
2. Name the reference pattern from section 3 you will use.
3. Sketch the new layout in words (top → bottom) and list the `Ig` components. Show me if it changes the flow.
4. Build it inside `if (context.isPhone)` using only tokens and `Ig` components. Keep every Key, provider and callback.
5. `dart format` · `flutter analyze` · related tests · check script.
6. Screenshot again, run `design-critique` on before vs after, fix anything rated weak.
7. Check the desktop golden for that screen still passes. Mark it done in the inventory and progress file. Commit.

**After every phase:** `tool/shots.sh after-phase-N`, a before/after table in the progress file, `design-critique` on
changed screens, `cuj-audit` on the journeys, `code-review` on the diff, desktop goldens green, and a list of what is
not finished. Then stop and wait for me.

---

## 7. Hard rules

1. **Phone only.** Every change sits behind `context.isPhone` or the phone theme. Desktop/tablet goldens and screenshots
   must match the baseline.
2. **UI only.** Do not touch providers, services, models, API calls, route paths, `isRouteAllowed`, role or workspace
   gating. If an idea needs new data or a new endpoint, stop and ask.
3. **Keep every widget `Key` and every route.** All tests stay green. If a test fails only because it checked old
   visuals, explain why before changing it.
4. Branch `feat/mobile-instagram-ui` (sub-branches per phase). Small commits, one concern each, clear messages.
   Never force-push. Never commit `.env*`, build folders, zips, PDFs or backups.
5. After each step: `dart format`, `flutter analyze` (no new warnings), `flutter test`, the check script.
6. **No new packages without asking.** Candidates I may approve: `cached_network_image`, `flutter_animate`.
7. Performance: `const`, slivers / `ListView.builder`, sized thumbnails (`cacheWidth`), `ref.watch(provider.select(...))`,
   no work in `build`. 60 fps on a mid-range Android.
8. Don't copy Instagram's logo, icons, name, gradient or exact screens — borrow **patterns**, keep Team N's brand.
9. Don't guess business rules or what a role needs — ask me.
10. Don't refactor giant files beyond extracting the phone widgets you are redesigning.
11. Never say something works without a screenshot or a passing test to show it.

---

## 8. Definition of done
- Every Tier A and B screen for every role uses the new shell, kit and tokens on phones; Tier C at least gets the theme
  mapping and no overflow.
- Usability audit: 0 issues at severity 3+. Accessibility: WCAG 2.1 AA on every redesigned screen.
- No full-page `CircularProgressIndicator` and no `AlertDialog` on redesigned phone screens.
- No hard-coded colours, font sizes or radii in phone widgets (check script passes).
- `flutter analyze` clean, all tests green, widget + golden tests for the whole `Ig` kit, desktop goldens unchanged.
- `docs/MOBILE_UX_AUDIT.md`, `MOBILE_UX_REFERENCES.md`, `MOBILE_SCREEN_INVENTORY.md`, `MOBILE_DESIGN_SYSTEM.md` and
  `MOBILE_REDESIGN_PROGRESS.md` written and current.

**Start now with section 2, then Phase 0. First tell me which test logins you need.**
