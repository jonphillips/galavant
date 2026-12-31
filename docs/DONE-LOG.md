# Done Log — completed enhancements

History, newest first. The PR that completes a dispatch adds its entry naming its branch
(jon-platform ADR-0005 D5). No dispatch reads this file.

## 2026-12-30 — Rating an idea is quick in a big library (`effort/ideas-row-lookups`)

- **Result:** Built row lookups once per redraw and reused header thumbnails in the trip column. Preserved rating and trip projections with regression coverage.
- **Verification:** Ran against bd0bbe2 (pushed to origin/effort/ideas-row-lookups). Passed: scripts/app-tests; xcodebuild test -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile -only-testing:GalavantTests; scripts/check-drift.sh; xcodebuild build-for-testing -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO; swift test --package-path GalavantMCP; swift test --package-path GalavantLibrary; swiftlint lint --strict. Failed: none. 114 app tests passed, including IdeaRowLookupsTests. No device walkthrough was performed.
- **Waits:** 9 polls (0 short), 0.7M of 3.3M input

## 2026-12-27 — The header photo credit fix is dropped (plan PR `plan/drop-trip-header-credit`)

- **Result:** Jon chose not to fix **trip-header-credit-merge**. Its brief is archived unbuilt, and ADR-0032 records the
  limitation as accepted.
- **Verification:** docs only.

## 2026-12-27 — Overlapping device passes folded, 21 to 18 (plan PR `plan/trip-header-credit`)

- **Result:** Three owed passes are folded into others that use the same screens or the same moment. No check was dropped.
  - **CloudSyncKit SQLiteData upgrade** is in **enrichment-duplicates-cleanup**: both start before an update.
  - **shared-package-adoption S1** and **S2** are one line, which also takes the L'Artusi step from
    **capture-and-calendar-fixes**.
  - **day-design-writes-in-place** is in **one-row-per-slot**, now run with Wendy's phone. Its comparison of two real
    trips is in **Trips match on every device**.
  - No feel gate has reached 21 days. The run sheet now covers all 18 lines.
- **Verification:** docs only.

## 2026-12-27 — Clear the photos and ratings enrichment doubled (`effort/enrichment-duplicates-cleanup`)

- **Result:** Launch cleanup converges duplicate sourced photos and ratings, preserving metadata and the displayed cover where available. Added regression coverage for party convergence, cleanup and refetch.
- **Verification:** Ran against 3c2998b (pushed to origin/effort/enrichment-duplicates-cleanup). Passed: scripts/app-tests; xcodebuild test -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile -only-testing:GalavantTests; scripts/check-drift.sh; xcodebuild build-for-testing -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO; swift test --package-path GalavantMCP; swift test --package-path GalavantLibrary; swiftlint lint --strict; swift test --package-path GalavantLibrary --filter EnrichmentCleanupTests|enrichmentCleanupConvergesAcrossDevices|refetchImages. Failed: none. 797 library tests and 113 app tests passed with existing known issues; focused cleanup, party sync and refetch tests passed.
- **Waits:** 4 polls (0 short), 0.3M of 3.6M input
- **Owed:** enrichment-duplicates-cleanup's device gate, in [device-passes.md](device-passes.md).

## 2026-12-27 — Captured names, all-day events, and three small fixes (`effort/capture-and-calendar-fixes`)

- **Result:** Preserved punctuation and entities in captured names, corrected page decoding and all-day calendar ranges, and kept separate visits on their original days. Restricted sharing controls to the owner and improved day pin contrast.
- **Verification:** Ran against 93f64b0 (pushed to origin/effort/capture-and-calendar-fixes). Passed: scripts/app-tests; xcodebuild test -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile -only-testing:GalavantTests; scripts/check-drift.sh; xcodebuild build-for-testing -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO; swift test --package-path GalavantMCP; swift test --package-path GalavantLibrary; swiftlint lint --strict. Failed: none. 792 package tests and 113 app tests passed, with 13 and 1 known issues respectively. Lint and test builds passed.
- **Waits:** 16 polls (0 short), 1.5M of 9.3M input
- **Owed:** capture-and-calendar-fixes's device gate, in [device-passes.md](device-passes.md).

## 2026-12-26 — One row per day, idea and photo (`effort/one-row-per-slot`)

- **Result:** Reconcile day regions and pulled ideas by stable IDs, replace photos and manual ratings as whole rows, and retire the rationale backfill.
- **Verification:** Ran against 18f7482 (pushed to origin/effort/one-row-per-slot). Passed: scripts/app-tests; xcodebuild test -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile -only-testing:GalavantTests; scripts/check-drift.sh; xcodebuild build-for-testing -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO; swift test --package-path GalavantMCP; swift test --package-path GalavantLibrary; swiftlint lint --strict. Failed: none.
- **Waits:** 38 polls (10 short), 5.4M of 15.2M input
- **Owed:** one-row-per-slot's device gate, in [device-passes.md](device-passes.md).

## 2026-12-25 — A form saves only what you changed (`effort/forms-save-what-changed`)

- **Result:** Editors merge changed fields into current rows, preserve concurrent selections and booking details, and discard enrichment for superseded links.
- **Verification:** Ran against 44a6a30 (pushed to origin/effort/forms-save-what-changed). Passed: scripts/app-tests; xcodebuild test -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile -only-testing:GalavantTests; scripts/check-drift.sh; xcodebuild build-for-testing -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO; swift test --package-path GalavantMCP; swift test --package-path GalavantLibrary; swiftlint lint --strict. Failed: none. Two-device, merge and enrichment regressions passed. App tests and drift gate passed.
- **Waits:** 15 polls (0 short), 1.8M of 10.5M input
- **Owed:** forms-save-what-changed, one PR's device gate, in [device-passes.md](device-passes.md).

## 2026-12-24 — Saved places keep their details (`effort/saved-places-keep-details`)

- **Result:** Putting a calendar event's place on a day keeps the saved idea's tags and booking window. Enrichment reads the idea again before writing, so edits made during the fetch stand, and scraped photos and ratings have derived IDs so two devices write one record. Existing duplicates are not cleaned up.
- **Verification:** Ran against 3c7d8a7 (pushed to origin/effort/saved-places-keep-details). Passed: scripts/app-tests; xcodebuild test -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile -only-testing:GalavantTests; scripts/check-drift.sh; xcodebuild build-for-testing -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO; swift test --package-path GalavantMCP; swift test --package-path GalavantLibrary; swiftlint lint --strict. Failed: none.
- **Waits:** no Codex transcript for this branch

## 2026-12-23 — A booking date follows its meal (`effort/booking-date-follows-the-meal`)

- **Result:** Booking openings remember the meal date, flag moved dates, and offer shared actions on the stop card and To Book. A deterministic note parser offers unsourced rules for review.
- **Verification:** Ran against 7b71ab0 (NOT pushed: origin/effort/booking-date-follows-the-meal is at a6117c4). Passed: scripts/app-tests TripBookingUITests; xcodebuild test -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile -only-testing:GalavantTests -only-testing:GalavantUITests/TripBookingUITests; scripts/check-drift.sh; xcodebuild build-for-testing -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO; swift test --package-path GalavantMCP; swift test --package-path GalavantLibrary; swiftlint lint --strict. Failed: none. 763 schema tests, 150 places tests, 17 capture tests, 39 web tests, 11 MCP tests, 105 app tests and one booking UI test passed; 13 schema and one app known issue remain.
- **Owed:** booking-date-follows-the-meal's device gate, in [device-passes.md](device-passes.md).

## 2026-12-22 — Hours gate retired, run sheet rewritten (plan PR `plan/run-sheet-after-tests`)

- **Result:** **hours-refresh-fills-weekly-grid** is retired: `IdeaFormHoursRefreshTests` proves both its claims
  (`gates-to-tests` D4). The run sheet is rewritten against the shortened lines (D6) and now covers all 16 gates.
- **Verification:** docs only; every owed gate is named by a run-sheet step.

## 2026-12-22 — Owed device passes covered by tests (`effort/gates-to-tests`)

- **Result:** Tests now prove the steps dropped from seven owed passes. No app code changed.
  - **M5 real-device gate**, shortened: `TripTests.updateSlidingStartDateRederivesPinnedStopsOnly`.
  - **Chat access**, shortened: `ChatInboxModelTests`, `TripPlanningSenseOfNowTests.savingRecommendationNoteCreatesOnePastedTripDocument`, `GalavantMCPTests`.
  - **Plan snapshot**, shortened: `ItineraryListTests.snapshotRowsCarryNumbersTimesOptionsAndOverlap`, `TripPlanningSenseOfNowTests`.
  - **Filling slots from the guide**, shortened: `GuideSlotActionTests.twoGuideRestaurantsShareLunchWithoutChangingTheRoute`.
  - **M7 calendar dogfood**, shortened: `CalendarReconciliationAccessTests`, `CalendarReconciliationTests`, `CalendarTripConstraintTests`, `CalendarPlanRepairTests`.
  - **day-design-writes-in-place**, shortened: `DayMoveTests`.
  - **booking-calendar-reminder**, shortened: `BookingCalendarReminderTests`, `BookingEditorMappingTests`, `CalendarReconciliationTests`, `SettingsUITests`.
  - **hours-refresh-fills-weekly-grid**, covered by `IdeaFormHoursRefreshTests`; the line stays until the architect retires it.
  - **Sync failure status** and **handoff-menu-adoption** stay as they were: one claim each has no test.
- **Verification:** Ran against e96e11a (pushed to origin/effort/gates-to-tests). Passed: scripts/app-tests SettingsUITests TripHandoffUITests; xcodebuild test -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile -only-testing:GalavantTests -only-testing:GalavantUITests/SettingsUITests -only-testing:GalavantUITests/TripHandoffUITests; scripts/check-drift.sh; xcodebuild build-for-testing -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO; swift test --package-path GalavantMCP; swift test --package-path GalavantLibrary; swiftlint lint --strict; xcodebuild test -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile -only-testing:GalavantTests. Failed: none.

## 2026-12-22 — Device passes marked, and one overlap folded (plan PR `plan/gates-to-tests`)

- **Result:** Every owed gate now carries `(risk)` or `(feel)`. `sync-check-says-why` is folded into **Sync failure
  status and retry**: its Couldn't-check step became that line's first check, whose "Settings → Sync on your iPhone"
  it repeated. No step was dropped. `gates-to-tests` is queued to move the rest of the testable steps into tests.

## 2026-12-21 — Verify in tiers: scripts/verify runs what the slice touched (`effort/verify-in-tiers`)

- **Result:** Adds scripts/verify and scripts/app-tests for slice and full verification, and gives each simulator UI test its own temporary store and defaults suite, kept off the chat folder.
- **Verification:** Ran against b31f870 (pushed to origin/effort/verify-in-tiers). Passed: scripts/app-tests --all; xcodebuild test -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile; scripts/check-drift.sh; xcodebuild build-for-testing -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO; swift test --package-path GalavantMCP; swift test --package-path GalavantLibrary; swiftlint lint --strict. Failed: none. Also passed: scripts/verify --full and scripts/verify (each runs scripts/check-drift.sh and scripts/app-tests --all: 4 UI tests and 86 app tests with 1 known issue, then the drift gate's library and MCP suites); ran --required; scripts/tests/verify.sh under /bin/bash 3.2.57 (with /bin first on PATH, so the inner scripts ran 3.2 too) and Homebrew bash 5.3.20. The 3.2 run first failed: it could not parse the unparenthesized case pattern inside a command substitution in scripts/verify, fixed in b31f870.

## 2026-12-21 — Adopt MapPlacesKit for place search (`effort/shared-package-adoption-s2`)

- **Result:** Search and map feature resolution use MapPlacesKit, with Galavant mappings preserving place and region facts. Location shares retain their existing readers as the architect directed.
- **Verification:** Ran against 6572d1c (pushed to origin/effort/shared-package-adoption-s2). Passed: xcodebuild test-without-building -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -only-testing:GalavantTests -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO; xcodebuild build-for-testing -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO; swift test --package-path GalavantMCP; swift test --package-path GalavantLibrary; swiftlint lint --strict; swift test --package-path GalavantLibrary --filter MapPlaceMappingTests. Failed: none. GalavantTests: 86 passed, one known issue; mapping tests: 2 passed; check-drift passed.
- **Owed:** shared-package-adoption S2's device gate, in [device-passes.md](device-passes.md).

## 2026-12-21 — Adopt shared page input and imaging packages (`effort/shared-package-adoption-s1`)

- **Result:** Use SharedWebPage for page shares and shared imaging and image-ranking packages, retaining parser passes with parity coverage and accepting the documented non-2xx and uppercase CSS changes.
- **Verification:** Ran against e813f9e (pushed to origin/effort/shared-package-adoption-s1). Passed: xcodebuild test-without-building -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -only-testing:GalavantTests -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO; xcodebuild build-for-testing -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO; swift test --package-path GalavantMCP; swift test --package-path GalavantLibrary; swiftlint lint --strict; swift test --package-path GalavantLibrary --filter PageImagesParityTests. Failed: none. Library suites: 749 tests with 13 known issues, plus 159, 17, 39 and 11 tests; app-target: 86 tests with 1 known issue. All amended grep checks passed.
- **Owed:** shared-package-adoption S1's device gate, in [device-passes.md](device-passes.md).

## 2026-12-21 — A wider dossier panel over the map (`effort/dossier-panel-width`)

- **Result:** Widened the shared dossier panel from 360 to 410 points; map framing reserves 422 points through the existing derived calculation.
- **Verification:** Ran against 8ee5035 (pushed to origin/effort/dossier-panel-width). Passed: xcodebuild test-without-building -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -only-testing:GalavantTests -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO; xcodebuild build-for-testing -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO; swift test --package-path GalavantMCP; swift test --package-path GalavantLibrary; swiftlint lint --strict; xcodebuild build-for-testing -project Galavant.xcodeproj -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -derivedDataPath /tmp/galavant-dd-codex -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO. Failed: none. The drift check passed; headless GalavantTests passed 86 tests in 19 suites with one known issue. The accessory layout and panel width await the iPad device pass.
- **Owed:** dossier-panel-width's device gate, in [device-passes.md](device-passes.md).

## 2026-12-14 — Booking reminders are a Calendar event you add (`effort/booking-calendar-reminder`)

- **Result:** Added a tap-driven Calendar event editor for future booking openings and removed device-local booking notifications.
- **Verification:** Ran against 0f08e12 (pushed to origin/effort/booking-calendar-reminder). Passed: xcodebuild test-without-building -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -only-testing:GalavantTests -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO; xcodebuild build-for-testing -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO; swift test --package-path GalavantMCP; swift test --package-path GalavantLibrary; swiftlint lint --strict. Failed: none. 748 GalavantLibrary tests and 86 GalavantTests passed; GalavantUITests compiled and linked (not run); check-drift passed.
- **Owed:** booking-calendar-reminder's device gate, in [device-passes.md](device-passes.md).

## 2026-12-13 — The sync check says why it failed (`effort/sync-check-says-why`)

- **Result:** Sync check failures preserve the underlying error and show it in copyable, wrapping details; the row distinguishes check failures from start errors. The change uses [CloudSyncKit PR #314](https://github.com/jonphillips/jon-platform/pull/314) and [Yes Chef PR #571](https://github.com/jonphillips/yes-chef/pull/571). The architect amended the brief in [this PR comment](https://github.com/jonphillips/galavant/pull/286#issuecomment-7686263666).
- **Verification:** Ran against 582b943 (pushed to origin/effort/sync-check-says-why). Passed: xcodebuild test-without-building -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -only-testing:GalavantTests -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO; xcodebuild build-for-testing -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -only-testing:GalavantTests -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO; scripts/check-drift.sh; xcodebuild build-for-testing -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO; swift test --package-path GalavantMCP; swift test --package-path GalavantLibrary; swiftlint lint --strict. Failed: none. Headless GalavantTests passed 87 tests. CloudSyncKit passed 99 tests; Galavant, Yes Chef, and Fit Happens iOS compatibility builds passed against jon-platform PR #314.
- **Owed:** sync-check-says-why's device gate, in [device-passes.md](device-passes.md).

## 2026-12-13 — Find and Refresh hours fill the weekly grid (`effort/hours-refresh-fills-weekly-grid`)

- **Result:** Find and Refresh now derive and store structured weekday hours alongside the source text; manual hours require confirmation before a forced refresh.
- **Verification:** Ran against ba2e617 (pushed to origin/effort/hours-refresh-fills-weekly-grid). Passed: xcodebuild test-without-building -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -only-testing:GalavantTests -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO; ./scripts/check-drift.sh; xcodebuild build-for-testing -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO; swift test --package-path GalavantMCP; swift test --package-path GalavantLibrary; swiftlint lint --strict. Failed: none. check-drift.sh passed; headless GalavantTests passed (86 tests in 19 suites).
- **Owed:** hours-refresh-fills-weekly-grid's device gate, in [device-passes.md](device-passes.md).

## 2026-12-13 — Booking reminders move to Calendar; the sync check says why (`plan/booking-calendar-and-sync-check`)

- **Result:** From Jon's second report. **booking-opens S2 is retired:** the alert didn't fire because the Settings
  switch was never turned on (Jon didn't find it), and the design also depended on the phone's sync, which was in
  error. Jon chose to replace the notifications with a tapped **Add to Calendar** (ADR-0056 D11, superseding D3),
  briefed as `booking-calendar-reminder`. **Sync finding:** Jon's iPhone read "Sync error", detail "Couldn't check
  which records have synced.", which `SyncHealthModel` writes in place of the real error; briefed as
  `sync-check-says-why`, queued ahead of the calendar work.
- **Verification:** Jon's reports, 2026-12-13; the cause read in `SyncHealthModel.currentSyncFailureReport` and
  `BookingReminderModel.setEnabled`.

## 2026-12-13 — Device passes, first sitting (`plan/device-passes-2026-12-13`)

- **Result:** **backup-variant passed** and its gate is cleared. **iCloud identity:** Jon's phone read on Production
  and Galavant Dev; OQ3 is answered (same record name in both environments) and OQ1–OQ2 are half answered in ADR-0051.
  Wendy's reading stays owed. **Held:** the chat helper was reinstalled and the ChatGPT plugin refreshed, so the line
  is gone. No new MCP tools is expected: booking rules from Chat (#261) travel inside `stage_trip_return` as
  `booking_window`, not as a tool. **Finding:** Find/Refresh hours fills only the hours text, never the Weekly hours
  grid, and Refresh doesn't re-fetch; queued as `hours-refresh-fills-weekly-grid`.
- **Verification:** Jon's reports and his iCloud identity readout, 2026-12-13; the hours finding read in
  `FieldSupplement.swift` and `IdeaFormModel.supplementHours()`.

## 2026-12-13 — Adopt the shared AI menu (`effort/handoff-menu-adoption`)

- **Result:** Replaced the trip's local AI toolbar menu with LLMHandoffUI's shared menu, preserving both handoff purposes and paste routing. Ask now now uses the shared Toggle bound to chat state.
- **Verification:** Ran against 7619964 (pushed to origin/effort/handoff-menu-adoption). Passed: xcodebuild build-for-testing -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO; swift test --package-path GalavantMCP; swift test --package-path GalavantLibrary; swiftlint lint --strict. Failed: none. SwiftLint and all package test suites passed; GalavantUITests compiled and linked but did not run.
- **Owed:** handoff-menu-adoption's device gate, in [device-passes.md](device-passes.md).

## 2026-12-13 — Adopt ChatAccessKit's export refresh (`effort/chat-access-export-refresh-adoption`)

- **Result:** Moved Galavant's export refresh lifecycle, background task assertion, cancellation, and outcome state into ChatAccessKit. Kept the Galavant export rows and builder, app-owned background notification hook, and existing Settings wording; reduced app coverage to an injected-folder format check.
- **Verification:** Ran against 8df9242 (pushed to origin/effort/chat-access-export-refresh-adoption). Passed: xcodebuild test-without-building -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -only-testing:GalavantTests -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO; xcodebuild build-for-testing -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO; swift test --package-path GalavantMCP; swift test --package-path GalavantLibrary; swiftlint lint --strict. Failed: none. The headless GalavantTests run passed all 85 tests. The drift gate passed SwiftLint, GalavantLibrary tests, and the GalavantUITests build. No device pass is required by the brief.

## 2026-12-13 — Day design rows keep identity (`effort/day-design-writes-in-place`)

- **Result:** Day note and time zone setters update existing rows in place, inserting only when absent. Day moves apply the pre-move content to destination days without deleting rows that remain.
- **Verification:** Ran against 1148966 (NOT pushed: no upstream branch). Passed: xcodebuild build-for-testing -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO; swift test --package-path GalavantMCP; swift test --package-path GalavantLibrary; swiftlint lint --strict; swift test --package-path GalavantLibrary --filter TripDayNoteTests|DayMoveTests|TripMoveDayDatabaseTests|TripDayDesignWriteInPlaceTests. Failed: none. check-drift passed: SwiftLint clean, all GalavantLibrary suites passed, and GalavantUITests compiled and linked.
- **Owed:** day-design-writes-in-place's device gate, in [device-passes.md](device-passes.md).

## 2026-12-12 — Device passes pruned by the triage (`plan/device-pass-triage`)

- **Result:** `device-passes.md` goes from 35 owed plus 14 older to 11, applying jon-platform's
  `docs/reviews/2026-12-12-device-pass-triage.md` (Galavant section) under `agent-collaboration.md` § Device gates.
  **Kept (risk):** M5, sync failure status, iCloud identity readings, launch-lock (device half), one folded Chat
  access pass (chat-access S2–S4, hand-off-purposes, Chat also said), plan snapshot, guide-slot-filling (data half),
  booking-opens S2, backup-variant, trips match, and M7 calendar dogfood (moved up from Older; ADR-0034 waits on it).
  **Replaced:** stay-tap-freeze and itinerary-scroll-freeze by plan-snapshot; guide-dossier-panel by
  ideas-map-and-guide; rank-list-label's list names by guide-list-filter. **Lapsed (feel, covered by daily use):**
  planning chrome alignment, stay-grouped day lens, Visited roll-up, idea-dossier, region-guide, guide-trip-lens, day
  design, trip-rationale-fields, ideas-map-and-guide, route-ideas, chat-reevaluation, guide-deliberation,
  guide-list-filter, taste-notes (its sync is in the M5 pass); their judge questions went to Jon as one message.
  **Setup done:** booking-opens S3 and rank-list-label were schema deploys, and the 2026-12-09 `cktool` export shows
  `ideas.bookingWindow` and `tripIdeas.rationalePriorityList` on Production. **Retired:** release-on-request (a
  jon-platform mini step; the mini's release log shows iPad requests releasing builds, 576 among them), the 13
  remaining **Older** lines, and **day-reorder** whole. The triage kept its "export the itinerary" step, but the
  calendar export has no entry point in the app (ADR-0034 demoted it; nothing calls `CalendarExportClient`), so the
  step can't be run, and the export identity following the stop is covered by day-reorder's tests. The
  bounded-intelligence gate is a decision, so it moved to `open-questions.md`. The chat helper reinstall moved under
  **Held** as an ops step. The run sheet is rewritten as four sittings.
- **Verification:** the architect ran launch-lock's files half: `testflight --feedback` on 2026-12-12 has no tester
  feedback and no crash report since 2026-11-08 (those four were the itinerary freeze plan-snapshot fixed). It names
  no termination codes, so the `busy`/`suspended` count isn't readable from files and is dropped. `jon-todo`'s
  count reads 11.

## 2026-12-09 — Device passes as a run sheet (`plan/device-pass-run-sheet`)

- **Result:** `device-passes.md` gains a run sheet: every gate, **Older** included, as seven sittings (before you
  start, the iPad alone, the iPad with ChatGPT, the iPhone, Wendy, the calendar, later), each step naming the gates
  it serves. The M7 calendar dogfood is written out as steps, with Part 3 E skipped because Day design covers a day's
  time zone now. Lines that left the gates: **rc-server-clean-restart** passed on the mini's evidence (after the
  2026-12-08 restart, `rc-server status` shows all eight servers running from the new log paths, no err log contains
  "already served", Mac Health reads all healthy, and this plan was written in a session served by the `galavant` server). **Chat access
  setup** is done: the helper is installed, the `galavant` tunnel is live and ready, and `MCP/Exports` has a file from
  each device; its Refresh check is chat-access S4's. **M4 CloudKit BLOB sync** folds into the M5 gate, which already
  held its round trip. The Held schema-deploy line becomes **Trips match on every device**, since the deploy is done.
  The two Held taste-notes lines merge into the Owed one, which had shipped. From **Older**, **Evaluate re-paste
  flow** and the v2 project-instructions re-copy are superseded by chat-reevaluation's re-paste and 1.3's re-copy.
  Idea dossier loses its iPad placement check, which Dossier over the map replaced.
- **Verification:** `cktool` exports of Production and Development on 2026-12-09 match exactly, including
  `tasteNotes`, `tripIdeas.rationalePriorityList`, `ideas.bookingWindow` and `trips.visitedRolledUpAt`, so the gates'
  deploy steps are done. TestFlight 0.2.0 (576) is tagged at 92e5c83, `main`'s head. The backup-variant step stops at
  the restore confirmation: CloudSyncKit checks the file before asking, so a refused Development backup and a
  TestFlight backup reaching "Restore This Backup?" prove the gate without a live restore. `jon-todo`'s count reads 35.

## 2026-12-07 — Adopt BookingWindowKit (`effort/booking-window-kit-adoption`)

- **Result:** BookingWindowKit now supplies Galavant's booking rules and civil-date types; the same-day monthly opening case flows through Chat and handoffs.
- **Verification:** Ran against c60939e (pushed to origin/effort/booking-window-kit-adoption). Passed: xcodebuild -project Galavant.xcodeproj -scheme Galavant -destination generic/platform=iOS -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO build; xcodebuild -project Galavant.xcodeproj -scheme Galavant -destination generic/platform=iOS -skipMacroValidation CODE_SIGNING_ALLOWED=NO build; ./scripts/check-drift.sh; xcodebuild build-for-testing -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO; swift test --package-path GalavantMCP; swift test --package-path GalavantLibrary; swiftlint lint --strict; swift test --package-path GalavantLibrary --filter BookingWindowTests. Failed: none.

## 2026-12-06 — Adopt the shared opening-hours packages (`effort/opening-hours-kit-adoption`)

- **Result:** Moved weekly-hours types, parser, and structured model request to shared packages; preserved encoded values and left string extraction unchanged.
- **Verification:** Ran against 2d5aaea (pushed to origin/effort/opening-hours-kit-adoption). Passed: xcodebuild -project Galavant.xcodeproj -scheme Galavant -destination generic/platform=iOS -skipMacroValidation CODE_SIGNING_ALLOWED=NO build; xcodebuild build-for-testing -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO; swift test --package-path GalavantMCP; swift test --package-path GalavantLibrary; swiftlint lint --strict. Failed: none.

## 2026-11-30 — Remote Control restart recovery (`effort/rc-server-clean-restart`)

- **Result:** After the mini restarts, `rc-server run` waits out the first 3 minutes after boot and then the network before it starts `claude`, and each launch gets fresh logs. `rc-server status` prints each server's live link and last seen status, and `mac-health` (formerly `tunnel-health`) reports an `already served` conflict to Jon instead of calling it healthy. Code is jon-platform #202 (`effort/rc-server-clean-restart`); this branch, of the same name, carries Galavant's records.
- **Verification:** Ran against 2f418cc (pushed to origin/effort/rc-server-clean-restart). Passed: swift test --package-path GalavantLibrary; git diff --check. Failed: none. PR #202 records both rc-server test shells, both tunnel-health test shells, and zsh syntax checks passing. Reinstalling the mini agents remains Jon’s step.
- **Owed:** rc-server-clean-restart's device gate, in [device-passes.md](device-passes.md).

## 2026-11-28 — One-tap release from the iPad (`effort/release-on-request`)

- **Result:** `testflight-renew request <app>` queues a release that a second LaunchAgent on the mini runs from the logged-in session, and renewal and release messages now go through the signed TestFlight Notifier app (jon-platform ADR-0012, ADR-0010 Amendment 1). Code is jon-platform #199 (`effort/release-on-request`); this branch, of the same name, carries Galavant's records.
- **Verification:** jon-platform #199: `bash -n scripts/testflight-renew` and `scripts/tests/testflight-renew.sh` passed under `/bin/bash` and `bash`, with `open`, `osacompile`, and `codesign` stubbed. Here: `check-handoff --strict` passed. No Galavant code changed. Installing on the mini is Jon's gate.
- **Owed:** release-on-request's device gate, in [device-passes.md](device-passes.md).

## 2026-11-28 — Backups say which build made them (`effort/backup-variant`)

- **Result:** Galavant backup configurations now stamp the exporting build variant, so TestFlight Galavant rejects development backups while Galavant Dev remains distinguishable.
- **Verification:** Ran against bcadafd (pushed to origin/effort/backup-variant). Passed: `scripts/check-drift.sh` (swiftlint lint --strict, 0 violations; swift test --package-path GalavantLibrary, one suite reporting 13 known issues; swift test --package-path GalavantMCP; xcodebuild build-for-testing and test-without-building -only-testing:GalavantTests on iPhone 18 Pro). Failed: none. GalavantUITests compiled and linked but were not run.
- **Owed:** backup-variant's device gate, in [device-passes.md](device-passes.md).

## 2026-11-28 — Booking rules from Chat (`effort/booking-opens-s3`)

- **Result:** Added the synced booking window fact, Chat handoff parsing, local opening calculations, and Use actions in the stop editor and To Book sheet. Booking sources and Visit notes are available from the booking surfaces.
- **Verification:** Ran against df90a24 (pushed to origin/effort/booking-opens-s3). Passed: xcodebuild test-without-building -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -only-testing:GalavantTests -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO; xcodebuild build-for-testing -scheme Galavant -destination platform=iOS Simulator,name=iPhone 18 Pro -skipMacroValidation -onlyUsePackageVersionsFromResolvedFile CODE_SIGNING_ALLOWED=NO; swift test --package-path GalavantMCP; swift test --package-path GalavantLibrary; swiftlint lint --strict. Failed: none. 764 GalavantLibrary tests and 11 GalavantMCP tests passed; 86 headless GalavantTests passed; GalavantUITests compiled and linked.
- **Owed:** booking-opens S3's device gate, in [device-passes.md](device-passes.md).

## 2026-11-27 — Booking reminders on Jon’s devices (`effort/booking-opens-s2`)

- **Result:** Added a device-local, off-by-default booking reminder setting with a pure planner, nearest-50 cap, 30-minute lead, and change-based reconciliation. Reconciliation follows trip-day time zones and notification taps open the trip’s To Book sheet.
- **Verification:** check-drift.sh passed: SwiftLint, GalavantLibrary 755 tests, GalavantMCP 151 tests, and generated app test-target build. Headless GalavantTests passed: 85 tests.
- **Owed:** booking-opens S2's device gate, in [device-passes.md](device-passes.md).

## 2026-11-27 — Booking opens S1 — the date (`booking-opens-s1`)

- **Result:** Adds a synced booking opening moment to trip stops, destination-zone editing and display, opening classification and To Book groups, and a header count for restaurants without an opening date. The To Book sheet refreshes its groups as opening times pass.
- **Verification:** scripts/check-drift.sh passed: SwiftLint, package tests (751, 151, 5, 17, 38 and 11 tests), and the GalavantUITests build. The headless app-target run passed with 85 tests in 17 suites.
- **Device pass:** passed 2026-11-27 on Jon's iPad, TestFlight 0.2.0 (558), after the Production deploy of `tripIdeas.bookingOpensAt`. Sweet Basil (Vail, Feb 9), set To book with Booking opens on Jan 10, 9:00 AM, showed under Opens later in the To Book sheet. With a trackpad, clicking the picker's time does nothing; tapping it works.

## 2026-11-17 — Show one of Chat's named lists in the guide, in rank order (`effort/guide-list-filter`)

- **Result:** Added a region and category scoped picker for Chat's named ranked lists. Selected lists order guide cards, filter the map, and combine with shelf and open-slot filters.
- **Verification:** scripts/check-drift.sh passed, including 747 GalavantLibrary tests and 151 GalavantMCP tests plus the UI-test build; headless GalavantTests passed with 75 tests in 17 suites.
- **Owed:** guide-list-filter's device gate, in [device-passes.md](device-passes.md).

## 2026-11-10 — Name Chat ranked lists (`effort/rank-list-label`)

- **Result:** Added list names to ranked handoff returns, persisted them beside each trip stop rank, and displayed them in considering rows, guide cards, candidate cards, and the trip dossier. Added the nullable synced tripIdeas.rationalePriorityList column.
- **Verification:** scripts/check-drift.sh passed: SwiftLint, 746 GalavantLibrary tests, 11 GalavantMCP tests, and the GalavantUITests build. Headless GalavantTests passed: 74 tests.
- **Owed:** rank-list-label's device gate, in [device-passes.md](device-passes.md).

## 2026-11-10 — Guide deliberation: trip ranks, day Guide button, Michelin ladder (`effort/guide-deliberation`)

- **Result:** Guide trip-lens cards show open-choice Chat medals; itinerary day headers open their region Guide; the manual Michelin picker stores Guide, Bib Gourmand, stars, and keys as recognizable evaluations.
- **Verification:** scripts/check-drift.sh passed; headless GalavantTests passed with 73 tests.
- **Owed:** guide-deliberation's device gate, in [device-passes.md](device-passes.md).

## 2026-11-09 — Re-evaluate with Chat and medals (`effort/chat-reevaluation`)

- **Result:** A newer Chat return now replaces the trip's rationale and per-return ranking on matching places. Resolve collisions fold automatically, and the top three show accessible medals while the choice is open.
- **Verification:** scripts/check-drift.sh passed: SwiftLint, GalavantLibrary and GalavantMCP package tests, and GalavantUITests build-for-testing. Headless GalavantTests passed with 73 tests.
- **Owed:** chat-reevaluation's device gate, in [device-passes.md](device-passes.md).

## 2026-11-09 — Plan: re-evaluate with Chat; medals (`plan/chat-reevaluation`)

- **Result:** ADR-0055 gains D8 (a newer return from Chat replaces its earlier evaluation, and a re-rank within one
  conversation replaces that conversation's ranking) and D9 (gold, silver and bronze for Chat's top three where the
  choice is open). ADR-0037 OQ5 is amended so that Keep Both is retired. New brief
  [`chat-reevaluation`](efforts/archive/chat-reevaluation.md). It supersedes
  [`rationale-priority-per-return`](efforts/archive/rationale-priority-per-return.md), which was never dispatched,
  because its "a repeat keeps its first stamp" rule went the opposite way.
- **Why:** Jon's dogfooding, 2026-11-09. He re-ranked with Chat and restaged. Merge kept the old rank and stacked the
  old and new reasoning, and Keep Both was the only way to keep a rank.

## 2026-11-09 — Ideas along the way (`effort/route-ideas`)

- **Result:** Added the selected-day route corridor, its filtered and cached idea pins, and one-tap add or move scheduling from idea detail.
- **Verification:** scripts/check-drift.sh passed: SwiftLint, GalavantLibrary tests, GalavantMCP tests, and the GalavantUITests build. Headless GalavantTests passed (73 tests).
- **Owed:** route-ideas's device gate, in [device-passes.md](device-passes.md).

## 2026-11-09 — Gate cleared: trip-rationale-priority; follow-up brief (`plan/rationale-priority-per-return`)

- **Gate cleared by Jon, 2026-11-09:** the architect imported `rationalePriority` and `rationalePriorityOutOf` on
  `tripIdeas` to Development with `cktool` (Production unchanged by the import), Jon deployed to Production, merged #239,
  and confirmed on TestFlight that Chat's pick shows and survives a shortlist reorder.
- **Follow-up:** [`rationale-priority-per-return`](efforts/archive/rationale-priority-per-return.md) counts a rank's "of N" per
  return, as ADR-0055 D7 says, instead of across the whole handoff session.

## 2026-11-09 — Preserve Chat’s ranked priority through shortlist changes (`effort/trip-rationale-priority`)

- **Result:** Chat’s one-based priority and ranked-set size now persist on each trip stop, survive shortlist reordering, matching, duplicate merges, and history backfill, and appear as Chat’s pick in On this trip and candidate review. Adds the nullable CloudKit fields, which need import and Production deployment before TestFlight, and updates the handoff instructions.
- **Verification:** scripts/check-drift.sh passed: SwiftLint, 721 GalavantLibrary tests, 151 GalavantMCP tests, and the GalavantUITests build. Headless GalavantTests passed: 71 tests.
- **Owed:** trip-rationale-priority's device gate, in [device-passes.md](device-passes.md).

## 2026-11-09 — Ideas map and Guide (`codex/ideas-map-and-guide`)

- **Result:** Restored pin taps, added a focused pin with camera panning, removed Ideas browse controls while the regular-width Guide is open, and added one-tap placement into an open meal slot from the dossier and cards.
- **Verification:** scripts/check-drift.sh passed; headless GalavantTests passed (71 tests).
- **Owed:** ideas-map-and-guide's device gate, in [device-passes.md](device-passes.md).

## 2026-11-09 — Drag days into a new order in Shape Trip (`effort/day-reorder`)

- **Result:** Shape Trip now reorders days as units, moving their scheduled stops, summaries, regions, and time-zone overrides while lodging remains with its nights. Booking and past-day locks are checked again inside the write transaction; only edited summaries are committed before a move.
- **Verification:** scripts/check-drift.sh passed (lint, package tests, UI-test build, handoff hygiene); headless GalavantTests passed with 71 tests.
- **Owed:** day-reorder's device gate, in [device-passes.md](device-passes.md).

## 2026-11-08 — Chat's trip rationale fields (`effort/trip-rationale-fields`)

- **Result:** Trip stops keep visit, why, and fit in separate synced fields. The dossier shows trip context, backfills from local handoff history, and moves Taste Notes according to visit history.
- **Verification:** scripts/check-drift.sh passed: GalavantLibrary 706 tests in 75 suites (13 known issues), related package suites 151/17, 5/1, 17/3, 38/5, and 11/1; headless GalavantTests passed: 71 tests in 15 suites.
- **Owed:** trip-rationale-fields's device gate, in [device-passes.md](device-passes.md).

## 2026-11-08 — Day design in Shape Trip (`effort/day-design-sheet`)

- **Result:** Shape Trip now edits each day’s region, time zone, and summary; itinerary headers display those facts and open the focused day editor. The meal lens carries day summaries on iPad and iPhone.
- **Verification:** check-drift.sh passed (SwiftLint, 922 GalavantLibrary tests, GalavantUITests build); headless GalavantTests passed (70 tests).
- **Owed:** day-design-sheet's device gate, in [device-passes.md](device-passes.md).

## 2026-11-08 — CloudKit expected-fields list covers every synced column (`claude/cloudkit-expected-fields-test`)

- **Result:** cloudkit-expected-fields.txt now lists all 434 CloudKit fields of the 26 synced tables, and CloudKitSchemaCoverageTests fails when a synced column's value or modification-time field is missing from it, so testflight's Production check covers what the code syncs.
- **Verification:** scripts/check-drift.sh (swiftlint, GalavantLibrary and GalavantMCP tests, UI-test build; UI tests compiled, not run). Removing trips visitedRolledUpAt from the list fails the new test. The list passes testflight's expected-fields check against a read-only Production export of 2026-11-07.

## 2026-11-08 — Filling slots from the guide (`effort/guide-slot-filling`)

- **Result:** Adds the guide Add to Trip menu, meal-slot focus, alternative management, and hotel stays using the trip operations.
- **Verification:** scripts/check-drift.sh passed: 685 GalavantLibrary tests, SwiftLint, handoff checks, and the GalavantUITests build; 70 headless GalavantTests passed.
- **Owed:** guide-slot-filling's device gate, in [device-passes.md](device-passes.md).

## 2026-11-08 — Trip lens from the region guide (`effort/guide-trip-lens`)

- **Result:** Added a read-only guide lens that projects each selected trip’s regional meal slots and night runs from a snapshot-built TripPlan, with trip badges and compact/regular layouts.
- **Verification:** scripts/check-drift.sh passed: 885 package tests, 11 headless GalavantTests, and GalavantUITests compiled and linked.
- **Owed:** guide-trip-lens's device gate, in [device-passes.md](device-passes.md).

## 2026-11-08 — Dossier over the map (`effort/guide-dossier-panel`)

- **Result:** Ideas and the Region Guide now keep their list visible while a place dossier floats over the map on regular width, or opens in a half-height sheet on compact width. The dossier uses explicit panel or navigation-bar chrome, and switching places replaces the dossier in place.
- **Verification:** scripts/check-drift.sh passed: SwiftLint, GalavantLibrary and GalavantMCP tests, and the GalavantUITests build. Headless IdeasListDeleteTests and RegionGuideModelTests passed (5 tests across 2 suites).
- **Owed:** guide-dossier-panel's device gate, in [device-passes.md](device-passes.md).

## 2026-11-07 — Region guide: see what we know about a place's restaurants and hotels (`effort/region-guide`)

- **Result:** Added a one-pass region-guide read model, guide screen, scoped map, and entry from Ideas. Cards group by current source-native accolades, show planner interests and notes, and derive default-hidden Not for Me places from interest.
- **Verification:** scripts/check-drift.sh passed (SwiftLint, package suites, and GalavantUITests build-for-testing); headless GalavantTests passed 64 tests.
- **Owed:** region-guide's device gate, in [device-passes.md](device-passes.md).

## 2026-11-07 — Idea dossier: tapping a place reads it before it edits (`effort/idea-dossier`)

- **Result:** Added a shared IdeaDossier projection and per-idea observable model, and wired Ideas, Trip, and Today to a read-first dossier. Ideas taps now open the dossier with interest editing, note creation, photo browsing, and a route to the existing editor.
- **Verification:** scripts/check-drift.sh passed: SwiftLint, 665 GalavantLibrary tests, 11 GalavantMCP tests, and GalavantUITests build-for-testing. Headless GalavantTests passed: 62 tests.
- **Owed:** idea-dossier's device gate, in [device-passes.md](device-passes.md).

## 2026-11-07 — Plan snapshot (`effort/plan-snapshot`)

- **Result:** Stored plan snapshots and one-pass itinerary facts remove repeated per-row plan work.
- **Verification:** scripts/check-drift.sh passed; 659 package tests passed; app-target tests were not run because the compile-only constraint prohibits simulator use.
- **Owed:** This slice's device gate, in [device-passes.md](device-passes.md).

## 2026-11-07 — Itinerary scroll freeze (`fix/itinerary-scroll-freeze`)

- **Result:** Unplanned fix on branch fix/itinerary-scroll-freeze. Removed `.onScrollGeometryChange` and the hero collapse, which froze the iPad itinerary on Eastern France and Bavaria/Dolemites. The hero is now each list's first section and scrolls away with it. Add Ideas moved below the segmented control. `NEXT_UP.md` is unchanged. Why the modifier freezes this list is still unknown, and so is why the freeze seemed to start only recently; see `KNOWN-ISSUES.md`.
- **Verification:** scripts/check-drift.sh (swiftlint, GalavantLibrary tests, and UI-test build; UI tests compiled, not run). On the iPad, TestFlight 0.2.0-487 scrolled and 0.2.0-491 froze. A Dev build with the modifier removed scrolled; restoring it froze again, including with cheap threshold-only callbacks and isolated state. Eastern France passed on a Dev build of the hero-in-list version before the final cleanup.
- **Owed:** the `itinerary-scroll-freeze` device gate, in [device-passes.md](device-passes.md).

## 2026-11-06 — Taste notes: keep what we learn about places, in our own words (`effort/taste-notes`)

- **Result:** Added a synced TasteNote record with durable place identity, direct add/edit/delete, reviewed conversation import, and bounded note context in trip briefs and chat.
- **Verification:** scripts/check-drift.sh passed (652 tests in 66 suites, 13 known issues, package test suites, UI-test build); headless GalavantTests passed (57 tests in 14 suites); check-handoff --strict.
- **Owed:** taste-notes's device gate, in [device-passes.md](device-passes.md).

## 2026-11-06 — Chat access S4 — Read tools (`effort/chat-access-read-tools`)

- **Result:** Completed on branch effort/chat-access-read-tools; moved the export transport from jon-platform #128 and Yes Chef adoption from yes-chef #458 into Galavant trip exports, read tools, and token-aware staging.
- **Verification:** scripts/check-drift.sh (644 GalavantLibrary tests, 13 known issues, and UI-test build); swift test --package-path GalavantMCP (11 tests); headless GalavantTests (57 tests in 14 suites on iPhone 18 Pro, iOS 27); check-handoff --strict.
- **Owed:** chat-access S4's device gate, in [device-passes.md](device-passes.md).

## 2026-11-06 — Chat access S3 — Stage trip seeds into Evaluate (`effort/chat-access`)

- **Result:** Trip seeds stage from chat into Evaluate and open the existing trip seed review. A successful import claims the inbox file, and retrying a failed claim reuses existing trip rows and the seed document.
- **Verification:** The drift gate passed with 851 library tests (13 known issues), five helper tests, and the UI-test build. All 55 headless GalavantTests passed.
- **Owed:** chat-access S3's device gate, in [device-passes.md](device-passes.md).

## 2026-11-05 — Chat access S2: stage options into Evaluate (`effort/chat-access-s2`)

- **Result:** Added the Galavant MCP staging helper, shared validation and import, and an opt-in iCloud inbox in Evaluate.
- **Verification:** The drift gate passed, including package and helper tests and the UI-test build; 53 headless app tests passed.

## 2026-11-05 — Chat access S1: `ChatAccessKit` (jon-platform `effort/chat-access-kit`, `effort/chat-access-variant-validation`; yes-chef `effort/chat-access-kit-adoption`)

- **Result:** Yes Chef's iCloud Drive inbox transport moved into jon-platform's `ChatAccessKit` ([#123](https://github.com/jonphillips/jon-platform/pull/123)), and Yes Chef adopted it ([#454](https://github.com/jonphillips/yes-chef/pull/454)). Debug builds and the helper's `--variant dev` now use `MCP-Dev/`, and the helper rejects any other argument ([#126](https://github.com/jonphillips/jon-platform/pull/126)). No Galavant code changed, and Vinyl Fever doesn't use the kit.
- **Verification:** `ChatAccessKit` tests, 14 helper tests, and 119 `YesChefTests`, run during the review of #454 and #126.
- **Device gate:** Yes Chef's gate passed on Jon's device report of 2026-11-05: on TestFlight, a staged recipe and a staged hand-off return both opened and discarded, and Yes Chef Dev on the same device didn't list them.

## 2026-11-05 — Hand off purposes (`effort/hand-off-purposes`)

- **Result:** Unified the trip AI menu and routed pasted recommendations and conversation seeds to their matching handoff sessions; markerless seeds import with a warning. Removed Discuss from Ideas.
- **Verification:** Schema and package tests, the UI-test build, and 53 headless app-model tests passed.

## 2026-11-04 — Protect the shared database at suspension (`effort/launch-lock-suspension`)

- **Result:** Added a serial sync start and redrain gate, quiet-only background suspension, protected bootstrap with timing logs, and extension suspension handling; jon-platform PR #116 supplied the shared start seam.
- **Verification:** Focused suspension tests, scripts/check-drift.sh, and 48 headless GalavantTests passed; CloudSyncKit verification is recorded on jon-platform PR #116.
- **Owed:** launch-lock-suspension's device gate, in [device-passes.md](device-passes.md).

## Tidied device-passes.md (`plan/device-passes-tidy`) — 2026-11-04

- **Result:** Split the file into Owed now, Held and Older, added how entries get added and cleared, and moved the
  production cutover and schema-deploy notes into a standing state and rule. Gates for work that isn't built yet
  (hand-off purposes, chat access, launch lock) are now Held. The identity readings gate no longer says "after the
  next TestFlight build", because 0.2.0-486 and later carry the readout. No pass was removed.
- **Verification:** Docs only. A script confirmed every other gate line moved unchanged; `check-handoff --strict` ran
  on the branch.

## Stay-tap freeze (`effort/stay-tap-freeze-probe`) — 2026-10-31

- Tapping a stay label on iPad no longer freezes the planning column. A temporary probe confirmed
  the loop before the fix: 59 offset samples alternating 0.0 ↔ 318.5, 59 header-state transitions,
  and 90 SwiftUI observation-feedback warnings. The hero image now sits above the itinerary list,
  outside its `safeAreaInset`, so hiding it can't change the scroll measurement. The collapse rule
  `TripHeaderCollapse.next` adds hysteresis: collapse past 40 pt, expand only at the top. The
  time-zone task keys on `TripPlan.scheduledStopCoordinates` instead of rebuilding the itinerary on
  every body pass, and the centroid reads the same list. No schema, sync or contract change.
- **Verification.** `scripts/check-drift.sh` passed; headless `GalavantTests` passed 48 tests,
  including the hysteresis tests. The architect ran `TripPlanTests` on `490627e`: 41 passed, including
  `scheduledStopCoordinatesMatchResolvedPlacedItineraryStops`. The iPad/iPhone stay-tap check and
  the § 4 capsule styling check remain in `device-passes.md`. The architect wrote this handoff at
  Jon's request after PR 193 merged.

## Stay-grouped day lens (`effort/stay-grouped-day-lens`) — 2026-10-31

- The canvas now has one lens strip: stay labels group the days slept there, and day labels remain
  compact across a month boundary. Stay/day selection stays mutually exclusive; the separate
  lodging strip is removed. Day ownership is a pure `TripPlan` projection, including move days,
  checkout day, and overlapping stays. No schema or migration changed.
- **Verification.** `scripts/check-drift.sh` passed SwiftLint (0 violations), all GalavantLibrary
  suites (613 tests, 9 known issues), and the GalavantUITests build. The focused TripStay suite
  passed 44 tests with 1 known issue. The grouped-lens iPad review remains in `device-passes.md`;
  the repo verification rule reserves device screenshots and walkthroughs for Jon.

## Planning chrome alignment (`effort/planning-chrome-alignment`) — 2026-10-31

- Trip planning now uses one Hand off menu, map-only day colors, quieter day headers and stop rows,
  and a collapsing itinerary hero image. Empty and invalid recommendation pastes surface warnings;
  their UI actions read the clipboard and pass text into the model. No schema or scheduling
  semantics changed. The iPad verification moved to `device-passes.md` per architect review.
- **Verification.** `scripts/check-drift.sh` passed SwiftLint, all GalavantLibrary suites, and the
  GalavantUITests build. Headless `GalavantTests` passed 45 tests after adding empty and invalid
  clipboard coverage. UI tests were compiled and linked but not run.

## iCloud identity readout (`effort/adr-0051-s0-identity-readout`) — 2026-10-30

- Settings → Planners now shows this device's CloudKit user record name and the travel-party share participants' identity, role, permission, and acceptance details. Refresh reads the current share from the correct private or shared database, falling back to SQLiteData's stored share copy when CloudKit fetch fails; Copy exports the full readout. The feature performs no writes and adds no schema or migration.
- **Verification.** `scripts/check-drift.sh` passed SwiftLint, all GalavantLibrary suites (816 tests, 9 known issues), and the GalavantUITests build. Headless `GalavantTests` passed 43 tests. The Production two-phone readout and Galavant Dev reading for OQ1–OQ3 remain a device gate.

## Visited roll-up (`effort/visited-rollup`) — 2026-10-30

- Past dated trips mark eligible scheduled, day-placed, not-skipped pool ideas as Visited once. Stops
  and their completion/skip overlays remain unchanged. Alternatives count only when checked off.
- Added nullable synced `Trip.visitedRolledUpAt` with an additive migration. Development sync must push
  the field and Production schema must be deployed before the next TestFlight build; the two-device
  visited roll-up check remains in `docs/device-passes.md`.
- **Verification.** `scripts/check-drift.sh` passed SwiftLint, all GalavantLibrary suites (809 tests,
  9 known issues), and the GalavantUITests build. Headless `GalavantTests` passed 43 tests. The
  Production schema deploy and device pass remain owed.

## Keep Chat's note and find ruled-out places (`effort/seed-handoff-cleanups`) — 2026-10-30

- Recommendation pastes retain surrounding prose or top-level string notes from a JSON object.
  The review shows the note, lets Jon save it once to Trip Documents, and clears it when the sheet
  closes. Unresolved ruled-out stops can open Find on Map; resolving one keeps its declined status
  and reason while adding the place to the Ideas pool. No schema, migration, or sync contract changed.
- **Verification.** `scripts/check-drift.sh` passed: SwiftLint (0 violations), all GalavantLibrary
  suites (805 tests, 9 known issues), and the GalavantUITests build. Headless `GalavantTests` passed
  42 tests. The device sync and Ruled out flow remain a verification gate.

## Sync status reports what didn't sync (`effort/sync-failure-surfacing`) — 2026-10-30

- `SyncHealthModel` now feeds the reducer the CloudSyncKit report counts, retains its verdict cache,
  coalesces overlapping refreshes, and surfaces report errors without hiding a start error. The
  Settings detail names stuck ideas, trips, and their children, groups rows by parent, and retries
  selected rows. The engine and failure report share one captured table-type pack. No schema or
  migration changed.
- **Verification.** `scripts/check-drift.sh` passed: SwiftLint (0 violations), all GalavantLibrary
  suites (802 tests, 9 known issues), and the GalavantUITests build. Headless `GalavantTests` passed
  41 tests. Real-device status and retry behavior remain a verification gate.

## Gates cleared: Galavant Dev, travelProfiles schema, TestFlight setup and first release, Wendy's share (`plan/close-dev-and-schema-gates`) — 2026-10-30

- **Galavant Dev portal setup and device pass (ADR-0050).** Jon built and installed Galavant Dev.
  `devicectl` shows `com.jonphillips.galavant.dev` installed next to `com.jonphillips.galavant` on the
  iPhone. Separate libraries, the share sheet, "CloudKit Development" in Settings and Weather are
  confirmed on Jon's word.
- **`travelProfiles` Production schema deploy.** Checked with `cktool export-schema`: Development and
  Production schemas are identical, and Production's `travelProfiles` has `travelPartyID`, `plannerID`
  and `preferences`. The two-device TestFlight check of the profile is now a verification gate.
- **TestFlight one-time setup and first release.** `testflight` is on PATH, `asc` 5.17.1 matches the
  pin, and the `cktool` token works. The first real run shipped **0.2.0 (477)**: the schema gate passed,
  the build uploaded and processed, the `testflight/0.2.0-477` tag is pushed, and What to Test is set.
  `testflight --feedback` wrote its file, but only the crash list filled in. The tester-feedback query
  fails with "AppId is invalid; must be a positive long number": the script passes the bundle ID where
  `asc testflight feedback list` needs the numeric App Store Connect app ID. That's a jon-platform
  script fix, not a Galavant gate.
- **Production cutover Phase 6: Wendy's install and share acceptance.** Jon reports Wendy installed
  from TestFlight, ran the app, and accepted his share. Recorded on his word. She hasn't added content
  yet, so the two-way changes, image round trip and pinned reservation (the M5 gate) stay owed.

## TestFlight release workflow (`effort/testflight-script`) — 2026-10-10

- Added Galavant's `testflight.conf`, ignored local archives/exports/recovery state, and documented
  git-derived `CURRENT_PROJECT_VERSION` as a floor override. The shared `testflight` command checks
  CloudKit Schema Language parity, verifies the unpacked IPA before Xcode upload, and, after a
  `--bump` merge, waits up to 20 minutes for CI on the new `main` commit before continuing. It then
  waits for processing before tagging and setting What to Test. Setup and recovery live in
  jon-platform `docs/ios/testflight.md`.
- Updated the Production release rule and held device gate. The first real release remains owed after
  Jon completes the one-time setup and device checks.
- **Verification.** `scripts/check-drift.sh` passed: SwiftLint (0 violations), GalavantLibrary
  suites (800 tests, 9 known issues), and the GalavantUITests build. The shared `testflight` shell
  fixture tests and shellcheck passed. Stubbed `testflight --dry-run` reported the missing `asc`
  install; after setup, the read-only Development schema export checks the `cktool` token. The real
  setup, CloudKit schema gate, upload, and device checks remain owed.

## Galavant Dev variant (`effort/galavant-dev-variant`) — 2026-10-08

- Debug now builds **Galavant Dev** with separate app and share-extension bundle IDs, a separate
  app group, display name, and DEV-badged icon. It shares the real iCloud container and therefore
  uses CloudKit Development. Release keeps the production identity.
- The database-change Darwin notification is scoped to the configured app group. Debug backup
  exports use the `Galavant Dev` display name and `Galavant-Dev-Backup-` filename prefix, so they
  are clearly distinguished from TestFlight backups. Missing `GalavantAppGroupID` reports an issue
  and fails store opening; no production app-group fallback remains.
- **Verification.** `scripts/check-drift.sh` passed SwiftLint, all GalavantLibrary suites (800
  tests, 9 known issues), and the GalavantUITests build. Headless `GalavantTests` passed 41 tests.
  Generic iOS Debug and Release builds passed. Device follow-up: after portal setup, confirm
  Galavant Dev installs next to TestFlight Galavant, both open their own libraries, the share sheet
  lists both, Settings shows "CloudKit Development", and Weather loads in Galavant Dev.

## Taste Profile identity (`effort/taste-profile-identity`) — 2026-10-08

- The Taste Profile editor now keeps **Your overlay** visible when this device has no valid planner
  identity, explains how to set one, and links to Planners inside the editor's navigation stack. It
  reads `currentPlannerID` live and only edits an overlay for a planner row present in the synced
  library.
- Added **This is me** to other planner rows in Settings → Planners. Switching from an existing
  identity confirms the change; the value remains device-local, with no schema, sync or migration
  change. Updated the editor's Settings → Library and profile-reader documentation.
- **Verification.** `scripts/check-drift.sh` passed SwiftLint, all GalavantLibrary suites (797 tests,
  7 known issues), and the GalavantUITests build. Headless `GalavantTests` passed 41 tests. Device
  follow-up: with no identity, open Settings → Taste Profile and confirm the overlay section explains
  and links to Planners; mark yourself **This is me**, return, and confirm the overlay field appears.

## Travel profile wiring (`effort/travel-profile`) — 2026-10-08

- Added Settings → Library → Taste Profile, with `SettingsModel` owning the shared profile summary and
  current planner's overlay editor. ChatGPT seed and recommendation briefs, plus each new in-app chat
  prompt, render the shared profile and known planner overlays through one pure helper. Writes converge
  duplicate household/planner rows to the lowest UUID; read paths select the same deterministic survivor.
- First writes to synced `travelProfiles`; no migration or contract-version change. The Production
  schema deploy and two-device TestFlight verification remain owed in `device-passes.md` before any
  TestFlight build from this code.
- **Verification.** `scripts/check-drift.sh` passed SwiftLint, all GalavantLibrary suites (797 tests,
  7 known issues), and the GalavantUITests build. Headless `GalavantTests` passed 38 tests. Device
  follow-up: save a household profile and planner overlay on a development build with sync on; confirm
  `travelPartyID`, `plannerID` and `preferences` in the Development schema; deploy to Production before
  archiving TestFlight; edit on one device and confirm sync, then check Discuss and a recommendation
  brief include the taste lines.

## Ideas quick filters (`effort/idea-quick-filters`) — 2026-10-08

- Added Food, Stay and Other quick filters to the Ideas list and map, plus Scheduled / Not scheduled
  filters while a trip is active. Group filters combine with OR, other filters combine with AND, and
  selecting All clears the trip-stage filter while preserving kind groups.
- Normalized tag selection to canonical IDs for filter state and menu checkmarks. No schema, migration,
  sync or contract change. Added the iPhone/iPad verification gate.
- **Verification.** `scripts/check-drift.sh` passed SwiftLint, all GalavantLibrary suites (791 tests,
  7 known issues), and the GalavantUITests build. Headless `GalavantTests` passed 37 tests. Device
  follow-up: on iPad and iPhone, Ideas → Denmark: tap Food, then Food + Stay, then Other; confirm the
  list and map pins narrow together. Tap Scheduled, then Not scheduled. Switch to All and confirm the
  stage capsules disappear and the kind selection stays.

## Tag management and Idea row tags (`effort/tag-management`) — 2026-10-08

- Moved tag convergence, rename/merge, deletion and unused-tag cleanup into `GalavantSchema`; added
  a pure `TagIndex` for canonical tags, idea-use counts and row labels. Duplicate tags choose the
  lowest UUID and repoint/collapse their joins in one write.
- Added Settings → Library → Tags with rename, delete confirmations and bulk unused-tag cleanup;
  retired the filter-menu manager and surfaced tag names on Idea rows. No schema or migration change.
- **Verification.** `scripts/check-drift.sh` passed SwiftLint, all GalavantLibrary suites (789 tests,
  7 known issues), and the GalavantUITests build. Headless `GalavantTests` passed 35 tests. Device
  follow-up: clear unused demo tags, verify an idea row label, and check same-name convergence after
  an offline iPhone/iPad sync.

## Calendar linked day-move display (`effort/calendar-linked-move-display`) — 2026-10-08

- Classified a linked Calendar event against its linked itinerary stop on any resolvable trip day;
  unresolved time zones remain visible for review, and stale links still fall through to the existing
  match ladder. `automaticPlan` still updates the existing binding by identity and creates the same
  moved-day repair; linked candidates do not affect new-link uniqueness counts.
- Moved **Plan Repair** above candidate sections, removed the fixed known issue, added the device
  pass, and advanced `NEXT_UP.md` to tag management. No schema or sync change.
- **Verification.** `scripts/check-drift.sh` passed lint, all GalavantLibrary suites (783 tests, 7
  known issues), and the GalavantUITests build. Headless `GalavantTests` passed 35 tests. Device
  follow-up: move a linked trip event to another trip day in Calendar, reconcile, and confirm the
  linked match and Plan Repair section order on device.

## Production cutover, Phases 1–5; plan the next three efforts (`plan/post-cutover-next-up`) — 2026-10-08

- **Galavant is on TestFlight against CloudKit Production** (ADR-0049 D3, `PROD-CUTOVER.md`). Phase 1
  audit and indexes were done 2026-10-07. The schema was deployed, the re-seed backup taken, and the
  TestFlight build installed over the development build on Jon's iPhone with the library intact. A fresh
  iPad install pulled the library, images and documents included, from Production, and syncs. Backup and
  restore worked. **Not recorded:** whether Production seeded in place before a restore (ADR-0049 OQ2
  stays open; Yes Chef's dry run can still answer it), and the Phase 5 dashboard counts. **Open:** Phase
  6, sharing with Wendy and the M5 gate.
- New standing rules in `AGENTS.md` § Production: schema deploys are permanent and additive, a first
  write of a synced column owes a deploy before TestFlight, and registered migrations are frozen.
- Planned three efforts, chained through NEXT_UP: `calendar-linked-move-display` (dispatched),
  `tag-management`, `travel-profile`. ADR-0015 §3 amended: the travel profile has named readers (the
  ChatGPT briefs and chat), not `ModelClient` injection. The open-questions tag candidates moved into the
  tags brief. The multi-select tag picker entry was dropped because `TagPickerView` already shipped it.

## ADR-0048 Slice 3 — seed matching (`effort/adr-0048-slice-3`) — 2026-10-07

- Seed review now matches saved ideas before searching Maps (four searches at a time), marks live
  trip collisions, and lets one tap confirm the obvious saved and map matches. Confirmed rows resolve
  through the capture merge inside the existing import transaction; resolved `place_notes` become
  Trip research evaluations, while unresolved rows retain their notes for Evaluate Recommendations.
  No schema change.
- Added a ruled-out-row follow-up to `open-questions.md` and the seed matching device pass.
- **Verification.** `scripts/check-drift.sh` passed SwiftLint, all GalavantLibrary suites (774 tests,
  7 known issues), and the GalavantUITests build. Headless `GalavantTests` passed 35 tests. Device
  follow-up: exercise matching, confirmation, resolved evaluations, and Evaluate leftovers on iPhone
  and iPad.

## ADR-0049 S2 — cutover runbook; device passes cleared (`plan/adr-0049-s2-cutover-and-slice-3`) — 2026-10-07

- Wrote `docs/PROD-CUTOVER.md`, the runbook for ADR-0049 D3: audit the Development schema both ways
  against `makeSyncEngine`, deploy it, take and check the re-seed backup, install TestFlight over the
  development build (sync is already on, so in-place seeding gets observed first), restore if Production
  is empty, confirm server-side and on a fresh iPad, then share with Wendy for the M5 gate. It absorbs the
  old `tripDocuments` promotion item. ADR-0049 marked accepted.
- **Device passes cleared by Jon, 2026-10-07:** ADR-0049 S1 backup and restore (iPhone export, iPad
  restore, contents match, sync hold and confirmed re-enable, undo, the importer selecting the backup
  with Yes Chef installed); the iPhone trip presentations opening and returning to the sheet's detent on
  iPhone and iPad; the empty-trip rows visible and tappable.
- ADR-0048 Slice 3 re-dispatched (it was parked behind S1).

## ADR-0049 S1 — backup & restore (`effort/adr-0049-s1-backup-restore`) — 2026-10-06

- Adopted CloudSyncKit backup and restore with Galavant's app-group store configuration, restore
  sync hold, and explicit-path migration entry point. Added owner-only Settings export, restore,
  undo, participant guidance, and separately confirmed sync re-enable.
- Moved the existing migration registrations into a shared ordered registry without changing their
  bodies. Added package coverage for Galavant backup identification, schema-version parity, image
  and document byte preservation through restore, and forward migration from the previous prefix.
- **Verification.** `scripts/check-drift.sh` passed SwiftLint, all GalavantLibrary tests, and the
  GalavantUITests build. Device follow-up: export from iPhone to Files, restore on iPad, verify
  contents, the sync hold and confirmation, and Undo Last Restore.

## ADR-0048 Slice 2 — seed verb (`effort/adr-0048-slice-2`) — 2026-10-06

- Added the v2 seed instructions and trip brief, lossless `GV-SEED` decoder, pure `SeedPlan`,
  bulk review, and transactional import of trip edits, freeform stays and verdict-bearing places.
  Grouped choices become considering rings; the narrative is saved as a founding document, and
  committed places are linked into the local handoff session. Candidate places stamped v1 still
  decode with the older-marker warning. No schema or migration change.
- **Verification.** `scripts/check-drift.sh` passed SwiftLint, all GalavantLibrary suites (758
  tests, 7 known issues), and the GalavantUITests build. Headless `GalavantTests` passed 35 tests.
  Device follow-up: re-copy the project instructions and exercise seed/review/import on iPhone and
  iPad, checking the founding document, stays, rings and Ruled out.

## iPhone trip presentations + Ideas empty state (`effort/iphone-trip-presentations`) — 2026-10-06

- Moved Add Ideas, booking, documents, recommendation, Start Day, and Calendar Reconciliation
  sheets into `TripDetailContent`; compact Discuss now presents from that sheet as well. Start Day
  and Calendar Reconciliation are `Destination` cases. Today and Journey retain their existing
  full-screen presentation paths.
- Replaced the Ideas empty-state overlay with an in-list section after Documents. The iPhone keeps
  its inline Add row; the iPad empty state provides its Add Ideas action. Added the presentation
  host rule and iPhone/iPad device passes.
- **Verification.** `scripts/check-drift.sh` passed lint, all GalavantLibrary suites (750 tests,
  7 known issues), and the GalavantUITests build. Headless `GalavantTests` passed 35 tests.
  Device follow-up: exercise the trip presentations on iPhone and iPad and confirm the empty-trip
  rows remain visible and tappable.

## ADR-0048 Slice 1 — `.declined` + trip documents (`effort/adr-0048-slice-1`) — 2026-10-04

- Added the trip-scoped Ruled out list with additive rationale, reconsider and pull-to-reuse
  behavior, and ruled-out context in recommendation briefs. Added synced trip documents with
  paste/import, rename/delete, and a read-only Markdown viewer.
- Added `TripDocument` migration and CloudKit table registration. This schema + sync change is
  flagged for escalation before merge. Device gates remain: verify both devices sync documents and
  ruled-out rows, and promote `tripDocuments` to the CloudKit Production schema before TestFlight.
- **Verification.** `scripts/check-drift.sh` passed lint, all GalavantLibrary suites (750 tests,
  7 known issues), and the GalavantUITests build. Headless `GalavantTests` passed 35 tests.

## Today polish (`effort/today-polish`) — 2026-10-04

- Preserved a live device fix when the Today map advances to a new day, keeping it in the camera
  frame when it is still within the existing radius. Corrected `bookingsDue` documentation to say
  the items are still to book.
- **Verification.** `scripts/check-drift.sh` passed and headless `GalavantTests` passed. Device
  follow-up: confirm the map keeps the position in frame across midnight or a clock change.

## Daily map on Today (`effort/today-day-map`) — 2026-09-29

- Added the Today day map with the day's numbered route, located lodging base, next endpoint highlight,
  settled-stop dimming, and idea pin taps. The camera frames the day and includes a live device fix
  only when it is within 20 km of a day point; later fixes move the dot without moving the camera.
- Extended `DeviceLocationModel` with a view-scoped coordinate stream that only runs while tracking
  on the live day and clears its ephemeral coordinate when cancelled. Moved `BasePin` into a shared
  file and reused the haversine distance through `MapFraming`.
- **Verification.** `scripts/check-drift.sh` passed lint, all GalavantLibrary test suites (including
  7 previously known issues), and the `GalavantUITests` build. Headless `GalavantTests` passed 35 tests.
  Device follow-up: check live-day framing with and without location, preview framing, and pin taps.

## ADR-0047 Scope 4 — book-ahead handoff hint + Today warning (`effort/booking-scope-4-hint-and-today`) — 2026-09-29

- Added the optional `book_ahead` recommendation hint without changing the v1 contract marker. The tolerant decoder accepts booleans and case-insensitive `true`/`yes` and `false`/`no` strings; malformed advisory values do not reject a paste. Committing seeds `.toBook` on a new stop or an undecided matching live stop, while preserving any stored decision. Candidate cards show “Book ahead” before commit.
- Added `TodayProjection.bookingsDue` from `TripBookingRollup` and a “Still to book” Today card for stops and stays due today or tomorrow. The card offers the effective booking link and uses the existing status write path to mark an item booked.
- **Verification.** `scripts/check-drift.sh` passed SwiftLint, all GalavantLibrary tests (735 tests across suites, with 7 known issues), and compile/link of `GalavantUITests`. Device follow-up: re-copy the recommendation project instructions, confirm the hint seeds To book, and check the Today card.

## Evaluate candidate re-paste reconciliation (`effort/evaluate-duplicate-candidate-sets`) — 2026-09-29

- Re-pasting a recommendation set now keeps the original candidates and their committed-row links,
  adding only new normalized name-and-locality matches. The paste reports its new candidates and
  candidates already represented on the trip.
- Candidate commit reuses a live matching trip row across handoff sessions. Resolved place rows use
  locality against the stored address to distinguish same-named places in different cities; rows
  without locality data retain the title-only fallback.
- **Verification.** `scripts/check-drift.sh` passed, and the headless `GalavantTests` run passed
  33 tests. Device follow-up: confirm the paste wording and re-paste flow.

## Token discipline + ADR-0005 architect/executor shape (`chore/token-discipline`) — 2026-09-29

- `check-drift.sh` runs its stages through jon-platform's `quiet-run` (~320 KB of raw output →
  ~20 lines) and ends with the shared `check-handoff`. `AGENTS.md` 5.6 KB → ~4.8 KB; the
  SessionStart hook no longer injects `agent-workflow.md`.
- Galavant moves to architect/executor. `CURRENT_HANDOFF.md` retired and split: `NEXT_UP.md`
  (Evaluate duplicate candidate sets), `open-questions.md` (candidates, designed/deferred,
  follow-ups), `device-passes.md` (real-device gates), `verification.md`. `docs/handoff/` →
  `docs/efforts/`, the `M*-EXECUTION`/`M7-DOGFOOD` briefs → `docs/milestones/`,
  `DONE_LOG.md` → `DONE-LOG.md`, `BACKLOG.md` removed; every relative link re-resolved.

## ADR-0047 Slice 1 — booking status core — IMPLEMENTED

- Added nullable per-stop/per-stay booking status, stay booking details, evidence →
  explicit → inferred resolution, and the trip-wide rollup. The rollup counts only
  live scheduled stops and stays, with day filtering and alternative-ring winners.
- Split pinned reservation dates from booking details; unpinning preserves the details.
  Added per-row status and stay detail writes, plus resolver, inference, persistence,
  and rollup tests.
- **Verification.** `scripts/check-drift.sh` passed SwiftLint, all 515
  `GalavantSchemaTests` (7 known issues from older malformed-data tests), and
  compile/link of `GalavantUITests` with regular Xcode. The UI test bundle was not
  run and no simulator was booted.

## ADR-0047 Slice 2 — booking editors — IMPLEMENTED

- Added the shared Booking section to idea-backed stops, freeform stops, and stays.
  The draft keeps the explicit choice and kind-based guess, then calls the schema
  resolver against its current pin and confirmation fields. The picker, footer, and
  fields follow that result; booking URLs remain available for To book and Booked.
  Stays save status and details without party size or a pin.
- Kept stop pinning as its own control with the existing Calendar-linked date
  restriction. Added Mark Booked / Mark To Book to the existing stop menu.
- Added `BookingEditorMappingTests` for unchanged and explicit choices, unpinned
  booked details, preserved details after unpinning, and stay booking writes, plus
  database-free draft resolution tests. The stop menu and model share the schema's
  quick-action status helper; evidence-booked rows have no action.
- **Verification.** `scripts/check-drift.sh` passed SwiftLint and the
  `GalavantLibrary` tests, and compiled/linked both app test bundles. The focused
  iPhone 17 Pro run passed all seven `GalavantTests` in the mapping and draft suites;
  UI tests were not run.

## ADR-0047 Slice 3 — booking-status display — IMPLEMENTED

- Added the shared ticket vocabulary: outline for a booking still needed and filled
  for booked. It appears on itinerary stop and stay rows and on lodging capsules;
  inferred values use the secondary tint, while evidence and explicit choices use
  the normal tint and VoiceOver labels.
- The trip toolbar shows a bordered “N to book” action when work remains; a quiet
  Bookings entry keeps confirmations reachable once it does not. The sheet also stays
  reachable while a decision is pending. It is driven by one `TripBookingRollup` built
  per planning render: To Book offers Book links and Mark booked, Decide records To
  book / Not needed, and Booked stays collapsed with selectable confirmation numbers.
  Row titles reopen their existing editors.
- The rollup now also exposes its resolved display items so rows and capsules use
  the same batch calculation without invoking booking resolution individually.
- **Verification.** `TripBookingTests` passed, including the rollup display-item
  coverage. `xcodebuild -scheme Galavant -destination 'platform=iOS Simulator,name=iPhone
  17 Pro' -skipMacroValidation build` passed with Xcode 27; no simulator was booted.

## Dogfood round 2026-09-28 (pm) — delete an Evaluate set, Ideas limited to the map area — SHIPPED

- **Evaluate sets can be deleted.** Swiping a set in the Evaluate queue offers Delete
  (no full-swipe); a confirmation dialog does the work. Deleting forgets the
  device-local `HandoffSession` only — needs `HandoffSessionStore.delete`, added to
  jon-platform's LLMHandoffKit — and the set's candidates stay on the trip under
  Consider.
- **Trip Ideas: "Only Ideas in Map Area."** A toggle on the trip's Ideas tab narrows
  Consider / Schedule / Scheduled to rows located inside the canvas camera's settled
  extent (`TripPlanningModel.canvasVisibleBox`, pure `MapFraming.Box.contains`,
  tested). Unlocated rows hide while it's on; the footer shows "N of M". It uses
  the whole camera extent, including any part the iPhone sheet covers. Shortlist
  reorder still applies to the full shortlist, so hidden rows keep their order.
- **Verification.** `scripts/check-drift.sh` passed (compile-only; no simulator).

## Dogfood round 2026-09-28 — Ideas filters, recommendation detail, and map previews — SHIPPED

- **Subregion chips filter pulled ideas.** Pinned ideas bypass the region
  constraint on the full trip lens only; selecting one or more subregions applies
  the region test to pulled ideas too. The rule is part of `poolFiltered` and is
  covered by `RegionFilterTests`.
- **Recommendation reasoning stays with the trip stop.** Consider, Schedule, and
  To-Be-Scheduled rows show the stop's `inlineNote`; idea details include the full
  “Why it's on this trip” text. Unresolved candidate rows open a detail sheet with
  region-biased place search, the existing merge/keep-both collision handling, and
  Remove.
- **Ideas rows preview on the canvas.** The first tap on a located row highlights
  it, adds a distinct temporary pin, and centres the map without changing its
  zoom; a second tap or pin tap opens detail. Visible itinerary stops use their
  existing selection. Preview state transitions are covered by
  `TripCanvasPreviewStateTests`.
- **Verification.** `scripts/check-drift.sh` passed SwiftLint, the
  `GalavantLibrary` tests, and compile/link of `GalavantUITests`. The test bundle
  was not run and no simulator was booted.

## Dogfood round 2026-09-27 — pin → row, lodging in the trip's regions, the day's "+" sheet — SHIPPED (2026-09-27)

- **Ideas map pin → its row.** Tapping a pin on the Ideas screen scrolls the list to
  that idea (beside the map on iPad; on iPhone when the list next appears), tints the
  row, and opens its detail — the pin and the row read as one selection.
- **Lodging picker scoped to the trip's regions.** `StaySheet`'s hotel picker offered
  every `.stay` idea in the pool; it now filters to the trip's regions through the
  tested `poolFiltered` (a trip with no regions is unconstrained), pins the stay's
  current hotel so editing never drops it, and offers "Show all" when hotels are
  hidden.
- **The day's "+" sheet is the itinerary's one add.** It leads with a one-line
  **purpose** field for the day, then **Add Custom Stop** (landing on that day) and
  **Add Lodging** (checking in that day), then the shortlist. The editors open after
  the sheet has dismissed (`queuedDestination`), since swapping sheets in one
  transaction drops the second. The itinerary's tab-wide "+ Add" menu is gone;
  **Shape Trip**, **Start Day** (when it applies), and **Reconcile Calendar** (dated
  trips) moved from the "···" menu to the trip toolbar, and the "···" menu is gone.
- **Day purpose note.** New synced `tripDayNotes` table (`TripDayNote`), mirroring
  `TripDayTimeZone`: one FK to `Trip`, at most one row per day, and an id derived from
  `(tripID, dayNumber)` so two devices writing the same day converge on one record.
  Blank clears; the note folds to one line and shows under the day header. Tested
  (`TripDayNoteTests`).

## Sketch a trip: days × regions as a first-class planning pass (dogfood Slice E) — SHIPPED (2026-09-12)

The shape of a trip — "four nights Loire, three nights Paris, fly home day 8" — is
decided before any stop exists, and Galavant had no surface for it: the only way to
record a day's region was one menu tap at a time in each day-section header. Slice E
adds the sketch, a **view + editor over `TripDayRegion` + `Trip.lengthInDays`**
(ADR-0012) — no new table. Design + sign-off: `docs/efforts/archive/trip-sketch-design.md`.

- **Pure core.** `TripSketch` (`GalavantSchema`) holds the per-day region array and
  projects contiguous **`DaySpan`s** — adjacent same-region days (and unassigned runs)
  coalesce; a region on two non-adjacent runs stays two spans. `assign(_:toDays:)`
  (a sub-range assignment *is* a split), `setLength(_:)` (grow → unassigned tail;
  shrink → drop the orphaned days), and `assignments()` (→ persistence) are all pure
  and tested (`TripSketchTests`: coalescing, gaps, non-adjacent same region, clamping,
  length grow/shrink).
- **Persistence, one transaction.** `TripDayRegion.replaceAssignments(_:forTrip:in:)`
  rewrites the whole layout (dropping cleared days and length-orphans); `Trip.setLength`
  is a focused duration write. Both are tested against a real database.
- **The surface.** `TripSketchSheet` — a duration stepper, a list of span rows each with
  a region menu (the trip's attached regions, "None", "Attach regions…"), and a
  "Set a region for specific days…" range editor (region + from/to steppers) that is how
  a span is split. Edits persist live, matching the day-header chip. Reachable **again**:
  a permanent "Shape Trip" item in the trip settings ("···") menu, plus a "Sketch your
  days" call-to-action leading the empty itinerary.
- **Regions (Q1).** No inline region creation — regions are made asynchronously on the
  Ideas map (ADR-0044); the sketch's "Attach regions…" routes to Edit Trip's Regions
  picker (the existing `editTripRegions` path) to attach them, then assigns them to days.
- **Lodging (Q2).** A per-span "Add lodging" (menu + swipe) seeds the existing `StaySheet`
  to the span (check-in = span start, check-out the morning after its last day); an
  overlapping stay shows as a hint on the span row. The region and lodging models stay
  separate (ADR-0011), never fused.
- **Canvas handoff.** Nothing new: assigned spans already frame each empty day to its
  region (ADR-0012 rung 2) and the day-header already shows the region chip (Slice 0);
  the sketch is the trip's skeleton and the canvas remains where stops land.

## Directions between any adjacent located waypoints + recentre-on-me (dogfood Slice C) — SHIPPED (2026-09-11)

Travel-time connectors were four hand-written special cases (`lodgingToStopRoute`,
`arrivalToStopRoute`, `stopToLodgingRoute`, `stayTransfer`), each gated by
`count == 1` conditions and woven into the timeline by a bespoke insertion pass that
matched connectors to rows by string-comparing endpoint IDs. Anything the four cases
did not name drew no directions — the heterogeneous-leg complaint from the Dolomites
dogfood (a located stop followed by a located check-in with no leg between them).

- **One rule replaces four.** `TripPlan.routeLegs(forDay:stops:stays:)` derives the
  day's ordered **located-waypoint chain** from a single shared `orderedEventRows`
  (the woven stream both the itinerary weave and the leg set now read), then emits a
  connector between each consecutive pair. A stop, a stay boundary, a home-base row,
  and (were it ever located) a calendar constraint are all just waypoints;
  `TravelConnector.Kind` (`fromLodging` / `toLodging` / `betweenLodgings` /
  `betweenStops`) is a **classification of the endpoints**, not a gate on whether a
  leg exists.
- **Previously-missing legs that now render:** overlapping stays covering one day
  (advisory, ADR-0011 §6 — legs degrade gracefully instead of vanishing); a stay that
  checks out with none arriving (the checkout hotel → first stop leg); a stop before a
  mid-day check-in (the leg into the check-in now renders adjacent to the row, not
  floated to the day's end); and unlocated stays (freeform lodging) no longer take the
  day's other legs down with them.
- **Invariants preserved:** alternatives rings still share one `travelEndpointID`
  (`ring-…`) so a swap keeps mode overrides (ADR-0043); no duplicate directed legs;
  the strict `transferConnector` (direct hotel→hotel only when the boundaries are
  adjacent — suppression is now just chain adjacency) and Journey's looser
  `lodgingChangeoverConnector` remain two rules for two consumers; `allLegs` /
  `legIdentities` enumerate exactly the legs the timeline renders; the leg graph is
  built **once per day** (PR #83 lockup rule) — `orderedEventRows` and `routeLegs`
  take already-derived stops/stays. An unlocated **stop** still breaks a stop→stop
  chain (no leg to a place with no coordinate), while a lodging bracket reaches past it
  to the first/last located stop.
- **The weave collapsed.** The `baseConnectorInserted` / `arrivalConnectorInserted` /
  `stayTransferInserted` bookkeeping, the string-matched `to.id == "stop-…"`
  comparisons, and the `function_body_length` waiver are gone: `itineraryItems` now
  buckets each chain leg's connector before the row it arrives at (the return-to-base
  leg trails the day's last stop row).
- **Recentre on me (ADR-0046 §5).** The trip-canvas location control now recentres the
  camera on the device — the system `MapUserLocationButton` already did this once
  authorized; the app's own "show my location" button, once its tap *grants*
  authorization, now brings the camera to the blue dot (`.userLocation(fallback:)`)
  instead of only lighting it. This is the sole path by which location moves the
  camera: a grant picked up from Settings via `refresh()` does not, because it is not
  an explicit in-app request. `frameSelection` / `revealStop` still never consult
  location, so a day- or stop-lens change takes the camera straight back to the plan.

Tests: 8 new named cases in `GalavantSchemaTests/HeterogeneousConnectorTests.swift`
(the dogfood repro + gaps 1–5 + two "a leg to nowhere is worse than no leg" cases);
the existing connector suites (`CheckInConnectorTests`, `TripStayTests`,
`TripPlanTests`, `CalendarTripConstraintTests`) stay green unchanged — 472
GalavantSchema tests pass. Verification: `scripts/check-drift.sh` — SwiftLint
`--strict` clean, GalavantSchema tests green, `build-for-testing` linked the app +
`GalavantUITests`. The recentre gesture and the redrawn legs are Jon's device review.

## Device location and the blue dot (dogfood Slice B1) — SHIPPED (2026-09-11)

The app had no location capability at all — no `CLLocationManager`, no usage-description
key, no `UserAnnotation` anywhere in the tree. Standing on a hillside in the Dolomites,
the trip canvas could show every pin except the one for where Jon was standing. **ADR-0046**
settles the terms this first capability arrives on; this slice builds it on the trip canvas
only.

- **`LocationClient`** (app layer, shaped like `DirectionsClient`): a `Sendable` struct of
  closures — `authorization()` reads the status *without* prompting, `updates()` yields an
  `AsyncStream` of readings. Built on the modern `CLLocationUpdate.liveUpdates()` sequence,
  not `CLLocationManager` delegation, so taking the when-in-use service session, prompting,
  and learning the answer all ride one channel with one lifetime. No singleton, no manager
  object.
- **A reading is a value, not a nullable coordinate plus flags**: `LocationReading` is
  `located / awaitingAuthorization / denied / restricted / unavailable`, and
  `LocationAuthorization` collapses the CoreLocation status enum to the four cases the UI
  can act on.
- **Asked for on use.** `DeviceLocationModel` (view-scoped `@Observable`, held in the map's
  `@State`) starts in `.offered` when authorization is undetermined; the stream — and
  therefore the system prompt — starts only when the user taps the map's location control.
  Opening a trip prompts nobody.
- **Two forms of one control.** Before authorization it's the app's own button; after, it's
  the system `MapUserLocationButton`, so follow-mode and heading behave like Maps. Denied or
  restricted renders neither, plus no dot and **no error state** — the map keeps working and
  says nothing.
- **Never persisted, never synced.** Location has no schema presence by design: no `@Table`,
  nothing registered with `GalavantCloudSync`, so it cannot reach CloudKit or the
  travel-party share. It lives in one view's state and is gone with it.
- **Camera framing untouched.** `frameSelection` / `revealStop` still frame the day lens and
  the selected stop (ADR-0012); the only way location moves the camera is the user tapping
  the system button.
- `NSLocationWhenInUseUsageDescription` added via `project.yml` (source of truth), with
  `project.pbxproj` and the generated `Info.plist` regenerated and committed alongside.

Tests: 11 cases in `GalavantTests/DeviceLocationTests.swift` — the prompting branch (offers
but never starts the stream on open or refresh; tap→grant tracks; tap→refuse goes quiet; a
settled state never re-asks; a grant made in Settings is picked up on return) and the
CoreLocation→app mapping. Verification: `scripts/check-drift.sh` green, and the new suites
run green on the simulator. Device verification (the actual dot and the first-launch prompt
string) is Jon's.

## Today: stay boundaries and constraints are real events (dogfood Slice F) — SHIPPED (2026-09-11)

One dogfood screenshot from a live trip (day 12 of 16, 13:45, a 15:00 check-in) showed
three defects at once: Today said *"Nothing else is scheduled / Your day is clear from
here"* while a pending stop and a 75-minutes-away check-in sat below it; the **Now** marker
rendered *below* the future 15:00 row; and the directions row leading to that check-in was
gone. One root cause — Today treated stops as the only real events, so every *decision*
about time ignored the stay boundaries and calendar constraints already woven into the
stream (ADR-0038 §10, amended).

- **One clock for the whole stream.** New pure `ItineraryTiming` (GalavantSchema) answers
  "when does this row happen?" for any `ItineraryItem`, using the same intra-day minutes
  the timeline weave sorts by. The marker placement, `next`, and the remaining timeline all
  read it, so they can no longer disagree; the duplicated date helpers in `TripPlan` and
  `TodayProjection` collapsed into it.
- **`next` is event-kind-agnostic.** A check-in, a check-out and a timed calendar
  constraint can be next. `LeaveBy` reads the row's `eventSchedule` — a real clock when the
  stay has one, an honest ETA when it doesn't — and the weather anchor for a boundary is
  the stay's own coordinate, falling back to the day's geography. All-day constraints stay
  day *context*: never next, always listed. Today's hero renders all three kinds.
- **The Now marker keys off the woven items**, not the bare stop list, so it lands between
  the last past row and the first future one whatever kind they are — on the whole-trip
  itinerary as well as on Today.
- **An undated stop is judged where it is drawn.** An Anytime stop (ADR-0033) resolves
  against its *effective* intra-day anchor instead of being dropped for "having no clock":
  anchored, it falls behind as its anchor passes; unanchored, it floats at the end of the
  day and stays ahead of you.
- **A connector belongs to the event it arrives at** and survives exactly when that event
  does — the filter inconsistency that showed a pending stop while hiding the directions
  to it is gone.

Tests: six named `TodayProjectionTests` cases built on the screenshot's shape (check-in as
next with a real `leaveBy`, the untimed-check-in ETA, marker above the check-in, the
surviving `.toLodging` leg, anchored-vs-floating Anytime, timed-vs-all-day constraints) plus
`nowMarkerSitsBeforeAFutureCheckInRow` on the itinerary surface. Verification:
`scripts/check-drift.sh` green.

## A sense of *now* on the planning surface (dogfood Slice A) — SHIPPED (2026-09-11)

Jon's complaint: *"When the trip is ON, everything needs a sense of now. Not just the
phone cockpit, but the planning surface as well. Don't make me scroll to the day and
select it."* The only live-day logic in the app was a private computed property inside
`TodayView`; the canvas's day lens was seeded to `nil` ("All") forever.

- **Live day promoted to the model.** `TripPlanningModel.liveDay` (+ `liveDay(at:)` for a
  caller with its own clock) derives from the pure `TodayProjection.tripDay`, now also
  offered over `lengthInDays` so a per-layout-pass reader never rebuilds `TripPlan`.
  `TodayView` reads the model's derivation on its own minute clock instead of keeping a
  copy, and the planning surface's two bare `Date.now` reads route through the model's
  `@Dependency(\.date)` clock.
- **The day lens opens on today.** `DayLensSeeding` (GalavantSchema, tested) is a
  one-shot: an underway trip focuses its live day on first appear, and a later tick — or
  an explicit "All" — never overrides the user. An underway trip also lands on Itinerary.
- **Today reads as *Today* in the chip strip**, named and ringed even when it isn't the
  selected lens, so "where I am" and "what I'm looking at" stay distinct.
- **The whole-trip itinerary is already on the live day** — day sections carry a scroll
  anchor, and the initial placement doesn't animate (it should already be there).
- **A lodging capsule moves the list**, not just the map: the itinerary stays whole-trip
  (a stay is a span) and scrolls to the stay's `checkInDay`, surfacing the Itinerary tab
  the way a pin tap does.

Tests: `PlanningDayLensTests` (live-day derivation + the seeding rule: undated, past,
future, day 1/day N boundaries, one-shot-ness) in GalavantSchema, and
`TripPlanningSenseOfNowTests` in the app target for the model wiring. Verification:
`scripts/check-drift.sh` green; both test bundles run. Remaining dogfood slices are in
`CURRENT_HANDOFF.md`.

## Plan-memoization — Phase 1 shipped, Phase 2 declined (2026-08-23)

The itinerary-recompute hazard is resolved. **Phase 1** — the one-pass travel graph
(`TripPlan.allLegPairs` deriving `itinerary`/stays once and threading them through the leg
helpers, `legModes`, #83) — shipped and captured nearly all the measured win. **Phase 2**
(an observation-backed `TripPlanRequest`/`@Fetch` snapshot cache) was **evaluated and
declined**: dogfooding a large trip on device was not sluggish, so the cache isn't needed,
and it would cost a second GRDB observation, duplicate reads, extra post-write
invalidations, and an accepted one-frame consistency window. The design stays on the shelf
in [`docs/efforts/archive/plan-memoization.md`](efforts/archive/plan-memoization.md) if a real trip ever
drags on device — pull it off then, not speculatively.

## Evaluation cockpit polish — dossier flyover + iPhone parity (ADR-0037) — SHIPPED (2026-08-23)

Two of the four post-ship cockpit follow-ups landed, dogfooded on iPad:

- **Slice 3 — dossier flyover (#100).** The focused candidate card in
  `RecommendationCandidateStrip` now expands as a flyover layered *over* its siblings
  instead of growing inline and shoving the queue sideways; the horizontal strip keeps a
  stable width and the reclaimed sibling space shows the full Why/Fit/Time/Placement
  dossier. Tapping focuses + raises; chevron/backdrop dismisses back to the compact row.
  The card/dossier presentation was extracted into a reusable component.
- **Slice 4 — iPhone parity (#101).** `RecommendationWorkspaceCompactLayout` dropped the
  stale pre-cockpit rail/cards and now presents the identical candidate state (dossier,
  resolved + Site status, Choose One, Add-to-Day menu via `model.addToDay`, image drop
  well) in the map-first bottom sheet, with the browser pushed and returning to the same
  active candidate (ADR-0037 D7). The old `RecommendationCandidateRail` /
  `RecommendationCandidateCard` were retired.

Verification: Xcode 27 build-only. Remaining cockpit follow-up: **Choose One
day-anchoring** (ring is still dayless/`.considering` — see `CURRENT_HANDOFF.md`).

## Active — paste on the Evaluate candidate strip — SHIPPED (2026-08-23)

The candidate strip has an image **drop** zone (#92) but no paste, while the Idea
editor already offers Photos + paste + drop (#56). Add a `PasteButton(supportedContentTypes:
[.image])` beside the drop well in `RecommendationWorkspaceImageDropWell`
(`Galavant/Trips/RecommendationWorkspaceView.swift`), reusing the existing
`droppedImage(from:)` loader and the `model.attachDroppedImage` sink, gated the same as
`canAcceptDrop`. Covers iPhone / one-handed / no-split-view, where drag fails. Prompt
written; Jon to release to Codex.


## Evaluate workspace geographic model (ADR-0045) — SHIPPED (2026-08-23)

All three stacked workstreams from `docs/efforts/archive/evaluate-geographic-model.md` landed,
fixing the coupled Evaluate-cockpit geography defects in
[ADR-0045](decisions/0045-evaluate-workspace-geographic-model.md):

- **WS1 — search biases, not fences (#93).** Undid PR #90's hard
  `regionPriority = .required` fence for "Search this map" / "Connect" so a named place
  plainly on screen resolves. iPad detail-popover sizing rode alongside (#94).
- **WS2 — real candidate display anchors (#97).** Replaced the phantom
  `fuzzyCoordinate` (region-name centroid) with session-only `candidateAnchors`,
  populated best-effort from the biased recommendation search after candidate-set load
  and threaded through the pure workspace projection (resolved Idea coordinate wins,
  then anchor, else no marker). Removed `fuzzyCoordinate` and the locality-box
  `RecommendationCandidateSearch` selector; workspace loading became async/cancellable
  via `.task`. Anchors are display-only — they never resolve or write an Idea.
- **WS3 — Evaluate map reuses `PlaceSelectionMap` (#98).** Replaced
  `RecommendationWorkspaceMap`'s bespoke `Map(position:)` with the shared
  `PlaceSelectionMap` (`.immediate` policy, extracted #70). Itinerary, candidate, active
  ringed-candidate, and purple resolve-result markers moved into the shared content
  builder; native Apple Maps POI selection now routes through `resolveResultTapped`
  while biased search, Connect, initial framing, and active-pin camera inclusion are
  preserved.

Verification: pure `GalavantSchema` projection/matcher/search suites passed; Xcode 27
build-only on iPhone 17 Pro / iOS 27. Device check (ADR-0044) still owed: unresolved
candidates draw grey pins at real rough locations, switching candidates frames the
active pin, and tapping a visible POI resolves the active candidate without breaking
search / Connect / candidate pins — on both iPad and iPhone.

## Calendar constraint promotion — IMPLEMENTED, pending review (2026-08-18)

The calendar constraint detail now offers a place-identity-only promotion path:
tap a real Apple Maps POI or search for a named place, then create an idea-backed
scheduled stop and route it through the existing `.linked` reconciliation path.
Constraint reaping, Calendar commitment timing, the shared ledger, and idempotent
reconciliation remain centralized in the existing core. Confirmed deletion of a
promoted event removes Calendar authority but keeps the Galavant stop as an
unbooked plan, clearing Calendar-derived timing and notes and recording `.unlinked`
history. See `docs/efforts/archive/calendar-constraint-to-linked-stop.md` and the ADR-0034
amendment.

Verification: Xcode 27 app build succeeded on iPhone 17 Pro / iOS 27; the filtered
`GalavantSchemaTests` suite passed all 25 tests.

## Stable travel-mode overrides — IMPLEMENTED (2026-08-18)

Travel-mode overrides now use stable stop/ring/stay endpoint identities while ETA
results remain coordinate-keyed. Alternative swaps retain a slot's mode, and moving
a stop carries its outgoing mode to the new successor. The local-only override table
is recreated by migration, intentionally resetting existing coordinate-keyed overrides.

Fixed a follow-on itinerary lockup: keying mode lookup through `plan.legIdentity(for:)`
rebuilt the whole leg-graph per leg (O(legs²·days) per render, froze large trips).
Resolution now lives in pure `TripPlan.legModes` / `legMode`, built once per render;
the model and `TripItineraryView` resolve in a single pass. Covered by pure tests.

## Lodging official vs. planned times — DONE (2026-08-18)

`TripStay` now stores independent planned check-in/check-out times alongside the
property's official times. The editor, itinerary, and Today timeline show the
planned time prominently, retain the official time parenthetically when both exist,
and sort boundaries by planned time first; the additive migration and pure display
helpers are tested.

## M7 calendar dogfood amendments (ADR-0041) — IMPLEMENTED, pending device verification

Implemented on `feat/m7-dogfood-followups` (2026-08-17), completing the M7 calendar
milestone (Slices 0–6 shipped earlier via PRs #12–#24). The reconciliation matcher now
promotes one unambiguous exact raw-title match, while manual link/unlink uses the same
durable binding path and preserves eligibility gates. A synced trip-scoped ignore table
hides ignored events before matching and constraint planning, supports un-ignore,
supersedes stale Calendar-originated constraints, and only reaps an ignored row after
confirmed deletion evidence. Absolute constraint rows recompute display from their full
Calendar snapshot in the event's own zone; synced per-day zone overrides resolve
override → day region → trip centroid, with coordinate-derived centroid fallback when
regions are absent.

A follow-up commit stabilized the repair path and cut the reconcile cost:
- **Unlink now sticks.** A `.unlinked` history entry (keyed by source fingerprint)
  suppresses auto-relink of an automatic match on the next reconcile; a human re-link
  bypasses the suppression via `manuallyRelinkedSourceFingerprint`.
- **Unlink reverts the stop** to Anytime-on-its-day (`revertCalendarSchedule`), dropping
  the borrowed Calendar clock time with alternative-ring consistency, instead of leaving
  a phantom manual time.
- **Fetch/reconcile split.** Ignore / un-ignore / link / unlink now re-run only the pure
  reconciliation over a cached ingest (no EventKit re-read, no geocoding, no loading
  flash); EventKit-dependent passes (deletion, moved-outside, freeze) stay gated to a full
  refresh.
- **iCal notes are viewable.** `EKEvent.notes` (and location) are captured into
  `CalendarObservedEvent`, stored on `CalendarTripConstraint` (fully-shared per ADR-0034
  §2), and shown by tapping a calendar row — a detail sheet with title, own-zone time,
  location, and selectable notes (chevron only when notes exist).

Note: EventKit exposes a single time zone per event (departure); a flight's *arrival*
zone is not in the public API, so a MUC→CLT flight displays instant-correct times in its
departure zone rather than Apple Calendar's dual GMT+2/EDT labels. Not pursued.
See `docs/milestones/archive/M7-DOGFOOD.md` Part 3 for the device pass.

Granular enhancement notes that have **fully shipped**, kept for history/context
(not milestone-scoped — see `ROADMAP.md` for those). Companion to
`docs/CURRENT_HANDOFF.md` (what's still open) — this file used to be one long
`docs/BACKLOG.md`; split 2026-07-11 to keep token cost down when an agent reads it
for context.

**Chronological, oldest first** (by the date the work actually shipped, not the
date the entry was originally written).

## Filter reminder above the list (from Jon, 2026-06-12) — DONE

Show active filter settings in small text above the filtered list. Implemented
2026-06-12 (filter summary bar via `safeAreaInset`).

## Icon enum — central SF Symbol vocabulary (from Jon, 2026-06-14) — DONE

Implemented 2026-06-14 (`Galavant/Design/Icon.swift`, own commit). Swept the
chrome literals across the 17 listed files to `Icon.x.label(…)` / `.image` /
`.systemName`. Deliberately left as-is: domain-enum `systemImage` properties
(`IdeaKind`, `DayPart`, `IdeasScreen.Mode`), interpolated generic helpers
(`AddIdeasSheet.addToggle`, the off-state filter glyph), and fill/outline toggle
pairs where the lit glyph has no role case (`star`/`star.fill`,
`calendar.badge.checkmark`, `heart`/`heart.fill`). Original draft retained below
for reference.

Adopt a single semantic icon enum (V2 had one; reviewed 2026-06-14). Today the
app has ~65 `Image(systemName:)`/`systemImage:` call sites across 26 distinct
stringly-typed symbols; a typo renders *blank*, never fails to compile. The enum
names each symbol by **role** (`.edit`, not `"pencil"`) so a glyph swaps in one
place and call sites read as intent. Lighter/stricter than V2's (which only got
partial adoption): no dependency, role-named, enforce "no raw `systemName:` in
chrome" in review. Domain enums (`IdeaKind`, `DayPart`) keep their own
`systemImage` — this is for shared UI affordances only.

**Do this as its own commit, after M3d is committed** (don't fold into M3d).
Lives in `Galavant/Design/Icon.swift` (new dir). Ready-to-go draft (every symbol
below is already in use, so all are known-valid):

```swift
import SwiftUI

/// The app's icon vocabulary: every SF Symbol used in chrome/actions, named by
/// *role* not glyph, so a symbol swaps in one place and call sites read as intent
/// (`Icon.edit`, not `"pencil"`). A mistyped symbol can't reach a view — the case
/// is the only spelling. Domain enums (`IdeaKind`, `DayPart`) keep their own
/// `systemImage`; this is for shared affordances.
enum Icon {
  // Create / edit / destroy
  case add            // primary add (toolbar / list)
  case addInline      // inline "create this" affordance
  case defineRegion   // create a map region
  case edit
  case delete         // permanently remove
  case remove         // take out of a set (e.g. a tag)
  case skip           // mark a stop skipped
  case revert         // move back / undo a placement

  // Status / controls
  case checkmark      // selected / confirmed
  case disclosure     // row chevron
  case filterActive   // filter control, engaged
  case manage         // manage / adjust (regions, tags)
  case sidebar

  // Scheduling
  case calendar       // generic / "nothing scheduled"
  case schedule       // place a stop on a day
  case unschedule     // pull a stop off its day
  case toBeScheduled  // committed but dayless

  // Places
  case map
  case location       // a stop/idea that has coordinates

  // Domains / sections
  case trips
  case ideas
  case shortlist
  case interest
  case tag
  case travelParty
  case emptyPool      // empty idea pool

  var systemName: String {
    switch self {
    case .add: "plus"
    case .addInline: "plus.circle"
    case .defineRegion: "plus.viewfinder"
    case .edit: "pencil"
    case .delete: "trash"
    case .remove: "minus.circle.fill"
    case .skip: "xmark.circle"
    case .revert: "arrow.uturn.backward"
    case .checkmark: "checkmark"
    case .disclosure: "chevron.right"
    case .filterActive: "line.3.horizontal.decrease.circle.fill"
    case .manage: "slider.horizontal.3"
    case .sidebar: "sidebar.left"
    case .calendar: "calendar"
    case .schedule: "calendar.badge.plus"
    case .unschedule: "calendar.badge.minus"
    case .toBeScheduled: "calendar.badge.clock"
    case .map: "map"
    case .location: "mappin.circle.fill"
    case .trips: "suitcase"
    case .ideas: "lightbulb"
    case .shortlist: "star"
    case .interest: "heart.fill"
    case .tag: "tag"
    case .travelParty: "person.2"
    case .emptyPool: "tray"
    }
  }

  /// The raw glyph (icon-only buttons, decorative images).
  var image: Image { Image(systemName: systemName) }

  /// A titled label — the common `Label("…", systemImage:)` shape.
  func label(_ title: LocalizedStringKey) -> Label<Text, Image> {
    Label(title, systemImage: systemName)
  }
}
```

Sweep when applying: replace the literals in these files —
`AppContainer`, `AppScreen`, `IdeaFormView`, `IdeasScreen`, `IdentityView`,
`InterestView`, `PoolMapView`, `RegionManagerView`, `StopMenu`, `TagManagerView`,
`TripCanvasMapView`, `TripDetailContent`, `TripFormView`, `TripIdeasView`,
`TripItineraryView`, `TripPlanningSheets`, `TripsScreen` — using
`Icon.x.label("…")`, `Icon.x.image`, or `Button("…", systemImage: Icon.x.systemName)`.
NB: don't name it so it collides with SwiftUI's `Label<Title, Icon>` generic —
keep the convenience on the enum (above), don't add a `Label where Icon == Image`
extension. Optional follow-on: if/when the app gets a unit-test target (or this
moves to a package module), add a test asserting `UIImage(systemName:) != nil`
for every case to catch future typos at test time.

## Grow the Itinerary stop detail into a richer screen — in-panel drill-down + first content growth (from Jon, 2026-06-14)

First growth landed 2026-06-15 (M3d follow-up): the detail now opens with a static
thumbnail **map** of the stop's pin, an **Open in Maps** handoff (maps.apple.com
URL), and an **On the Itinerary** section (day + time, or the bucket) via
`stopContext` (nil for a plain pool idea).

The shared read-only `IdeaDetailView` ships as an **in-panel drill-down** (M3d
follow-up): `TripDetailContent` swaps in the detail as an opaque overlay keyed on
`detailIdeaID` (with its own back header) *within the panel itself* (the iPhone
bottom sheet / the iPad right column) rather than presenting a sheet over the map —
the map stays visible the whole time. (Not a nested `NavigationStack`: one inside
the iPad `NavigationSplitView` detail stack made the trip push pop straight back.)
The Trip Ideas list pushes on row tap; the Itinerary keeps row-tap = stop selection
and pushes from a trailing info-circle button (its own hit target, beside the
`StopMenu`).

**Remaining scope** (MKDirections travel time, opening hours, booking — the
reasons to eventually break out of the panel into full-screen) — see
`docs/CURRENT_HANDOFF.md`.

## Ideas list trip-awareness: active-trip capsules + cell trip-badges (from Jon, 2026-06-15) — DONE

Implemented 2026-06-15 on branch `m3e-ideas-trip-awareness`. **(a)** A capsule row
tops the Ideas screen — "All" plus the lifecycle-derived in-play trips
(`Trip.activeCapsules`: every dated + targeted, plus the top-of-backlog someday;
the someday slot approximates "most-recently-touched" by backlog rank since `Trip`
has no touch timestamp). Tapping a trip scopes the pool to that trip's `TripRegion`
lens (reusing `poolFiltered`) and turns each row into a pull/shortlist surface for
*that* trip (the considering/star toggles, mirroring the Add-Ideas sheet, over the
tested `TripIdea` ops); the filter menu's Region submenu hides while a trip is
active. **(b)** In the "All" pool each cell shows a derived `IdeaTripBadge` —
most-actionable across joins (scheduled > upcoming > someday > visited), free ideas
blank; certainty-stage tint (dated blue / targeted orange / someday gray) shared by
the capsule dot. New pure cores `IdeaTripBadge` + `Trip.activeCapsules` with tests.
**Deferred:** the mockup's "match" pill belongs to the next item (his/hers rating +
match), not built here; "Visited" badge drops the year (no visited-date on `Idea`).
Original note below.

*Wants to land soon after the itinerary cleanup.* Two related additions that make the
eternal pool aware of the 2–3 trips actually in play.

**(a) Active-trip capsules.** A row of pills at the top of the Ideas screen = the
in-play trips (Dated + Targeted, plus the most-recently-touched Someday). Tapping a
capsule scopes the pool to **that trip's lens** — the region-scoped pool primed to
pull/rate *for that trip* (PRODUCT.md:17 — pulling happens in the trip's lens; two
Virginia trips are two capsules over one region, so "pull onto which?" is never
ambiguous). Intent: the Ideas screen becomes **dual-purpose** — a launchpad (jump
into an active trip) on top, the firehose below; don't let it drift into "just another
filter bar." Derive the capsule set from the **trip certainty lifecycle**
(recovered-requirements §1: someday→targeted→dated), *not* raw filter MRU (which
lingers stale).

**(b) Cell trip-badges.** Each idea cell shows a **derived** badge of its trip
association — *scheduled* / *on an upcoming trip* / *held in a someday* / *visited* —
projected from the `TripIdea` join records. **No schema change**: there is no
`idea.tripID` (ADR-0007 / PRODUCT.md:56); association is a query over joins. **Free
ideas show no badge** (keep the junk drawer clean). An idea can be on several trips,
so the badge shows the **most-actionable** status: scheduled > upcoming > someday >
visited. Pays off most inside a capsule (trip-scoped) view — the "still free to pull
vs. already committed" signal, same data the not-yet-visited filter uses. Refs:
`TripIdea` join lifecycle, `IdeasScreen` / `PoolMapView`, ADR-0004 (map+filter is the
guide). **Mockup:** `docs/mockups/ideas-trip-awareness.html`.

## His/hers rating rendering redesign + "match" signal (from Jon, 2026-06-15) — DONE

Implemented 2026-06-15 on branch `m3e-ideas-trip-awareness`. The repeated-hearts
render is gone: `InterestView` now draws each planner's level as a **4-segment
filled bar** (Must Do 4 red / Want to Do 3 orange / Could Do 1 yellow), a red
minus for Do Not Do, a "?" for Decide Later, and an empty outline for *pending*
— so Decide Later reads distinct from not-yet-rated. The his/hers row appears
only once **someone** has rated (every party planner then shows, the unrated one
pending), keeping fully-unrated ideas quiet. **Match** (`Interest.standing` /
`isMatch`: ≥2 planners ≥ Want to Do; `passed` = ≥2 Do Not Do) surfaces as a
warm-pink `MatchPill` plus a "Matches only" filter and a "Matches first" sort
(both in the filter menu) that floats matches up and sinks mutual passes — the
worklist. The 5-level scale and rawValues are untouched (ADR-0007 intact). New
pure core in `Interest.swift` with `InterestMatchTests`. Original note below.

*Presentation-only — model is already settled, do NOT touch the scale.* The flames
rating is implemented (per-planner `IdeaInterest`, ADR-0007; 5-level scale Must Do /
Want to Do / Could Do / Do Not Do / Decide Later, recovered-requirements §2) but
renders **illegibly** as repeated hearts ("Jon ❤❤❤ Sam ❤") — you can't tell intensity
from count, and "Decide Later" / not-yet-rated isn't visually distinct from "unrated."
Fix the rendering: show each person's level as a **single legible indicator**, and make
**"Decide Later" distinct from "not yet rated"** (pending). **Keep the 5 levels** — the
scale is load-bearing for shortlist default-ordering and the start-day solver's
weighting (recovered-requirements §2; trip-time-model.md §3 "Must Do loud, Could Do
whisper"); collapsing to yes/no would re-open ADR-0007 and gut the solver.

Additive: surface **"match"** — both planners rated it highly (threshold, e.g. both
≥ Want to Do) — as a derived badge + a sort/filter ("show matches"), turning the pool
into a worklist (matches float up, passed sinks). Match is a **projection of the
flames**, not a separate vote — keeps ADR-0007 intact. Refs: `InterestView`,
`IdeaInterest`, ADR-0007.

## Reveal a selected stop above the iPhone sheet (from Jon, 2026-06-15) — DONE

Implemented 2026-06-15 (M3d follow-up). `MapFraming.reveal` gained a `bottomInset`
(the southern fraction the sheet covers); the canvas feeds it a *measured*
sheet-height ÷ map-height ratio (via `onGeometryChange`, capped at 0.6) and
re-reveals when it changes, so a pin the rising sheet would swallow pans up into
the clear. iPad (inset 0) is unchanged. 3 new MapFraming tests. Original note below.

Selecting a stop pans its pin on screen with the **minimum** move, keeping the
current zoom and not re-centring (`MapFraming.reveal` + `TripCanvasMapView`
`revealStop`, shipped). It pans against the **full** map region, which is exact on
iPad (the detail is a side column, map unobscured) but imperfect on iPhone: the
bottom sheet covers the lower map, so a stop revealed near the bottom edge can land
*behind* the sheet — geometrically on screen, visually hidden. Fix: treat the
sheet-covered height as a **bottom inset** on the reveal box (pan the pin into the
unobscured area above the sheet). Needs the sheet's current height plumbed from
`TripPlanningView` (it owns `sheetDetent`) into the map; system detents
(`.medium`/`.large`) are only approximable, so a measured/inset approach is better
than mapping detents to points. Costs a bit more than the strict minimum pan, by
design (keep the pin out from under the sheet).

## Itinerary panel cleanup: one time vocabulary + drop redundant city (from Jon, 2026-06-15) — DONE

Implemented 2026-06-16 on branch `m3e-ideas-trip-awareness`. **(a) One time
vocabulary** — the itinerary stop's time (the `StopMenu` trailing label, the only
place the vocabularies mixed; the Ideas tab shows just a calendar icon and the
stop detail keeps the verbose `Schedule.display`) now renders by one rule: a
`.timed` stop shows its clock range in **mono + primary** (a hard constraint), a
`.daypart` shows the daypart in secondary (a soft bucket), and a bare-`.day` stop
drops the "Anytime" word for a faint **clock glyph** (`Icon.timeOfDay`) that still
opens the time menu. **(b) Drop the redundant city** — `PlanningRow` gained a
`Subtitle` mode; the Itinerary and Trip Ideas tab pass `.category` (the idea's
kind, e.g. "Museum"), while the Add-Ideas sheet keeps `.region` (the wider pool,
where the city disambiguates). Presentation-only, no schema/test change.
**Deferred (the mockup's unmet half — no data yet):** the subtitle's *neighborhood*
part (we store only locality/city as `regionName` — gated on the search-first
capture work that captures `placemark` sublocality) and the day headers' *area*
label (gated on per-day region stops, deferred in M3). Original note below.

*Leads the design-review batch below; explored with mockups in the 2026-06-15
design session.* The trip itinerary list currently mixes time vocabularies in one
column — meal/daypart anchors (`Morning` / `Lunch` / `Afternoon` / `Anytime`)
sitting next to exact clock ranges (`19:00–21:00`) — which reads as three systems.
Settle on **one spine**: the existing `DayPart` dayparts (Morning / Midday /
Afternoon / Evening) as the default, with an **exact clock time shown only when the
stop is `.timed`**, rendered in **mono** so a pinned time reads as a hard constraint
vs. a soft bucket. Drop `Anytime` as a visible label (it's just "no daypart set").

Separately: every stop row repeats the trip's city ("Tokyo") underneath — pure noise
inside a single-destination trip. **Strip the city subtitle in single-destination
contexts** (itinerary list AND the trip Ideas tab) and put **neighborhood / category**
there instead (signal, not the city we already know). Rule of thumb: show the city
only where it disambiguates (the global pool), hide it where context supplies it
(inside a trip). **Not in scope:** stop drill-down detail content — being revised in
a parallel session, leave it alone. Refs: `Schedule` facade / `DayPart`
(trip-time-model.md), `TripItineraryView`, `TripIdeasView`. **Mockup:**
`docs/mockups/itinerary-cleanup.html`.

## Capture form should be search-first and auto-populated (from Jon, 2026-06-12) — DONE

Implemented 2026-06-16. The New Idea form now **leads with the place search**
(`Section("Place")` at the top); picking a result drives the rest. New schema-side
pure mapping `IdeaKind(pointOfInterestCategoryRawValue:)` (keyed on MapKit's stable
`MKPOICategory*` raw strings so the schema package stays MapKit-free and fully
tested — `IdeaKindTests`; unknown/future categories fall back to nil → Unspecified).
A new SPM module **`GalavantPlaces`** holds the search boundary: a `Place` value
type (the hit + kind/url/phone/address), an injectable `PlaceSearchClient`
(`@Dependency(\.placeSearch)`, MapKit isolated behind it), and the view-facing
`PlaceSearchModel` (query/results/debounce). `IdeaFormModel.setLocation(_:)` fills
name/kind/link **only when still empty** (confirm-and-tweak), refreshing
address/phone/region as facts about the place. New `address`/`phone` columns on
`Idea` (additive migration); the detail view surfaces address + a tappable `tel:`
phone row. Uses the iOS 26 `MKMapItem.location`/`address`/`addressRepresentations`
API (`placemark` deprecated) — no `Contacts`/`CNPostalAddressFormatter` needed.
`PlaceSearchModelTests` overrides the client with a fixture (no MapKit/network) —
the first feature-model test, establishing the package-home pattern for
dependency-backed models (the app target has no test bundle). **Deferred:** the
*neighborhood* subtitle (we store full address, not parsed sublocality — still
gated here). Original note below.

The New Idea form currently leads with Name, then a Location section midway
down. It should **invert**: location search at the *top*, driving the form. You
search a place, pick it, and the rest fills in from what MapKit returns:

- **Kind** ← `MKMapItem.pointOfInterestCategory` mapped to `IdeaKind`
  (e.g. `.restaurant` → `.food`, `.museum` → `.museum`, `.hotel` → `.stay`).
  Build the category→kind table; fall back to unspecified.
- **Link** ← `MKMapItem.url` (the place's website).
- **Address / phone** ← `MKMapItem.placemark` / `phoneNumber` (we currently
  only keep locality as `regionName`; capture more).
- Name is already auto-filled; the rest of the form becomes confirm-and-tweak.

This is the on-device cousin of the V1 server enrichment (scraping-enrichment.md)
— MKMapItem is itself a rich enrichment source we're underusing. Pull forward
into M2 capture polish or fold into M4.

## Location search robustness (from Jon, 2026-06-12) — DONE

Fixed 2026-06-16. Root cause: `MKLocalSearchCompleter` biases to the device's
location (Cupertino in the sim) and handles combined "<name> <city>" fragments
poorly, so Copenhagen's Noma never surfaced. Switched `PlaceSearchClient` to
`MKLocalSearch` with a **natural-language query** over a **world-wide region**
(`MKCoordinateRegion(MKMapRect.world)`) — what Maps uses; "Noma Copenhagen" now
resolves. Debounced (300 ms) with in-flight cancellation since `MKLocalSearch` is
throttled, and the last results stay put on throttle/cancel rather than flashing
empty. Bonus: each hit carries its full `MKMapItem`, so picking is synchronous (no
second resolve round-trip). **Note:** a bare 1–2 word name with no city is still
inherently ambiguous worldwide — results sharpen as the user adds the city.
Original note below.

"Noma Copenhagen" returned no results, while "Tivoli Gardens" worked.
Hypothesis: a combined `"<name> <city>"` query underperforms in
`MKLocalSearchCompleter` versus searching `"<name>"` with a **region bias**
(set `completer.region` to the area of interest). Investigate: bias the
completer by the user's current map region (or last-used region), and/or split
trailing city tokens. Also confirm `resultTypes`/`pointOfInterestFilter` aren't
over-narrowing.

## On-device Apple Intelligence for capture enrichment (2026-06-17) — DONE

Shipped as **M4d** (2026-06-17, commit e7b0ebe; see ROADMAP). `PlaceIntelligence`,
an injectable `FoundationModels` client in `GalavantPlaces`, refines the parse
before the Apple Maps match via one guided-generation call (`@Generable` +
`@Guide`): clean name, mined city/region, classified `IdeaKind`, de-marketed
notes; availability-gated with silent fallback to the deterministic parser, and
unit-tested with a fixture. Built as described below. Original note retained for
context.

Use the on-device **Foundation Models** framework (Apple Intelligence; iOS 26+, we
deploy 27) to clean and supplement what the `GalavantCapture` parser extracts —
**replacing** the heuristics M4c added, not stacking on them. Surfaced while
capturing real pages (restaurantalouette.dk, forestis.it): structured-source
priority + pipe-tagline clipping + "confident Apple Maps name overrides a chrome
title" get us far, but they're brittle separator/side rules.

Where it earns its place:
- **Clean place name** from a messy chrome title in one general step — handles both
  "Forestis Dolomites | … Hotel in Brixen" → "Forestis" and "Home — Alouette" →
  "Alouette" without guessing which side of the separator the brand is on.
- **Mine city/locality from free-text description** — the real fix for the "Koan"
  miss (Copenhagen only appears in prose), feeding a far better Apple Maps query
  than a bare name worldwide search.
- **Classify `IdeaKind`** when schema.org `@type` is generic (`LocalBusiness`), and
  **summarize** the page into clean notes.

How to fit it without breaking house style:
- **Guided generation** (`@Generable` structs, `LanguageModelSession`) for typed
  extraction — slots into the value-voting as a high-confidence source, or a
  fallback when JSON-LD/microdata are absent.
- Wrap in an **injectable client** (like `PlaceMatcher`/`PlaceSearchClient`) so the
  deterministic parser stays the fallback and it's testable.
- **Gate on `SystemLanguageModel.availability`** — degrade to today's parser when
  Apple Intelligence is off/unsupported.
- Caveats: runs in the share extension (watch the ~120 MB budget — model is a
  system resource but sessions cost), few-second latency (fine behind the
  "Reading page…" spinner), non-deterministic (hence injectable for tests). New API
  past Claude's training cutoff — check current Foundation Models docs and the
  Xcode `swiftui-*` skills before implementing.

## Itinerary completion model — "now" marker shipped (from Jon, 2026-06-13)

The **"now" marker shipped 2026-06-20** (commit 5353650): a you-are-here divider
on active dated trips (`TripItineraryView` + the `TripPlan` core), so the current
moment's place in the itinerary is shown.

Original context: Jon removed per-stop **Mark Done** from M3c — "no one wants to
mark Done on an itinerary; just assume they did it." Skipped stays (an explicit
negative signal). So completion should be **inferred**, not tapped: once a trip's
day/time has passed, its non-skipped stops are effectively done, and a **"you are
here / now" highlight** should show where the current moment falls in the
itinerary (design TBD at the time).

**Remaining scope** (the inferred completion / trip-level done→visited rollup) —
see `docs/CURRENT_HANDOFF.md`.

## Freeform itinerary stops not tied to an idea (from Jon, 2026-06-13) — DONE

Shipped 2026-06-20 across three slices per **ADR-0010** (commits b3a1015 /
61d900a / d3f4008): (1) schema migration + read-model core — `TripIdea.ideaID`
made optional with `inlineTitle`/`inlineNote` columns, the read-model resolving
each stop into a `StopContent` enum (`.idea` / `.freeform`); (2) stop ops re-keyed
from `Idea.ID` to `TripIdea.ID` so freeform stops work end-to-end; (3) the write
path — per-section "+" and an Add Custom Stop flow. Freeform stops are born
`.scheduled` and carry no coordinate (so no map pin / travel-leg, handled for
free). One record, one itinerary pipeline. See ADR-0010 for the full rationale
(incl. why not a sibling record).

## Hours extraction misses unstructured-markup sites (ADR-0016, 2026-06-23) — DONE

**On-demand ladder DONE (2026-06-23, branch `m6-hours-extractor`).** Shipped the
`HoursExtractor` (`GalavantPlaces/HoursExtractor.swift`) — the on-device LLM
extract-only fallback, mirroring `EvaluationExtractor` (on-device `ModelClient` tier,
strict extract-only prompt, tolerant JSON-object parse degrading to `nil`,
`testValue` → `nil`). Wired into **both** `FieldSupplement` paths via a shared
`resolvedHours(from:)` helper: rung 2 (official-site fetch → `.official`) and the
HITL `applyBrowsedHours` (→ `.unverified`), deterministic structured hours first so a
structured page never pays for a model call. 8 tests (the brewerybhavana-shaped
unstructured fixture + the pure parse degrade). The existing "Find hours" affordance +
HITL browser (`IdeaFormModel`/`IdeaFormView`) now reach unstructured sites with no UI
change.

**Capture-time fallback DONE (2026-06-23).** Two steps shipped together:

1. **Persist deterministic hours at capture** — `CaptureModel.persistCapture` now
   reads `captured.openingHours` (JSON-LD/microdata, already parsed) and writes
   `openingHours`/`hoursProvenance`/`hoursVerifiedAt` onto the `Idea.Draft` (and
   into the merge's `supplemented()` path — fill-blanks-only). Stamped `.official`
   with `now`. The clock is only consulted when there's something to stamp
   (evaluations **or** hours), preserving the original design intent.

2. **LLM fallback deferred to `PlaceEnricher`** — rather than running a second model
   call in the share extension (already at ~120 MB budget from `PlaceIntelligence`),
   the `HoursExtractor` is wired into `PlaceEnricher.enrichIfNeeded` (the app-side
   second hop, M4g) alongside the deterministic pass. Deterministic first; LLM only
   when the parser comes up empty; fill-blanks-only (skipped when the idea already
   has hours from capture). Stamped `.official`. 5 new tests across
   `CaptureModelTests` + `PlaceEnricherTests`.

**Follow-up — the LLM fallback was reaching the model with the wrong text (DONE
2026-06-23, branch `fix/unstructured-hours-excerpt`).** Surfaced on
**das-achental.com/en/es-senz.html**: hours present as free text ("Wednesday –
Saturday 6.30 –11 pm") in a bottom-of-page contact block, but `HoursExtractor`
still came up empty. Root cause was two compounding defects in
`PageParser.textExcerpt`, not the model:
1. **Boilerplate strip was tag-only** (`nav/header/footer/aside`). The site ships
   **zero** semantic landmarks — its whole menu is `<ul><li><a class="single-menu">` —
   so the strip removed nothing and the menu filled the excerpt.
2. **The 1500-char cap then clipped the real content.** The hours sat at char
   offset ~3700, well past the cap; the model only ever saw nav chrome.
Fix: (a) `cleanedBodyText` now also strips by boilerplate class/id and by **link
density** (a block whose visible text is mostly link text is nav, not prose; we
deliberately *don't* strip `class*=menu` — that's a restaurant's food menu); (b) the
single excerpt was split — `textExcerpt` stays a short summary lead (1500, a
deliberate product budget for the summarizer), and a new **uncapped**
`ParsedPage.bodyText` (the full cleaned page) feeds the fact extractors, since
hours/ratings routinely live deep or in a footer. `HoursExtractor` now reads
`bodyText`. (c) Sizing input to a model is the model layer's job, not the parser's:
`OnDeviceModelClient` now **fits the prompt to its own context window**
(`SystemLanguageModel.contextSize` ≈ 4096 tokens — read from the model, not pinned;
reserve system + output, char-budget the rest with a safety margin), so a whole-page
extract or a long chat degrades to a shorter prompt instead of throwing
`contextSizeExceeded`. 6 tests (`PageParserTests` link-density + footer-hours,
`HoursExtractorTests` live-path-reads-bodyText, `OnDeviceFitTests` fit math).
**Still structured-data-blind only if a site renders hours purely client-side**
(no hours in the fetched DOM at all) — that remains the HITL-browser's job.

## Capture never persists opening hours at all (found 2026-06-23) — DONE

Fixed as part of the "Unstructured-hours capture fallback" above (2026-06-23).
`CaptureModel.persistCapture` now writes the deterministic hours from
`captured.openingHours` onto the idea at save time. See the entry above for full
details.

## ADR-0033 Slice 4 — floating-untimed-stops UI — DONE (2026-07-10)

Shipped 2026-07-10. The stop clock-time editor (`StopTimeSheet` + `Destination.stopTime`,
pre-filled from `Schedule.suggestedTime`), the menu-based **"Move Earlier / Later in
Day"** reorder (`reorderDayStops`, bare-Anytime-only, "earlier" disabled at the first-timed
boundary), and destination-day time seeding on Move-to-Day (`moveToDay`) all landed on
`StopMenu` / `TripPlanningModel+Scheduling`. The §2 "before the first timed stop"
limitation was kept, not lifted (a daypart is still the way to seat a stop ahead of the
day's first timed stop) — see the ADR-0033 §2 "Slice 4 resolution" note for why (it would
have re-seated dogfooded Anytime stops). Original scope below.

ADR-0033's functional core (a per-stop intra-day `dayRank`; anchored interleave of
"Anytime" stops between timed ones; a pure `Schedule.suggestedTime(after:before:)`)
shipped and is unit-tested. The **UI is the remaining slice**, and it's net-new, not
a wiring-up:

1. **Stop clock-time editor.** There is *no* way to set an exact time on a stop today
   — `StopMenu` offers only Anytime + dayparts + Move-to-Day; `.timed` stops exist only
   in demo fixtures. Add a "Set time…" affordance that opens an hour-minute editor
   (clone the stay editor's `timeRow`/`DatePicker` in `TripPlanningSheets`), **pre-filled
   from `Schedule.suggestedTime`** using the stop's ordered-day neighbors. Also pre-fill
   it on a cross-day move (ADR-0030) so the new day's neighbors seed the time.
2. **Non-drag intra-day reorder** writing `dayRank` via `TripIdea.reorderDayStops`. Drag
   is blocked — the Xcode 27 beta 1 `List` drop-timeout (KNOWN-ISSUES, and the
   cross-day-drag entry in `docs/CURRENT_HANDOFF.md`), *and* the itinerary row stream is
   heterogeneous (stops + connectors + now-marker + check rows), so `.onMove` needs the
   `ScrollView`/`LazyVStack` rebuild noted there. Until then, a menu-based "Move
   earlier / later in day" on `StopMenu` is the tractable affordance (mirrors the
   existing Move-to-Day idiom).

`swiftui-specialist` checkpoint; app target is untestable so verify on the iPad Pro
13-inch sim. Note the anchor limitation from ADR-0033 §2: an Anytime stop can't yet be
placed *before* the day's first timed stop via order alone — give it a daypart, or let
the reorder UI teach the anchor a "before-first" case.

## Sync status indicator: adopt the CloudSyncKit `.downloading` state (jon-platform ADR-0028, 2026-07-10) — DONE

**DONE 2026-07-10** (same session as the CloudSyncKit fix; not yet committed — Jon does
the git dance). Both app-side sites updated to match Yes Chef: `SyncHealthModel.refresh()`
now feeds `isFetchingChanges: isEngineRunning && syncEngine.isFetchingChanges`, and
`SyncStatusSection`'s three switches handle `.downloading` (blue dot, "Downloading changes
from iCloud" detail line, first-large-sync-takes-a-while explanation). Build succeeds
(`iPad Pro 13-inch (M5)` sim, `-skipMacroValidation`); `swiftlint --strict` clean. The
original note is kept below for context.

**Origin:** Yes Chef's two-device dogfood found the Settings sync row lying "Up to
date" while a fresh device was still pulling a large library *down* from CloudKit
(nothing pending to upload, so the reducer flipped green the instant the first batch
landed — a throttled bulk initial sync drip-feeds tens of thousands of rows over
hours). The fix landed in **CloudSyncKit** (the shared package, referenced here by
local path `../../jon-platform/packages/CloudSyncKit`), so Galavant inherits the
reducer change automatically — **and inherits a compile break until the app-side
switches handle the new case.**

**What changed in CloudSyncKit (`SyncHealth.swift`):**
- `SyncHealth` gained a boolean input `isFetchingChanges` (defaulted `false`, so the
  `SyncHealth(...)` init call still compiles unchanged).
- `SyncDisplayStatus` gained a new case **`.downloading`** — pull-in-flight, nothing
  left to push. This is what makes the exhaustive `switch`es over `SyncDisplayStatus`
  **fail to build** until updated.
- Reducer gates `.downloading` *after* the upload-pending check (an upload carries a
  count and is the more useful thing to show; both are honest "in progress" states).
  `.downloading.summary == "Syncing…"` (same glanceable text as `.syncing`).

**Galavant app-side changes to mirror (parallel to Yes Chef's, same file names):**
1. **`Galavant/Settings/SyncHealthModel.swift`** — in `refresh()`, feed the new input:
   `isFetchingChanges: isEngineRunning && syncEngine.isFetchingChanges` into the
   `SyncHealth(...)` init (line ~59). No view-wiring change needed — `SettingsScreen`'s
   existing `.onChange(of: syncHealth.isSynchronizing)` already covers fetch toggles
   (`isSynchronizing == isSendingChanges || isFetchingChanges`).
2. **`Galavant/Settings/SyncStatusSection.swift`** — add `.downloading` to the three
   exhaustive switches: the dot color (`case .syncing, .downloading: .blue`), the
   detail line (e.g. `"Downloading changes from iCloud"`), and the explanation footer
   (a "first sync of a large library can take a while — keep on Wi-Fi and power" note
   reads well here). These are the compile-forcing sites.

**Scope note (don't chase it):** there is **no public rate-limit/backoff signal** —
SQLiteData swallows the throttle `CKError`s internally (SyncEngine.swift ~1794/1830),
so the row can't say "paused by iCloud, will resume" and may briefly flash "Up to
date" *between* throttled fetch batches. Accepted limitation, same as Yes Chef; a
truthful pause state would need an upstream SQLiteData change. See
`yes-chef/docs/decisions/ADR-0028-*.md` for the full write-up.

## ADR-0008 logical-uniqueness convergence — sync dedup hardening — DONE

Shipped 2026-08-12 (PR #20, branch `codex/adr-0008-logical-uniqueness-dedup`).
Closes the open half of ADR-0008: SQLiteData's CloudKit sync has no unique indexes, so
two devices editing offline can each insert a row for the same logical key, syncing into
a logical duplicate. Added:

- **`GalavantSchema/LogicalUniqueness.swift`** — pure `Sequence.convergingByKey`, generic
  over `Identifiable where ID == UUID`, keeps the lowest-`id` survivor (a total, stable
  order so every device independently converges), returns `(survivors, losers)`. These
  tables carry only `id`, so lowest-UUID *is* the order — no new synced column (contrast
  Yes Chef's recipe convergence, which orders by `dateCreated` → `id`).
- **IdeaInterest** — his/hers reads collapse duplicates **non-mutatingly** (a duplicated
  opinion no longer double-counts into the match projection); `IdeaInterest.set` does the
  deterministic pick + loser-delete on the owning write, merging any distinct loser notes.
- **IdeaTag / TripRegion** — cleanup on the owning write path; reads were already `Set`-safe.
- **`TravelParty.ensureDefault`** — prefers a populated party over an empty first-run stray,
  repoints all 7 direct child tables (Idea/Planner/MapRegion/Tag/TravelProfile/Trip/
  IdeaEvaluation) to the survivor **before** deleting losers, and fast-paths the common
  single-party case.

Invariants held: read paths never delete (only owning writes do); survivor is deterministic
and order-independent; no new synced columns. 9 seeded-duplicate/convergence tests in
`GalavantSchemaTests`, run with `swift test --filter "LogicalUniqueness|Convergence"` to
avoid the FoundationModels host-gap abort. Reference: Yes Chef's shipped
`RecipeRepository+Import.swift` convergence + jon-platform `persistence-and-sync.md` law 3.
Follow-ups tracked in `CURRENT_HANDOFF.md`: real two-device dogfooding of the party merge;
`Planner.create` planner-level dedup for the two-populated-parties edge.

## M9 recommendation-handoff substrate + evaluation-workspace core (ADR-0036 S1/S2, ADR-0037 P1–P2) — DONE

The external-LLM handoff substrate and the settled core of the evaluation workspace shipped.

- **Handoff seam + paste door (ADR-0036 S1).** Device-local handoff record; tokenized brief;
  strict-JSON candidate decode (HoursExtractor pattern) → row-grain review → commit as
  `.considering` `TripIdea` (rationale in `inlineNote`); `GV-CONTRACT` staleness marker; in-app
  Copy-brief / Paste-result door.
- **Resolution ops + choose-one (ADR-0036 S2).** Use This Place wired to the capture merge/dedup
  (ADR-0019); "choose one" → alternatives ring (ADR-0035).
- **Evaluation workspace core (ADR-0037 P1–P2).** Three-surface inbox with the candidate rail +
  always-one-selected traversal (tested pure core in `GalavantSchema`), three-layer map, the
  Use This Place resolve (dedup-keyed `Idea`, AI rationale preserved on the trip stop), and
  Save-to-Ideas / Add-to-itinerary / dismiss-with-undo, plus resolve-time duplicate reconcile
  (default merge, keep-both).

**Now shipped and dogfooded** (merged): the layout was reworked into a dedicated **evaluation
cockpit** — Evaluate promoted to a top-level section (Slice 1) plus the iPad
browser/map/candidate-strip cockpit with Add-to-Day placement, prominent map pins, direct
search-resolve, toolbar Connect, Site badge, Google search, opt-in consent auto-accept, and
⌘-number section shortcuts (Slice 2/3) — **PR #36** (superseded the P3/P4 arrangement from
#31/#32). The **lift** (ADR-0036 S3) also shipped in **PR #35**: `LLMHandoffKit` created in
`jon-platform/packages`; Galavant consumes it via an `@_exported` shim (behavior-neutral).
Open follow-ups (in `CURRENT_HANDOFF.md`): cross-repo **yes-chef adoption** of LLMHandoffKit,
and cockpit polish — Choose One day-anchoring, dossier flyover (cover siblings), iPhone
map-first layout.

## App unit-test bundle + IdeasListModel filtered-delete regression (Codex review 2026-06-16) — DONE

The app target had no unit-test bundle, so `IdeasListModel` behavior had no automated regression
guard — the long-standing blocker on the filtered swipe-delete test from the 2026-06-16 alignment
review. Shipped 2026-08-16 (PR #46, `feat/app-unit-test-infra`):

- **Host-backed `GalavantTests` Xcode target**, generated from `project.yml` (both `project.yml` and
  the regenerated `project.pbxproj` committed together, per the XcodeGen workflow). Links only
  `DependenciesTestSupport` directly; `GalavantSchema`, `SQLiteData`, and `Dependencies` inherit
  through the `Galavant` test host (`TEST_HOST`/`BUNDLE_LOADER`) to avoid duplicate SQLiteData
  symbols in Xcode's dynamic test overlay. Added to the `Galavant` scheme's Test action.
- **`IdeasListDeleteTests`** runs on an in-memory `bootstrapDatabase()` (test context → sync
  `.disabled`, no CloudKit). It seeds two disjoint regions with one idea each, filters to region B,
  deletes displayed index 0 via the real `deleteIdeas(filteredIdeas, at:)` path, and asserts the
  region-B idea is deleted while the globally-first region-A idea survives — the exact structural
  bug (indexing the global name-ordered list instead of the displayed slice) the earlier fix closed.

Verification: `xcodebuild test -only-testing:GalavantTests/IdeasListDeleteTests` passed;
`swift test --package-path GalavantLibrary` still green (the pre-existing `GalavantUITests-Runner`
bootstrap crash is unrelated). Now that the bundle exists, it's the seam to pull more
`IdeasListModel` behavior under test.

## Today execution — complete / skip / defer / tap-to-detail (ADR-0039) — DONE

Turned the Today iPhone cockpit from a read-only projection into a light execution
surface. Shipped 2026-08-16 (PR pending, `feat/today-execution`); implements
ADR-0039 (supersedes ADR-0038's read-only restraint for Today — Journey stays
read-only). Fixes the inert "Anytime day" where the clock can't advance NEXT.

- **Overlay schema (Phase 1).** Two nullable, mutually-exclusive columns on
  `TripIdea` — `completedAt` / `skippedAt` — with a total in-memory `StopOutcome`
  facade (`.pending` / `.done(Date)` / `.skipped`) and `isPending`. The stop stays
  `.scheduled`; execution is a lens over the plan, not a status change. Additive
  nullable migration, rides SQLite→CloudKit like all domain state (ADR-0003).
- **DB ops (Phase 2).** `complete` / `uncomplete` / `skip` / `unskip` statics on
  `TripIdea`, each enforcing mutual exclusion in the DB layer. Defer reuses existing
  scheduling: `deferStopToTomorrow` = `schedule(.day(day+1))`; `deferStopToLaterToday`
  = new `TripIdea.moveToEndOfDay` (max-`dayRank`+1, propagated across an alternative
  ring).
- **Projection (Phase 3).** NEXT is the first *pending* upcoming stop (so checking one
  off advances it); `TodayProjection.Progress(done, total)` with skipped excluded from
  the denominator; collapse driven by outcome for stops (`.done(count:)` /
  `.skipped(count:)` summaries — replacing the old clock-based `.earlierToday`) layered
  on the Phase 0 past-ness divider for boundaries/connectors. Preview stays a faithful
  full-plan read.
- **Model wrappers (Phase 4).** Thin `@MainActor` async methods on `TripPlanningModel`
  over the Phase-2 ops, timestamp from `@Dependency(\.date)`, `@FetchAll` refresh (no
  manual state).
- **View (Phase 5).** Live-gated affordances: header progress count, NEXT-hero "Done"
  button, per-row check circle + `⋯` menu (Skip / Do later today / Do tomorrow, last
  hidden on the final day), "Done · N" / "Skipped · M" collapse rows, per-leg Directions
  on connectors (current leg prominent, trivial <1min walk suppressed, orphaned-origin
  legs labelled "From X"), and a tap-to-detail sheet on stops with an idea (live and
  preview). Also folds in the Phase 0 transfer-day REMAINING fix (already on `main`, #50)
  and the ADR-0039 addendum (Directions belong to the leg, not the NEXT hero).
- **Reversible collapse.** The "Done · N" / "Skipped · M" summaries are **expandable
  disclosures** — `TodayProjection` surfaces `doneStops` / `skippedStops` next to the
  counts, and expanding one (`TodayTimeline.outcomeDisclosure`) reveals its stops as full
  rows that keep their check-circle and `⋯` menu (uncheck / "Undo done" / "Unskip"). Undo
  stays reachable while the default timeline stays compact — closing the review's one gap.

Verification: `swift test --package-path GalavantLibrary` green (380 tests, incl. four
new outcome/ops/projection tests); `xcodebuild build -scheme Galavant` clean on iPhone 17
Pro / iOS 27.

## M10 Today SwiftUI surface + iPad Journey (ADR-0038) — DONE

Completed the M10 arc around the Today execution core above. Done and dogfooded.

- **Today surface (Slices 1–4).** Pure `TodayProjection` core in `GalavantSchema` (NEXT
  across `now`, `.nowMarker` + earlier-today, tonight/tomorrow, pure `WeatherAnchor`
  coordinate ladder) — PR #38; the app-target `@Dependency weatherClient` over WeatherKit
  decoding to a framework-free `WeatherSummary` with a pure request policy and process-local
  cache (PR #41, device-verified: the `WDSJWTAuthenticator Code=2` dual-enablement gotcha);
  and the iPhone `TodayView` + thin `TodayModel` rendering the projection with
  destination-time forecasts for weather-sensitive anchors and no-weather as the first-class
  default. Runtime coordination (one tick source, cache-driven weather, bounded ETA
  freshness) folded in.
- **iPad Journey (J1–J3).** The anticipation/comprehension view — a coarse, read-only
  `TripPlan` projection (`JourneyProjection`): whole-trip shape with day story, stay bands,
  a journey map, one weather anchor per day, and a trip summary; reuses the same
  pure-projection discipline and weather foundation as Today, no new persistent trip concept
  (ADR-0038 §1). Includes per-region "romance" photography (dual-source) and a
  selection-driven image panel (PRs #53–#56). Reachable via the iPad toolbar.

Deferred per ADR-0038 §8 (someday): AI themes, severe-weather/minute advisory, device-GPS
"you are here", climatology, auto-entry into Today.
