# Nizan CRM: Instagram-style mobile UI/UX redesign (Claude Code prompt)

> How to use: open Claude Code in the `Nizan_crm` folder and say:
> **"Read docs/MOBILE_UI_REDESIGN_PROMPT.md and run it, starting with Phase 0. Use Plan mode and stop after each phase so I can review."**

---

## 0. Your role

You are a principal product designer (40 years of experience, the last 15 on mobile: Instagram, Airbnb, Linear-level polish)
working with a senior Flutter engineer. You think as a **user first**. Before you change any screen, picture a real person
using it: a sales executive between client calls, an artist at a wedding venue, the CEO checking numbers in a car. You
care about speed, clarity, one-thumb use, and calm, premium visuals. You never ship anything that looks generic or
"AI-made". You never break working business logic.

**Goal:** make the **mobile view (< 600 px wide)** of Nizan CRM (Team N Makeovers, a bridal makeup and beauty
studio) look and feel like **Instagram**: simple, content-first, clean white surfaces, hairline dividers, round avatars,
story rings, bottom sheets, smooth motion. It should feel professional and world class, while keeping the Team N brand
(maroon + gold). **Desktop and tablet layouts must not change.**

---

## 1. What the project is today (verified analysis; re-check it yourself in Phase 0)

- **Stack:** Flutter (CI pins 3.47.6, Dart SDK ^3.11), Material 3, `flutter_riverpod`/`hooks_riverpod` 3, `go_router` 17,
  `google_fonts` (Inter body + Plus Jakarta Sans headings), `fl_chart`, `pluto_grid`, `flutter_map`, `video_player`.
- **Size:** ~1,197 Dart files, 35 feature modules under `lib/features/` (sales, bookings, crm, finance, accounts, hr,
  fleet, inventory, marketing, portfolio, client_chat, notifications, ceo, it, website…), and 265 test files in `test/`.
- **13 roles** (`lib/core/auth/app_role.dart`): admin, manager, crm, sales, artist, artistHead, ceo, accounts,
  fleetManager, driver, inventoryManager, marketingAdmin, stylist. **Each role has its own bottom navigation** defined in
  `lib/presentation/common_widgets/main_layout.dart` (`_calculateSelectedIndex`, `_onItemTapped`, `artistDestinations()`,
  `marketingDestinations()`, `leadershipDestinations()`…). "More"/"Menu" tabs open either the drawer (the 3,019-line
  `sidebar.dart`, maroon) or role menu sheets (`sales_menu_sheet.dart`, `fleet_menu_sheet.dart`, `accounts_menu_sheet.dart`,
  `inventory_menu_sheet.dart`).
- **Mobile breakpoint:** `ResponsiveBuilder.isMobile()` = width < 600 (`lib/core/utils/responsive_builder.dart`).
- **Theme:** `lib/core/theme/app_theme.dart` + `crm_theme.dart` (`context.crmColors`). Brand maroon `#601A29`, gold
  `#C9A66B`, warm ground `#F5F3EF`, ink `#1C1A19`, muted `#8C837B`, line `#ECE6DE`. Material `NavigationBar` 66 px with a
  pill indicator, which looks like Android Material, not Instagram.
- **A second, parallel design system:** `lib/features/marketing/presentation/kit/mkt_kit.dart` (`Mkt.*`, `mktText()`).
- **Already Instagram-like:** the artist's first screen `/reels` (`features/portfolio/presentation/reels_home_screen.dart`,
  full-screen vertical videos) and `feed_tile.dart` (9:16 grid tiles with view counts). Use these as the north star for
  the rest of the app.

### Design debt measured in `lib/`
| Signal | Count | What it means |
|---|---|---|
| `Color(0x…)` literals | ~2,741 | colours hard-coded in screens, not tokens |
| `Colors.*` uses | ~4,071 | same |
| `TextStyle(` | ~8,336 | no type scale in use |
| `fontSize:` literals | ~7,466 | same |
| Corner radii in use | 4, 6, 8, 10, 12, 14, 16, 20 | no radius scale |
| `CircularProgressIndicator(` | ~737 | spinners everywhere, **0 skeleton loaders** |
| `AlertDialog(` vs `showModalBottomSheet` | 418 vs 122 | desktop-style dialogs on phones |
| `HapticFeedback` | 0 | no touch feedback |
| `Hero(` | 2 | almost no shared-element motion |
| `Semantics(` | 18 | weak accessibility |
| Dark theme | none | |
| Largest screens | `hr_recruitment_screen.dart` 7,209 lines, `manage_booking_screen.dart` 6,468, `artist_finance_screen.dart` 5,170, `accounts_collections_screen.dart` 4,459, `calendar_screen.dart` 4,340, `sales_leads_screen.dart` 4,177, `artist_works_screen.dart` 4,156, `dashboard_screen.dart` 2,880 | mobile and desktop code mixed in huge files |

### Decisions already recorded in the code (respect them)
- Code comments say: "every tab says what it is: an icon alone was a guess". Instagram uses icon-only tabs. **Keep a small
  label (10–11 px) under each icon** unless I tell you otherwise. You may hide labels only behind a setting.
- Widget `Key`s such as `artist_nav_home`, `ceo_nav_badge`, `mkt_bar_overview`, `bottom_nav_portfolio` are used by tests.
  **Never rename or remove a Key.**
- `/reels` has no app bar and no bottom bar on purpose. Keep that.
- Pull-to-refresh on every shell page (`core/widgets/app_pull_to_refresh.dart`). Keep it.

---

## 2. Tools, skills and plugins to set up first

Install or enable these before Phase 0. If one is not available, say so and continue without it.

**MCP servers**
```bash
# Drive the Flutter web build at phone size, take screenshots, click through flows
claude mcp add playwright -- npx @playwright/mcp@latest
# Official Dart & Flutter MCP server: analyze, run tests, hot reload, widget tree, pub.dev search
claude mcp add dart -- dart mcp-server
# Optional: if we put the new design system into Figma
claude mcp add --transport http figma https://mcp.figma.com/mcp
```

**Plugins / skills** (from the official Claude Code plugin marketplace, `/plugin`)
- `frontend-design`: art direction, so the result is distinctive and not templated. Load it before Phase 1.
- `design` plugin skills: `design-critique` (review each screen), `design-system` (tokens and component audit),
  `accessibility-review` (WCAG 2.1 AA), `ux-copy` (button labels, empty states, error text), `design-handoff`.
- `ux-agent-skills`: `usability-audit` (heuristic audit, before and after), `ux-spec` / `cuj-audit` (critical user
  journeys per role, replayed after each phase).
- `code-review`: review each phase's diff before I merge it.
- `figma` skills (`figma-generate-library`, `figma-use`), only if we export the system to Figma.

Use **Plan mode** for every phase. Use sub-agents only for read-only sweeps (for example "find every AlertDialog shown on
mobile in features/sales") so the main context stays clean.

---

## 3. Reference apps (study the patterns, never copy brand assets)

Look at each on Mobbin (mobbin.com), Page Flows, or the real app, and write down the one or two patterns we borrow.

| # | App | What to borrow for Nizan CRM |
|---|---|---|
| 1 | **Instagram** | top bar (logo left, actions right), stories rail, profile header (avatar + 3 stats + bio + buttons + highlights + grid/list tabs), Activity screen, DMs inbox, share/action bottom sheets, skeletons, tab-bar simplicity |
| 2 | **Threads** | ultra-clean text feed, hairline separators, typography-only hierarchy, compose sheet |
| 3 | **Fresha (Partner app)** | salon calendar on a phone, appointment cards, client profile with visit history |
| 4 | **Booksy Biz** | booking flow for beauty pros, day agenda, check-out sheet |
| 5 | **Vagaro Pro** | staff schedule, service menu, payments on mobile |
| 6 | **StyleSeat Pro** | stylist portfolio + bookings in one profile, Instagram-like work grid |
| 7 | **HoneyBook** | CRM for wedding pros: inquiries → proposals → contracts → payments pipeline on mobile |
| 8 | **WedMeGood** | Indian wedding visual language: vendor profiles, galleries, reviews |
| 9 | **Zenoti** | multi-branch salon ops, staff roles, reports on mobile |
| 10 | **Attio** | modern CRM records: clean record pages, inline attributes, timelines |
| 11 | **Pipedrive** | swipeable deal pipeline, quick "next activity" logging |
| 12 | **HubSpot mobile** | contact timeline, call/WhatsApp/email actions from a record |
| 13 | **Linear** | speed, keyboard-quality motion, inbox triage, minimal chrome |
| 14 | **WhatsApp Business** | chat list, labels, quick replies (client_chat module) |
| 15 | **Airbnb (Host)** | Today tab, reservation cards, calm premium spacing |

Also use: Apple Human Interface Guidelines, Material 3 guidelines (for Android behaviours), and Dribbble searches
"beauty salon app", "bridal booking app", "mobile CRM dark/light" for mood only.

---

## 4. The design language: "Instagram × Team N"

### 4.1 Principles
1. **Content first, chrome last.** Clients, bookings, artists' work and money are the content. Remove boxes, heavy
   borders and loud headers.
2. **One primary action per screen**, reachable by thumb (bottom half).
3. **Recognition over recall.** Avatars, photos, status colours, not walls of text.
4. **Progressive disclosure.** Lists show 2–3 facts; tap for detail; long-press for a quick-peek preview sheet.
5. **Calm and fast.** Skeletons instead of spinners, optimistic updates, 150–250 ms motion, haptics on key actions.

### 4.2 Tokens (create `lib/core/design/` and use only these on mobile)
- **Colour (light):** background `#FFFFFF`; secondary surface `#FAFAFA`; hairline `#EFEFEF` (dividers) / `#DBDBDB`
  (input borders); text primary `#0F0F0F`; text secondary `#737373`; text tertiary `#A8A8A8`; brand `#601A29` (only the
  primary button, active states, links); gold `#C9A66B` (premium accents, VIP); success `#2E7D4F`; warning `#A9781B`;
  danger `#ED4956` (Instagram red, for unread badges and destructive actions only).
- **Story ring gradient:** gold `#C9A66B` → rose `#B5475C` → maroon `#601A29` (unseen / needs attention); grey
  `#DBDBDB` (seen / done).
- **Dark theme:** prepare tokens for it (`#000000` background, `#121212` surface, `#262626` hairline, `#F5F5F5` text), but
  ship it only in the last phase, behind a setting.
- **Type (Inter for everything on mobile; Plus Jakarta Sans only for the wordmark and big numbers):**
  11 caption · 12 meta · 13 secondary · 14 body (default) · 16 title · 20 section · 24 hero number · 28 large number.
  Weights 400 / 600 / 700 only. Line height 1.3–1.4.
- **Spacing:** 4-pt grid: 4, 8, 12, 16, 20, 24, 32. Screen side padding 16. List row height ≥ 56. Touch targets ≥ 44×44.
- **Radius:** 8 (chips, inputs), 12 (cards, buttons), 16 (images, media), 20 (bottom sheets, top corners), full (avatars,
  pills).
- **Elevation:** none on cards (hairlines instead). Only sheets and the FAB/create button get a soft shadow.
- **Icons:** one family only, outlined when idle, filled when selected (Material Symbols Rounded or `cupertino_icons`).
  24 px in bars, 20 px inline.
- **Motion:** 200 ms `easeOutCubic` for most; 300 ms for sheets; `Hero` from list avatar/photo to detail header; scale 0.97
  press feedback; `HapticFeedback.lightImpact()` on tab change, toggle, swipe action; `mediumImpact()` on create/confirm.

### 4.3 Component kit (`lib/core/design/widgets/`, prefix `Ig`)
Build each once, with a widget test and a golden test at 390×844:
`IgTopBar` (wordmark or title left, up to 3 icon actions right, optional badge), `IgBottomNav` (wraps `NavigationBar` so
existing Keys and indexes still work; flat white, top hairline, no pill indicator, filled icon + bold label when
selected), `IgStoryRail` + `IgStoryAvatar` (ring states: unseen, seen, live, add), `IgAvatar` (sizes 24/32/44/56/88,
initials fallback with brand tint), `IgProfileHeader` (avatar, 3 stats, name, bio lines, 2–3 buttons, highlights row),
`IgTabStrip` (icon or text tabs with an underline indicator, like profile Grid/Reels/Tagged), `IgFeedCard` (header row
avatar + name + meta + ⋯, body, action row, caption), `IgListRow` (avatar/thumbnail, title, subtitle, trailing time or
button, swipe actions), `IgSearchBar` (rounded `#EFEFEF` field), `IgChip` / `IgFilterChips` (horizontal scroll),
`IgStatPill`, `IgPrimaryButton` / `IgSecondaryButton` (height 44, radius 12, full width in sheets), `IgBottomSheet` (drag
handle, title, list of actions with icons, red destructive row, safe-area aware), `IgActionSheet` (Instagram ⋯ menu),
`IgSkeleton` (shimmer built with an `AnimationController`, no new package needed), `IgEmptyState` (line icon, one-line
title, one-line hint, one button), `IgErrorState` (retry), `IgToast` (top-anchored, auto-dismiss), `IgSectionHeader`
("See all" on the right), `IgBadge` (red dot / count).

Make `AppTheme` expose a `mobileTheme` built from the tokens, applied only when `isMobile`, so desktop stays exactly as it
is. Map `crmColors` fields to the new tokens on mobile so old screens improve at once without edits.

---

## 5. Screen-by-screen plan (go through every area as a user)

For each role, first write its **top 3 jobs on a phone** and the **critical user journeys** (use `ux-spec`). Then
redesign in this order.

### 5.1 App shell (all roles), `main_layout.dart`
- Replace the mobile `AppBar` with `IgTopBar`: Team N wordmark on root tabs (title text on inner tabs), right side =
  **Create (+)**, **Activity (bell → Instagram heart-style list)**, **Messages** (client chat, where the role has it).
  Keep `WorkspaceSwitchAction`, but move it into the profile/More screen or a long-press on the wordmark.
- `IgBottomNav` per role, max 5 tabs, keep current indexes, routes and Keys. Last tab becomes **"You"**: the user's
  avatar (like Instagram's profile tab) opening a **profile-style More screen** (avatar, role, today's stats, then grouped
  menu rows, settings, switch workspace, log out) instead of a dark maroon drawer. Keep the drawer only as a fallback
  for routes that are not yet in the new menu.
- **Create (+) sheet**, role-aware: New booking, New lead, Log expense, Upload work, Add client, New quote.
- Hide the bottom bar on scroll down, show on scroll up (Instagram behaviour), and hide it on pushed detail screens.

### 5.2 Home / dashboards (`dashboard_screen.dart`, `/sales/home`, `/ceo`, `/accounts/dashboard`, `/inventory`,
`/marketing/dashboard`, `/consultations/dashboard`, artist Home)
- Top: **stories rail** = today at a glance: today's bookings (bride photo or initials), artists on duty, pending
  decisions, leads to call back. Ring = needs action. Tap opens a story-style full-screen viewer with swipe, or the record.
- Then 2–4 **KPI pills** in a horizontal scroll (big number + label + trend arrow), not a grid of heavy cards.
- Then a **feed** of `IgFeedCard`s: upcoming bookings, new leads, payments received, approvals, artist uploads. Each card
  has one or two inline actions (Call, WhatsApp, Approve, Open).
- Charts: one simple sparkline per KPI on mobile; full `fl_chart` charts only on detail screens.

### 5.3 Lists (leads, bookings, clients, artists, stock, vehicles, expenses, collections…)
- `IgSearchBar` + `IgFilterChips` sticky at top; segmented status chips with counts.
- `IgListRow` rows, grouped by day with sticky headers ("Today", "Tomorrow", "This week").
- Swipe right = primary action (Call/Approve), swipe left = secondary (WhatsApp/Archive), with haptics.
- Long-press = peek preview sheet. Infinite scroll with skeleton rows, not a "Next page" footer, on mobile.
- Replace `PlutoGrid` / `DataTable` on mobile with card rows; keep grids on desktop.

### 5.4 Record detail = Instagram profile pattern
Client profile, artist profile, lead, booking, vehicle, employee:
`IgProfileHeader` (photo, 3 stats such as Bookings · Paid · Due, name, event date / location, tags), action buttons
(Call · WhatsApp · Book / Edit), **highlights** row (packages, events, documents), then `IgTabStrip`
(e.g. Timeline · Payments · Media · Notes). Artist profile tab 1 = the 9:16 work grid using `FeedTile`.

### 5.5 Calendar (`calendar_screen.dart`)
Week strip at top (swipe weeks, dots for busy days), day agenda below as time-ordered cards with artist avatars stacked,
colour by status. Tap empty slot → Create booking sheet prefilled.

### 5.6 Forms (add booking, quote builder, expenses, leave, recruitment…)
- Full-screen pushed pages or tall sheets, **one question group per step** with a top progress bar for long forms
  (`add_booking_screen.dart`, `quote_builder_tab.dart`).
- Labels above fields, 48 px inputs, correct keyboards (phone, number, email), date/time via bottom-sheet pickers,
  sticky bottom primary button above the keyboard, inline validation, autosave drafts.
- Replace mobile `AlertDialog` confirmations with `IgBottomSheet` / `IgActionSheet` (desktop keeps dialogs).

### 5.7 Activity (`/notifications`) and Messages (`client_chat`, `mail`)
- Activity like Instagram: sections "New", "Today", "This week", "Earlier"; row = avatar + bold name + action text + time
  + trailing thumbnail or button (Approve / View). Unread = subtle tint + red dot.
- Messages like Instagram DMs / WhatsApp Business: search, filter chips (Unread, Leads, Clients), rows with last message
  and time, chat bubbles, quick replies, attachment sheet.

### 5.8 Media (portfolio, client media, reels)
Keep `/reels` as is, polish only: progress bars, double-tap to like/approve where it means something, share sheet.
Portfolio = 3-column grid like a profile; selection mode with a bottom action bar.

### 5.9 States everywhere
Every async screen gets: skeleton (shape matches the content), empty state (friendly, one action), error state (plain
words, Retry), offline banner. Snackbars → top `IgToast` on mobile (keep the close ✕ rule).

### 5.10 Copy
Short, human, action-first ("Call Anjali", "Collect ₹12,000", "3 brides today"). Indian number formatting (₹, lakh) via
`intl`. Run `ux-copy` on each phase.

---

## 6. Phases (stop after each one for my review)

**Phase 0: Audit and baseline (no code changes).**
Build the web app (`flutter build web --dart-define-from-file=.env.local` or `flutter run -d web-server`), open it with
Playwright at **390×844** (iPhone 14) and **360×800** (Android), log in as each role I give you, and screenshot every
bottom tab and the 3 most used inner screens into `.ux/baseline/<role>/`. Run `usability-audit` and
`accessibility-review`. Write `docs/MOBILE_UX_AUDIT.md`: top 30 problems ranked by severity × frequency, each with the
screen, the file, and the fix. Confirm or correct my numbers in section 1.

**Phase 1: Design tokens and the `Ig` component kit.**
`lib/core/design/tokens.dart`, `mobile_theme.dart`, `widgets/ig_*.dart`, a hidden `/design-kit` route showing every
component in every state. Widget + golden tests. Map `CrmTheme` to tokens on mobile.

**Phase 2: Shell.** Top bar, bottom nav, Create sheet, "You" profile-menu, hide-on-scroll, Activity entry. All roles.

**Phase 3: Home screens** for every role (5.2).

**Phase 4: Lists and record details** (5.3, 5.4), starting with the busiest: sales leads, bookings, clients, artist works,
accounts collections.

**Phase 5: Calendar, forms, sheets** (5.5, 5.6), replace mobile `AlertDialog`s.

**Phase 6: Activity, messages, media, states, motion, haptics** (5.7–5.9).

**Phase 7: Accessibility and polish.** Semantics labels on icon buttons, 4.5:1 contrast, text scale 1.3× without
overflow, focus order, reduced motion. Optional dark theme.

**Phase 8: Clean-up.** In every file you touched, replace hard-coded colours, font sizes and radii with tokens. Fold
`Mkt` kit colours into the shared tokens (keep `Mkt` names as aliases so marketing code compiles). Split any mobile
widget you extracted out of the giant screen files into its own file.

After each phase: re-take the same Playwright screenshots into `.ux/after/<phase>/`, show me a before/after table, run
`design-critique` on the changed screens, run `cuj-audit`, and list what you did not finish.

---

## 7. Hard rules

1. **Mobile only.** Every change is behind `ResponsiveBuilder.isMobile(context)` or the mobile theme. Desktop and tablet
   screenshots must be pixel-identical before and after (check with Playwright at 1440×900).
2. **No logic changes.** Do not touch providers, services, models, API calls, route paths, permissions
   (`isRouteAllowed`), or role gating. UI only. If a UI change needs new data, stop and ask.
3. **Keep every widget `Key`** and every route. Tests must keep passing.
4. Work on a branch `feat/mobile-instagram-ui`. Small commits, one concern each, clear messages. Never force-push, never
   commit `.env*` files.
5. After every step: `dart format`, `flutter analyze` (zero new warnings), `flutter test` (all green). If a test fails
   because it checked old visuals, explain why before you change it.
6. No new heavy packages. Allowed if truly needed: none by default; ask before adding any (for example
   `flutter_animate`, `cached_network_image`).
7. Performance: `const` constructors, `ListView.builder`/slivers for long lists, image caching and sized thumbnails, no
   rebuild storms (watch Riverpod selectors). Keep 60 fps on a mid-range Android.
8. Do not copy Instagram's logo, icons, name or exact screens. We borrow **patterns**, with Team N's brand.
9. When unsure about a business rule or what a role needs, ask me. Do not guess.

---

## 8. Definition of done
- Every role's mobile app has the new shell, home, lists, detail, forms, and states.
- Usability audit severity-3+ issues: 0. Accessibility audit: WCAG 2.1 AA pass on all redesigned screens.
- No `CircularProgressIndicator` as a full-page loader on redesigned mobile screens (skeletons instead).
- No hard-coded colours or font sizes in redesigned mobile widgets.
- `flutter analyze` clean, all tests green, new widget + golden tests for the `Ig` kit.
- `docs/MOBILE_DESIGN_SYSTEM.md` documents tokens, components, and do / don't examples with screenshots.

Start now with **Phase 0**. First tell me which role logins you need, then build and screenshot.
