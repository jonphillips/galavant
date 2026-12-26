import Foundation
import Testing

@testable import GalavantSchema

@Suite struct FormMergeTests {
  private func properties<T>(_ value: T) -> [String: String] {
    Dictionary(uniqueKeysWithValues: Mirror(reflecting: value).children.compactMap {
      guard let label = $0.label else { return nil }
      return (label, String(reflecting: $0.value))
    })
  }

  private func assertDifferentProperties<T>(_ full: T, _ blank: T, excluding: Set<String>) {
    let a = properties(full)
    let b = properties(blank)
    #expect(Set(a.keys) == Set(b.keys))
    for key in a.keys where !excluding.contains(key) {
      #expect(a[key] != b[key], "Fixture must exercise \(key)")
    }
  }

  @Test func everyIdeaFieldSurvivesBothDirections() {
    let id = UUID()
    let date = Date(timeIntervalSince1970: 1000)
    let blank = Idea(id: id)
    let full = Idea(id: id, name: "Name", description: "Description", notes: "Notes",
      kind: .food, regionName: "Region", address: "Address", phone: "Phone",
      latitude: 1, longitude: 2, url: "https://example.com", visited: true,
      openingHours: "Hours", hoursProvenance: .manual, hoursVerifiedAt: date,
      structuredHours: "Structured", enrichedAt: date, mapItemIdentifier: "Map",
      travelPartyID: UUID(), bookingWindow: "Window")
    assertDifferentProperties(full, blank, excluding: ["id"])
    let b = Idea.Draft(blank)
    let f = Idea.Draft(full)
    #expect(properties(Idea.Draft.merging(opened: b, draft: f, current: b)) == properties(f))
    #expect(properties(Idea.Draft.merging(opened: b, draft: b, current: f)) == properties(f))
  }

  @Test func everyTripFormFieldSurvivesBothDirections() {
    let id = UUID()
    let date = Date(timeIntervalSince1970: 1000)
    let blank = Trip(id: id)
    let full = Trip(id: id, name: "Name", notes: "Notes", certaintyStage: .dated,
      somedayRank: 4, targetYear: 2030, targetQuarter: .q2, startDate: date,
      lengthInDays: 12, mainTransportMode: .walking, calendarReconciliationFrozenAt: date,
      visitedRolledUpAt: date, travelPartyID: UUID(), headerImageURL: "URL",
      headerImageColor: "Color", headerPhotographerName: "Name", headerPhotographerUsername: "User")
    assertDifferentProperties(full, blank, excluding: ["id"])
    let ignored: Set<String> = ["visitedRolledUpAt", "calendarReconciliationFrozenAt",
      "headerImageURL", "headerImageColor", "headerPhotographerName", "headerPhotographerUsername"]
    let b = Trip.Draft(blank)
    let f = Trip.Draft(full)
    func formFields(_ draft: Trip.Draft) -> [String: String] {
      properties(draft).filter { !ignored.contains($0.key) }
    }
    var normalized = f
    normalized.apply(.dated(start: date))
    #expect(formFields(.merging(opened: b, draft: f, current: b)) == formFields(normalized))
    #expect(formFields(.merging(opened: b, draft: b, current: f)) == formFields(normalized))
    let merged = Trip.Draft.merging(opened: b, draft: f, current: b)
    #expect(merged.headerImageURL == nil)
    #expect(merged.visitedRolledUpAt == nil)
  }

  @Test func groupedFieldsUseTheEntireDraftWhenOnePartChanges() {
    let opened = Idea.Draft(Idea(id: UUID(), latitude: 1, longitude: 2, openingHours: "Old"))
    var draft = opened
    draft.latitude = 3
    draft.structuredHours = "Manual"
    var current = opened
    current.longitude = 9
    current.openingHours = "New"
    let result = Idea.Draft.merging(opened: opened, draft: draft, current: current)
    #expect(result.latitude == 3)
    #expect(result.longitude == 2)
    #expect(result.openingHours == "Old")
    #expect(result.structuredHours == "Manual")
  }
}
