# Open questions & candidates

The architect's and Jon's scratch pad: candidates, designed-but-unscheduled work, and parked decisions.
**The executor never reads this file** (jon-platform ADR-0005). Work becomes dispatchable only when a
plan PR moves it into a milestone or effort and sets `docs/NEXT_UP.md`. Seeded 2026-09-29 from the
retired `CURRENT_HANDOFF.md` and `ROADMAP.md`'s open items.

## Candidates

- **Siri AI tool intents — wait for the release, not the beta** (Jon and the architect, 2026-11-16). Apple's
  Siri AI developer preview ([news](https://developer.apple.com/news/?id=gdk2umrf),
  [docs](https://developer.apple.com/documentation/appintents/bringing-custom-actions-and-content-to-siri)) lets
  Siri call an App Intent marked `@AppIntent(.tool)` from natural speech, across apps. It's 27.3-beta only, and
  only for dev-signed and internal-TestFlight builds. Revisit when Siri AI ships to customers and App Store
  submission opens (spring 2027). Galavant has no App Intents today, so nothing here is cheap. The natural first
  tool mirrors the `create_idea` MCP tool: "add that ramen place to Galavant ideas." It needs a new intent and a
  write path. Before building it, check that both Jon and his wife are internal testers, or that it has shipped publicly.
- **Does chat keep direct `create_idea` authority?** (Jon's decision; was the "bounded-intelligence gate" in
  `device-passes.md` until 2026-12-12.) `docs/milestones/archive/M6-EXECUTION.md` asks whether in-app chat and the MCP
  `create_idea` tool should keep writing ideas straight into the pool, or stage them for review as Chat Access returns
  do (ADR-0052). Nothing is blocked on it; decide from use.
- **Galavant's own accent.** Galavant and Cockpit's chrome both read as system blue, so the family
  doesn't look deliberate (2026-10-31 review). Picking Galavant's accent belongs to its foundation slice
  (jon-platform `ui-and-platforms.md` § Visual craft), not to a polish effort. Jon's call.
- **Full-screen day map from Today.** The Today map card (effort `today-day-map`) is deliberately
  non-interactive, so it doesn't fight the scroll view, and has no follow-mode control. If Jon wants to
  pan or zoom on the ground, a tap on the card opening a full-screen interactive day map (with
  `MapUserLocationButton`) is the natural next step. Wait for dogfood evidence before adding it.
- **Start Day and Calendar out of the trip toolbar.** The one unshipped piece of the archived
  [`trip-view-declutter.md`](efforts/archive/trip-view-declutter.md) (Phase 3b): Start Day is still a
  toolbar item in `TripPlanningView`. Its spec is in that brief. Only worth doing if the toolbar
  feels crowded on device.
- **Recommendation wording on the seed sheet** (PR 205 review). On "Hand off · Summarize Conversation", the
  door still says to paste "candidate JSON", and the error alert still reads "Can't import recommendations"
  (`RecommendationHandoffSheet.swift`). A small copy fix, both by `session.taskType`.
- **Raise SQLiteData from 1.9.0** (architect, 2026-12-12). The app's `Package.resolved` pins sqlite-data 1.9.0, and
  1.13.0 fixed a delete winning over a re-insert of the same id
  ([pointfreeco/sqlite-data#418](https://github.com/pointfreeco/sqlite-data/issues/418)), among other sync fixes. The
  `day-design-writes-in-place` effort removes Galavant's own instance of that pattern, so this isn't urgent, but it's a
  dependency change with its own risk: read the release notes from 1.9 to current, check what Yes Chef and Bright
  Lights run, and do it as its own effort with a two-device pass.
- **Published lists, for choosing before a trip, with no "been" score** (Jon, 2026-12-07). Bright Lights builds
  place lists (its ADR-0011): import a published list such as the NYT 100, every entry a place, and a household
  score, "31 of 100 been". Galavant wants the import but not the score. We rarely return to a destination, and a
  place we returned to often would need little of Galavant's planning, so "been" barely matters here; an Idea's
  `visited` and a stop's done are enough. In Galavant a list ("Eater 38 Copenhagen", "Michelin Lisbon") stocks a
  region's pool and ranks ideas while choosing. Most of it exists: an entry's rank is an ADR-0015 source
  evaluation, a batch into the pool follows ADR-0018's `PlaceMatcher` → dedup path, and Evaluate is where the
  ranking is used. What's new is the list as its own record (title, page, re-import) and the bulk matching of
  printed places. **Building it is when Galavant adopts Bright Lights' matching decision** (printed place →
  matched, uncertain, not found) as a shared package, for the list import only. Capture stays on `PlaceMatcher`
  until it has a reason to move (jon-platform `SEAM-LEDGER.md`, "Deciding that a printed place is an Apple Maps
  place"). Not scheduled: it needs an ADR and a trip Jon wants a list for.

### Taste record and region guide (ADR-0053, proposed 2026-11-04)

S1 `taste-notes` shipped. S2 [`idea-dossier`](efforts/archive/idea-dossier.md) shipped, and S3
[`region-guide`](efforts/archive/region-guide.md) shipped. Jon's first use of it (2026-11-08) produced ADR-0053 D8, the
guide's trip lens, built as S3.1–S3.3 (`guide-dossier-panel`, `guide-trip-lens`, `guide-slot-filling`). After those: S4
recommendation records (question, narrative, stances with reasons, prediction beside outcome), then the universe gate and
S5. Candidate hotels for the same nights is ADR-0053 OQ5, a schema decision held until S3.3 has been used on a real trip. The S3 brief
names the ADR's "Favorites" shelf "Noted", because notes carry no sentiment; the review settles whether a real Favorites is
wanted. **Owed by Jon, no code:** export ChatGPT conversations now, so the history behind the notes backfill is safe whatever
else happens. Exports never go in this repo, which is public. ADR OQ1–OQ4 stay in the ADR.

### Trip seed handoff (ADR-0048, accepted 2026-10-04)

Bridges an open-ended Chat "bearings" conversation into a Galavant trip: a `seedTrip` verb, a
narrative + JSON return, `.declined` status, a `TripDocument` founding document, and a bulk review that
matches saved ideas before searching the map. **Slice 0 passed
2026-10-04** (run 2 of the hand-run; `docs/fixtures/seed-denmark.txt` is now that real return). Slice 1
(`.declined` + `TripDocument`) shipped in #149. Slice 2 (seed verb) is dispatched; Slice 3 (matching) is
queued behind it. ADR OQ1–OQ5 stay in the ADR.

### M9 cockpit polish (post-ship follow-ups)

M9 (recommendation handoff + evaluation cockpit) and the LLMHandoffKit lift shipped and
are dogfooded (`docs/DONE-LOG.md`). Slices 3 (dossier flyover, #100) and 4 (iPhone parity,
#101) shipped 2026-08-23. Remaining, non-blocking:

- **Choose One day-anchoring.** Marking 2+ candidates + Choose One builds an
  alternatives ring (ADR-0035), but the ring is dayless/`.considering`, so it never
  appears on the itinerary. Commit the ring **to a day** at creation (born scheduled).
- **yes-chef adoption of LLMHandoffKit** (ADR-0036 consumer #1). yes-chef has an
  equivalent handoff spine; converging it onto the shared jon-platform package is its own
  repo/PR (like the WebExtractorKit lift's still-open yes-chef rewire).

### Pending Xcode 27.0 re-verification — cross-day drag + sectioned inline reorder

*Parked 2026-10-30 (ADR-0005 D10): the brief moved to `efforts/archive/`; un-park it into the
root as **Designed** when the re-verification passes.*

Within-day drag-to-reorder ships (#72; `dayRank` for Anytime stops per ADR-0033). Two
related next steps depend on the DnD subsystem; their beta limitations need
re-verification against the release build:

- **Drag stops across day sections** and **out of the "To Be Scheduled" bucket onto a
  day** — same gesture: drop target → day number → `TripIdea.schedule(.onDay(n))` /
  `scheduleUnplaced`. Needs cross-section drag (single-collection `reorderable()` can't).
- **Sectioned inline reorder** — render day-anchored rows (hotel/calendar/home-base/now)
  inline at their time position and drag events between days, via the
  `reorderContainer(for:in:)` overload.

Both need the sectioned reorder overload, **recorded dead on beta 5; re-verify on Xcode 27.0 release** (#73). Full spec
with the two paid-for gotchas (no custom `dragContainer`, no long-press `.contextMenu` in
a reorderable row) and a spike-first plan:
`docs/efforts/archive/sectioned-reorder-inline-boundaries.md`. Durable fallback if reorder stays
broken: render the itinerary as `ScrollView`/`LazyVStack` instead of `List`. See
`docs/KNOWN-ISSUES.md`; menus cover the function meanwhile.

## Designed / deferred (product)

- **Consolidate remaining management UIs into Settings.** A Settings area now exists
  (region management, sync health, AI). Tag management moves there in effort
  `tag-management` and the travel profile in `travel-profile`. Still to come:
  **planner identity / switching** when that lands.
- **M6 designs the old roadmap marked unbuilt** (as of its 2026-08-09 rebaseline): ADR-0015 source
  evaluations and a taste profile, ADR-0016 source-aware capture, ADR-0017 the context-aware chat
  window, ADR-0018 the discovery pipeline (proposed), and ADR-0030 itinerary-aware suggestions
  (proposed). Parts have shipped since (the travel profile, Discuss), so check each ADR and
  `DONE-LOG.md` before scheduling one. Slice detail: [the archived roadmap](archive/ROADMAP-2026-10-30.md)
  and [M6](milestones/archive/M6-EXECUTION.md).
- **Also deferred in the old roadmap:** tags as first-class (M2), the in-app browser capture flow
  ported from V2's WebSearch (M4), and M9's two-part return with a synced `Learning` home.

## Engineering discipline / small follow-ups

- **Today map reframe after a sync.** `TodayDayMapCard` frames only on appear, on a day change,
  and at the first device fix. If a sync adds or locates a stop while Today is open, the camera keeps
  the old box. Wait for dogfood evidence; the fix is to key the reframe on the day's points rather
  than `day` alone. (From the #145 review.)
- **UUID dependency-control for new schema ops.** Existing ops call `UUID()` directly
  (`TripOperations`, `PoolOperations`, `Tag`, `TripRegion`, `IdeaTag`). Don't churn
  working code, but *new* vertical slices should accept IDs as args (model supplies a
  `@Dependency(\.uuid)`).
- **ADR-0008 TravelParty follow-ups.** Sync-dedup hardening shipped (#20). Still open:
  (1) real two-device dogfooding of the TravelParty merge (deletes party rows + repoints
  children; only manifests on a genuine offline race); (2) `Planner.create`
  planner-level dedup — merging two *populated* parties repoints blindly and can leave
  duplicate planners/tags (extreme edge; merge-with-dup beats data loss). Adjacent to
  planner-identity above. (3) **The survivor depends on local state** (found in Bright Lights' S2
  review, bright-lights PR #6, 2026-11-18).
  - **The problem.** `ensureDefault` picks the first party that has content. Whether a party has
    content depends on how much each device has synced, so it isn't a total order (jon-platform law 3).
    Suppose a device holds a peer's party but not yet its children, for example mid-fetch. It can keep
    its own party while the other device keeps the peer's. Each then deletes the party the other kept,
    and the cascade can take that device's children with it. The window is narrow, but the cost is data
    loss.
  - **Why dropping the probe isn't the fix.** It's what keeps an empty first-run stray from beating
    the real party, because `TravelParty` has no `createdAt` to order by. The party carrying the
    `CKShare` must also never lose.
  - **A candidate rule:** the shared root first, then a stable order (add `createdAt`, which is a
    Production schema change), with the content probe gone.
  - **Before choosing:** write a seeded-duplicate test that reproduces the partial-sync state. Bright
    Lights faces the same question at its M2 sharing slice (bright-lights `docs/open-questions.md`).

## Superseded framing — provenance, see the ADRs (do not build from these)

Older long-form direction notes, kept only as pointers; the real record is the ADR:

- **AI pool-stocking / discovery pipeline** → ADR-0018 + `docs/milestones/archive/M6-EXECUTION.md` (M6e).
  The `findPlaces`/`createIdea` App-Intent verb vocabulary is the later composable
  payoff, not a v1 slice. Adjacent long-term bets from the same 2026-06-22 chat (match
  *prediction*, semantic pool search, latent-trip clustering) ripen into their own
  entries when real.
- **In-app conversational assistant framing** → superseded by ADR-0014 (AI strategy),
  GalavantAI substrate, ADR-0016 (M6c capture), ADR-0017 (M6d chat panel).
- **Guide-link enrichment + in-app browser generalization** → automated rung shipped
  (ADR-0021); the reusable "load URL → rendered HTML → run an extractor" piece is largely
  covered by the persistent browser (ADR-0025) and the `WebExtractorKit` lift. Re-check
  those before treating as open.
- **Portfolio extraction seams (parser engine + image tools)** → `WebExtractorKit` lifted
  to `jon-platform/packages`; image processing isolated in `GalavantImaging`. Honor
  "isolate now, extract on the second real consumer" (ADR-0006) when touching these.
