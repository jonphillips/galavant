import CustomDump
import Dependencies
import DependenciesTestSupport
import Foundation
@testable import GalavantSchema
import SQLiteData
import Testing

@testable import GalavantPlaces

@MainActor
@Suite struct MapPlaceCaptureTests {
  @Test func createsAPrefilledDraftForANewPlace() async {
    await withDependencies {
      try? $0.bootstrapDatabase()
      $0.uuid = .incrementing
    } operation: {
      let draft = await MapPlaceCapture().draft(for: Self.place)

      #expect(draft.id != nil)
      expectNoDifference(draft.name, "Noma")
      expectNoDifference(draft.kind, .food)
      expectNoDifference(draft.regionName, "Copenhagen")
      expectNoDifference(draft.address, "Refshalevej 96, Copenhagen")
      expectNoDifference(draft.phone, "+45 32 96 32 97")
      expectNoDifference(draft.url, "https://noma.dk")
      expectNoDifference(draft.mapItemIdentifier, "map-item-noma")
    }
  }

  @Test func reusesAnExistingMapsIdentityAndFillsItsBlanks() async throws {
    let existingID = UUID(uuidString: "00000000-0000-0000-0000-0000000000A1")!
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.uuid = .incrementing
    } operation: {
      @Dependency(\.defaultDatabase) var database
      try await database.write { db in
        try Idea.insert {
          Idea.Draft(
            id: existingID,
            name: "Our Noma note",
            notes: "Book the garden table.",
            mapItemIdentifier: "map-item-noma"
          )
        }
        .execute(db)
      }

      let draft = await MapPlaceCapture().draft(for: Self.place)

      expectNoDifference(draft.id, existingID)
      expectNoDifference(draft.name, "Our Noma note")
      expectNoDifference(draft.notes, "Book the garden table.")
      expectNoDifference(draft.kind, .food)
      expectNoDifference(draft.address, "Refshalevej 96, Copenhagen")
      expectNoDifference(draft.url, "https://noma.dk")
    }
  }

  @Test func neverDeduplicatesAPlaceWithoutAMapsIdentity() async throws {
    let existingID = UUID(uuidString: "00000000-0000-0000-0000-0000000000A1")!
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.uuid = .incrementing
    } operation: {
      @Dependency(\.defaultDatabase) var database
      try await database.write { db in
        try Idea.insert {
          Idea.Draft(id: existingID, name: "Noma", latitude: 55.6839, longitude: 12.6109)
        }
        .execute(db)
      }

      var place = Self.place
      place.mapItemIdentifier = nil
      let draft = await MapPlaceCapture().draft(for: place)

      #expect(draft.id != nil)
      #expect(draft.id != existingID)
    }
  }

  @Test func puttingASavedPlaceOnADayKeepsItsTagsAndBookingWindow() async throws {
    let ideaID = UUID(uuidString: "00000000-0000-0000-0000-0000000000A1")!
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.uuid = .incrementing
    } operation: {
      @Dependency(\.defaultDatabase) var database
      let (idea, tags, stop) = try await database.write { db in
        let trip = try Trip.create(name: "Trip", lengthInDays: 3, in: db)
        try Idea.save(
          Idea.Draft(
            id: ideaID, name: "Noma", bookingWindow: "invented window",
            mapItemIdentifier: "map-item-noma"),
          tagNames: ["Michelin", "date night"], in: db)
        let stopID = try TripIdea.add(Self.place, newIdeaID: UUID(), toDay: 2, of: trip.id, in: db)
        return (
          try Idea.find(ideaID).fetchOne(db),
          try IdeaTag.where { $0.ideaID.eq(ideaID) }.fetchCount(db),
          try TripIdea.find(stopID).fetchOne(db)
        )
      }

      #expect(tags == 2)
      expectNoDifference(idea?.bookingWindow, "invented window")
      expectNoDifference(idea?.address, "Refshalevej 96, Copenhagen")
      expectNoDifference(stop?.ideaID, ideaID)
      expectNoDifference(stop?.dayNumber, 2)
    }
  }

  @Test func calendarPlacementReusesOnlyAnUnlinkedStopOnTheRightDay() async throws {
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.uuid = .incrementing
    } operation: {
      @Dependency(\.defaultDatabase) var database
      try await database.write { db in
        let trip = try Trip.create(name: "Trip", lengthInDays: 5, in: db)
        let first = try TripIdea.add(Self.place, newIdeaID: UUID(), toDay: 2, of: trip.id, in: db)
        let same = try TripIdea.add(Self.place, newIdeaID: UUID(), toDay: 2, of: trip.id, in: db)
        #expect(same == first)
        let later = try TripIdea.add(Self.place, newIdeaID: UUID(), toDay: 5, of: trip.id, in: db)
        #expect(later != first)
        #expect(try TripIdea.find(first).fetchOne(db)?.dayNumber == 2)
        #expect(try TripIdea.find(later).fetchOne(db)?.dayNumber == 5)
        let linked = try TripIdea.add(
          Self.place, newIdeaID: UUID(), toDay: 5, of: trip.id, linkedStopIDs: [later], in: db)
        #expect(linked != later)
        let ideaID = try #require(TripIdea.find(first).fetchOne(db)?.ideaID)
        let pending = TripIdea(id: UUID(), tripID: trip.id, ideaID: ideaID, status: .declined)
        try TripIdea.insert { TripIdea.Draft(pending) }.execute(db)
        let placed = try TripIdea.add(
          Self.place, newIdeaID: UUID(), toDay: 4, of: trip.id, in: db)
        #expect(placed == pending.id)
        #expect(try TripIdea.find(placed).fetchOne(db)?.dayNumber == 4)
        #expect(try TripIdea.find(placed).fetchOne(db)?.status == .scheduled)
        var inactive = TripIdea(id: UUID(), tripID: trip.id, ideaID: ideaID, status: .scheduled)
        inactive.apply(.day(3))
        inactive.alternativeGroupID = UUID()
        inactive.isActive = false
        try TripIdea.insert { TripIdea.Draft(inactive) }.execute(db)
        let visible = try TripIdea.add(Self.place, newIdeaID: UUID(), toDay: 3, of: trip.id, in: db)
        #expect(visible == inactive.id)
        #expect(try TripIdea.find(visible).fetchOne(db)?.dayNumber == 3)
      }
    }
  }

  @Test func calendarPlacementReschedulesASkippedStopOnTheSameDay() async throws {
    try await withDependencies {
      try $0.bootstrapDatabase()
      $0.uuid = .incrementing
    } operation: {
      @Dependency(\.defaultDatabase) var database
      try await database.write { db in
        let trip = try Trip.create(name: "Trip", lengthInDays: 5, in: db)
        let skipped = try TripIdea.add(Self.place, newIdeaID: UUID(), toDay: 2, of: trip.id, in: db)
        try TripIdea.markSkipped(stopID: skipped, in: db)
        let placed = try TripIdea.add(Self.place, newIdeaID: UUID(), toDay: 2, of: trip.id, in: db)
        #expect(placed == skipped)
        #expect(try TripIdea.find(placed).fetchOne(db)?.status == .scheduled)
        #expect(try TripIdea.find(placed).fetchOne(db)?.dayNumber == 2)

        // A stop still on the itinerary wins over a skipped one.
        try TripIdea.markSkipped(stopID: skipped, in: db)
        let ideaID = try #require(TripIdea.find(skipped).fetchOne(db)?.ideaID)
        let current = try TripIdea.repeatScheduled(ideaID: ideaID, into: trip.id, on: .day(2), in: db)
        let reused = try TripIdea.add(Self.place, newIdeaID: UUID(), toDay: 2, of: trip.id, in: db)
        #expect(reused == current.id)
        #expect(try TripIdea.find(skipped).fetchOne(db)?.status == .skipped)
      }
    }
  }

  nonisolated private static let place = Place(
    id: UUID(uuidString: "00000000-0000-0000-0000-0000000000B2")!,
    name: "Noma",
    latitude: 55.6839,
    longitude: 12.6109,
    regionName: "Copenhagen",
    kind: .food,
    url: "https://noma.dk",
    phone: "+45 32 96 32 97",
    address: "Refshalevej 96, Copenhagen",
    mapItemIdentifier: "map-item-noma"
  )
}
