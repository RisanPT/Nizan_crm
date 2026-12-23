# Artist Portfolio on phones — plan (Part B)

> Phase 0, step 6 of `docs/MOBILE_FIXES_PORTFOLIO_BRIEF.md`. **Nothing here is built yet: it waits for your yes**,
> including the open questions at the end. Desktop and tablet (≥ 600 px) stay exactly as they are.

## 1. Before (baseline screenshots, test artist with 8 works and 12 photos/videos)

Folder `.ux/baseline/artist/` (open `index.html` there): `portfolio__360x800.png`, `portfolio__390x844.png`,
`portfolio__430x932.png`, `portfolio__560x900.png`, each with a `…__bottom.png` scrolled to the end, plus `1024x768` and
`1440x900` for the desktop check.

## 2. What is wrong with the current Portfolio on a phone

Seen in `.ux/baseline/artist/portfolio__360x800.png` (and 390/430/560):

1. **She can't see her own profile.** Photo, name, role, the 3 numbers and her highlights sit behind the small "SU" circle in
   the top row (a sheet). An Instagram-style profile shows them first.
2. **Fixed top block, then a second scroller.** Search bar + bookmark + profile circle + the pill row stay fixed (~110 px under
   the 56 px app bar) and only the grid scrolls under them: two scroll areas, and less than ¾ of a 360×800 screen shows work.
3. **Pills cut off.** At 360 and 390 the row ends mid-word ("Still t…"); "Rejected" and "Sent back (1)" are off-screen and only
   reached by swiping the row sideways (visible at 560 only). The things she must act on are the least visible.
4. **Opens on "All (12)"**, which mixes her colleagues' works with hers when colleagues have posted; the search box placeholder
   ("Search client, location, or artist…") is about other people's work.
5. **No add button in view** when the company Dropbox isn't connected (the test backend has it off, as live does today): ＋ and
   "Add raw + edited" are hidden then, with nothing telling her why. (Rule unchanged in the redesign; noted for your awareness.)
6. **The help tab sits on the grid's right column** (shared fix S6 in the audit).
7. **Status badges are fine** ("Photos due", "Sent back", "Waiting for CD 90%", lock on protected photos) and the 3-across 9:16
   grid with thin gaps already reads like Instagram: the grid itself is kept, only moved into one scroll view.

## 3. Target layout → existing code

Everything new lives in `lib/features/portfolio/presentation/mobile/` and is used only when `context.isPhone`
(width < 600). `ArtistPortfolioScreen` picks the phone layout or today's layout; today's layout is not edited.

| # | Target (brief §6) | Built from (existing, reused) | Data (existing providers only) |
|---|---|---|---|
| 1 | Top bar: her name left; **＋** (Create) and **⋯** right; white, no maroon block | ＋ → `pickWorkAndSubmit(context, me)` (`submit_work_sheet.dart`), shown only when `me.dropbox` as today. ⋯ → a sheet with today's actions: Saved works (bookmark), Autoplay (`PortfolioAutoplayToggle`), Filter (`showPortfolioFilters`), Instagram handle (`_Header._editHandle`) | `portfolioMeProvider` |
| 2 | Profile header (scrolls away): 86 px avatar with story ring, 3 stats, name + role line, bio from skills, buttons | `MyStoryAvatar` (ring unseen/none from her live stories; its tap already offers View story / Add to story / Change profile photo) · role line = today's `portfolio_role` text · skills via `partLabel` | `PortfolioMe.totalWorks`, `.totalPosts`, `.avgClientScore`, `.clientReviews`, `.skills`, `.artistRole` |
| 3 | Highlights row | `HighlightsRow(employeeId: me.employeeId, mine: true)` — the "New" circle and editor are already in it | `artistStoriesProvider` |
| 4 | Sticky icon tabs: Grid · Videos · To add (badge) · Reviews | New `SliverPersistentHeader` (pinned) + `TabBar`-style strip; selection kept in the screen's state like today's `_view` | counts from `stillToAdd(me)`, `rejectedWorks(me)`, `sentBackVideos(me)` (all already in `portfolio_screen.dart`) |
| 5 | Grid: 3 columns, 1.5 px gaps, 9:16 tiles, video mark, status badges, protected photos | `FeedTile` exactly as `_Feed` builds it today (same badge rules, `locked`, `pending`, `previewId`, menu, keys `portfolio_post_<id>`), placed in a `SliverGrid` with a builder delegate instead of `FeedGrid`'s `Wrap` | `portfolioMeProvider` works → posts (her own only) |
| 5b | Tap → full-screen viewer swiping through the works; long-press → peek | Videos: `showVideoPlayer` with the grid's videos (as `_Feed.playFrom` does today). Photos and the rest: `showWorkDetail`. Long-press: `FeedTile`'s own menu/peek (unchanged) | — |
| 6 | To add tab | `_StillToAdd` rows + the rejected and sent-back lists that today sit behind pills and sheets (`_showRejected`, `_showSentBack`), each row one action (open the work / upload a new version) | same helpers |
| 7 | Reviews tab | `ReviewsList(reviews, own: true)` content, restyled as a plain list (avatar, name, stars, text, date, hairlines) in a phone-only widget; desktop keeps `ReviewsList` | `myReviewsProvider` |

Build rules I will follow: one `CustomScrollView` (header and highlights as slivers, pinned tab strip, `SliverGrid` with
`SliverChildBuilderDelegate`), so there are no nested scrollers; `RefreshIndicator` → `refreshPortfolioScreens(ref)`; a skeleton grid
while loading (no full-screen spinner); "No work yet" + Add work when empty; `AppErrorView` + Retry on error; `Hero` from tile to
viewer; `HapticFeedback.selectionClick` on tab change and `lightImpact` on long-press; `cacheWidth` on grid pictures; `Semantics`
labels on icon buttons and tiles; works at 360/390/430/560 px and text scale 1.3. Colours, sizes and radii go in
`mobile/tokens.dart` (checked by `tool/check_mobile_tokens.sh`): white ground, hairline #EFEFEF, text #0F0F0F / #737373,
maroon #601A29 only for the primary button and the selected tab, gold #C9A66B only on the story/highlight accents.

## 4. The 3 numbers in the header

**Works · Posts · Rating**: `PortfolioMe.totalWorks`, `PortfolioMe.totalPosts`, and `PortfolioMe.avgClientScore` shown as
"4.5★" with "Rating" under it (its count, `clientReviews`, goes in the label: "4 reviews"). These are the same three numbers the
header shows today; no new data.

## 5. Keys and tests

15+ tests already pump the Portfolio at 390×844 (`test/portfolio_submission_test.dart`, `portfolio_training_test.dart`,
`portfolio_rejection_test.dart`, `reel_reviews_test.dart`, `artist_portfolio_test.dart`). Every key they use stays reachable on a
phone with the same behaviour:

| Key | Today (phone) | After (phone) |
|---|---|---|
| `portfolio_screen` | Scaffold | Scaffold |
| `portfolio_submit` | ＋ icon at the top | ＋ in the top bar |
| `portfolio_add_raw_edited` | first pill | primary **Add work** button in the header |
| `portfolio_post_<id>`, `others_post_<id>` | grid tiles | grid tiles (her own); colleagues' in Explore (question 1) |
| `portfolio_name`, `portfolio_role`, `portfolio_instagram`, `my_story_avatar` | profile sheet | header |
| `portfolio_still_to_add_pill`, `portfolio_still_to_add`, `portfolio_work_<id>` | pill → sheet | To add tab (the pill key moves to the tab) |
| `portfolio_rejected_pill` / `portfolio_sent_back_pill` and their sheets | pills | To add tab sections |
| `portfolio_tab_all/works/others/reviews`, `portfolio_search`, `portfolio_filter`, `portfolio_saved`, `portfolio_autoplay` | pills / top row | tab strip, ⋯ sheet, Explore (question 1) |

If a test only checked the old phone look (for example "the pill row scrolls sideways"), I will say which and why before
changing it.

## 6. Open questions — answered 18 Dec 2026: every proposal below approved (see the progress doc, "Decisions")

1. **Colleagues' works.** Today the phone opens on "All" (her works mixed with her colleagues') with a search bar and an
   "Other Artists" pill. An Instagram profile shows only her. **Proposal:** a search icon in the top bar opens today's view (search +
   All · Other Artists · filters) as its own page, unchanged; the profile shows only her works. OK?
2. **The 3 numbers:** Works · Posts · Rating (section 4). OK?
3. **"Edit profile" and "Share" buttons.** Edit profile = a sheet with the two things she can edit today (profile photo, Instagram
   handle). Share = share her Instagram profile link (`instagram.com/<handle>`) with the phone's share sheet (`share_plus`, already
   in the app); hidden when she has no handle. OK, or leave Share out?
4. **Videos tab:** her own videos only (a filter of the grid). OK?

## 7. Notes from the baseline screenshots

- Test artist: 8 finished works, 12 posts (10 published, 1 submitted, 1 sent back), 4 client reviews (avg 4.5), 3 head reviews,
  no live stories, Dropbox off. Pictures are local gradient placeholders, so photo detail isn't judged here.
- 1024×768 and 1440×900 shots of `/portfolio` are the desktop reference; the desktop golden test (Phase 0 step 3) locks them before
  any change, and Phase 3 re-runs both.
- For Phase 3 screenshots with ＋ / Add work visible, the test backend needs a "Dropbox connected" flag without reaching
  Dropbox. I'll look for a safe local switch first and ask before changing anything in the backend copy's behaviour.
