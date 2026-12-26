# Effort — One row per day, idea and photo

Status: Ready
Summary: Two people shaping one trip, pulling the same idea, or picking a region's photo end with one row that both devices agree on, and a rank removed on one device stays removed. No schema change.

Takes `docs/bugs.md` **day-regions-diverge**, **duplicates-no-winner** and **rank-returns**.
Related: [2026-12-24 bug hunt](../reviews/2026-12-24-bug-hunt.md), ADR-0012 (day regions), ADR-0004 (pull), ADR-0008 (no
unique constraints), jon-platform `docs/ios/persistence-and-sync.md` law 3.

## Why

Synced tables can't have unique constraints, so "one row per X" holds only if both devices write the same row. These
writes delete and re-insert with random IDs, so each device adds its own row, and reads take whichever comes first.

## Decisions

1. **The pattern is the one `TripDayNote` and #303 use.** A new row's ID is derived from what makes it unique, through
   `CalendarReconciliationFingerprint`. An existing row is updated in place, whatever its ID. Reads pick the lowest ID
   with `convergingByKey`, and the write that owns the slot deletes the losers. Never rewrite an existing row's ID.
2. **Write only differences.** An unchanged row isn't touched, so two people editing different days don't collide.

### Day regions

3. `TripDayRegion.replaceAssignments` compares with the stored rows: delete the losers and the cleared days, update
   changed regions, insert new days with an ID derived from (trip, day). `setRegion` goes through the same code.
4. **`Trip.moveDay` must stop changing `dayNumber` on region rows.** With derived IDs, that leaves day 1's ID on a day-4
   row, and the next write to day 1 fails on the primary key. Move the regions the way `moveDesignRows` moves notes:
   set each destination day's region from its source day.
5. A phone on an older build can still move a row that way. When a derived ID is already taken by another day's row,
   insert with a fresh `uuid()` instead. Don't upsert over it.
6. **One reader rule.** Add one helper that returns a trip's day regions with one row per day, and use it in
   `TripPlan`, `TripSketch.init` (which keeps the *last* row today), `TripDayDesign`, `GuideTripLens`, and
   `TripDayTimeZoneResolution`. Grep `TripDayRegion` and `dayRegions` for any other reader.

### Pulled ideas, region photos, Michelin

7. **`TripIdea.pull` inserts with an ID derived from (trip, idea).** It still returns an existing row first, so a repeat
   visit or an older random-ID row is unaffected. `repeatScheduled` keeps random IDs: a second visit is meant to be a
   second row. If the derived ID is somehow taken, use the D5 fallback.
8. **`RegionImage.set` updates the region's row in place**, or inserts with an ID derived from the region. Drop its `id`
   parameter. `image(forRegion:)`, `JourneyModel` (two queries) and `RegionManagementSettingsModel` read the lowest ID.
9. **The hand-set Michelin rating is written only when you changed the picker.** `applyManualRating` compares with what
   `loadManualRating` read. A change updates the existing manual row in place, or inserts one with an ID derived from the
   idea and "manual Michelin". None deletes every manual Michelin row, as today. Move the write into `GalavantSchema`.

### Ranks

10. **Retire the rationale backfill.** It was a one-time repair for returns imported before 2026-11-10, and it has run at
    every launch since. Imports write the rank themselves. No stored value tells "removed" from "never written", so the
    only correct backfill is none. Delete `TripRationaleBackfillModel`, `TripRationaleBackfill`, their tests, and the call
    in `AppContainer`.

## What the architect already checked (2026-12-25)

On a throwaway prototype of D3, D7 and D8, against the hunt's two-device harness:

- `editingDifferentDays…`, `sameDayRegion…`, `ideaPulledOnTwoDevices…` and `regionPhotoPickedOnTwoDevices…` pass. All
  four fail on `main`. `TripSketchTests`, `DayMoveTests` and `TripTests` still pass.
- **Adding back a deleted derived ID syncs.** An idea pulled, removed, then pulled again from the other device ends as
  one row on both. So does a day's region assigned, cleared on one device, then assigned on the other.
- Not run: the `moveDay` clash in D4 (found by reading; the existing tests don't reach it), the D5 fallback, and D9.

## Tests

- From the review, in the two-device file [forms-save-what-changed](archive/forms-save-what-changed.md) sets up:
  `editingDifferentDays…`, `sameDayRegion…`, `ideaPulledOnTwoDevices…`, `regionPhotoPickedOnTwoDevices…`. D10 replaces
  `launchBackfill…`: there's no backfill left to test.
- Also on two devices: pull, sync, remove on the iPad, sync, pull again on the phone → one row on both; assign a day,
  clear it on the phone, assign it again on the iPad → the new region on both; the same Michelin change on both → one row.
- `DayMoveTests`: assign days 1–3 through `replaceAssignments`, move day 1 to day 3, then assign day 1 → no error, right
  regions, one row a day. Repeat with a row whose `dayNumber` an older build moved (D5).
- `TripSketchTests`: with two stored rows for a day, every reader in D6 shows the lowest ID's region, whatever the array
  order, and the next save leaves one row.
- Saving the idea form without touching the Michelin picker writes no rating.

**Verification:** `scripts/verify`, per `docs/verification.md`.

**Done when:** the tests above pass, no delete-then-insert is left in the three operations, and closeout has run.

## Out of scope

- Clearing duplicates already in the store, apart from the ones D1's writes meet. Photos and ratings that enrichment
  doubled are [enrichment-duplicates-cleanup](enrichment-duplicates-cleanup.md).
- Two devices each adding the same idea to the pool.

## Device gate (Jon)

- **one-row-per-slot:** (risk) TestFlight on the iPad and your iPhone, a scratch trip of five days. Put the iPhone in Airplane mode. On the iPad, set days 1–2 to one region in Shape Trip; on the iPhone, set days 4–5 to another. Turn the network back on → within a minute both devices show the same region on every day. Drag day 1 to day 4 on the iPad, then give day 1 a region → both devices agree again.
