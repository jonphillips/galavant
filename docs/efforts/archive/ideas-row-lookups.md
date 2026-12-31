# Effort — Rating an idea is quick in a big library

Status: Ready
Summary: Rating an idea and opening Ideas are much faster in a big library. The list builds its lookups once instead of once per row. Nothing looks different.

Takes `docs/bugs.md` **ideas-rows-rebuild-lookups**. Related: jon-platform's
[live-query audit](https://github.com/jonphillips/jon-platform/blob/main/docs/reviews/2026-12-30-live-query-cost.md),
finding 7, and `swift-style.md`'s rule "A row never reads a computed property that walks the library".

## Why

Each `IdeaRow` in `IdeasScreen.ideaRows` asks `IdeasListModel` for its values, and most of those calls rebuild a lookup over
the whole library. The audit measured it on a simulator: with 1,500 ideas, rating one took 6.8 s and opening Ideas 33 s. With
the lookups built once above the `List`, those fell to 1.0 s and 2.9 s.

## Decisions

1. **One value, `IdeaRowLookups`, holds everything a row looks up.** `IdeasListModel.rowLookups` builds it, in a new file,
   `Galavant/Ideas/IdeasListModel+RowLookups.swift`. `ideaRows` reads it once into a `let` beside `tagIndex`, and the row
   closure reads only that `let`. The closure touches `model` only inside its tap, rate, trip-action and delete handlers.
2. **It is built from single passes.** Converge the interests once and sort the planners once. It answers, per idea:
   - header thumbnail and headline evaluation;
   - rating row, whether it's a match, and my interest;
   - in All, the trip badge; with a trip capsule on, the trip stage. Build only the one the current mode shows.
3. **The answers don't change.** Keep today's rules: the rating row is empty until someone rates, planners sort by
   `displayName`, the first thumbnail wins, and the first `TripIdea` for an idea decides its stage even when that stage is nil.
   `RegionGuide` and `PlannerInterest.list` sort differently, so don't switch to them.
4. **Remove the per-idea calls, so a row can't go back to them.** Delete `ratingRow(for:)`, `isMatch(_:)`,
   `myInterest(for:)`, `tripBadge(for:)`, `activeTripStage(for:)` and the model's `headerThumbnailByIdea` and
   `headlineEvaluationByIdea`. Delete `activeTripStatus(for:)` too: nothing calls it. `filteredIdeas` keeps using
   `standingByIdea` and `activeTripStagesByIdea`; drop `private` where the new file needs them.
5. **Don't cache it on the model.** Building it once per redraw is what the audit timed, and a cache would need invalidating.
6. **The trip's Ideas column has the same habit, once.** `TripIdeasView.scheduledRow` reads `model.headerThumbnailByIdea` for
   every scheduled row. Read it once above the `List`, only when `usesColumn`, and pass each row its thumbnail. Found while
   writing this brief; not timed.

## Tests

In a new `GalavantTests/IdeaRowLookupsTests.swift`, through `IdeasListModel` and a bootstrapped database, as
`IdeasQuickFilterTests` does:

- Two planners and three ideas: both want to go → a match, with both levels in name order; one has rated → no match, and the
  other's level is nil; nobody has rated → an empty rating row. My interest is the current planner's.
- Two `IdeaInterest` rows for the same idea and planner → one level, the one `convergingByKey` keeps.
- An idea with a soft mention and a star → the star is the headline. An idea with no evaluation or header → nil for both.
- In All, an idea scheduled on one trip and considered on another → the scheduled badge, and no stage. With the second
  trip's capsule on → Consider, and no badge.
- Rate an idea with `setMyInterest`, load `$interests`, and read `rowLookups` again → the new level.

No timing test: it would be flaky, and D4 is what stops the cost coming back. The screen looks the same, so it needs no new
UI test.

**Verification:** `scripts/verify`, per `docs/verification.md`.

**Done when:** the tests above pass, the calls in D4 are gone, and closeout has run.

## Out of scope

- The second that's left at 1,500 ideas. The audit didn't say where it goes, and 1,500 is a guess at the library's size.
- `filteredIdeas`, which the list, the map and the filter bar each compute once per redraw.

## Device gate (Jon)

None. The change is local and the tests cover the answers. If rating still feels slow in daily use, tell the architect.
