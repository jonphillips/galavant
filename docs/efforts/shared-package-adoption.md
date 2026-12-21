# Effort — Finish adopting the lifted packages: share input, ImagingKit, PageImagesKit, MapPlacesKit

**Status:** Ready · **Summary:** Galavant still runs its own copies of four packages lifted out of it. Slice 1
moves the share extension's page input onto WebExtractorKit's `SharedWebPage`, which fixes a live bug (sharing a
bare URL captures nothing), and swaps the identical ImagingKit and PageImagesKit copies for the packages. Slice 2
swaps place search and the location share onto MapPlacesKit. No schema, sync or export change.

**Implements:** jon-platform [`docs/audits/2026-12-12-convergence-audit.md`](https://github.com/jonphillips/jon-platform/blob/main/docs/audits/2026-12-12-convergence-audit.md)
candidate 1, and the `EXTRACTION-NOTES.md` rows that record these lifts as moves. Branch `effort/shared-package-adoption`,
one PR per slice. No jon-platform change: every package already has what Galavant needs, and Bright Lights is
already its consumer.

## Why

- **A live bug the package already fixed.** `GalavantShare/CaptureExtraction.swift`'s bare-URL fallback reads
  `loaded as? URL`. The async `loadItem` hands a URL back as `Data`, so a link shared from Messages, Notes or Mail
  finds nothing. `SharedWebPage.from(_:)` reads both (`URL(dataRepresentation:)`), and Bright Lights' share
  extension uses it.
- **Copies drift.** The audit found `GalavantImaging/ImageProcessing.swift` identical to ImagingKit's apart from
  comments, and `BodyImageExtractor`, `ImageFiltering`, `ImageRanking` and `ImageRecommender` identical to
  PageImagesKit's apart from access modifiers. `PlaceSearch.swift` and `PlaceSearchCompletion.swift` have been frozen
  since 2026-09-28 while `MapPlaceSearch` gained point-of-interest search and share candidates. The next fix to any of
  them would land in one place only.

## Slice 1 — Share page input, ImagingKit and PageImagesKit

### Decisions pinned in this plan

1. **The page half of `CaptureExtraction.input(from:)` calls `SharedWebPage.from(providers)`.** Steps 1 and 2 (the
   JS preprocessing results, then the bare-URL fetch) and `fetchHTML` are deleted. A page becomes
   `Input(html: page.html ?? "", url: page.url)`, so a failed fetch behaves as today: the URL arrives with no HTML.
   The location half (step 0) is untouched in this slice. `ExtensionPreProcessing.js` stays Galavant's: it already
   returns `html` and `url` under the keys `SharedWebPage` reads. `GalavantShare` declares the `WebExtractorKit`
   product in `project.yml` (verification.md § XcodeGen: an undeclared product drops on regenerate).
2. **`GalavantImaging` goes.** Delete the target, its product and `GalavantImagingTests` from
   `GalavantLibrary/Package.swift`. Its importers (`GalavantPlaces`' `CaptureModel`, `PlaceEnricher` and
   `RegionPhotoPicker`, and the app's `IdeaFormModel` and `RecommendationWorkspaceModel`) import `ImagingKit`
   instead, and the targets that import it depend on the package. A Galavant test that covers a case ImagingKit's own
   tests lack moves to `GalavantPlacesTests`, against `ImagingKit`; the rest are deleted with the target.
3. **The four PageImagesKit copies go.** Delete `GalavantCapture/{BodyImageExtractor,ImageFiltering}.swift` and
   `GalavantPlaces/{ImageRanking,ImageRecommender}.swift`; their callers import `PageImagesKit`. Where Galavant
   widened an access modifier or calls something the package keeps internal, stop and ask in the PR
   (`question-for-architect`). Don't widen the package's API here. Tests follow D2's rule.
4. **No behavior change apart from the bug.** No call site changes what it passes or what it does with the result.

### Tests

The bug's regression test already lives with the fix (`WebExtractorKit`'s `SharedWebPageTests`). Galavant's
existing `GalavantLibrary` and `GalavantTests` suites pass unchanged, apart from tests deleted or moved under D2 and
D3. The PR lists each deleted test with the package test that covers the same case.

### Done when

`scripts/check-drift.sh` passes, and the app-target tests (verification.md § App-target tests) pass with their
"Test run with N tests" count in the PR body. `git grep -n "loaded as? URL" GalavantShare` and
`git grep -n "GalavantImaging" -- '*.swift' 'project.yml' 'GalavantLibrary/Package.swift'` print nothing. Closeout
appends the device gate below.

### Device gate (Jon)

On the iPhone, share a bare link to a restaurant's page from Messages or Notes into Galavant → the capture sheet
shows the page's place, not an empty capture. Then share the same page from Safari → it captures as before.

## Slice 2 — Place search and the location share onto MapPlacesKit

### Decisions pinned in this plan

1. **`PlaceSearch` and `PlaceSearchCompletion` become MapPlacesKit's.** Delete
   `GalavantPlaces/PlaceSearch.swift` and `PlaceSearchCompletion.swift`; callers use `MapPlaceSearch` and the
   package's `PlaceSearchCompletion`. Galavant-only meaning (how a result becomes a Galavant place) stays in
   `GalavantPlaces` as a mapping from `MapPlace`, not as a second search.
2. **The location share reads `MapPlaceShareCandidate.from(providers)`.** `CaptureExtraction`'s step 0 maps the
   returned `MapPlace` into `SharedLocation`, and its own Maps-item and vCard readers are deleted. `SharedLocation`
   stays: it's what the capture pipeline is seeded with (ADR-0020).
3. **Parity, not features.** The package's extra point-of-interest search is available, but no screen changes what
   it searches for in this slice. If the package lacks something Galavant's copy does, stop and ask in the PR.

### Tests

`SharedLocationCaptureTests` keeps passing, with a test for the `MapPlace` → `SharedLocation` mapping. Search tests
that duplicate MapPlacesKit's own are deleted, listed in the PR body as in Slice 1.

### Done when

As Slice 1, and `git grep -n "struct PlaceSearch\b\|enum PlaceSearch\b" GalavantLibrary` prints nothing. Closeout
appends the device gate below.

### Device gate (Jon)

Share a place from Apple Maps into Galavant → it captures with its name and pin as before. In a trip, search for a
place by name → the results match what Apple Maps finds.
