import CoreGraphics
import Dependencies
import DependenciesTestSupport
import Foundation
import GalavantCapture
@testable import GalavantSchema
import ImageIO
import PageImagesKit
import SQLiteData
import Testing
import UniformTypeIdentifiers

@testable import GalavantPlaces

@MainActor
@Suite struct PlaceEnricherTests {
  @Test("Image ranking lets a larger late candidate beat a smaller early candidate")
  nonisolated func imageRankingFavorsLargerCandidates() {
    let ranked = ImageRanking.ordered([
      ImageRankingCandidate(index: 0, visionScore: 0.80, width: 600, height: 600),
      ImageRankingCandidate(index: 1, visionScore: 0.79, width: 1600, height: 1200),
    ])

    #expect(ranked.map(\.index) == [1, 0])
  }

  @Test("Image ranking excludes icon-sized candidates")
  nonisolated func imageRankingExcludesSmallCandidates() {
    let ranked = ImageRanking.ordered([
      ImageRankingCandidate(index: 0, visionScore: 1, width: 399, height: 399),
      ImageRankingCandidate(index: 1, visionScore: 0, width: 400, height: 300),
    ])

    #expect(ranked.map(\.index) == [1])
  }

  @Test("Image ranking uses parser order for ties")
  nonisolated func imageRankingUsesParserOrderForTies() {
    let ranked = ImageRanking.ordered([
      ImageRankingCandidate(index: 2, visionScore: 0.5, width: 800, height: 600),
      ImageRankingCandidate(index: 0, visionScore: 0.5, width: 800, height: 600),
      ImageRankingCandidate(index: 1, visionScore: 0.5, width: 800, height: 600),
    ])

    #expect(ranked.map(\.index) == [0, 1, 2])
  }

  nonisolated private static let websiteHTML = """
    <html><head>
    <meta property="og:title" content="Koan">
    <meta property="og:description" content="A Korean-Nordic tasting menu in Copenhagen.">
    <meta property="og:image" content="https://koancph.dk/exterior.jpg">
    <meta property="og:image" content="https://koancph.dk/dining-room.jpg">
    <script type="application/ld+json">{
      "@context": "https://schema.org", "@type": "Restaurant", "name": "Koan",
      "address": { "@type": "PostalAddress", "addressLocality": "Copenhagen" }
    }</script>
    </head><body></body></html>
    """

  nonisolated private static let relativeImageHTML = """
    <html><head>
    <meta property="og:image" content="images/og.jpg">
    </head><body><img src="/photos/body.jpg"></body></html>
    """

  nonisolated private static let titleWithoutImagesHTML = """
    <html><head><title>Venue</title></head><body><p>A useful page.</p></body></html>
    """

  /// A restaurant site with structured opening hours — the deterministic parser finds them.
  nonisolated private static let siteWithHoursHTML = """
    <html><head>
    <script type="application/ld+json">{
      "@context": "https://schema.org", "@type": "Restaurant", "name": "Spot",
      "openingHours": "Tu-Sa 17:00-23:00"
    }</script>
    </head><body></body></html>
    """

  /// A Squarespace-shaped site (brewerybhavana.com miss): styled hours widget, no schema.org markup.
  nonisolated private static let unstructuredSiteHTML = """
    <html><head>
    <script type="application/ld+json">{
      "@context": "https://schema.org", "@type": "Organization", "name": "Brewery Bhavana"
    }</script>
    </head><body>
    <div class="module--hours"><p class="hours-entry">Wed–Sun</p><p class="hours-entry">5pm–10pm</p></div>
    </body></html>
    """

  @Test("A changed link discards an in-flight page and the next pass reads the new link")
  func changedLinkDuringEnrichment() async throws {
    let id = UUID()
    let fetched = LockIsolated<[String]>([])
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.date = .constant(Date(timeIntervalSince1970: 1000))
      $0.imageFetcher = .testValue
      $0.imageRecommender = .testValue
    } operation: {
      @Dependency(\.defaultDatabase) var database
      try await database.write { db in
        let party = try TravelParty.ensureDefault(in: db)
        try Idea.insert {
          Idea.Draft(id: id, name: "Venue", url: "https://old.example", travelPartyID: party.id)
        }.execute(db)
      }
      try await withDependencies {
        $0.pageFetcher = PageFetcher { url in
          fetched.withValue { $0.append(url.absoluteString) }
          if url.host() == "old.example" {
            try? await database.write { db in
              try Idea.find(id).update { $0.url = "https://new.example" }.execute(db)
            }
          }
          return fetchedDocument(Self.websiteHTML, at: url)
        }
      } operation: {
        await PlaceEnricher().enrichIfNeeded(ideaID: id)
        let old = try await database.read { db in try #require(try Idea.find(id).fetchOne(db)) }
        #expect(old.url == "https://new.example")
        #expect(old.description.isEmpty)
        #expect(old.enrichedAt == nil)
        await PlaceEnricher().enrichIfNeeded(ideaID: id)
        let new = try await database.read { db in try #require(try Idea.find(id).fetchOne(db)) }
        #expect(new.enrichedAt != nil)
        #expect(!new.description.isEmpty)
        try await database.write { db in
          var draft = Idea.Draft(new)
          draft.url = "https://third.example"
          try Idea.save(draft, tagNames: [], opened: Idea.Draft(new), in: db)
        }
        let saved = try await database.read { db in try #require(try Idea.find(id).fetchOne(db)) }
        #expect(saved.enrichedAt == nil)
        await PlaceEnricher().enrichIfNeeded(ideaID: id)
        let refreshed = try await database.read { db in try #require(try Idea.find(id).fetchOne(db)) }
        #expect(refreshed.enrichedAt != nil)
        #expect(fetched.value.contains("https://third.example"))
      }
      #expect(fetched.value.contains("https://new.example"))
    }
  }

  @Test("Saving a different link clears the enrichment stamp")
  func savingNewLinkClearsEnrichmentStamp() async throws {
    try await withDependencies {
      try $0.bootstrapDatabase()
    } operation: {
      @Dependency(\.defaultDatabase) var database
      try await database.write { db in
        let party = try TravelParty.ensureDefault(in: db)
        let idea = Idea(id: UUID(), name: "Venue", url: "https://old.example",
          enrichedAt: Date(timeIntervalSince1970: 10), travelPartyID: party.id)
        try Idea.insert { Idea.Draft(idea) }.execute(db)
        var draft = Idea.Draft(idea)
        draft.url = "https://new.example"
        try Idea.save(draft, tagNames: [], opened: Idea.Draft(idea), in: db)
        let saved = try #require(try Idea.find(idea.id).fetchOne(db))
        #expect(saved.url == "https://new.example")
        #expect(saved.enrichedAt == nil)
      }
    }
  }

  @Test("Enrich takes the second hop: backfills blanks, stores ranked images, stamps enrichedAt")
  func enrichBackfillsAndStores() async throws {
    let stamp = Date(timeIntervalSince1970: 1_700_000_000)
    let ideaID = UUID()
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.uuid = .incrementing
      $0.date = .constant(stamp)
      $0.pageFetcher = PageFetcher { url in fetchedDocument(Self.websiteHTML, at: url) }
      $0.imageFetcher = ImageFetcher { url in Self.png(for: url) }
      // The dining room scores above the logo (which Vision would flag as utility).
      $0.imageRecommender = ImageRecommender { data in
        data == Self.png(for: URL(string: "https://koancph.dk/dining-room.jpg")!) ? 0.9 : 0.2
      }
    } operation: {
      @Dependency(\.defaultDatabase) var database
      try await database.write { db in
        let party = try TravelParty.ensureDefault(in: db)
        try Idea.insert {
          Idea.Draft(
            id: ideaID, name: "Koan", url: "https://koancph.dk", travelPartyID: party.id
          )
        }
        .execute(db)
      }

      await PlaceEnricher().enrichIfNeeded(ideaID: ideaID)

      let (idea, images) = try await database.read { db in
        try (
          Idea.find(ideaID).fetchOne(db),
          ImageAsset.images(forIdea: ideaID, in: db)
        )
      }
      // Backfilled blanks from the re-parsed website (descriptor → description, ADR-0026).
      #expect(idea?.description == "A Korean-Nordic tasting menu in Copenhagen.")
      #expect(idea?.regionName == "Copenhagen")
      #expect(idea?.kind == .food)  // schema.org Restaurant
      #expect(idea?.enrichedAt == stamp)  // stamped, so it won't run again
      // Both images stored; the higher-scored dining room is the header (over the logo).
      #expect(images.count == 2)
      #expect(images.first?.sourceURL == "https://koancph.dk/dining-room.jpg")
      #expect(images.first?.isHeader == true)
    }
  }

  @Test("Enrich runs once — a second call is a no-op (enrichedAt guard)")
  func enrichRunsOnce() async throws {
    let fetchCount = LockIsolated(0)
    let ideaID = UUID()
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.uuid = .incrementing
      $0.date = .constant(Date(timeIntervalSince1970: 1_700_000_000))
      $0.pageFetcher = PageFetcher { url in
        fetchCount.withValue { $0 += 1 }
        return fetchedDocument(Self.websiteHTML, at: url)
      }
      $0.imageFetcher = .testValue
      $0.imageRecommender = .testValue
    } operation: {
      @Dependency(\.defaultDatabase) var database
      try await database.write { db in
        let party = try TravelParty.ensureDefault(in: db)
        try Idea.insert {
          Idea.Draft(id: ideaID, name: "Koan", url: "https://koancph.dk", travelPartyID: party.id)
        }
        .execute(db)
      }
      let enricher = PlaceEnricher()
      await enricher.enrichIfNeeded(ideaID: ideaID)
      await enricher.enrichIfNeeded(ideaID: ideaID)
      #expect(fetchCount.value == 1)  // second call short-circuits on enrichedAt
    }
  }

  @Test("Refetch images ignores enrichedAt, is idempotent, and preserves a manual header")
  func refetchImages() async throws {
    let ideaID = UUID()
    let fetchCount = LockIsolated(0)
    let refreshed = LockIsolated(false)
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.uuid = .incrementing
      $0.pageFetcher = PageFetcher { url in
        fetchCount.withValue { $0 += 1 }
        return fetchedDocument(Self.websiteHTML, at: url)
      }
      $0.imageFetcher = ImageFetcher { url in
        Self.png(for: refreshed.value ? url.appending(queryItems: [URLQueryItem(name: "revision", value: "2")]) : url)
      }
      $0.imageRecommender = .testValue
    } operation: {
      @Dependency(\.defaultDatabase) var database
      try await database.write { db in
        let party = try TravelParty.ensureDefault(in: db)
        try Idea.insert {
          Idea.Draft(
            id: ideaID,
            name: "Already enriched",
            url: "https://koancph.dk",
            enrichedAt: Date(timeIntervalSince1970: 1_700_000_000),
            travelPartyID: party.id)
        }
        .execute(db)
      }

      let enricher = PlaceEnricher()
      #expect(await enricher.refetchImages(ideaID: ideaID) == .refreshed(storedCount: 2))
      let firstImages = try await database.read { db in
        try ImageAsset.images(forIdea: ideaID, in: db)
      }
      #expect(firstImages.count == 2)

      // Old builds could store the same URL under a random ID.
      let original = try #require(firstImages.first)
      try await database.write { db in
        try ImageAsset.insert {
          ImageAsset(id: UUID(uuidString: "FFFFFFFF-FFFF-4FFF-BFFF-FFFFFFFFFFFF")!,
            ideaID: ideaID, display: original.display, thumbnail: original.thumbnail,
            sourceURL: original.sourceURL, sortRank: original.sortRank)
        }.execute(db)
        _ = try EnrichmentCleanup.run(in: db)
      }
      let manualHeaderID = try #require(firstImages.last?.id)
      try await database.write { db in
        try ImageAsset.setHeader(manualHeaderID, ideaID: ideaID, in: db)
      }

      refreshed.withValue { $0 = true }
      #expect(await enricher.refetchImages(ideaID: ideaID) == .refreshed(storedCount: 2))
      #expect(await enricher.refetchImages(ideaID: ideaID) == .refreshed(storedCount: 2))
      let (images, idea) = try await database.read { db in
        try (ImageAsset.images(forIdea: ideaID, in: db), Idea.find(ideaID).fetchOne(db))
      }
      #expect(fetchCount.value == 3)
      #expect(Set(images.map(\.id)) == Set(firstImages.map(\.id)))
      for image in images {
        let original = try #require(firstImages.first { $0.id == image.id })
        #expect(image.display != original.display)
        #expect(image.thumbnail != original.thumbnail)
      }
      #expect(images.count == 2)
      #expect(images.first(where: \.isHeader)?.id == manualHeaderID)
      #expect(idea?.enrichedAt == Date(timeIntervalSince1970: 1_700_000_000))
    }
  }

  @Test("Raw redirects resolve relative image URLs against the effective page URL")
  func rawRedirectUsesEffectiveImageBase() async throws {
    let ideaID = UUID()
    let requestedURL = URL(string: "https://redirector.example/start")!
    let effectiveURL = URL(string: "https://venue.example/somepath/")!
    let fetchedImageURLs = LockIsolated<[URL]>([])

    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.uuid = .incrementing
      $0.pageFetcher = PageFetcher { _ in
        fetchedDocument(Self.relativeImageHTML, at: effectiveURL)
      }
      $0.imageFetcher = ImageFetcher { url in
        fetchedImageURLs.withValue { $0.append(url) }
        return Self.png(for: url)
      }
      $0.imageRecommender = .testValue
    } operation: {
      @Dependency(\.defaultDatabase) var database
      try await database.write { db in
        let party = try TravelParty.ensureDefault(in: db)
        try Idea.insert {
          Idea.Draft(
            id: ideaID, name: "Redirected venue", url: requestedURL.absoluteString,
            travelPartyID: party.id
          )
        }
        .execute(db)
      }

      let outcome = await PlaceEnricher().refetchImages(ideaID: ideaID)
      #expect(outcome == .refreshed(storedCount: 2))
      #expect(
        Set(fetchedImageURLs.value) == Set([
          URL(string: "https://venue.example/somepath/images/og.jpg")!,
          URL(string: "https://venue.example/photos/body.jpg")!,
        ])
      )

      let (idea, images) = try await database.read { db in
        try (Idea.find(ideaID).fetchOne(db), ImageAsset.images(forIdea: ideaID, in: db))
      }
      #expect(idea?.url == requestedURL.absoluteString)
      #expect(
        Set(images.map(\.sourceURL)) == Set(fetchedImageURLs.value.map(\.absoluteString))
      )
    }
  }

  @Test("Rendered redirects resolve relative images against the rendered effective URL")
  func renderedRedirectUsesEffectiveImageBase() async throws {
    let ideaID = UUID()
    let requestedURL = URL(string: "https://redirector.example/start")!
    let renderedURL = URL(string: "https://venue.example/final/path/")!
    let fetchedImageURLs = LockIsolated<[URL]>([])

    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.uuid = .incrementing
      $0.pageFetcher = PageFetcher { url in fetchedDocument(Self.shellHTML, at: url) }
      $0.renderedPageFetcher = RenderedPageFetcher { _ in
        fetchedDocument("<html><body><img src=\"hero.jpg\"></body></html>", at: renderedURL)
      }
      $0.imageFetcher = ImageFetcher { url in
        fetchedImageURLs.withValue { $0.append(url) }
        return Self.png(for: url)
      }
      $0.imageRecommender = .testValue
    } operation: {
      @Dependency(\.defaultDatabase) var database
      try await database.write { db in
        let party = try TravelParty.ensureDefault(in: db)
        try Idea.insert {
          Idea.Draft(
            id: ideaID, name: "Rendered redirect", url: requestedURL.absoluteString,
            travelPartyID: party.id
          )
        }
        .execute(db)
      }

      let outcome = await PlaceEnricher().refetchImages(ideaID: ideaID)
      #expect(outcome == .refreshed(storedCount: 1))
      #expect(fetchedImageURLs.value == [URL(string: "https://venue.example/final/path/hero.jpg")!])
    }
  }

  @Test("An image-specific static miss renders even when the page has a title")
  func imageMissRendersTitleOnlyStaticPage() async throws {
    let ideaID = UUID()
    let renderedFetchCount = LockIsolated(0)

    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.uuid = .incrementing
      $0.pageFetcher = PageFetcher { url in
        fetchedDocument(Self.titleWithoutImagesHTML, at: url)
      }
      $0.renderedPageFetcher = RenderedPageFetcher { url in
        renderedFetchCount.withValue { $0 += 1 }
        return fetchedDocument(Self.relativeImageHTML, at: url)
      }
      $0.imageFetcher = ImageFetcher { url in Self.png(for: url) }
      $0.imageRecommender = .testValue
    } operation: {
      @Dependency(\.defaultDatabase) var database
      try await database.write { db in
        let party = try TravelParty.ensureDefault(in: db)
        try Idea.insert {
          Idea.Draft(id: ideaID, name: "Title only", url: "https://venue.example", travelPartyID: party.id)
        }
        .execute(db)
      }

      let outcome = await PlaceEnricher().refetchImages(ideaID: ideaID)
      #expect(outcome == .refreshed(storedCount: 2))
      #expect(renderedFetchCount.value == 1)
    }
  }

  @Test("An image hit keeps the cheap static path and skips rendering")
  func imageHitSkipsRenderedFetch() async throws {
    let ideaID = UUID()
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.uuid = .incrementing
      $0.pageFetcher = PageFetcher { url in fetchedDocument(Self.relativeImageHTML, at: url) }
      $0.renderedPageFetcher = RenderedPageFetcher { _ in
        Issue.record("the rendered fetch must not run when static images exist")
        return nil
      }
      $0.imageFetcher = ImageFetcher { url in Self.png(for: url) }
      $0.imageRecommender = .testValue
    } operation: {
      @Dependency(\.defaultDatabase) var database
      try await database.write { db in
        let party = try TravelParty.ensureDefault(in: db)
        try Idea.insert {
          Idea.Draft(id: ideaID, name: "Static images", url: "https://venue.example", travelPartyID: party.id)
        }
        .execute(db)
      }

      #expect(
        await PlaceEnricher().refetchImages(ideaID: ideaID) == .refreshed(storedCount: 2)
      )
    }
  }

  @Test("Image refresh distinguishes unavailable pages, missing candidates, and unusable images")
  func imageRefreshReportsDiagnosableMisses() async throws {
    let unavailableID = UUID()
    let noCandidatesID = UUID()
    let noneUsableID = UUID()

    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.pageFetcher = .testValue
      $0.renderedPageFetcher = .testValue
      $0.imageFetcher = .testValue
    } operation: {
      @Dependency(\.defaultDatabase) var database
      try await database.write { db in
        let party = try TravelParty.ensureDefault(in: db)
        for (id, name) in [
          (unavailableID, "Unavailable"),
          (noCandidatesID, "No candidates"),
          (noneUsableID, "None usable"),
        ] {
          try Idea.insert {
            Idea.Draft(id: id, name: name, url: "https://venue.example", travelPartyID: party.id)
          }
          .execute(db)
        }
      }

      let enricher = PlaceEnricher()
      #expect(await enricher.refetchImages(ideaID: unavailableID) == .pageUnavailable)
    }

    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.pageFetcher = PageFetcher { url in fetchedDocument(Self.titleWithoutImagesHTML, at: url) }
      $0.renderedPageFetcher = .testValue
      $0.imageFetcher = .testValue
    } operation: {
      @Dependency(\.defaultDatabase) var database
      try await database.write { db in
        let party = try TravelParty.ensureDefault(in: db)
        try Idea.insert {
          Idea.Draft(
            id: noCandidatesID, name: "No candidates", url: "https://venue.example", travelPartyID: party.id
          )
        }
        .execute(db)
      }
      #expect(await PlaceEnricher().refetchImages(ideaID: noCandidatesID) == .noCandidates)
    }

    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.pageFetcher = PageFetcher { url in fetchedDocument(Self.relativeImageHTML, at: url) }
      $0.imageFetcher = .testValue
    } operation: {
      @Dependency(\.defaultDatabase) var database
      try await database.write { db in
        let party = try TravelParty.ensureDefault(in: db)
        try Idea.insert {
          Idea.Draft(
            id: noneUsableID, name: "None usable", url: "https://venue.example", travelPartyID: party.id
          )
        }
        .execute(db)
      }
      #expect(await PlaceEnricher().refetchImages(ideaID: noneUsableID) == .noneUsable)
    }
  }

  @Test("Enrich is a no-op for an idea with no website URL")
  func enrichSkipsWhenNoURL() async throws {
    let ideaID = UUID()
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.uuid = .incrementing
      $0.pageFetcher = PageFetcher { _ in Issue.record("should not fetch"); return nil }
      $0.imageFetcher = .testValue
      $0.imageRecommender = .testValue
    } operation: {
      @Dependency(\.defaultDatabase) var database
      try await database.write { db in
        let party = try TravelParty.ensureDefault(in: db)
        try Idea.insert {
          Idea.Draft(id: ideaID, name: "No website", travelPartyID: party.id)
        }
        .execute(db)
      }
      await PlaceEnricher().enrichIfNeeded(ideaID: ideaID)
      let idea = try await database.read { db in try Idea.find(ideaID).fetchOne(db) }
      #expect(idea?.enrichedAt == nil)  // never stamped
    }
  }

  @Test("A failed page fetch leaves the idea unstamped for a later retry")
  func enrichLeavesRetryableOnFetchFailure() async throws {
    let ideaID = UUID()
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.uuid = .incrementing
      $0.pageFetcher = .testValue  // returns nil
      $0.imageFetcher = .testValue
      $0.imageRecommender = .testValue
    } operation: {
      @Dependency(\.defaultDatabase) var database
      try await database.write { db in
        let party = try TravelParty.ensureDefault(in: db)
        try Idea.insert {
          Idea.Draft(id: ideaID, name: "Koan", url: "https://koancph.dk", travelPartyID: party.id)
        }
        .execute(db)
      }
      await PlaceEnricher().enrichIfNeeded(ideaID: ideaID)
      let idea = try await database.read { db in try Idea.find(ideaID).fetchOne(db) }
      #expect(idea?.enrichedAt == nil)  // unstamped → retryable
    }
  }

  @Test("Enrich backfills hours from the place's own site via the deterministic parser")
  func enrichBackfillsStructuredHours() async throws {
    let stamp = Date(timeIntervalSince1970: 1_700_000_000)
    let ideaID = UUID()
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.uuid = .incrementing
      $0.date = .constant(stamp)
      $0.pageFetcher = PageFetcher { url in fetchedDocument(Self.siteWithHoursHTML, at: url) }
      $0.imageFetcher = .testValue
      $0.imageRecommender = .testValue
    } operation: {
      @Dependency(\.defaultDatabase) var database
      try await database.write { db in
        let party = try TravelParty.ensureDefault(in: db)
        try Idea.insert {
          Idea.Draft(id: ideaID, name: "Spot", url: "https://spot.example", travelPartyID: party.id)
        }
        .execute(db)
      }

      await PlaceEnricher().enrichIfNeeded(ideaID: ideaID)

      let idea = try #require(try await database.read { db in try Idea.find(ideaID).fetchOne(db) })
      #expect(idea.openingHours == "Tu-Sa 17:00-23:00")
      #expect(idea.hoursProvenance == .official)
      #expect(idea.hoursVerifiedAt == stamp)
      // ADR-0029: the same deterministic pass also structures the weekday hours.
      let structured = try #require(idea.weeklyHours)
      #expect(structured[.tuesday] == .open([ServicePeriod(interval: OpenInterval(open: 1020, close: 1380))]))
      #expect(structured[.saturday].serves(.dinner) == true)
      #expect(structured[.monday] == .unknown)
    }
  }

  @Test("Enrich structures hours via the LLM fallback when markup carries none")
  func enrichStructuresHoursViaLLMFallback() async throws {
    let stamp = Date(timeIntervalSince1970: 1_700_000_000)
    let ideaID = UUID()
    let modelHours: WeeklyHours = {
      var hours = WeeklyHours.unknown
      hours[.friday] = .open([ServicePeriod(meal: .dinner)])
      return hours
    }()
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.uuid = .incrementing
      $0.date = .constant(stamp)
      $0.pageFetcher = PageFetcher { url in fetchedDocument(Self.unstructuredSiteHTML, at: url) }
      $0.imageFetcher = .testValue
      $0.imageRecommender = .testValue
      // No structured markup → the string rung fills the free-form field, the
      // structured rung emits WeeklyHours with a prose-stated meal.
      $0.hoursExtractor = HoursExtractor(
        extract: { _ in "Fri dinner only" },
        structured: { _ in modelHours }
      )
    } operation: {
      @Dependency(\.defaultDatabase) var database
      try await database.write { db in
        let party = try TravelParty.ensureDefault(in: db)
        try Idea.insert {
          Idea.Draft(id: ideaID, name: "Bhavana", url: "https://brewerybhavana.com", travelPartyID: party.id)
        }
        .execute(db)
      }

      await PlaceEnricher().enrichIfNeeded(ideaID: ideaID)

      let idea = try #require(try await database.read { db in try Idea.find(ideaID).fetchOne(db) })
      let structured = try #require(idea.weeklyHours)
      #expect(structured[.friday] == .open([ServicePeriod(meal: .dinner)]))
      #expect(idea.hoursProvenance == .official)
    }
  }

  @Test("Enrich never clobbers a manual structured-hours override")
  func enrichPreservesManualStructuredHours() async throws {
    let ideaID = UUID()
    let manual: WeeklyHours = {
      var hours = WeeklyHours.unknown
      hours[.monday] = .closed
      return hours
    }()
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.uuid = .incrementing
      $0.date = .constant(Date(timeIntervalSince1970: 1_700_000_000))
      $0.pageFetcher = PageFetcher { url in fetchedDocument(Self.siteWithHoursHTML, at: url) }
      $0.imageFetcher = .testValue
      $0.imageRecommender = .testValue
    } operation: {
      @Dependency(\.defaultDatabase) var database
      try await database.write { db in
        let party = try TravelParty.ensureDefault(in: db)
        try Idea.insert {
          Idea.Draft(
            id: ideaID, name: "Spot", url: "https://spot.example",
            hoursProvenance: .manual, structuredHours: manual.encoded(), travelPartyID: party.id
          )
        }
        .execute(db)
      }

      await PlaceEnricher().enrichIfNeeded(ideaID: ideaID)

      let idea = try #require(try await database.read { db in try Idea.find(ideaID).fetchOne(db) })
      // The manual override survives — enrichment left the structured hours untouched.
      #expect(idea.weeklyHours == manual)
      #expect(idea.hoursProvenance == .manual)
    }
  }

  @Test("Enrich backfills hours via LLM fallback for an unstructured-markup site")
  func enrichBackfillsHoursViaLLMFallback() async throws {
    let stamp = Date(timeIntervalSince1970: 1_700_000_000)
    let ideaID = UUID()
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.uuid = .incrementing
      $0.date = .constant(stamp)
      $0.pageFetcher = PageFetcher { url in fetchedDocument(Self.unstructuredSiteHTML, at: url) }
      $0.imageFetcher = .testValue
      $0.imageRecommender = .testValue
      $0.hoursExtractor = HoursExtractor { _ in "Wed–Sun 5:00 PM–10:00 PM" }
    } operation: {
      @Dependency(\.defaultDatabase) var database
      try await database.write { db in
        let party = try TravelParty.ensureDefault(in: db)
        try Idea.insert {
          Idea.Draft(id: ideaID, name: "Brewery Bhavana", url: "https://brewerybhavana.com", travelPartyID: party.id)
        }
        .execute(db)
      }

      await PlaceEnricher().enrichIfNeeded(ideaID: ideaID)

      let idea = try #require(try await database.read { db in try Idea.find(ideaID).fetchOne(db) })
      #expect(idea.openingHours == "Wed–Sun 5:00 PM–10:00 PM")
      #expect(idea.hoursProvenance == .official)
      #expect(idea.hoursVerifiedAt == stamp)
    }
  }

  @Test("Enrich does not overwrite existing hours (fill-blanks-only)")
  func enrichPreservesExistingHours() async throws {
    let ideaID = UUID()
    let originalHours = "Mo-Fr 10:00-18:00"
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.uuid = .incrementing
      $0.date = .constant(Date(timeIntervalSince1970: 1_700_000_000))
      $0.pageFetcher = PageFetcher { url in fetchedDocument(Self.siteWithHoursHTML, at: url) }
      $0.imageFetcher = .testValue
      $0.imageRecommender = .testValue
    } operation: {
      @Dependency(\.defaultDatabase) var database
      try await database.write { db in
        let party = try TravelParty.ensureDefault(in: db)
        try Idea.insert {
          Idea.Draft(id: ideaID, name: "Spot", url: "https://spot.example", travelPartyID: party.id)
        }
        .execute(db)
        try Idea.setOpeningHours(
          ideaID: ideaID, hours: originalHours, provenance: .manual,
          verifiedAt: Date(timeIntervalSince1970: 1), in: db
        )
      }

      await PlaceEnricher().enrichIfNeeded(ideaID: ideaID)

      let idea = try #require(try await database.read { db in try Idea.find(ideaID).fetchOne(db) })
      #expect(idea.openingHours == originalHours)  // not clobbered by the re-parsed site
      #expect(idea.hoursProvenance == .manual)
    }
  }

  // MARK: Render-on-miss (ADR-0024)

  /// A JS-app shell the raw GET returns: an empty container that parses to nothing.
  nonisolated private static let shellHTML = """
    <html><head></head><body><div id="root"></div></body></html>
    """

  @Test("Render-on-miss: an empty static parse escalates to the rendered DOM, which backfills")
  func enrichRendersOnEmptyStaticParse() async throws {
    let stamp = Date(timeIntervalSince1970: 1_700_000_000)
    let ideaID = UUID()
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.uuid = .incrementing
      $0.date = .constant(stamp)
      $0.pageFetcher = PageFetcher { url in fetchedDocument(Self.shellHTML, at: url) }  // raw GET: empty shell
      $0.renderedPageFetcher = RenderedPageFetcher { url in fetchedDocument(Self.websiteHTML, at: url) }  // rendered: rich
      $0.imageFetcher = ImageFetcher { url in Self.png(for: url) }
      $0.imageRecommender = .testValue
    } operation: {
      @Dependency(\.defaultDatabase) var database
      try await database.write { db in
        let party = try TravelParty.ensureDefault(in: db)
        try Idea.insert {
          Idea.Draft(id: ideaID, name: "Koan", url: "https://koancph.dk", travelPartyID: party.id)
        }
        .execute(db)
      }

      await PlaceEnricher().enrichIfNeeded(ideaID: ideaID)

      let idea = try #require(try await database.read { db in try Idea.find(ideaID).fetchOne(db) })
      #expect(idea.description == "A Korean-Nordic tasting menu in Copenhagen.")  // from the rendered DOM
      #expect(idea.regionName == "Copenhagen")
      #expect(idea.enrichedAt == stamp)
    }
  }

  @Test("The rendered fetch is skipped when the cheap GET already parses to something usable")
  func renderedFetchSkippedOnUsableStaticParse() async throws {
    let ideaID = UUID()
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.uuid = .incrementing
      $0.date = .constant(Date(timeIntervalSince1970: 1_700_000_000))
      $0.pageFetcher = PageFetcher { url in fetchedDocument(Self.websiteHTML, at: url) }  // already usable
      $0.renderedPageFetcher = RenderedPageFetcher { _ in
        Issue.record("the heavy rendered fetch must not run when the GET parsed fine")
        return nil
      }
      $0.imageFetcher = .testValue
      $0.imageRecommender = .testValue
    } operation: {
      @Dependency(\.defaultDatabase) var database
      try await database.write { db in
        let party = try TravelParty.ensureDefault(in: db)
        try Idea.insert {
          Idea.Draft(id: ideaID, name: "Koan", url: "https://koancph.dk", travelPartyID: party.id)
        }
        .execute(db)
      }
      await PlaceEnricher().enrichIfNeeded(ideaID: ideaID)
    }
  }

  // MARK: Guide-link rung (ADR-0021)

  /// A restaurant's own site that links out to its Michelin guide page in the body.
  nonisolated private static let siteLinkingToGuideHTML = """
    <html><head><meta property="og:title" content="Es Senz"></head>
    <body><p>Find us on the <a href="https://guide.michelin.com/en/madrid/restaurant/es-senz">MICHELIN Guide</a>.</p></body></html>
    """

  nonisolated private static let siteWithRelativeGuideLinkHTML = """
    <html><head><meta property="og:title" content="Es Senz"></head>
    <body><p>Find us on the <a href="es-senz">MICHELIN Guide</a>.</p></body></html>
    """

  /// The Michelin guide detail page — its award text yields ★★★.
  nonisolated private static let michelinGuideHTML = """
    <html><head><script type="application/ld+json">{
      "@context": "https://schema.org", "@type": "Restaurant", "name": "Es Senz",
      "award": "Three MICHELIN Stars"
    }</script></head>
    <body><p>Three MICHELIN Stars · MICHELIN Guide 2024</p></body></html>
    """

  @Test("Enrich follows a recognized guide link and records its rating (ADR-0021)")
  func enrichFollowsGuideLink() async throws {
    let stamp = Date(timeIntervalSince1970: 1_700_000_000)
    let ideaID = UUID()
    let fetched = LockIsolated<[String]>([])
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.uuid = .incrementing
      $0.date = .constant(stamp)
      $0.pageFetcher = PageFetcher { url in
        fetched.withValue { $0.append(url.absoluteString) }
        return fetchedDocument(
          url.host()?.contains("michelin") == true
            ? Self.michelinGuideHTML : Self.siteLinkingToGuideHTML,
          at: url
        )
      }
      $0.imageFetcher = .testValue
      $0.imageRecommender = .testValue
    } operation: {
      @Dependency(\.defaultDatabase) var database
      try await database.write { db in
        let party = try TravelParty.ensureDefault(in: db)
        try Idea.insert {
          Idea.Draft(id: ideaID, name: "Es Senz", url: "https://es-senz.com", travelPartyID: party.id)
        }
        .execute(db)
      }

      await PlaceEnricher().enrichIfNeeded(ideaID: ideaID)

      let evals = try await database.read { db in try IdeaEvaluation.all.fetchAll(db) }
      #expect(fetched.value.contains("https://guide.michelin.com/en/madrid/restaurant/es-senz"))
      let michelin = try #require(evals.first { $0.sourceName == "Michelin Guide" })
      #expect(michelin.nativeValueText == "3 stars")
      #expect(michelin.confidence == .official)
    }
  }

  @Test("A relative guide link uses the effective URL of the redirected place page")
  func enrichResolvesRelativeGuideLinkAgainstEffectiveURL() async throws {
    let ideaID = UUID()
    let requestedURL = URL(string: "https://redirector.example/start")!
    let effectivePlaceURL = URL(string: "https://guide.michelin.com/en/restaurant/")!
    let expectedGuideURL = URL(string: "https://guide.michelin.com/en/restaurant/es-senz")!
    let fetched = LockIsolated<[URL]>([])

    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.uuid = .incrementing
      $0.date = .constant(Date(timeIntervalSince1970: 1_700_000_000))
      $0.pageFetcher = PageFetcher { url in
        fetched.withValue { $0.append(url) }
        if url == expectedGuideURL {
          return fetchedDocument(Self.michelinGuideHTML, at: expectedGuideURL)
        }
        return fetchedDocument(Self.siteWithRelativeGuideLinkHTML, at: effectivePlaceURL)
      }
      $0.imageFetcher = .testValue
      $0.imageRecommender = .testValue
    } operation: {
      @Dependency(\.defaultDatabase) var database
      try await database.write { db in
        let party = try TravelParty.ensureDefault(in: db)
        try Idea.insert {
          Idea.Draft(
            id: ideaID, name: "Es Senz", url: requestedURL.absoluteString, travelPartyID: party.id
          )
        }
        .execute(db)
      }

      await PlaceEnricher().enrichIfNeeded(ideaID: ideaID)

      #expect(fetched.value == [requestedURL, expectedGuideURL])
      let evaluation = try await database.read { db in
        try IdeaEvaluation.all.fetchOne(db)
      }
      #expect(evaluation?.sourceName == "Michelin Guide")
      #expect(
        try await database.read { db in try Idea.find(ideaID).fetchOne(db)?.url }
          == requestedURL.absoluteString
      )
    }
  }

  @Test("The guide hop is idempotent: a rating the idea already carries isn't duplicated")
  func enrichGuideHopIsIdempotent() async throws {
    let ideaID = UUID()
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.uuid = .incrementing
      $0.date = .constant(Date(timeIntervalSince1970: 1_700_000_000))
      $0.pageFetcher = PageFetcher { url in
        fetchedDocument(
          url.host()?.contains("michelin") == true
            ? Self.michelinGuideHTML : Self.siteLinkingToGuideHTML,
          at: url
        )
      }
      $0.imageFetcher = .testValue
      $0.imageRecommender = .testValue
    } operation: {
      @Dependency(\.defaultDatabase) var database
      try await database.write { db in
        let party = try TravelParty.ensureDefault(in: db)
        try Idea.insert {
          Idea.Draft(id: ideaID, name: "Es Senz", url: "https://es-senz.com", travelPartyID: party.id)
        }
        .execute(db)
        // The idea already has the ★★★ (recorded with different casing, to exercise the
        // case-insensitive de-dup identity shared across the parser, merge, and record).
        try IdeaEvaluation.record(
          ParsedEvaluation(
            sourceName: "michelin guide", kind: .stars, valueText: "3 STARS", display: "★★★"),
          ideaID: ideaID, travelPartyID: party.id, confidence: .official,
          asOf: Date(timeIntervalSince1970: 1), in: db
        )
      }

      await PlaceEnricher().enrichIfNeeded(ideaID: ideaID)

      // The hop follows the link and re-detects ★★★, but the (source, kind, value)
      // identity matches the existing row case-insensitively, so nothing is doubled.
      let count = try await database.read { db in try IdeaEvaluation.all.fetchCount(db) }
      #expect(count == 1)
    }
  }

  nonisolated private static let ratedSiteHTML = """
    <html><head>
    <meta property="og:title" content="Koan">
    <meta property="og:image" content="https://koancph.dk/exterior.jpg">
    <meta property="og:image" content="https://koancph.dk/dining-room.jpg">
    <script type="application/ld+json">{
      "@context": "https://schema.org", "@type": "Restaurant", "name": "Koan", "telephone": "+45 1",
      "openingHours": "Tu-Sa 17:00-23:00",
      "aggregateRating": { "@type": "AggregateRating", "ratingValue": "4.5", "bestRating": "5", "ratingCount": "12" }
    }</script>
    </head><body></body></html>
    """

  /// Run `operation` against its own database, as one device. `duringFetch` runs
  /// while the enricher is waiting for the page.
  private func onDevice<T: Sendable>(
    duringFetch: @escaping @Sendable (any DatabaseWriter) async -> Void = { _ in },
    _ operation: @MainActor (any DatabaseWriter) async throws -> T
  ) async throws -> T {
    var bootstrapped = DependencyValues()
    try bootstrapped.bootstrapDatabase()
    let database = bootstrapped.defaultDatabase
    return try await withDependencies {
      $0.defaultDatabase = database
      $0.uuid = UUIDGenerator { UUID() }
      $0.date = .constant(Date(timeIntervalSince1970: 1_700_000_000))
      $0.pageFetcher = PageFetcher { url in
        await duringFetch(database)
        return fetchedDocument(Self.ratedSiteHTML, at: url)
      }
      $0.imageFetcher = ImageFetcher { url in Self.png(for: url) }
      $0.imageRecommender = .testValue
    } operation: {
      try await operation(database)
    }
  }

  @Test("Two devices enriching one idea write the same photo and rating records")
  func enrichingOnTwoDevicesKeepsOneOfEachPhotoAndRating() async throws {
    let partyID = UUID()
    let ideaID = UUID()
    func enrich(_ database: any DatabaseWriter) async throws -> ([ImageAsset], [IdeaEvaluation]) {
      try await database.write { db in
        try TravelParty.insert { TravelParty.Draft(TravelParty(id: partyID)) }.execute(db)
        try Idea.insert {
          Idea.Draft(id: ideaID, name: "Koan", url: "https://koancph.dk", travelPartyID: partyID)
        }
        .execute(db)
      }
      await PlaceEnricher().enrichIfNeeded(ideaID: ideaID)
      return try await database.read { db in
        try (ImageAsset.all.fetchAll(db), IdeaEvaluation.all.fetchAll(db))
      }
    }
    let phone = try await onDevice { try await enrich($0) }
    try await onDevice { database in
      _ = try await enrich(database)
      // The phone's rows arrive: sync unions them by primary key.
      try await database.write { db in
        for image in phone.0 { try ImageAsset.upsert { ImageAsset.Draft(image) }.execute(db) }
        for evaluation in phone.1 {
          try IdeaEvaluation.upsert { IdeaEvaluation.Draft(evaluation) }.execute(db)
        }
      }
      let (images, evaluations) = try await database.read { db in
        try (ImageAsset.images(forIdea: ideaID, in: db), IdeaEvaluation.all.fetchAll(db))
      }
      #expect(phone.0.count == 2)
      #expect(phone.1.count == 1)
      #expect(images.count == 2, "photos: \(images.compactMap(\.sourceURL))")
      #expect(images.filter(\.isHeader).count == 1)
      #expect(evaluations.count == 1, "ratings: \(evaluations.map(\.nativeDisplay))")
    }
  }

  @Test("An edit made while the page was loading survives enrichment")
  func enrichmentKeepsAnEditMadeWhileItWasFetching() async throws {
    let ideaID = UUID()
    try await onDevice(duringFetch: { database in
      try? await database.write { db in
        try Idea.find(ideaID).update {
          $0.kind = #bind(IdeaKind.stay)
          $0.phone = #bind("edited")
          $0.description = "Edited description"
          $0.openingHours = #bind("Dinner only")
          $0.hoursProvenance = #bind(FactProvenance.manual)
        }
        .execute(db)
      }
    }) { database in
      try await database.write { db in
        let party = try TravelParty.ensureDefault(in: db)
        try Idea.insert {
          Idea.Draft(id: ideaID, name: "Koan", url: "https://koancph.dk", travelPartyID: party.id)
        }
        .execute(db)
      }
      await PlaceEnricher().enrichIfNeeded(ideaID: ideaID)
      let idea = try await database.read { db in try Idea.find(ideaID).fetchOne(db) }
      #expect(idea?.kind == .stay)
      #expect(idea?.phone == "edited")
      #expect(idea?.description == "Edited description")
      #expect(idea?.openingHours == "Dinner only")
      #expect(idea?.hoursProvenance == .manual)
      #expect(idea?.structuredHours == nil)
    }
  }

  @Test("Enrichment writes nothing when another device finished during the fetch")
  func enrichmentStandsDownWhenAnotherDeviceFinishedFirst() async throws {
    let ideaID = UUID()
    let theirStamp = Date(timeIntervalSince1970: 1_600_000_000)
    try await onDevice(duringFetch: { database in
      try? await database.write { db in
        try Idea.find(ideaID).update { $0.enrichedAt = #bind(theirStamp) }.execute(db)
      }
    }) { database in
      try await database.write { db in
        let party = try TravelParty.ensureDefault(in: db)
        try Idea.insert {
          Idea.Draft(id: ideaID, name: "Koan", url: "https://koancph.dk", travelPartyID: party.id)
        }
        .execute(db)
      }
      await PlaceEnricher().enrichIfNeeded(ideaID: ideaID)
      let (idea, images, ratings) = try await database.read { db in
        try (
          Idea.find(ideaID).fetchOne(db), ImageAsset.all.fetchCount(db),
          IdeaEvaluation.all.fetchCount(db))
      }
      #expect(idea?.enrichedAt == theirStamp)
      #expect(idea?.phone == nil)
      #expect(images == 0)
      #expect(ratings == 0)
    }
  }

  // A distinct solid-color 800x600 PNG per URL so the fixture recommender can tell
  // them apart while meeting the image-ranking minimum.
  nonisolated private static func png(for url: URL) -> Data {
    let hash = abs(url.absoluteString.hashValue)
    let red = Double(hash % 255) / 255
    let context = CGContext(
      data: nil, width: 800, height: 600, bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpaceCreateDeviceRGB(),
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    context.setFillColor(red: red, green: 0.4, blue: 0.6, alpha: 1)
    context.fill(CGRect(x: 0, y: 0, width: 800, height: 600))
    let image = context.makeImage()!
    let buffer = NSMutableData()
    let destination = CGImageDestinationCreateWithData(
      buffer as CFMutableData, UTType.png.identifier as CFString, 1, nil
    )!
    CGImageDestinationAddImage(destination, image, nil)
    _ = CGImageDestinationFinalize(destination)
    return buffer as Data
  }
}
