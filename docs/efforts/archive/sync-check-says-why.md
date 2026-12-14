# Effort — The sync check says why it failed

**Status:** Ready · **Summary:** When Settings → Sync can't check which records have synced, it shows and logs the real
error instead of a fixed sentence, and the detail can be copied. No schema, migration, sync-contract, or
handoff-contract change.

**Implements:** the M5-sync status surface ([`M5-EXECUTION.md`](../../milestones/archive/M5-EXECUTION.md) → M5-sync) and
jon-platform `persistence-and-sync.md`'s rule that sync never fails silently. Found on Jon's iPhone (TestFlight, Production)
in the 2026-12-13 device pass: the Sync row read **Sync error**, and its Details line read "Couldn't check which records
have synced." Nothing else, and nothing to send the architect.

## What's wrong today (read these first)

- `SyncHealthModel.currentSyncFailureReport` (`Galavant/Settings/SyncHealthModel.swift`) catches every error from
  `GalavantCloudSync.syncFailureReport` and replaces it with that fixed sentence. The error itself is dropped, so
  nobody can tell which query or table failed.
- `syncFailureReportError` feeds `SyncHealth.lastError`, so a failed *check* paints the whole row red as **Sync error**,
  even when the engine may be syncing fine.
- `SyncStatusDetailView` shows the message in a `LabeledContent`, which truncates a long one, and it can't be copied.

## The work

1. **Keep the error.** The catch keeps `"Couldn't check which records have synced: \(error)"`. Use `String(describing:)`,
   so a GRDB `DatabaseError` keeps its SQL and message. Also send it to `reportIssue`, so it reaches the device log and a
   TestFlight crash or feedback report.
2. **Say it's the check.** In `SyncDisplayStatus.error`, Galavant shows "Couldn't check sync" as the row summary when
   the error came from the check, and keeps "Sync error" for a failed start. Make the two sources different cases, not a
   string compare. If that needs a CloudSyncKit change (the `SyncHealth` reducer lives there), stop and say so in the PR,
   with the `question-for-architect` label, and do step 1 and step 3 alone.
3. **Copyable detail.** The Details text in `SyncStatusDetailView` wraps to as many lines as it needs and has a **Copy**
   button that puts the summary, the detail, and the build number on the pasteboard.

**Tests:** a `SyncHealthModel` test with a failing report client: the detail carries the underlying error's text, and a
failed check reads as the check's summary, not as a failed start. Inject the failure through the existing dependencies;
don't add a test-only seam to `GalavantCloudSync` if one already exists.

**Out of scope:** fixing whatever the check is failing on. Jon copies the new detail after this ships, and that answer
sets the next slice.

**Verification:** `scripts/check-drift.sh` and the headless `GalavantTests` run, per `docs/verification.md`.

**Done when:** the tests pass, check-drift is green, and closeout runs (ADR-0005 D16), appending the device gate below.

## Device gate (Jon)

- **sync-check-says-why:** TestFlight, your iPhone. Settings → Sync. If the row reads "Couldn't check sync" → tap it →
  the Details line shows the whole error → **Copy** → send it to the architect. If it reads "Up to date", say so.

## Merge

This owes a gate, so Jon merges it (ADR-0005 D9).
