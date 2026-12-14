# Effort — Find and Refresh hours fill the weekly grid

**Status:** Ready · **Summary:** The Idea form's **Find hours** / **Refresh hours** fills the **Weekly hours** grid from
the same page it reads the hours text from, and **Refresh** really re-fetches. No schema, migration, sync-contract, or
handoff-contract change.

**Implements:** ADR-0029 §3 (structured hours come from the same supplement ladder, deterministic first, fill-blanks-only,
never over a `.manual` edit) on the ADR-0016 ladder, which today carries only the string. Found on Jon's iPad on
2026-12-13: an idea showed "Verified · Dec 13, 2026" hours text (`Wednesday,Thursday,Friday,Saturday,Sunday
11:30-15:00` …) while every weekday in Weekly hours read Unknown.

## What's wrong today (read these first)

- `FieldSupplement.supplementHours(ideaID:force:)` (`GalavantPlaces/FieldSupplement.swift`) writes only
  `openingHours` through `Idea.setOpeningHours`. It never derives `structuredHours`. `applyBrowsedHours` (rung 3) is the
  same.
- Only `PlaceEnricher` derives the grid (`structuredHoursIfAbsent`: `WeeklyHoursParser.parse(page.openingHours)`, then
  `hoursExtractor.structured(page)`), and only once, at enrichment.
- `IdeaFormModel.supplementHours()` never passes `force`, so with hours present **Refresh hours** returns
  `.alreadyPresent` and shows "Already up to date." without fetching anything.

## The work

1. **`FieldSupplement`, rungs 2 and 3:** from the `ParsedPage` that yielded the hours text, also resolve `WeeklyHours`
   the way `PlaceEnricher` does (the deterministic parser first, then `hoursExtractor.structured`). Share one helper with
   `PlaceEnricher` rather than copying it. Write the text and the grid in one `database.write`. Rung 1 (MapKit) yields
   nothing today; leave it alone.
2. **When the grid is written:** when the idea has no `structuredHours`, or when this is an explicit Refresh (below).
   A page that yields no grid never clears an existing one. Absent never clears (the house rule).
3. **Refresh re-fetches:** `IdeaFormModel.supplementHours()` passes `force: true` when the idea already has hours. A
   forced run replaces the text, and the grid when the page yields one, and stamps the rung's provenance.
4. **A hand edit is asked about, not overwritten:** when `hoursProvenance == .manual`, tapping **Refresh hours** first
   shows a confirmation ("Replace your edited hours with the ones from the place's site?" · **Replace** / Cancel),
   presented from an optional on the form model (as `hoursBrowserURL` is), not a Boolean. Find hours (no hours yet)
   never asks. `reloadHours()` already reloads `weeklyHours`, so the grid updates without closing the form.

**Tests (pure or in-memory DB, `GalavantPlacesTests`):** the schema.org string from the screenshot fills Wednesday–Sunday
lunch 11:30–15:00 and Monday–Sunday 15:00–17:00 and 17:00–21:00; a page with text but no parseable grid leaves an
existing grid untouched; a non-forced run on an idea with hours is still `.alreadyPresent`; a forced run replaces both;
a `.manual` idea isn't touched by a non-forced run. One `IdeaFormModel` test: Refresh on a `.manual` idea presents the
confirmation and writes nothing until **Replace**.

**Out of scope:** reformatting the raw hours text in the Hours section (the comma-joined day names), the Idea detail
screen's Weekly hours section, and re-enrichment of existing ideas in bulk.

**Verification:** `scripts/check-drift.sh` and the headless `GalavantTests` run, per `docs/verification.md`.

**Done when:** the tests above pass, check-drift is green, and closeout runs (ADR-0005 D16), appending the device gate
below.

## Device gate (Jon)

- **hours-refresh-fills-weekly-grid (feel):** TestFlight, iPad. Open the idea from the 2026-12-13 screenshot → Edit →
  **Refresh hours** → Weekly hours fills Wednesday–Sunday with lunch and Monday–Sunday with the afternoon and dinner
  sittings, without closing the form. Hand-edit one weekday, Save, Edit again → **Refresh hours** asks first; Cancel
  keeps your edit.

## Merge

This owes a gate, so Jon merges it (ADR-0005 D9).
