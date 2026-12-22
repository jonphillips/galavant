# Effort — Finish adopting the lifted packages: share input, ImagingKit, PageImagesKit, MapPlacesKit

**Status:** Ready · **Summary:** Galavant still runs its own copies of four packages lifted out of it. Slice 1
moves the share extension's page input onto WebExtractorKit's `SharedWebPage`, which fixes a live bug (sharing a
bare URL captures nothing), and swaps the ImagingKit copy and PageImagesKit's ranking half for the packages (D3 keeps the parser's image passes). Slice 2
swaps place search onto MapPlacesKit. The location share keeps Galavant's own readers (D2). No schema, sync or export change.

**Implements:** jon-platform [`docs/audits/2026-12-12-convergence-audit.md`](https://github.com/jonphillips/jon-platform/blob/main/docs/audits/2026-12-12-convergence-audit.md)
candidate 1, and the `EXTRACTION-NOTES.md` rows that record these lifts as moves. Branch `effort/shared-package-adoption`,
one PR per slice. No jon-platform change. Each package already covers what Galavant needs from it, and Bright
Lights already consumes each one. The exception is MapPlacesKit's share candidate, which has a different contract,
so Slice 2 leaves Galavant's location readers in place (answered on #294).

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
   A non-2xx response counts as a failed fetch, because `SharedWebPage` drops its body (answered on #293). The old
   fallback parsed whatever came back, but a 403 or 404 body is a bot challenge or an error page. Seeding a capture
   from it puts "Just a moment…" or "Page not found" where the place should be. Safari shares are unaffected, since
   they arrive as the rendered DOM and are never fetched.
   The location half (step 0) is untouched in this slice. `ExtensionPreProcessing.js` stays Galavant's: it already
   returns `html` and `url` under the keys `SharedWebPage` reads. `GalavantShare` declares the `WebExtractorKit`
   product in `project.yml` (verification.md § XcodeGen: an undeclared product drops on regenerate).
2. **`GalavantImaging` goes.** Delete the target, its product and `GalavantImagingTests` from
   `GalavantLibrary/Package.swift`. Its importers (`GalavantPlaces`' `CaptureModel`, `PlaceEnricher` and
   `RegionPhotoPicker`, and the app's `IdeaFormModel` and `RecommendationWorkspaceModel`) import `ImagingKit`
   instead, and the targets that import it depend on the package. A Galavant test that covers a case ImagingKit's own
   tests lack moves to `GalavantPlacesTests`, against `ImagingKit`; the rest are deleted with the target.
3. **The ranking half of PageImagesKit replaces Galavant's; the parser's image passes stay.** Delete
   `GalavantPlaces/{ImageRanking,ImageRecommender}.swift`, and replace `PlaceEnricher`'s private
   `imageDimensions(in:)` with `ImageDimensions.read(_:)` (the two are identical). Their callers import
   `PageImagesKit`. Tests follow D2's rule. Don't widen the package's API here.

   `GalavantCapture/{BodyImageExtractor,ImageFiltering}.swift` stay, answered on #293. They are passes inside
   `PageParser` that write into `ParseBuilder`, beside the facts the other passes vote on. The package's only
   public entry, `PageImageCandidates.urls(inHTML:pageURL:)`, is a separate image-only parse, and it has drifted
   from Galavant's: its JSON-LD pass reads every node's `image` where Galavant's reads only place nodes (after
   `cleanedJSON`), it keeps only http(s), and it needs a page URL that `PageParser` treats as optional. Calling
   it would change which image heads a capture, which D4 forbids. What the two still share, the body sweep and
   the hygiene filter, is pinned by a parity test instead. In `GalavantCaptureTests` (which gains a
   `PageImagesKit` test dependency), a body-only fixture holds lazy `data-*` `<img>`, `srcset` and `<picture>`,
   inline and `<style>` `background-image`, a `data-bg` hook, a `<noscript>` fallback, relative URLs, and
   URLs the filter drops (a logo, an `.svg`, a tracking pixel). Assert that
   `PageParser.parse(html:sourceURL:).imageURLs` equals `PageImageCandidates.urls(inHTML:pageURL:)` for the
   same page URL. A fix to either copy that the other lacks turns it red. That's the seam ledger's trigger to
   expose the two passes from the package.

   One fix has already drifted (answered on #293). In Galavant's `BodyImageExtractor.cssURLs`, the guard is
   `css.contains("url(")`, which is case-sensitive, so it throws away `URL(...)` before the case-insensitive regex
   runs. CSS function names are case-insensitive, and the package's guard is too. Galavant's copy takes the
   package's guard, `css.range(of: "url(", options: .caseInsensitive) != nil`, and the fixture gains an uppercase
   `URL(...)` background. Nothing else in the pass changes. The `<noscript>` fallback stays in the body as
   specified. SwiftSoup parses body `<noscript>` content as elements, so the general `<img>` scan finds it as well
   as the dedicated pass. That's fine: the test pins what both copies output, not which pass found an image, and
   both copies carry the same dedicated pass. Add no test seam for it.
4. **No behavior change apart from the bug.** No call site changes what it passes or what it does with the result.
   There are two exceptions, both the package's behavior: D1's non-2xx rule, and D3's case-insensitive `url(` guard.

### Tests

The bug's regression test already lives with the fix (`WebExtractorKit`'s `SharedWebPageTests`). Galavant's
existing `GalavantLibrary` and `GalavantTests` suites pass unchanged, apart from tests deleted or moved under D2 and
D3. The PR lists each deleted test with the package test that covers the same case.

### Done when

`scripts/check-drift.sh` passes, and the app-target tests (verification.md § App-target tests) pass with their
"Test run with N tests" count in the PR body. `git grep -n "fetchHTML" GalavantShare` and
`git grep -n "GalavantImaging" -- '*.swift' 'project.yml' 'GalavantLibrary/Package.swift'` print nothing, and so does
`git grep -nE "enum ImageRanking\b|struct ImageRecommender\b|func imageDimensions" GalavantLibrary/Sources`. D3's
parity test is in the count. `git grep -n "loaded as? URL" GalavantShare` matches only step 0's vCard reader, which D1
leaves alone (answered on #293). It stays in Slice 2 as well (D2, answered on #294). Closeout appends the device gate below.

### Device gate (Jon)

On the iPhone, share a bare link to a restaurant's page from Messages or Notes into Galavant → the capture sheet
shows the page's place, not an empty capture. Then share the same page from Safari → it captures as before.

## Slice 2 — Place search and the location share onto MapPlacesKit

### Decisions pinned in this plan

1. **`PlaceSearch` and `PlaceSearchCompletion` become MapPlacesKit's.** Delete
   `GalavantPlaces/PlaceSearch.swift` and `PlaceSearchCompletion.swift`; callers use `MapPlaceSearch` and the
   package's `PlaceSearchCompletion`. Galavant-only meaning (how a result becomes a Galavant place) stays in
   `GalavantPlaces` as a mapping from `MapPlace`, not as a second search.

   The architect diffed the two copies with renames normalized (answered on #294). Search, completion and
   suggestion merging are the same code. Two things differ, and the mapping covers both. `Place.kind:
   IdeaKind?` comes from `MapPlace.pointOfInterestCategory` through the same
   `IdeaKind(pointOfInterestCategoryRawValue:)` that `Place.init(mapItem:)` uses today. Galavant's
   `MapRegion` maps to `MapPlaceRegion`, which has the same four fields. `Place` stays as Galavant's value
   type, keeping `ideaCapture(id:)`, and gains `init(_: MapPlace)`. So `PlaceMatcher`, `CaptureModel` and the
   views keep the type they use today.

   `Galavant/MapPlaceResolver.swift` goes too. Its callers use the package's `MapPlaceResolver` and map the
   result with that same initializer. One difference is accepted: the resolver's fallback name "Pinned
   Location" loses its `String(localized:)`. Galavant has no string catalog, so nothing changes on screen.
   Galavant's targets are iOS-only, so the package's `#if os(iOS)` branch is the one that runs.
2. **The location share keeps Galavant's readers** (answered on #294). `CaptureExtraction`'s step 0, its
   Maps-item reader and its vCard reader all stay as they are. `MapPlaceShareCandidate` has a different
   contract, and Galavant's is the one capture depends on. Galavant passes a vCard's street, city, state,
   postal code and country through as separate fields and leaves geocoding to the capture matcher, so a named
   vCard with no address still captures by name. The package geocodes in the extension and returns nil
   without an address. Its `MapPlace` keeps one formatted address and one region name, and a nameless Maps
   item comes back named "Location". Collapsing those fields is a semantic-fidelity loss (jon-platform
   `semantic-fidelity.md`). Adapting the package would mean adding structured address fields to `MapPlace`
   for Bright Lights as well, which is a jon-platform change this effort rules out. That's two small readers
   for a cost Bright Lights doesn't need to pay. The architect records this divergence in jon-platform's
   `EXTRACTION-NOTES.md`. That's not this PR's job.
3. **Parity, not features.** The package's extra point-of-interest search is available, but no screen changes what
   it searches for in this slice. If the package lacks something Galavant's copy does, stop and ask in the PR.

### Tests

`SharedLocationCaptureTests` keeps passing unchanged (D2 leaves its readers alone). Add a test for the
`MapPlace` → `Place` mapping: a known POI category gives its `IdeaKind`, and an unknown one gives nil. Search tests
that duplicate MapPlacesKit's own are deleted, listed in the PR body as in Slice 1. A test of Galavant's mapping
or of `PlaceSearchModel` behavior that the package's tests don't cover moves onto the package types.

### Done when

As Slice 1, and `git grep -nwE "class PlaceSearchModel|struct PlaceSearchClient|struct PlaceSearchViewport|struct PlaceSuggestion|enum PlaceSearchResult" GalavantLibrary` (`-w`, not `\b`, which this git's `-E` ignores, so the grep passes even while the types still exist)
and `git ls-files Galavant/MapPlaceResolver.swift` print nothing. `git grep -n "loaded as? URL" GalavantShare`
still matches step 0's vCard reader (D2). Closeout appends the device gate below.

### Device gate (Jon)

Share a place from Apple Maps into Galavant → it captures with its name and pin as before. In a trip, search for a
place by name → the results match what Apple Maps finds.
