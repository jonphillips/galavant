import Dependencies
import DependenciesTestSupport
import Foundation
import GalavantPlaces
import GalavantSchema
import SQLiteData
import Testing

@testable import Galavant

@Suite(.dependencies { try $0.bootstrapDatabase() })
struct IdeaFormHoursRefreshTests {
  @Dependency(\.defaultDatabase) private var database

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
}
