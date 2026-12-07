# Effort — Adopt the shared opening-hours packages

**Status:** Dispatched · **Summary:** Replace Galavant's own `WeeklyHours`, its parser, and the structured half of
`HoursExtractor` with jon-platform's `OpeningHoursKit` and `OpeningHoursModel`, lifted from them unchanged for Bright
Lights M9 (jon-platform #268). No schema, migration, sync-contract, or handoff-contract change.

**Implements:** the lift recorded in jon-platform `EXTRACTION-NOTES.md` ("`GalavantSchema/WeeklyHours.swift` …",
2026-12-06). The package files are byte-identical to Galavant's, so this is a move, not a redesign. Every encoded
`WeeklyHours` value and every `Weekday` and `Meal` raw value stays the same.

## The work

1. **`GalavantLibrary/Package.swift`:** add `.package(path: "../../jon-platform/packages/OpeningHoursKit")` and
   `…/OpeningHoursModel`. `GalavantSchema` depends on `OpeningHoursKit`, and `GalavantPlaces` on `OpeningHoursModel`.
2. **Delete** `GalavantSchema/WeeklyHours.swift` and `WeeklyHoursParser.swift`, and their tests,
   `Tests/GalavantSchemaTests/WeeklyHoursTests.swift` and `WeeklyHoursParserTests.swift`. The package carries the
   same tests.
3. **`GalavantSchema/OpeningHoursExports.swift`:** `@_exported import OpeningHoursKit`, with a comment naming the lift,
   following `GalavantAI/LLMHandoffExports.swift`, so `import GalavantSchema` call sites compile unchanged.
4. **`HoursExtractor`:** the `structured` live closure builds its request with `WeeklyHoursModel.request(pageText:)`
   and parses with `WeeklyHoursModel.parse(_:)`. To keep the page title the model sees today, the page text is
   `"Title: \(title)\n\(excerpt)"` when there is a title, and the excerpt alone when there isn't. Delete
   `structuredInstructions`, `structuredPrompt`, `parseStructured`, and the helpers only they used. The string
   `extract` half stays as it is. In `HoursExtractorTests`, the `parseStructured` tests call `WeeklyHoursModel.parse`
   instead, with their fixtures unchanged. `PlaceEnricher`'s `WeeklyHoursParser.parse` call compiles through the
   re-export in step 3.

**Out of scope:** the string-only hours summary (`instructions`, `parse`), `PlaceEnricher`'s order of rungs, and any
change to the start-day solver.

**Verification:** `scripts/check-drift.sh`, `GalavantLibrary` tests, and the app build, per `docs/verification.md`.
The `PlaceEnricher` and `StartDaySolver` tests pass unchanged.

**Done when:** Galavant has no `WeeklyHours` source of its own, the build and tests are green, and closeout runs
(ADR-0005 D16).

## Merge

No device gate: the encoded values are identical and the behaviour is unchanged. The architect merges it.
