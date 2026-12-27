# Effort — Clear the photos and ratings enrichment doubled

Status: Ready
Summary: Ideas that two devices enriched before #303 lose their doubled photos and ratings, once and the same way on every device. It deletes synced rows in the real library, so merging this plan is Jon's approval for that. No schema change.

Takes `docs/bugs.md` **enrichment-duplicates-remain** and **party-merge-loses-stops**. The second is already fixed in
the library (jon-platform #403) and only needs its test here.
Related: #303 (which stopped new ones), ADR-0019 §3 (what makes two ratings the same), ADR-0049 D2 (a restore is a
two-person event), jon-platform `docs/ios/persistence-and-sync.md` law 3.

## Decisions

1. **What counts as a duplicate.** Photos: the same `ideaID` and the same non-nil `sourceURL`. Ratings: the same
   `ideaID`, source name, kind and value, ignoring case, and not `.manual`. This is `EvaluationKey`; reuse it. A photo
   you picked or pasted has no URL and is never touched.
2. **The lowest ID stays**, through `convergingByKey`. A row is deleted only when a lower one is there, so the
   lowest is never deleted and a group can't empty, even if one device hasn't received every copy yet.
3. **Carry over first, then delete, in one transaction.**
   - A photo: if a removed row was the header, the kept one becomes it. It also takes the group's lowest `sortRank`.
   - A rating: the kept row's nil `evaluationDate`, `guideYear`, `lastVerifiedAt`, `sourceURL` and `summary` fill from the
     removed rows, lowest ID first. No screen edits a stored rating today, so there are no other hand corrections to keep.
   - An idea left with two header photos keeps the one it shows now: lowest `sortRank`, then lowest ID.
   - **Accepted limit** (#309): with three or more copies, if no device holds them all, what only the highest copy
     carries can be lost: the phone moves it to a middle copy that the iPad is deleting. The lowest row still stays. Add
     no retention rule, sync gate or header repair for this. Two copies can't lose anything, and the device gate has both
     devices fully synced before either cleans.
4. **Only update and delete.** Never insert, and never move a row to its derived ID: that would delete and re-add a
   synced record.
5. **It runs at each launch**, from `AppContainer`'s `.task`, and writes nothing when there's nothing to do. A run-once
   flag would miss rows that arrive later from a phone still on an old build.
6. **Read without the image bytes.** Select only `id`, `ideaID`, `sourceURL`, `sortRank` and `isHeader`.
7. **The plan is a pure function** in `GalavantSchema`: rows in, updates and deletions out. A thin operation applies it.
   Log the counts it removed; show nothing on screen.
8. **party-merge-loses-stops: a test, no app change.** jon-platform #403 fixed the cause: the receiving device now moves
   rows before it deletes their old parent. Copy `convergingTwoPartiesKeepsStopsOnTheOtherDevice` from the
   [2026-12-24 bug hunt](../../reviews/2026-12-24-bug-hunt.md) into `TwoDeviceSyncTests`, whose harness it already fits. Give
   it its own commit. The architect ran it there on 2026-12-26 with #403 merged, and all 26 tests in the suite passed. If it
   fails for you, ask in the PR (`question-for-architect`); don't work around it in the app.

## Tests

- `convergingTwoPartiesKeepsStopsOnTheOtherDevice` (decision 8).
- The pure plan: two and three copies, a header on a removed copy, two headers, different case in the source name, a
  manual rating beside an identical fetched one (both stay), photos with no URL (all stay), no duplicates (an empty plan).
- Two devices, in the shared harness: seed both with random-ID doubles, clean each **before** they sync, then sync → the
  same single rows on both, one header. Then one device holding only some of the copies cleans first → still one row, and
  never none.
- A second run plans nothing. After a cleanup, `PlaceEnricher.refetchImages` updates the kept rows and adds none.

**Verification:** `scripts/verify`, per `docs/verification.md`.

**Done when:** the tests above pass and closeout has run.

## Out of scope

- The same photo under two URLs, or two ratings that disagree.
- Duplicate ideas, tags or stops.

## Device gate (Jon)

- **enrichment-duplicates-cleanup:** (risk) Before updating, open Galavant on your iPhone and iPad and wait until Settings → Sync says "Up to date" on both. Make a backup in Settings on your iPhone, and find an idea with doubled photos. Install the build on your iPhone, then the iPad → that idea shows each photo once with the same cover, its ratings once, and Settings → Sync returns to "Up to date" on both.
