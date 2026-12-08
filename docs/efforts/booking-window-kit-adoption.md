# Effort — Adopt BookingWindowKit

**Status:** Ready · **Summary:** Replace Galavant's own `LocalDate`, `LocalTime`, `LocalDateTime`, and
`BookingWindowRule` with jon-platform's `BookingWindowKit`, lifted from them for Bright Lights M10 S1 (jon-platform
#277). Galavant gains the package's new `sameDayMonthsAhead` case. No schema, migration, or sync change, and the chat
instructions stay as they are.

**Implements:** the lift recorded in jon-platform `EXTRACTION-NOTES.md` ("`GalavantSchema/BookingWindow.swift`'s
`LocalDate` …", 2026-12-07). The four types are Galavant's, with one added case (`sameDayMonthsAhead(Int, releaseTime:)`:
the meal's date moved back that many months, clamped to the earlier month's last day) and a `summary` string Galavant
doesn't use. Every existing encoded rule keeps its shape: the package test decodes each of the four old kinds from
Galavant's JSON.

## The work

1. **`GalavantLibrary/Package.swift`:** add `.package(path: "../../jon-platform/packages/BookingWindowKit")`.
   `GalavantSchema` depends on `BookingWindowKit`.
2. **`GalavantSchema/BookingWindow.swift`:** delete `LocalDate`, `LocalTime`, `LocalDateTime`, and `BookingWindowRule`.
   `BookingWindowSource`, `BookingWindow`, `BookingWindowHandoff`, and `BookingSuggestion` stay.
3. **`GalavantSchema/BookingWindowExports.swift`:** `@_exported import BookingWindowKit`, with a comment naming the
   lift, following `OpeningHoursExports.swift`, so `import GalavantSchema` call sites compile unchanged.
4. **The new case, where a switch now needs it:**
   - `BookingWindowHandoff.init(from:)` writes kind `same_day_months_ahead` with `months_ahead` and `release_time`.
   - `BookingWindow.fromHandoff` reads the same kind back (`months_ahead` ≥ 0 required, and a malformed `release_time`
     drops it as the other kinds do), so a window round-trips through the handoff.
   - `BookingOpeningFormat.ruleString` phrases it "same day, 1 month ahead" or "same day, 2 months ahead", in the style
     of its `monthly` phrase.
5. **Tests:** delete the three rule tests the package now carries from `GalavantSchemaTests/BookingWindowTests.swift`
   (`daysAheadUsesRestaurantCivilTimeAcrossSweetBasilBoundary`, `monthlyInvalidDayReturnsNilAndYearBoundaryIsHandled`,
   `daysAheadKeepsCivilTimeAcrossDSTAndMonthEnd`). Keep the window, suggestion, and format tests. Add: a
   `same_day_months_ahead` window round-trips through `BookingWindowHandoff`; one with a negative `months_ahead` is
   dropped; and `ruleString` phrases it.

**Out of scope:** asking Chat for the new kind. `RecommendationHandoffContractInstructions` and ADR-0056 D7's kind list
stay at four kinds; teaching Chat a fifth is a separate product call. Galavant's `BookingOpeningFormat` stays its one
formatter (ADR-0056 D2) rather than the package's `summary`.

**Verification:** `scripts/check-drift.sh`, `GalavantLibrary` tests, and the app build, per `docs/verification.md`.

**Done when:** Galavant has no `LocalDate` or `BookingWindowRule` source of its own, the build and tests are green, and
closeout runs (ADR-0005 D16).

## Merge

No device gate: every stored rule decodes unchanged, and nothing a person sees changes until Chat is asked for the new
kind. The architect merges it.
