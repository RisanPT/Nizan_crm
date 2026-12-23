# Nizan CRM (Flutter app) — notes for Claude

## Project basics
- Team N Makeovers CRM. Flutter, Material 3, Riverpod 3, go_router (`lib/core/routing/app_router.dart`), dio.
- The API URL is compile-time: build or run with `--dart-define-from-file=.env.local` (dev) or `.env.production`
  (release). Without it the app calls `http://localhost:5001/api`.
- Checks: `flutter analyze lib`, `flutter test`.

## Mobile UI rules (branch `feat/mobile-fixes-portfolio`)
**Read `docs/MOBILE_REDESIGN_PROGRESS.md` first in every new session**, and update it at the end of every step.
The brief is `docs/MOBILE_FIXES_PORTFOLIO_BRIEF.md` (Part A: fix broken phone UI without restyling; Part B: an
Instagram-style artist Portfolio on phones). The older `MOBILE_UI_REDESIGN_PROMPT*.md` files are superseded.

1. **Phone only:** width < 600 px, `ResponsiveBuilder.isMobile(context)` (`lib/core/utils/responsive_builder.dart`),
   or a fix that is provably neutral on desktop. Desktop and tablet must not change: the 1024×768 / 1440×900 shots and
   the desktop golden tests must match the baseline.
2. **UI only:** never change providers, services, models, API calls, route paths, `isRouteAllowed`, or role/workspace
   gating. If an idea needs new data or a new endpoint, stop and ask.
3. **Never rename or remove a widget `Key`.** Run `grep -rn "Key('" test/` before touching a widget. All tests stay
   green; if a test fails only because it checked old visuals, explain why before changing it.
4. **Part A = no restyling:** no new colours, fonts, components or layout ideas. Smallest fix that reads well
   (Expanded/Flexible, ellipsis, Wrap, LayoutBuilder, slivers, builder lists, SafeArea, viewInsets). Use existing theme
   values (`context.crmColors`). If a screen needs a real redesign, note it and ask.
5. **Part B (portfolio):** new phone-only widgets go in `lib/features/portfolio/presentation/mobile/`; the desktop
   branch of `portfolio_screen.dart` stays exactly as it is. Reuse the existing story/feed/viewer widgets. Literal
   colours, font sizes and radii go only in a `tokens.dart` file; `tool/check_mobile_tokens.sh` checks every
   `*/mobile/` folder.
6. **No new packages without asking** (pubspec or npm).
7. **After each step:** format, `flutter analyze` (no new issues), `flutter test`, the overflow test, the check script.
   - **Formatting:** 1,333 of the 1,468 Dart files are not `dart format`-clean (measured 18 Dec 2026). Formatting one
     of those rewrites the whole file and buries the real change. So run `dart format` only on new files and on files
     whose committed version is already clean; the PostToolUse hook in `.claude/settings.json` does exactly this. In
     any other file, match the surrounding style by hand. Never format a folder or a glob.
8. **Git:** small commits, one concern each (`fix(sales-leads): lead row overflow at 360px`); never force-push; never
   commit `.env*`, build folders, zips, PDFs or backups. In `.ux/`, only `.ux/cujs/` is committed.
9. Borrow Instagram's **patterns**, never its logo, icons, name, gradient or exact screens. Keep Team N's brand.
10. Don't guess business rules: ask. Never say something works without a screenshot or a passing test.

## Screenshots and test data
- `tool/shots_backend.sh start` runs a throwaway backend copy on :5099 with a local MongoDB on 127.0.0.1:27099,
  seeded with made-up data and one test user per role (logins saved in `.ux/.auth/`, git-ignored). A network guard
  blocks every non-local connection. Never point it at the live database. `tool/shots_backend.sh stop` when done.
- `SHOTS_ENV_FILE=.ux/shots.env tool/shots.sh <folder> all` builds web against it and screenshots every role's routes
  (`tool/shots_routes/<role>.txt`) at 360, 390, 430, 560, 1024 and 1440 px into `.ux/<folder>/<role>/`.

## Flutter agent rules (official)
Flutter retired its single rules file (see `docs/rules/README.md` in flutter/flutter). Its guidance now ships in the
`dart-flutter` plugin (flutter/agent-plugins) as one rule plus skills. Applied here:

- **Hot reload** (the plugin's `flutter-hot-reload` rule): after editing a `.dart` file under `lib/`, connect to the
  running app through the Dart MCP server (`dtd` → `listDtdUris` → `connect`) and call `hot_reload`. Use
  `hot_restart` when `initState`, global/static state or `main()` changed. Skip it for edits outside `lib/` (tests,
  tools) and for comment- or whitespace-only changes. Never stop the user's own `flutter run`.
- **Use the plugin's skills** when they fit: `flutter-build-responsive-layout`, `flutter-fix-layout-issues`,
  `flutter-add-widget-test`, `flutter-add-widget-preview`, `dart-use-pattern-matching`, `dart-run-static-analysis`.
  In this repo, only analyze: never run `dart fix --apply` on the whole project (it would touch hundreds of files).
- **Project conventions win** over generic advice: Riverpod (not Provider/ChangeNotifier), go_router, and the
  packages already in `pubspec.yaml`.
