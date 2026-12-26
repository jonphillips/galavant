import Dependencies
import DependenciesTestSupport
import Foundation
import GalavantPlaces
import GalavantSchema
import OpeningHoursModel
import SQLiteData
import Testing

@testable import Galavant

@Suite(.dependencies { try $0.bootstrapDatabase() })
struct IdeaFormHoursRefreshTests {
  @Dependency(\.defaultDatabase) private var database

  @Test @MainActor
  func refreshFillsTheWholeWeekInTheOpenForm() async throws {
    // The hours on the 2026-12-13 page (efforts/archive/hours-refresh-fills-weekly-grid.md).
    let html = """
      <html><head><script type="application/ld+json">{
        "@context": "https://schema.org", "@type": "Restaurant", "name": "Spot",
        "openingHoursSpecification": [
          { "@type": "OpeningHoursSpecification", "dayOfWeek": ["Wednesday", "Thursday", "Friday", "Saturday", "Sunday"], "opens": "11:30", "closes": "15:00" },
          { "@type": "OpeningHoursSpecification", "dayOfWeek": ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"], "opens": "15:00", "closes": "17:00" },
          { "@type": "OpeningHoursSpecification", "dayOfWeek": ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"], "opens": "17:00", "closes": "21:00" }
        ]
      }</script></head><body></body></html>
      """
    try await withDependencies {
      $0.date = .constant(Date(timeIntervalSince1970: 1_780_000_000))
      $0.pageFetcher = PageFetcher { url in FetchedDocument(html: html, effectiveURL: url) }
    } operation: {
      let idea = try await database.write { db in
        let party = try TravelParty.ensureDefault(in: db)
        let idea = Idea(id: UUID(), name: "Spot", url: "https://spot.example", travelPartyID: party.id)
        try Idea.insert { Idea.Draft(idea) }.execute(db)
        try Idea.setOpeningHours(
          ideaID: idea.id, hours: "Old hours", provenance: .official, verifiedAt: Date(), in: db)
        return try #require(try Idea.find(idea.id).fetchOne(db))
      }
      let model = IdeaFormModel(draft: Idea.Draft(idea))

      await model.supplementHours()

      let lunch = ServicePeriod(interval: OpenInterval(open: 690, close: 900))
      let afternoon = ServicePeriod(interval: OpenInterval(open: 900, close: 1020))
      let dinner = ServicePeriod(interval: OpenInterval(open: 1020, close: 1260))
      for day in [Weekday.monday, .tuesday] {
        #expect(model.weeklyHours[day] == .open([afternoon, dinner]))
      }
      for day in [Weekday.wednesday, .thursday, .friday, .saturday, .sunday] {
        #expect(model.weeklyHours[day] == .open([lunch, afternoon, dinner]))
      }
      // The open form holds the new grid, with no confirmation or browser raised over it.
      #expect(model.hoursStatus == "Hours updated.")
      #expect(model.pendingHoursRefresh == nil)
      #expect(model.hoursBrowserURL == nil)
    }
  }

  @Test @MainActor
  func cancellingRefreshKeepsTheSavedManualWeekday() async throws {
    let edited = WeeklyHours(days: Array(repeating: .closed, count: 7))
    let idea = try await database.write { db in
      let party = try TravelParty.ensureDefault(in: db)
      let idea = Idea(id: UUID(), name: "Spot", url: "https://spot.example", travelPartyID: party.id)
      try Idea.insert { Idea.Draft(idea) }.execute(db)
      try Idea.setOpeningHours(ideaID: idea.id, hours: "My hours", provenance: .manual, verifiedAt: Date(), in: db)
      try Idea.setStructuredHours(ideaID: idea.id, hours: edited, provenance: .manual, verifiedAt: Date(), in: db)
      return try #require(try Idea.find(idea.id).fetchOne(db))
    }
    let model = IdeaFormModel(draft: Idea.Draft(idea))
    await model.supplementHours()
    #expect(model.pendingHoursRefresh == .replaceManual)
    model.pendingHoursRefresh = nil // Cancel dismisses the confirmation binding.
    #expect(model.weeklyHours == edited)
    let saved = try #require(try await database.read { db in try Idea.find(idea.id).fetchOne(db) })
    #expect(saved.weeklyHours == edited)
    #expect(saved.hoursProvenance == .manual)
  }

  @Test @MainActor
  func manualRefreshAsksBeforeWritingAndReplaceRefreshesHours() async throws {
    let html = """
      <html><head><script type="application/ld+json">{
        "@context":"https://schema.org","@type":"Restaurant","name":"Spot",
        "openingHours":"Mo-Su 12:00-22:00"
      }</script></head><body></body></html>
      """
    try await withDependencies {
      $0.date = .constant(Date(timeIntervalSince1970: 1_780_000_000))
      $0.pageFetcher = PageFetcher { url in
        FetchedDocument(html: html, effectiveURL: url)
      }
    } operation: {
      let ideaID = try await database.write { db -> Idea.ID in
        let party = try TravelParty.ensureDefault(in: db)
        let id = UUID()
        let idea = Idea(
          id: id,
          name: "Spot",
          url: "https://spot.example",
          openingHours: "My edited hours",
          hoursProvenance: .manual,
          travelPartyID: party.id
        )
        try Idea.insert { Idea.Draft(idea) }.execute(db)
        return id
      }
      let model = IdeaFormModel(draft: Idea.Draft(Idea(
        id: ideaID,
        name: "Spot",
        url: "https://spot.example",
        openingHours: "My edited hours",
        hoursProvenance: .manual
      )))

      await model.supplementHours()
      #expect(model.pendingHoursRefresh == .replaceManual)
      let before = try #require(try await database.read { db in try Idea.find(ideaID).fetchOne(db) })
      #expect(before.openingHours == "My edited hours")
      #expect(before.hoursProvenance == .manual)

      await model.confirmHoursRefresh()
      #expect(model.pendingHoursRefresh == nil)
      let after = try #require(try await database.read { db in try Idea.find(ideaID).fetchOne(db) })
      #expect(after.openingHours == "Mo-Su 12:00-22:00")
      #expect(after.hoursProvenance == .official)
    }
  }

  @Test @MainActor
  func changingKindWithoutPickingARatingPreservesManualMichelin() async throws {
    let idea = try await database.write { db in
      let party = try TravelParty.ensureDefault(in: db)
      let idea = Idea(id: UUID(), name: "Bistro", travelPartyID: party.id)
      try Idea.insert { Idea.Draft(idea) }.execute(db)
      try IdeaEvaluation.setManualMichelin(.bibGourmand, for: idea.id, in: db)
      return idea
    }
    let model = IdeaFormModel(draft: Idea.Draft(idea))
    await model.task()
    #expect(model.manualRating == .bibGourmand)
    model.draft.kind = .stay
    model.ratingKindChanged(to: .stay)
    #expect(model.manualRating == .bibGourmand, "the picker shows what is saved")
    #expect(model.ratingChoices.contains(.bibGourmand))
    await model.applyManualRating(ideaID: idea.id)
    let rows = try await database.read { db in try IdeaEvaluation.manualMichelinRows(for: idea.id, in: db) }
    #expect(rows.first.flatMap(MichelinDistinction.init(evaluation:)) == .bibGourmand)

    // A rating you just picked still follows the kind.
    model.pickManualRating(.keys(2))
    model.ratingKindChanged(to: .food)
    #expect(model.manualRating == .stars(2))
    await model.applyManualRating(ideaID: idea.id)
    let picked = try await database.read { db in try IdeaEvaluation.manualMichelinRows(for: idea.id, in: db) }
    #expect(picked.map(MichelinDistinction.init(evaluation:)) == [.stars(2)])
  }
}
