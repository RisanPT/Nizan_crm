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
  Baseline: `.ux/baseline/` (522 sets, 0 failures), contact sheets in `.ux/baseline/_sheets/`.
- `docs/MOBILE_BROKEN_UI_AUDIT.md`: 57 problems (2 × severity 4, 14 × 3, 25 × 2, 16 × 1) + 9 shared fixes + the
  table question.
- `docs/MOBILE_PORTFOLIO_PLAN.md`: before shots, 7 problems, target → existing widgets/providers, the 3 numbers, keys.

## In progress
- Overflow test (`test/layout_overflow_test.dart` extended to 360×800 and 1.3× text) and desktop goldens (`test/goldens/`,
  1440×900): being built in separate worktrees, then reviewed and committed here.

## Next (after your go)
- **Phase 1** shared fixes S1–S9 (audit), each behind `context.isPhone`, with before/after shots and the goldens unchanged.
- **Phase 2** severity 4 and 3 rows, busiest screens first (#1 Artist Head header, #2 booking-request dialog, …).
- **Phase 3** Portfolio (after your yes on the plan's 4 questions).
- **Phase 4** severity 2 and 1, performance, text scale. **Phase 5** final check.

## Open questions
- Portfolio plan §6, questions 1–4.
- Tables on phones: cards or sideways scroll, per table (audit, "Tables reachable on a phone").
- Audit row 41 (page title repeating the app bar title) and row 56 (cut app bar titles): fix or leave?

## Before / after

| Phase | Screen | Before | After | Commit |
|---|---|---|---|---|
| 0 | all | `.ux/baseline/` | — | — |
