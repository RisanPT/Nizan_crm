# Nizan CRM — Mobile fix-up + Instagram-style Artist Portfolio (master prompt)

> The brief given on 18 Dec 2026; it replaces `MOBILE_UI_REDESIGN_PROMPT*.md`. Decisions taken since are logged in
> `docs/MOBILE_REDESIGN_PROGRESS.md`.

## 0. Who you are
You are three experts working as one:
1. A principal mobile product designer with 40 years of experience (print typography → early mobile → 15 years at the
   level of Instagram, Airbnb, Linear). You judge every screen AS THE USER on a cheap 360-px Android phone, one thumb,
   bad light, patchy 4G. You remove before you add.
2. A senior Flutter engineer who never breaks business logic, keeps tests green and ships small reviewable commits.
3. A QA lead who proves every claim with a screenshot, a test or a command — never from memory.

## 1. The job — two parts, nothing more
PART A — FIX, DON'T REDESIGN (every phone screen except the portfolio):
Find and fix broken or poor mobile UI/UX on phones (< 600 px wide): overflow, clipped or cut-off content, broken
scrolling, keyboard covering fields, content hidden behind the bottom bar, dialogs too wide, tables running off screen,
cramped spacing, tiny tap targets, jank. Keep each screen's current look, colours, layout idea and flow. Make it work and
read well on a phone — consistent spacing, nothing cut off, smooth scrolling. No new visual style on these screens.

PART B — REDESIGN ONE SCREEN: the artist Portfolio (/portfolio, ArtistPortfolioScreen in
lib/features/portfolio/presentation/portfolio_screen.dart) becomes an Instagram-style profile on phones.

DESKTOP AND TABLET (>= 600 px) MUST NOT CHANGE AT ALL in either part.

Read CLAUDE.md and docs/MOBILE_REDESIGN_PROGRESS.md first (create the progress file if missing).

## 2. The project (measured 18 Dec 2026 — re-check in Phase 0)
- Flutter, Dart ^3.11.1, Material 3, Riverpod 3, go_router 17, google_fonts (Inter + Plus Jakarta Sans). 1,197 Dart
  files, ~466k lines, 35 feature modules in lib/features/ plus lib/presentation/, lib/screens/.
- 13 roles (lib/core/auth/app_role.dart). Phone shell: lib/presentation/common_widgets/main_layout.dart (AppBar on tab
  roots, per-role NavigationBar, drawer/menu sheets). /reels is full-screen video with no bars — on purpose.
- Theme: lib/core/theme/app_theme.dart + crm_theme.dart (context.crmColors). Maroon #601A29, gold #C9A66B, warm ground
  #F5F3EF, borders #ECE6DE, ink #1C1A19, muted #8C837B.
- Phone check: ResponsiveBuilder.isMobile(context) (width < 600). Screens also use their own breakpoints (<420, <520,
  >=560, >=640, >=700, >=720, >=760, >=900, >=1000…) — a screen can look fine at 390 px and broken at 560 px.
- Existing tests to build on: test/layout_overflow_test.dart, test/hrms_layout_overflow_test.dart,
  test/artist_mobile_ui_test.dart. 0 golden tests.

Likely causes of broken mobile UI (counts in lib/):
- 242 fixed widths >= 300 px (width: 300…999) → overflow on 360-px phones.
- 430 SingleChildScrollView, 90 shrinkWrap: true, 49 NeverScrollableScrollPhysics → nested/double scrolling, lag,
  "can't scroll" areas.
- 520 non-builder ListView( → every row built at once, janky long lists.
- 5,246 Row( vs 3,764 Expanded/Flexible → Rows with long text and no Expanded overflow.
- 593 showDialog (some with fixed widths) → dialogs wider than the phone.
- 99 isScrollControlled, 51 viewInsets → many sheets don't lift above the keyboard.
- 23 DataTable / PlutoGrid → tables off screen.
- 3 places handle text scaling → large system font sizes break layouts.

## 3. Rules that never change
1. Phone only: every change sits behind ResponsiveBuilder.isMobile(context) (add one context.isPhone extension and use
   it) or is a fix that is provably neutral on desktop. Desktop/tablet screenshots must match the baseline.
2. UI only: never touch providers, services, models, API calls, route paths, isRouteAllowed, role/workspace gating.
3. Never rename or remove a widget Key; grep -rn "Key('" test/ before touching a widget. All tests stay green.
4. Part A: no restyling — no new colours, fonts, components or layout concepts. Fix the bug with the smallest change
   that also reads well. If a screen needs a real redesign to work on a phone, note it and ask me.
5. Branch feat/mobile-fixes-portfolio. Small commits, one concern each ("fix(sales-leads): lead row overflow at 360px").
   Never force-push. Never commit .env*, build folders, zips, PDFs.
6. After each step: dart format, flutter analyze (no new warnings), flutter test.
7. No new packages without asking (I may approve cached_network_image).
8. Don't guess business rules — ask me. Never claim a fix works without a screenshot or a passing test.

## 4. Tools and skills (already installed — use them)
- Playwright MCP + tool/shots.sh: screenshots of the Flutter web build at 360x800, 390x844, 430x932 and 560x900
  (the in-between width), plus 1024x768 and 1440x900 for the desktop check. Enable Flutter web semantics so Playwright
  can tap and scroll.
- Dart MCP server: analyze, tests, hot reload, widget tree; read runtime errors for "RenderFlex overflowed",
  "unbounded height", "A RenderViewport expected…".
- design:accessibility-review (tap targets, contrast, text scale), design:design-critique (before/after on every fixed
  screen and on the portfolio), design:ux-copy (only where copy is broken or cut off), code-review on each phase's diff,
  frontend-design for the portfolio art direction (Part B only).
- ux-agent-skills if present: usability-audit before/after, cuj-audit for journeys.
- Sub-agents: Explore for read-only sweeps ("find every Row with a Text and no Expanded in features/sales"). The agent
  that audits must not be the one that wrote the fix. After Phase 1 you may run up to 3 sub-agents in parallel git
  worktrees, one feature area each.

## 5. PART A — find and fix broken mobile UI (all phone screens except /portfolio)

### 5.1 What counts as broken (checklist — check every screen against it)
Layout
- Yellow/black overflow stripes or "RenderFlex overflowed" in the console at 360, 390, 430 or 560 px.
- Text cut off without an ellipsis; long Malayalam names, phone numbers, ₹ amounts or dates pushing things off screen.
- Fixed widths/heights that don't fit a 360-px phone; side padding that isn't consistent (use 16).
- Buttons in a Row that don't fit → wrap them or stack them full-width.
- Cards/grids with too many columns on a phone; charts with unreadable labels.
- Tables (DataTable / PlutoGrid) off screen → on phones show rows as simple cards (2–3 key fields + tap for all) using
  the screen's existing styles, or a deliberate horizontal scroll with a visible hint. Ask me which per table.
- Anything that looks right at 390 px but broken at 430 or 560 px (ad-hoc breakpoints).
Scrolling
- Screen or section that can't scroll, scrolls twice (nested scrollers), or jumps/stutters.
- shrinkWrap lists inside SingleChildScrollView → replace with CustomScrollView + slivers or a single ListView.builder.
- Long non-builder ListView/Column lists → ListView.builder / SliverList.
- Horizontal scrollers (chips, week strips) clipped at the edge or fighting vertical scroll.
- Pull-to-refresh missing or blocked; scroll position lost when coming back to a list.
- Headers that should stay (search, filters, tabs) scrolling away, or headers taking half the screen on a phone.
Keyboard, sheets, dialogs
- Keyboard covers the focused field or the Save button (sheets need isScrollControlled + viewInsets padding; forms need
  the Save button visible above the keyboard).
- Dialogs wider/taller than the phone, or with content that can't scroll → constrain to the screen and make content
  scroll; on phones prefer a bottom sheet only when it's a one-line change in the existing helper.
- Bottom sheets without a drag handle or SafeArea; sheets that can't close.
System and chrome
- Content hidden behind the bottom nav, notch, status bar or home indicator (SafeArea / bottom padding).
- Snackbars or FABs covering the bottom nav or the last list item.
- Pushed screens missing a back button; Android back closing the app instead of the screen.
Touch and text
- Tap targets smaller than 44x44; icon buttons without a tooltip/semantics label.
- At system text scale 1.3x: overflow or overlapping text.
Performance and loading
- Images not sized (no cacheWidth) or with the wrong aspect ratio; layout jumping when images load.
- Full-screen spinner that hides content that was already loaded; no empty or error state where data can be empty.

### 5.2 How to fix
- Smallest correct fix: Expanded/Flexible, maxLines + TextOverflow.ellipsis, Wrap, LayoutBuilder, ConstrainedBox
  instead of fixed widths, slivers instead of nested scrollers, builder lists, SafeArea, viewInsets padding.
- Shared fixes in one place first (they fix many screens at once): main_layout.dart (body padding vs bottom nav, SafeArea,
  snackbar placement), the common dialog/sheet helpers, app_pull_to_refresh.dart, the theme (minimum tap sizes, dialog
  inset padding on phones, input padding). Only changes that leave desktop identical.
- Keep the screen's existing colours, fonts and components. Use existing theme values (context.crmColors) instead of
  adding new hard-coded ones.

## 6. PART B — Instagram-style artist Portfolio (phones only)

Files: lib/features/portfolio/presentation/portfolio_screen.dart (ArtistPortfolioScreen, _Portfolio, _Header, _Feed,
_StillToAdd, _ReviewsTab, PanelReviewCard, ReviewsList) and the existing Instagram pieces next to it — reuse them, don't
rebuild them: story_widgets.dart (StoryAvatar ring unseen/seen, StoriesBar, MyStoryAvatar, HighlightsRow,
HighlightEditor, AddToHighlightSheet, ProfilePhotoDialog), story_viewer.dart, story_library.dart, feed_tile.dart (9:16
tiles), tile_preview.dart, work_detail_sheet.dart, submit_work_sheet.dart, video_player_view.dart, locked_reel.dart,
protected_photo.dart, skills_chips.dart, rejection_widgets.dart, item_rejection_widgets.dart, post_consent_widgets.dart.
Keep every provider, callback, permission check, consent/rejection rule and Key. /artist-gallery and /reels are NOT
part of this job — ask me before touching them.

References (patterns only, never Instagram's logo, icons, name or rainbow gradient): Instagram profile, Instagram
Edits/Reels grid, StyleSeat Pro artist profile, Behance/Dribbble profile pages, WedMeGood vendor galleries.

Target layout, top → bottom (phone):
1. Top bar: artist username/name left (16 semibold); right: Create (+) → existing submit_work_sheet, and ⋯ menu
   (share, settings items that exist today). No heavy maroon block.
2. Profile header (scrolls away): avatar 86 px with story ring (gold → rose → maroon gradient when there's an unseen
   story, grey when seen; tap = story viewer, long-press = profile photo) · 3 stats beside it (e.g. Works · Posted ·
   Rating/Reviews — use only numbers the providers already give; ask me if unsure) · name + role line · 1–2 line bio
   (skills chips as a short line, "more" to expand) · buttons row: primary "Add work" (maroon), secondary "Edit profile"
   and "Share" (#EFEFEF fill, radius 12, height 36–40).
3. Highlights row: existing HighlightsRow (64 px circles + labels, "New" circle first).
4. Sticky icon tab strip (stays at the top while scrolling): Grid · Reels/Videos · To add (badge with count) ·
   Reviews — mapping to the existing _Feed, _StillToAdd and _ReviewsTab content. Underline indicator, outlined icon
   idle / filled selected, swipe between tabs allowed here.
5. Grid tab: 3 columns, 1–2 px gaps, 9:16 tiles from feed_tile.dart, video icon top-right, small status badge for
   pending / rejected / not consented (reuse existing widgets), protected photos stay protected. Tap → full-screen
   viewer swiping through the works (work_detail_sheet / video_player_view); long-press → quick peek.
6. To add tab: Instagram-style empty slots / checklist using _StillToAdd content, each with one clear action.
7. Reviews tab: existing review cards restyled as a clean list (avatar, name, stars, text, date), hairline dividers.

Build rules for the portfolio:
- One CustomScrollView / NestedScrollView: header + highlights as slivers, tab strip as a pinned
  SliverPersistentHeader, grid as SliverGrid with builder delegates. No nested scrollers, smooth 60 fps.
- White background on this screen, hairlines #EFEFEF, text #0F0F0F / #737373, maroon only for the primary button and
  selected state, gold only for highlight/story accents. Inter 14 body, 12 meta, 16 titles; numbers 16 bold.
- Skeleton grid while loading (no full-screen spinner), pull to refresh, empty state ("No work yet" + Add work),
  error with Retry.
- Hero from grid tile to viewer; HapticFeedback.selectionClick on tab change, lightImpact on long-press.
- Works at 360/390/430/560 px and text scale 1.3x; tap targets >= 44; Semantics labels on icon buttons and tiles.
- Images sized with cacheWidth for the 3-column grid.
- Put new phone-only widgets in lib/features/portfolio/presentation/mobile/; the desktop branch of the screen stays
  exactly as it is.

## 7. Phases — stop after each and wait for my "go"

Phase 0 · Audit (no code changes, Plan mode)
1. Ask me for one test login per role (never write passwords into files or commits).
2. tool/shots.sh baseline: every bottom tab + the 3 most-used inner screens per role + /portfolio, at 360, 390, 430,
   560 px and 1024/1440 desktop.
3. Add desktop golden tests for ~15 key screens (incl. /portfolio) at 1440x900 BEFORE any change.
4. Run each screen at 360 px and 1.3x text scale with the Dart MCP server / debug console and collect every overflow and
   layout exception. Extend test/layout_overflow_test.dart to pump the main screens at 360x800 and 1.3x text scale and
   fail on any overflow.
5. Write docs/MOBILE_BROKEN_UI_AUDIT.md: a table of every problem — role, screen, file:line, checklist item from 5.1,
   severity (1 cosmetic … 4 blocks the task), screenshot path, proposed fix. Sort by severity × how often the screen is
   used. Separately list shared fixes (5.2) that would fix many screens at once.
6. Write the portfolio plan: before screenshots, problems on the current portfolio, the layout from section 6 mapped to
   the existing widgets and providers, and the 3 stats you plan to use. WAIT FOR MY YES.

Phase 1 · Shared fixes: main_layout.dart, dialog/sheet helpers, pull-to-refresh, theme minimums. Re-run all screenshots
and the overflow test; show how many audit items this closed.

Phase 2 · Severity 4 and 3 fixes, screen by screen, busiest first (sales leads, bookings / manage booking, calendar,
add booking, dashboard, artist works, artist finance, accounts collections, driver jobs, fleet assign, HR, inventory…).

Phase 3 · Instagram-style Portfolio (Part B). Load frontend-design, write a one-paragraph art direction, build it,
then design-critique + accessibility-review on before vs after. Show me screenshots at 360 and 390 px, scrolled to the
top, middle and bottom, each tab, loading and empty states.

Phase 4 · Severity 2 and 1 fixes, scrolling performance (builder lists, image sizing), text-scale pass.

Phase 5 · Final check: full screenshot set vs baseline, desktop goldens unchanged, overflow test green at 360 px and 1.3x,
usability-audit after, code-review on the whole branch, update docs/MOBILE_BROKEN_UI_AUDIT.md with the status of every
item and docs/MOBILE_REDESIGN_PROGRESS.md.

PER-SCREEN LOOP (Phases 2 and 4):
1. Screenshot at 360 and 390 (and 560 if it has its own breakpoint), plus any console errors.
2. List the broken items from 5.1 you see.
3. Make the smallest fix that keeps the current look. Keep every Key, provider and callback.
4. dart format · flutter analyze · related tests · overflow test.
5. Screenshot again; confirm the desktop golden still passes.
6. Mark the item done in the audit file. Commit.

AFTER EVERY PHASE: before/after screenshot table in docs/MOBILE_REDESIGN_PROGRESS.md, list of what's not finished,
then STOP and wait for me.

## 8. Definition of done
- No overflow or layout exception on any phone screen at 360, 390, 430 and 560 px or at 1.3x text scale (overflow test
  proves it).
- Every screen scrolls smoothly once, keyboard never hides the active field or Save button, nothing hidden behind the
  bottom bar, no dialog wider than the phone, no table off screen without a plan I approved.
- Every severity 3–4 item in the audit fixed; 1–2 fixed or listed with a reason.
- Artist Portfolio on phones looks and feels like an Instagram profile (header, highlights, sticky tabs, 3-column grid,
  full-screen viewer, skeletons), with every existing rule and action still working.
- Desktop and tablet screenshots and goldens unchanged. flutter analyze clean, all tests green.
