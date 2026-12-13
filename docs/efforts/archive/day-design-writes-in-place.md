# Effort — A day's summary and time zone are written in place

**Status:** Dispatched · **Summary:** Editing a day's summary or time zone, and dragging days in Shape Trip, delete
`tripDayNotes` and `tripDayTimeZones` rows and insert them again under the same primary key in one write. jon-platform
forbids that because it loses rows on the other device, and Galavant builds with SQLiteData 1.9.0, before upstream's
fix for the delete winning (1.13.0). Write those rows in place instead. No schema, migration, or behavior change.

**Implements:** jon-platform `docs/ios/persistence-and-sync.md` § Edits preserve row identity ("Re-inserting the same
IDs is not the fix", 2026-12-09). Found by the architect on 2026-12-12 reading `origin/main` 39d3287 against that rule.
Background: yes-chef `docs/efforts/overwrite-sync-loss.md` (58 rows lost from iCloud and the other device, the
writing device reporting nothing pending) and upstream
[pointfreeco/sqlite-data#418](https://github.com/pointfreeco/sqlite-data/issues/418).

## Today

Both tables key a row by trip and day: `TripDayNote.id(tripID:day:)` and `TripDayTimeZone`'s default id both come from
`CalendarReconciliationFingerprint` (`dayNoteID`, `timeZoneID`). Three writes break the rule:

- **`TripDayNote.set`** (`GalavantSchema/TripDayNote.swift`) deletes the day's row, then upserts a row with the same
  derived id. Every changed day summary does this (`TripPlanningModel+DaySheet.swift`).
- **`TripDayTimeZone.set`** (`GalavantSchema/TripDayTimeZone.swift`) does the same for a day's time zone
  (`TripPlanningModel+Scheduling.swift`).
- **`Trip.moveDay` → `moveDesignRows`** (`GalavantSchema/DayMove.swift`) deletes every moved day's note and zone, then
  calls the two `set`s for their new days. Every day in a move's range gets a new position, so a move deletes and
  re-inserts ids across the whole range: dragging day 1 to day 3 deletes `id(1)`, `id(2)`, `id(3)` and inserts the
  same three.

`TripDayRegion` is fine: `moveDay` updates its `dayNumber` in place, and its own `set` inserts fresh UUIDs.

## The work

The model: **a row stays on its day; what moves is its content.** Nothing ever changes a design row's `dayNumber`,
so a derived id always names the row for that day.

1. **`TripDayNote.set`:** fetch the day's row by `tripID` and `dayNumber`, as today. Blank line → delete that row, if
   there is one. A row exists → `update` its `note`. No row → `insert` with the derived id. Keep the early return when
   the note is unchanged.
2. **`TripDayTimeZone.set`:** the same shape. `nil` → delete the day's row; a row exists → update its
   `timeZoneIdentifier`; none → insert with the derived id.
3. **`moveDesignRows`:** for each day `d` in the move's range, take the content of the day that lands on `d` (the
   inverse of `mapping()`, which is a permutation of `affectedDays`), read from the rows fetched before any write.
   Write it to `d` with the two `set`s from steps 1 and 2: content → update or insert; none → delete. Don't delete
   anything first. Stops and day regions keep their current in-place updates.
4. **Look for any other instance.** `git grep` the app and `GalavantLibrary` for a write that deletes rows and then
   inserts or upserts a derived or reused id in the same transaction. The architect checked calendar constraints,
   ignored events, plan repairs, interests, travel profiles, tags and region images, and found none. Fix any you find
   the same way, and name each one in the PR.

**Tests (`GalavantSchemaTests`)**

- **No id is deleted and inserted in one write.** Add a test helper that installs a temporary `AFTER DELETE` trigger
  on `tripDayNotes` and `tripDayTimeZones`, recording deleted ids into a temp table, as Yes Chef's S1 tests do. Then:
  - changing a day's summary deletes nothing, and the row keeps its id;
  - clearing a summary deletes only that day's id;
  - the same two for a time zone;
  - `moveDay(DayMove(from: 1, to: 3))` with a note and a zone on days 1–4 deletes nothing; afterwards, day 1 holds day
    2's old content, day 2 day 3's, day 3 day 1's, and day 4 is untouched;
  - a move where a day with no note lands on a day with one deletes exactly that one id.
- **Update `moveCarriesDayData`.** Its name says it "regenerates derived ids". Keep its assertions about where the
  content lands, and add that each day's row keeps its derived id for that day. Rename it to match.
- `TripDayNoteTests` stays green as written.

**Out of scope:** raising SQLiteData from 1.9.0 to 1.13.0 or later. It's a separate change with its own risk, and this
fix stands on either version. Any repair of rows already lost belongs to the device gate's findings, not this slice.

**Verification:** `scripts/check-drift.sh`, `GalavantLibrary` tests, and the app build, per `docs/verification.md`.

**Done when:** no write in Galavant deletes and inserts the same primary key in one transaction, the tests above pass,
and closeout runs (ADR-0005 D16) with the gate below.

## Device gate

TestFlight, the iPad and Wendy's phone (or your iPhone), on a scratch trip of five dated days. On the iPad, give each
day a summary in Shape Trip and days 2 and 4 a time zone → both appear on the other phone. Drag day 1 to day 4 →
the other phone shows the same summaries and zones on the same days, and nothing is missing. Change one summary and
clear another → both show on the other phone. Settings → Sync on both reads "Up to date", and the not-applied count is
zero. Then, on Eastern France and Bavaria/Dolemites, compare every day's summary and time zone on the iPad and the
other phone, and report any day that differs: that's a row an earlier edit lost.

## Merge

The architect merges it after review. The gate is Jon's, after the TestFlight build.
