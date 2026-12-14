import Dependencies
import DependenciesTestSupport
import Foundation
@testable import GalavantSchema
import OpeningHoursModel
import SQLiteData
import Testing

@testable import GalavantPlaces

/// On-demand field supplement (ADR-0016 §2): the cheapest-source ladder fills an
/// idea's opening hours and stamps provenance; hours land on `Idea` (facts), never
/// `IdeaEvaluation`. MapKit (rung 1) has no hours API on iOS 27, so the tested path
/// is the official-site fetch (rung 2) + the HITL write-back (rung 3).
@MainActor
@Suite struct FieldSupplementTests {
  /// A site whose JSON-LD carries an opening-hours rule the parser already mines.
  nonisolated private static let siteHTML = """
    <html><head><script type="application/ld+json">{
      "@context": "https://schema.org", "@type": "Restaurant", "name": "Spot",
      "openingHours": "Tu-Sa 17:00-23:00"
    }</script></head><body></body></html>
    """

  nonisolated private static let multiPeriodSiteHTML = """
    <html><head><script type="application/ld+json">{
      "@context": "https://schema.org", "@type": "Restaurant", "name": "Spot",
      "openingHoursSpecification": [
        { "@type": "OpeningHoursSpecification", "dayOfWeek": ["Wednesday", "Thursday", "Friday", "Saturday", "Sunday"], "opens": "11:30", "closes": "15:00" },
        { "@type": "OpeningHoursSpecification", "dayOfWeek": ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"], "opens": "15:00", "closes": "17:00" },
        { "@type": "OpeningHoursSpecification", "dayOfWeek": ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"], "opens": "17:00", "closes": "21:00" }
      ]
    }</script></head><body></body></html>
    """

  nonisolated private static let textOnlySiteHTML = """
    <html><head><script type="application/ld+json">{
      "@context": "https://schema.org", "@type": "Restaurant", "name": "Spot",
      "openingHours": "Call ahead for current hours"
    }</script></head><body></body></html>
    """

  /// A Squarespace-shaped page (the brewerybhavana.com miss): JSON-LD is only an
  /// `Organization` node with no `openingHours`, no microdata; the hours live in a
  /// styled `.module--hours` widget the deterministic parser can't read.
  nonisolated private static let unstructuredHTML = """
    <html><head><script type="application/ld+json">{
      "@context": "https://schema.org", "@type": "Organization", "name": "Brewery Bhavana"
    }</script></head><body>
    <div class="module--hours"><p class="hours-entry">Wed–Sun</p><p class="hours-entry">5pm–10pm</p></div>
    </body></html>
    """

  /// A JS-app shell: the raw GET returns an empty container, no hours anywhere — the
  /// rendered DOM (`siteHTML`) is where the hours actually live (ADR-0024).
  nonisolated private static let shellHTML = """
    <html><head></head><body><div id="root"></div></body></html>
    """

  nonisolated private func seedIdea(url: String = "https://spot.example", in db: Database) throws -> Idea.ID {
    let party = try TravelParty.ensureDefault(in: db)
    let id = UUID()
    try Idea.insert {
      Idea.Draft(id: id, name: "Spot", url: url, travelPartyID: party.id)
    }
    .execute(db)
    return id
  }

  @Test("Rung 2 fills hours from the place's own site, stamped official")
  func officialSiteFillsHours() async throws {
    let stamp = Date(timeIntervalSince1970: 1_780_000_000)
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.date = .constant(stamp)
      $0.pageFetcher = PageFetcher { url in fetchedDocument(Self.siteHTML, at: url) }
    } operation: {
      @Dependency(\.defaultDatabase) var database
      let ideaID = try await database.write { db in try self.seedIdea(in: db) }

      let outcome = await FieldSupplement().supplementHours(ideaID: ideaID)
      #expect(outcome == .filled(.official))

      let idea = try #require(try await database.read { db in try Idea.find(ideaID).fetchOne(db) })
      #expect(idea.openingHours == "Tu-Sa 17:00-23:00")
      #expect(idea.hoursProvenance == .official)
      #expect(idea.hoursVerifiedAt == stamp)
    }
  }

  @Test("Rung 1 (MapKit) wins when a probe yields hours")
  func mapKitProbeWinsWhenAvailable() async throws {
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.date = .constant(Date(timeIntervalSince1970: 1_780_000_000))
      // Simulate a future iOS where MapKit hands us hours — the official-site fetch
      // must never be consulted once rung 1 succeeds.
      $0.mapItemHoursProbe = MapItemHoursProbe { _, _, _ in "Daily 09:00-17:00" }
      $0.pageFetcher = PageFetcher { _ in Issue.record("rung 2 must not run"); return nil }
    } operation: {
      @Dependency(\.defaultDatabase) var database
      let ideaID = try await database.write { db in
        let party = try TravelParty.ensureDefault(in: db)
        let id = UUID()
        try Idea.insert {
          Idea.Draft(id: id, name: "Spot", latitude: 1, longitude: 2, travelPartyID: party.id)
        }
        .execute(db)
        return id
      }
      let outcome = await FieldSupplement().supplementHours(ideaID: ideaID)
      #expect(outcome == .filled(.official))
      let idea = try #require(try await database.read { db in try Idea.find(ideaID).fetchOne(db) })
      #expect(idea.openingHours == "Daily 09:00-17:00")
    }
  }

  @Test("An idea that already has hours is left alone unless forced")
  func alreadyPresentIsLeftAlone() async throws {
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.date = .constant(Date(timeIntervalSince1970: 1_780_000_000))
      $0.pageFetcher = PageFetcher { _ in Issue.record("must not fetch when hours present"); return nil }
    } operation: {
      @Dependency(\.defaultDatabase) var database
      let ideaID = try await database.write { db -> Idea.ID in
        let id = try self.seedIdea(in: db)
        try Idea.setOpeningHours(
          ideaID: id, hours: "Mo-Fr 10-18", provenance: .manual,
          verifiedAt: Date(timeIntervalSince1970: 1), in: db
        )
        return id
      }
      let outcome = await FieldSupplement().supplementHours(ideaID: ideaID)
      #expect(outcome == .alreadyPresent)
      let idea = try #require(try await database.read { db in try Idea.find(ideaID).fetchOne(db) })
      #expect(idea.openingHours == "Mo-Fr 10-18")
      #expect(idea.hoursProvenance == .manual)
    }
  }

  @Test("A page without a parseable grid leaves existing structured hours intact")
  func textWithoutGridPreservesStructuredHours() async throws {
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.date = .constant(Date(timeIntervalSince1970: 1_780_000_000))
      $0.pageFetcher = PageFetcher { url in fetchedDocument(Self.textOnlySiteHTML, at: url) }
    } operation: {
      @Dependency(\.defaultDatabase) var database
      let prior = WeeklyHours(days: Array(repeating: .closed, count: 7))
      let ideaID = try await database.write { db -> Idea.ID in
        let id = try self.seedIdea(in: db)
        try Idea.setStructuredHours(ideaID: id, hours: prior, provenance: .manual, verifiedAt: Date(), in: db)
        return id
      }
      #expect(await FieldSupplement().supplementHours(ideaID: ideaID, force: true) == .filled(.official))
      let idea = try #require(try await database.read { db in try Idea.find(ideaID).fetchOne(db) })
      #expect(idea.openingHours == "Call ahead for current hours")
      #expect(idea.weeklyHours == prior)
    }
  }

  @Test("A forced refresh replaces text and structured hours together")
  func forcedRefreshReplacesBoth() async throws {
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.date = .constant(Date(timeIntervalSince1970: 1_780_000_000))
      $0.pageFetcher = PageFetcher { url in fetchedDocument(Self.multiPeriodSiteHTML, at: url) }
    } operation: {
      @Dependency(\.defaultDatabase) var database
      let old = WeeklyHours(days: Array(repeating: .closed, count: 7))
      let ideaID = try await database.write { db -> Idea.ID in
        let id = try self.seedIdea(in: db)
        try Idea.setOpeningHours(ideaID: id, hours: "Old hours", provenance: .official, verifiedAt: Date(), in: db)
        try Idea.setStructuredHours(ideaID: id, hours: old, provenance: .official, verifiedAt: Date(), in: db)
        return id
      }
      #expect(await FieldSupplement().supplementHours(ideaID: ideaID, force: true) == .filled(.official))
      let idea = try #require(try await database.read { db in try Idea.find(ideaID).fetchOne(db) })
      #expect(idea.openingHours?.contains("Wednesday,Thursday,Friday,Saturday,Sunday 11:30-15:00") == true)
      let structured = try #require(idea.weeklyHours)
      #expect(structured[.wednesday] == .open([
        ServicePeriod(interval: OpenInterval(open: 690, close: 900)),
        ServicePeriod(interval: OpenInterval(open: 900, close: 1020)),
        ServicePeriod(interval: OpenInterval(open: 1020, close: 1260)),
      ]))
      #expect(structured[.monday] == .open([
        ServicePeriod(interval: OpenInterval(open: 900, close: 1020)),
        ServicePeriod(interval: OpenInterval(open: 1020, close: 1260)),
      ]))
      #expect(structured[.monday] != old[.monday])
    }
  }

  @Test("No rung can fill → notFound (the app then offers the HITL browser)")
  func notFoundFallsThrough() async throws {
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.date = .constant(Date(timeIntervalSince1970: 1_780_000_000))
      $0.pageFetcher = PageFetcher { url in
        fetchedDocument("<html><body>No hours here.</body></html>", at: url)
      }
    } operation: {
      @Dependency(\.defaultDatabase) var database
      let ideaID = try await database.write { db in try self.seedIdea(in: db) }
      let outcome = await FieldSupplement().supplementHours(ideaID: ideaID)
      #expect(outcome == .notFound)
      let idea = try #require(try await database.read { db in try Idea.find(ideaID).fetchOne(db) })
      #expect(idea.openingHours == nil)
    }
  }

  @Test("Rung 3 HITL write-back stamps hours unverified")
  func browsedHoursAreUnverified() async throws {
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.date = .constant(Date(timeIntervalSince1970: 1_780_000_000))
    } operation: {
      @Dependency(\.defaultDatabase) var database
      let ideaID = try await database.write { db in try self.seedIdea(in: db) }
      let filled = await FieldSupplement().applyBrowsedHours(
        html: Self.siteHTML, sourceURL: nil, ideaID: ideaID
      )
      #expect(filled)
      let idea = try #require(try await database.read { db in try Idea.find(ideaID).fetchOne(db) })
      #expect(idea.openingHours == "Tu-Sa 17:00-23:00")
      #expect(idea.hoursProvenance == .unverified)
    }
  }

  @Test("Rung 2 LLM fallback fills hours from an unstructured-markup site, stamped official")
  func llmFallbackFillsUnstructuredSite() async throws {
    let stamp = Date(timeIntervalSince1970: 1_780_000_000)
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.date = .constant(stamp)
      $0.pageFetcher = PageFetcher { url in fetchedDocument(Self.unstructuredHTML, at: url) }
      $0.hoursExtractor = HoursExtractor { _ in "Wed–Sun 5:00 PM–10:00 PM" }
    } operation: {
      @Dependency(\.defaultDatabase) var database
      let ideaID = try await database.write { db in try self.seedIdea(in: db) }

      let outcome = await FieldSupplement().supplementHours(ideaID: ideaID)
      #expect(outcome == .filled(.official))

      let idea = try #require(try await database.read { db in try Idea.find(ideaID).fetchOne(db) })
      #expect(idea.openingHours == "Wed–Sun 5:00 PM–10:00 PM")
      #expect(idea.hoursProvenance == .official)
      #expect(idea.hoursVerifiedAt == stamp)
    }
  }

  @Test("Deterministic structured hours win — the LLM rung is never consulted")
  func deterministicWinsOverLLM() async throws {
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.date = .constant(Date(timeIntervalSince1970: 1_780_000_000))
      $0.pageFetcher = PageFetcher { url in fetchedDocument(Self.siteHTML, at: url) }
      $0.hoursExtractor = HoursExtractor { _ in
        Issue.record("the LLM rung must not run when structured hours exist")
        return nil
      }
    } operation: {
      @Dependency(\.defaultDatabase) var database
      let ideaID = try await database.write { db in try self.seedIdea(in: db) }
      let outcome = await FieldSupplement().supplementHours(ideaID: ideaID)
      #expect(outcome == .filled(.official))
      let idea = try #require(try await database.read { db in try Idea.find(ideaID).fetchOne(db) })
      #expect(idea.openingHours == "Tu-Sa 17:00-23:00")
    }
  }

  @Test("Unstructured site + the LLM finds nothing → notFound")
  func llmEmptyFallsThrough() async throws {
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.date = .constant(Date(timeIntervalSince1970: 1_780_000_000))
      $0.pageFetcher = PageFetcher { url in fetchedDocument(Self.unstructuredHTML, at: url) }
      // hoursExtractor defaults to testValue → nil (no model offline).
    } operation: {
      @Dependency(\.defaultDatabase) var database
      let ideaID = try await database.write { db in try self.seedIdea(in: db) }
      let outcome = await FieldSupplement().supplementHours(ideaID: ideaID)
      #expect(outcome == .notFound)
      let idea = try #require(try await database.read { db in try Idea.find(ideaID).fetchOne(db) })
      #expect(idea.openingHours == nil)
    }
  }

  @Test("Rung 3 HITL LLM fallback fills unstructured hours, stamped unverified")
  func browsedLLMFallbackUnverified() async throws {
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.date = .constant(Date(timeIntervalSince1970: 1_780_000_000))
      $0.hoursExtractor = HoursExtractor { _ in "Daily 11:00–23:00" }
    } operation: {
      @Dependency(\.defaultDatabase) var database
      let ideaID = try await database.write { db in try self.seedIdea(in: db) }
      let filled = await FieldSupplement().applyBrowsedHours(
        html: Self.unstructuredHTML, sourceURL: nil, ideaID: ideaID
      )
      #expect(filled)
      let idea = try #require(try await database.read { db in try Idea.find(ideaID).fetchOne(db) })
      #expect(idea.openingHours == "Daily 11:00–23:00")
      #expect(idea.hoursProvenance == .unverified)
    }
  }

  @Test("Rung 2 render-on-miss: a JS-shell page renders, then fills hours, stamped official")
  func renderOnMissFillsHours() async throws {
    let stamp = Date(timeIntervalSince1970: 1_780_000_000)
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.date = .constant(stamp)
      $0.pageFetcher = PageFetcher { url in fetchedDocument(Self.shellHTML, at: url) }  // raw GET: no hours
      $0.renderedPageFetcher = RenderedPageFetcher { url in fetchedDocument(Self.siteHTML, at: url) }  // rendered: hours
    } operation: {
      @Dependency(\.defaultDatabase) var database
      let ideaID = try await database.write { db in try self.seedIdea(in: db) }

      let outcome = await FieldSupplement().supplementHours(ideaID: ideaID)
      #expect(outcome == .filled(.official))

      let idea = try #require(try await database.read { db in try Idea.find(ideaID).fetchOne(db) })
      #expect(idea.openingHours == "Tu-Sa 17:00-23:00")
      #expect(idea.hoursProvenance == .official)
    }
  }

  @Test("The rendered fetch is skipped when the cheap GET already yields hours")
  func renderedFetchSkippedOnStaticHit() async throws {
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.date = .constant(Date(timeIntervalSince1970: 1_780_000_000))
      $0.pageFetcher = PageFetcher { url in fetchedDocument(Self.siteHTML, at: url) }  // hours already here
      $0.renderedPageFetcher = RenderedPageFetcher { _ in
        Issue.record("the heavy rendered fetch must not run when the GET found hours")
        return nil
      }
    } operation: {
      @Dependency(\.defaultDatabase) var database
      let ideaID = try await database.write { db in try self.seedIdea(in: db) }
      let outcome = await FieldSupplement().supplementHours(ideaID: ideaID)
      #expect(outcome == .filled(.official))
    }
  }

  @Test("Both the GET and the render come up empty → notFound")
  func renderOnMissStillEmptyFallsThrough() async throws {
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.date = .constant(Date(timeIntervalSince1970: 1_780_000_000))
      $0.pageFetcher = PageFetcher { url in fetchedDocument(Self.shellHTML, at: url) }
      $0.renderedPageFetcher = RenderedPageFetcher { url in fetchedDocument(Self.shellHTML, at: url) }
    } operation: {
      @Dependency(\.defaultDatabase) var database
      let ideaID = try await database.write { db in try self.seedIdea(in: db) }
      let outcome = await FieldSupplement().supplementHours(ideaID: ideaID)
      #expect(outcome == .notFound)
    }
  }

  @Test("setOpeningHours clears the field and provenance on blank input")
  func clearingHours() async throws {
    try await withDependencies {
      try $0.bootstrapDatabase()
    } operation: {
      @Dependency(\.defaultDatabase) var database
      let ideaID = try await database.write { db -> Idea.ID in
        let id = try self.seedIdea(in: db)
        try Idea.setOpeningHours(
          ideaID: id, hours: "Mo-Fr 10-18", provenance: .manual, verifiedAt: Date(), in: db
        )
        try Idea.setOpeningHours(
          ideaID: id, hours: "   ", provenance: .manual, verifiedAt: Date(), in: db
        )
        return id
      }
      let idea = try #require(try await database.read { db in try Idea.find(ideaID).fetchOne(db) })
      #expect(idea.openingHours == nil)
      #expect(idea.hoursProvenance == nil)
      #expect(idea.hoursVerifiedAt == nil)
    }
  }
}
