import CloudKit
import ConcurrencyExtras
import Dependencies
import DependenciesTestSupport
import Foundation
import Testing

@testable import GalavantSchema
@testable import SQLiteData

/// Two devices, each running Galavant's own engine table list on SQLiteData's
/// CloudKit mock, sharing one mock private database.
@Suite(.dependencies { $0.uuid = UUIDGenerator { UUID() } })
struct TwoDeviceSyncTests {
  final class Device: @unchecked Sendable {
    let database: any DatabaseWriter
    let engine: SyncEngine

    init(clock: LockIsolated<Int64>, cloud: Device?) async throws {
      var dependencies = DependencyValues()
      let path = FileManager.default.temporaryDirectory
        .appending(path: "hunt-\(UUID().uuidString)", directoryHint: .isDirectory)
      try FileManager.default.createDirectory(at: path, withIntermediateDirectories: true)
      try dependencies.bootstrapDatabase(
        path: path.appending(path: "galavant.sqlite").path(percentEncoded: false),
        syncMode: .configured(startImmediately: false))
      database = dependencies.defaultDatabase
      engine = dependencies.defaultSyncEngine
      try await engine.start()
      if let cloud {
        let engine = engine
        engine.syncEngines.withValue {
          $0 = SyncEngines(
            private: MockSyncEngine(
              database: cloud.engine.private.database, parentSyncEngine: engine, state: MockSyncEngineState()),
            shared: MockSyncEngine(
              database: cloud.engine.shared.database, parentSyncEngine: engine, state: MockSyncEngineState()))
        }
      }
    }

    func send() async throws {
      try await engine.private.sendChanges(CKSyncEngine.SendChangesOptions())
      while !engine.private.state.pendingRecordZoneChanges.isEmpty {
        try await engine.private.sendChanges(CKSyncEngine.SendChangesOptions())
      }
    }
    func fetch() async throws { try await engine.private.fetchChanges(CKSyncEngine.FetchChangesOptions()) }
  }

  /// Both devices online: everything pending goes up, everything new comes down, on both sides.
  static func sync(_ a: Device, _ b: Device) async throws {
    for _ in 0..<2 {
      try await a.send()
      try await b.fetch()
      try await b.send()
      try await a.fetch()
    }
  }

  static func at<T>(_ time: Int64, _ operation: () async throws -> T) async rethrows -> T {
    try await withDependencies { $0.currentTime.now = time } operation: { try await operation() }
  }

  struct World {
    var ipad: Device
    var phone: Device
    var party: UUID
    var trip: Trip
    var idea: Idea
    var regions: [MapRegion]
  }

  static func makeWorld() async throws -> World {
    let clock = LockIsolated<Int64>(0)
    let ipad = try await at(1) { try await Device(clock: clock, cloud: nil) }
    let phone = try await at(1) { try await Device(clock: clock, cloud: ipad) }
    let seeded = try await at(10) {
      try await ipad.database.write { db -> (UUID, Trip, Idea, [MapRegion]) in
        let party = try TravelParty.ensureDefault(in: db)
        let trip = try Trip.create(name: "Trip", lengthInDays: 5, in: db)
        let idea = Idea(id: UUID(), name: "Bistro", notes: "old notes", travelPartyID: party.id)
        try Idea.insert { Idea.Draft(idea) }.execute(db)
        let regions = ["North", "South"].map {
          MapRegion(id: UUID(), name: $0, centerLatitude: 1, centerLongitude: 1,
            latitudeDelta: 1, longitudeDelta: 1, travelPartyID: party.id)
        }
        for region in regions { try MapRegion.insert { region }.execute(db) }
        return (party.id, trip, idea, regions)
      }
    }
    try await at(20) { try await sync(ipad, phone) }
    let arrived = try await phone.database.read { db in
      (try Trip.fetchCount(db), try Idea.fetchCount(db), try MapRegion.fetchCount(db))
    }
    #expect(arrived == (1, 1, 2), "harness: the seed must reach the phone")
    return World(ipad: ipad, phone: phone, party: seeded.0, trip: seeded.1, idea: seeded.2, regions: seeded.3)
  }

  @Test func convergingTwoPartiesKeepsStopsOnTheOtherDevice() async throws {
    let w = try await Self.makeWorld()
    // A second party with content: a device that made a trip before its first sync. Higher ID, so it loses.
    let stray = UUID(uuidString: "FFFFFFFF-FFFF-4FFF-BFFF-FFFFFFFFFFFF")!
    let stopID = try await Self.at(30) {
      try await w.phone.database.write { db -> UUID in
        try TravelParty.insert { TravelParty.Draft(TravelParty(id: stray)) }.execute(db)
        let trip = Trip(id: UUID(), name: "Stray trip", lengthInDays: 3, travelPartyID: stray)
        try Trip.insert { Trip.Draft(trip) }.execute(db)
        let idea = Idea(id: UUID(), name: "Stray idea", travelPartyID: stray)
        try Idea.insert { Idea.Draft(idea) }.execute(db)
        return try TripIdea.pull(ideaID: idea.id, into: trip.id, in: db).id
      }
    }
    try await Self.at(40) { try await Self.sync(w.ipad, w.phone) }
    #expect(try await w.ipad.database.read { db in try TripIdea.find(stopID).fetchOne(db) } != nil, "setup: stop on iPad")
    // iPad converges; the phone only receives.
    try await Self.at(50) {
      _ = try await w.ipad.database.write { db in try TravelParty.ensureDefault(in: db) }
      try await w.ipad.send()
      try await w.phone.fetch()
    }
    for (name, device) in [("ipad", w.ipad), ("phone", w.phone)] {
      let (parties, trips, stop) = try await device.database.read { db in
        (try TravelParty.fetchCount(db), try Trip.fetchCount(db), try TripIdea.find(stopID).fetchOne(db))
      }
      #expect(parties == 1, "\(name)")
      #expect(trips == 2, "\(name)")
      #expect(stop != nil, "\(name) lost the stop")
    }
  }

  @Test func enrichmentCleanupConvergesAcrossDevices() async throws {
    let w = try await Self.makeWorld()
    let ideaID = w.idea.id
    let ids = (0..<3).map { _ in UUID() }.sorted { $0.uuidString < $1.uuidString }
    let ratingIDs = (0..<3).map { _ in UUID() }.sorted { $0.uuidString < $1.uuidString }
    for device in [w.ipad, w.phone] {
      try await Self.at(30) {
        try await device.database.write { db in
          for (index, id) in ids.enumerated() {
            let photo = ImageAsset(id: id, ideaID: ideaID, display: Data([1]), thumbnail: Data([2]),
              sourceURL: "https://example.com/photo", sortRank: index, isHeader: index == 2)
            try ImageAsset.insert { photo }.execute(db)
            let rating = IdeaEvaluation(id: ratingIDs[index], travelPartyID: w.party, ideaID: ideaID,
              sourceName: "Guide", kind: .stars, nativeValueText: "Three", nativeDisplay: "★★★",
              recordedAt: Date(timeIntervalSince1970: 0), confidence: .official, staleness: .current,
              summary: index == 2 ? "Details" : nil)
            try IdeaEvaluation.insert { rating }.execute(db)
          }
        }
      }
    }
    for device in [w.ipad, w.phone] {
      try await Self.at(50) {
        let counts = try await device.database.write { db in try EnrichmentCleanup.run(in: db) }
        #expect(counts.photos == 2 && counts.evaluations == 2)
      }
    }
    try await Self.at(60) { try await Self.sync(w.ipad, w.phone) }
    for device in [w.ipad, w.phone] {
      let (photos, ratings) = try await device.database.read { db in
        (try ImageAsset.where { $0.ideaID.eq(ideaID) }.fetchAll(db),
         try IdeaEvaluation.where { $0.ideaID.eq(ideaID) }.fetchAll(db))
      }
      #expect(photos.map(\.id) == [ids[0]])
      #expect(photos.first?.isHeader == true)
      #expect(ratings.map(\.id) == [ratingIDs[0]])
      #expect(ratings.first?.summary == "Details")
      let counts = try await device.database.write { db in try EnrichmentCleanup.run(in: db) }
      #expect(counts.photos == 0 && counts.evaluations == 0)
    }
    // The phone has two copies of a new photo; the iPad has only the survivor.
    let subsetID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
    try await Self.at(70) {
      for device in [w.ipad, w.phone] {
        try await device.database.write { db in
          try ImageAsset.insert {
            ImageAsset(id: subsetID, ideaID: ideaID, display: Data([1]), thumbnail: Data([2]),
              sourceURL: "https://example.com/other")
          }.execute(db)
          if device === w.phone {
            try ImageAsset.insert {
              ImageAsset(id: UUID(), ideaID: ideaID, display: Data([1]), thumbnail: Data([2]),
                sourceURL: "https://example.com/other")
            }.execute(db)
          }
        }
      }
      let counts = try await w.phone.database.write { db in try EnrichmentCleanup.run(in: db) }
      #expect(counts.photos == 1)
      let retained = try await w.phone.database.read { db in try ImageAsset.find(subsetID).fetchOne(db) }
      #expect(retained != nil)
    }
    try await Self.at(80) { try await Self.sync(w.ipad, w.phone) }
    for device in [w.ipad, w.phone] {
      let photos = try await device.database.read { db in
        try ImageAsset.where { $0.ideaID.eq(ideaID) }.fetchAll(db)
      }
      #expect(photos.filter { $0.sourceURL == "https://example.com/other" }.map(\.id) == [subsetID])
    }
  }

  @Test func cleanupOnADeviceMissingTheLowestCopyStillConverges() async throws {
    let w = try await Self.makeWorld()
    let ideaID = w.idea.id
    let ids = (1...3).map { UUID(uuidString: "00000000-0000-0000-0000-00000000000\($0)")! }
    func insert(_ id: UUID, on device: Device) async throws {
      try await device.database.write { db in
        try ImageAsset.insert {
          ImageAsset(id: id, ideaID: ideaID, display: Data([1]), thumbnail: Data([2]),
            sourceURL: "https://example.com/photo", isHeader: true)
        }.execute(db)
      }
    }
    func photos(on device: Device) async throws -> [ImageAsset] {
      try await device.database.read { db in try ImageAsset.where { $0.ideaID.eq(ideaID) }.fetchAll(db) }
    }
    // Both devices hold the two higher copies. Only the iPad has the lowest, not sent yet.
    try await Self.at(30) {
      for id in ids.dropFirst() { try await insert(id, on: w.ipad) }
      try await Self.sync(w.ipad, w.phone)
    }
    try await Self.at(40) { try await insert(ids[0], on: w.ipad) }
    #expect(Set(try await photos(on: w.phone).map(\.id)) == Set(ids.dropFirst()), "setup: the phone's subset")

    try await Self.at(50) {
      _ = try await w.phone.database.write { db in try EnrichmentCleanup.run(in: db) }
    }
    #expect(try await photos(on: w.phone).map(\.id) == [ids[1]])
    try await Self.at(60) { try await Self.sync(w.ipad, w.phone) }
    for device in [w.ipad, w.phone] {
      #expect(Set(try await photos(on: device).map(\.id)) == Set(ids.prefix(2)))
    }

    try await Self.at(70) {
      _ = try await w.ipad.database.write { db in try EnrichmentCleanup.run(in: db) }
      try await Self.sync(w.ipad, w.phone)
    }
    for device in [w.ipad, w.phone] {
      let kept = try await photos(on: device)
      #expect(kept.map(\.id) == [ids[0]])
      #expect(kept.first?.isHeader == true)
    }
  }

  @Test func control_columnMergeWorksWhenNoFormIsOpen() async throws {
    let w = try await Self.makeWorld()
    let id = w.idea.id
    try await Self.at(30) {
      try await w.phone.database.write { db in try Idea.find(id).update { $0.notes = "Wendy's notes" }.execute(db) }
    }
    try await Self.at(31) {
      try await w.ipad.database.write { db in try Idea.find(id).update { $0.phone = #bind("555") }.execute(db) }
    }
    try await Self.at(40) { try await Self.sync(w.ipad, w.phone) }
    for device in [w.ipad, w.phone] {
      let idea = try await device.database.read { db in try Idea.find(id).fetchOne(db) }
      #expect(idea?.notes == "Wendy's notes")
      #expect(idea?.phone == "555")
    }
  }

  @Test func staleIdeaFormPreservesOtherDevicesNotes() async throws {
    let w = try await Self.makeWorld()
    let id = w.idea.id
    let opened = try await w.ipad.database.read { db in try #require(try Idea.find(id).fetchOne(db)) }
    try await Self.at(30) {
      try await w.phone.database.write { db in try Idea.find(id).update { $0.notes = "Wendy's notes" }.execute(db) }
    }
    try await Self.at(40) { try await Self.sync(w.ipad, w.phone) }
    #expect(try await w.ipad.database.read { db in try Idea.find(id).fetchOne(db)?.notes } == "Wendy's notes")
    try await Self.at(50) {
      try await w.ipad.database.write { db in
        var draft = Idea.Draft(opened)
        draft.phone = "555"
        try Idea.save(draft, tagNames: [], opened: Idea.Draft(opened), openedTagIDs: [:], in: db)
      }
    }
    try await Self.at(60) { try await Self.sync(w.ipad, w.phone) }
    let onPhone = try await w.phone.database.read { db in try Idea.find(id).fetchOne(db) }
    #expect(onPhone?.phone == "555")
    #expect(onPhone?.notes == "Wendy's notes")
  }

  @Test func staleTripFormPreservesOtherDevicesChanges() async throws {
    let w = try await Self.makeWorld()
    let id = w.trip.id
    let opened = try await w.ipad.database.read { db in try #require(try Trip.find(id).fetchOne(db)) }
    try await Self.at(30) {
      try await w.phone.database.write { db in
        try Trip.setLength(9, tripID: id, in: db)
        try Trip.setHeaderImage(
          TripHeaderImage(url: "https://example.com/a.jpg", color: nil, photographerName: nil, photographerUsername: nil),
          tripID: id, in: db)
      }
    }
    try await Self.at(40) { try await Self.sync(w.ipad, w.phone) }
    try await Self.at(50) {
      try await w.ipad.database.write { db in
        var draft = Trip.Draft(opened)
        draft.name = "Renamed"
        try Trip.update(draft, certainty: opened.certainty, opened: Trip.Draft(opened), in: db)
      }
    }
    try await Self.at(60) { try await Self.sync(w.ipad, w.phone) }
    let onPhone = try await w.phone.database.read { db in try Trip.find(id).fetchOne(db) }
    #expect(onPhone?.name == "Renamed")
    #expect(onPhone?.lengthInDays == 9)
    #expect(onPhone?.headerImageURL == "https://example.com/a.jpg")
  }

  @Test func staleStopEditorPreservesBooking() async throws {
    let w = try await Self.makeWorld()
    let stop = try await Self.at(30) {
      try await w.ipad.database.write { db in try TripIdea.pull(ideaID: w.idea.id, into: w.trip.id, in: db) }
    }
    try await Self.at(31) { try await Self.sync(w.ipad, w.phone) }
    try await Self.at(32) {
      try await w.phone.database.write { db in
        try TripIdea.setBookingDetails(confirmationNumber: "ABC123", bookingURL: nil, partySize: 2, stopID: stop.id, in: db)
        try TripIdea.setPinnedReservation(ReservationPin(date: Date(timeIntervalSince1970: 2_000_000)), stopID: stop.id, in: db)
      }
    }
    try await Self.at(33) { try await Self.sync(w.ipad, w.phone) }
    try await Self.at(34) {
      try await w.ipad.database.write { db in
        var draft = stop
        draft.inlineNote = "window table"
        try TripIdea.saveEditor(opened: stop, draft: draft, editPin: true, in: db)
      }
    }
    try await Self.at(35) { try await Self.sync(w.ipad, w.phone) }
    let onPhone = try await w.phone.database.read { db in try TripIdea.find(stop.id).fetchOne(db) }
    #expect(onPhone?.inlineNote == "window table")
    #expect(onPhone?.confirmationNumber == "ABC123")
    #expect(onPhone?.pinnedDate == Date(timeIntervalSince1970: 2_000_000))
  }

  @Test func tagsAndRegionsMergeAsDeltas() async throws {
    let w = try await Self.makeWorld()
    let ideaID = w.idea.id
    let tripID = w.trip.id
    let (oldTag, newTag) = try await w.ipad.database.write { db in
      let old = try Tag.findOrCreate(named: "Old", in: db).id
      let new = try Tag.findOrCreate(named: "New", in: db).id
      try IdeaTag.add(tagID: old, to: ideaID, in: db)
      try TripRegion.setRegions([w.regions[0].id], forTrip: tripID, in: db)
      return (old, new)
    }
    try await Self.at(30) { try await Self.sync(w.ipad, w.phone) }
    try await Self.at(31) {
      try await w.phone.database.write { db in
        try IdeaTag.add(tagID: newTag, to: ideaID, in: db)
        try TripRegion.setRegions(Set(w.regions.map(\.id)), forTrip: tripID, in: db)
      }
    }
    try await Self.at(32) { try await Self.sync(w.ipad, w.phone) }
    try await Self.at(33) {
      try await w.ipad.database.write { db in
        try Idea.save(Idea.Draft(w.idea), tagNames: [], opened: Idea.Draft(w.idea),
          openedTagIDs: ["Old": [oldTag]], in: db)
        try TripRegion.setRegions(
          mergeSelection(opened: [w.regions[0].id], draft: [],
            current: Set(try TripRegion.regionIDs(forTrip: tripID, in: db))),
          forTrip: tripID, in: db)
      }
    }
    try await Self.at(34) { try await Self.sync(w.ipad, w.phone) }
    let (tags, regions) = try await w.phone.database.read { db in
      (try IdeaTag.where { $0.ideaID.eq(ideaID) }.fetchAll(db).map(\.tagID),
       try TripRegion.regionIDs(forTrip: tripID, in: db))
    }
    #expect(Set(tags) == [newTag])
    #expect(!tags.contains(oldTag))
    #expect(Set(regions) == [w.regions[1].id])
  }

  @Test func stayNotePreservesConfirmation() async throws {
    let w = try await Self.makeWorld()
    let stay = try await Self.at(30) {
      try await w.ipad.database.write { db -> TripStay in
        let id = try TripStay.create(tripID: w.trip.id, ideaID: w.idea.id,
          checkInDay: 1, checkOutDay: 3, in: db)
        return try #require(try TripStay.find(id).fetchOne(db))
      }
    }
    try await Self.at(31) { try await Self.sync(w.ipad, w.phone) }
    try await Self.at(32) {
      try await w.phone.database.write { db in
        try TripStay.setBookingDetails(confirmationNumber: "HOTEL", bookingURL: nil, stayID: stay.id, in: db)
      }
    }
    try await Self.at(33) { try await Self.sync(w.ipad, w.phone) }
    try await Self.at(34) {
      try await w.ipad.database.write { db in
        var draft = stay
        draft.inlineNote = "Quiet room"
        try TripStay.saveEditor(opened: stay, draft: draft, in: db)
      }
    }
    try await Self.at(35) { try await Self.sync(w.ipad, w.phone) }
    let result = try await w.phone.database.read { db in try TripStay.find(stay.id).fetchOne(db) }
    #expect(result?.inlineNote == "Quiet room")
    #expect(result?.confirmationNumber == "HOTEL")
  }

  @Test func unchangedStartDoesNotRederivePins() async throws {
    let w = try await Self.makeWorld()
    let date = Date(timeIntervalSince1970: 1_900_000_000)
    let later = date.addingTimeInterval(86400)
    let trip = try await w.ipad.database.write { db -> Trip in
      try Trip.update(Trip.Draft(w.trip), certainty: .dated(start: date), in: db)
      return try #require(try Trip.find(w.trip.id).fetchOne(db))
    }
    let stop = try await w.ipad.database.write { db in
      let stop = try TripIdea.pull(ideaID: w.idea.id, into: trip.id, in: db)
      try TripIdea.setPinnedReservation(ReservationPin(date: later), stopID: stop.id, in: db)
      return stop
    }
    try await Self.sync(w.ipad, w.phone)
    try await w.phone.database.write { db in
      try Trip.update(Trip.Draft(trip), certainty: .dated(start: later), in: db)
    }
    try await Self.sync(w.ipad, w.phone)
    // A legacy or independently edited day differs from the pin's derived day.
    try await w.ipad.database.write { db in
      try TripIdea.find(stop.id).update { $0.dayNumber = #bind(42) }.execute(db)
    }
    let before = try await w.ipad.database.read { db in try TripIdea.find(stop.id).fetchOne(db)?.dayNumber }
    #expect(before == 42)
    try await w.ipad.database.write { db in
      var draft = Trip.Draft(trip)
      draft.name = "New name"
      try Trip.update(draft, certainty: trip.certainty, opened: Trip.Draft(trip), in: db)
    }
    let (updated, after) = try await w.ipad.database.read { db in
      (try Trip.find(trip.id).fetchOne(db), try TripIdea.find(stop.id).fetchOne(db)?.dayNumber)
    }
    #expect(updated?.startDate == later)
    #expect(after == before)
  }
  @Test func removingTagSurvivesPeerRename() async throws {
    let w = try await Self.makeWorld()
    let tag = try await w.ipad.database.write { db in
      let tag = try Tag.findOrCreate(named: "Old", in: db)
      try IdeaTag.add(tagID: tag.id, to: w.idea.id, in: db)
      return tag
    }
    try await Self.sync(w.ipad, w.phone)
    try await w.phone.database.write { db in
      try Tag.find(tag.id).update { $0.name = "New" }.execute(db)
    }
    let other = try await w.phone.database.write { db in
      let other = try Tag.findOrCreate(named: "Other", in: db)
      try IdeaTag.add(tagID: other.id, to: w.idea.id, in: db)
      return other
    }
    try await Self.sync(w.ipad, w.phone)
    _ = try await w.ipad.database.write { db in
      try Idea.save(Idea.Draft(w.idea), tagNames: [], opened: Idea.Draft(w.idea),
        openedTagIDs: ["Old": [tag.id]], in: db)
    }
    try await Self.sync(w.ipad, w.phone)
    let ids = try await w.phone.database.read { db in
      try IdeaTag.where { $0.ideaID.eq(w.idea.id) }.fetchAll(db).map(\.tagID)
    }
    #expect(Set(ids) == [other.id])
  }

  @Test func concurrentSomedayTransitionKeepsAssignedRank() async throws {
    let w = try await Self.makeWorld()
    let date = Date(timeIntervalSince1970: 1_900_000_000)
    try await w.ipad.database.write { db in
      try Trip.update(Trip.Draft(w.trip), certainty: .dated(start: date), in: db)
    }
    try await Self.sync(w.ipad, w.phone)
    let opened = try await w.ipad.database.read { db in try #require(try Trip.find(w.trip.id).fetchOne(db)) }
    try await w.phone.database.write { db in
      try Trip.update(Trip.Draft(opened), certainty: .someday(rank: 0), in: db)
      try Trip.find(opened.id).update { $0.somedayRank = #bind(5) }.execute(db)
    }
    try await Self.sync(w.ipad, w.phone)
    try await w.ipad.database.write { db in
      try Trip.update(Trip.Draft(opened), certainty: .someday(rank: 0), opened: Trip.Draft(opened), in: db)
    }
    let rank = try await w.ipad.database.read { db in try Trip.find(opened.id).fetchOne(db)?.somedayRank }
    #expect(rank == 5)
  }

  @Test func mealDateOnlyEditSavesBothOpeningFields() async throws {
    let w = try await Self.makeWorld()
    let date = Date(timeIntervalSince1970: 1_900_000_000)
    let opened = try await w.ipad.database.write { db -> TripIdea in
      let stop = try TripIdea.pull(ideaID: w.idea.id, into: w.trip.id, in: db)
      try TripIdea.find(stop.id).update {
        $0.bookingOpensAt = #bind(date)
        $0.bookingOpensForDate = #bind("2030-04-10")
      }.execute(db)
      return try #require(try TripIdea.find(stop.id).fetchOne(db))
    }
    try await Self.sync(w.ipad, w.phone)
    try await w.phone.database.write { db in
      try TripIdea.find(opened.id).update { $0.bookingOpensAt = #bind(date.addingTimeInterval(60)) }.execute(db)
    }
    try await Self.sync(w.ipad, w.phone)
    try await w.ipad.database.write { db in
      var draft = opened
      draft.bookingOpensForDate = "2030-04-11"
      try TripIdea.saveEditor(opened: opened, draft: draft, editPin: false, in: db)
    }
    let saved = try await w.ipad.database.read { db in try #require(try TripIdea.find(opened.id).fetchOne(db)) }
    #expect(saved.bookingOpensAt == date)
    #expect(saved.bookingOpensForDate == "2030-04-11")
  }

  @Test func removingDuplicateTagsSurvivesConvergence() async throws {
    let w = try await Self.makeWorld()
    let losingID = UUID(uuidString: "FFFFFFFF-FFFF-4FFF-BFFF-FFFFFFFFFFFF")!
    let winningID = UUID(uuidString: "00000000-0000-4000-8000-000000000001")!
    try await w.ipad.database.write { db in
      try Tag.insert { Tag.Draft(Tag(id: losingID, name: "Patio", travelPartyID: w.party)) }.execute(db)
      try IdeaTag.add(tagID: losingID, to: w.idea.id, in: db)
    }
    try await w.ipad.database.write { db in
      try Tag.insert { Tag.Draft(Tag(id: winningID, name: "Patio", travelPartyID: w.party)) }.execute(db)
    }
    _ = try await w.ipad.database.write { db in
      try Idea.save(Idea.Draft(w.idea), tagNames: ["Outdoor"], opened: Idea.Draft(w.idea),
        openedTagIDs: ["Patio": [losingID]], in: db)
    }
    let tags = try await w.ipad.database.read { db in
      try IdeaTag.where { $0.ideaID.eq(w.idea.id) }.fetchAll(db).compactMap { try Tag.find($0.tagID).fetchOne(db)?.name }
    }
    #expect(tags == ["Outdoor"])
  }

  @Test func unchangedTagsDoNotConvergeUnrelatedRows() async throws {
    let w = try await Self.makeWorld()
    let (first, second) = try await w.ipad.database.write { db -> (UUID, UUID) in
      let first = UUID()
      let second = UUID()
      try Tag.insert { Tag.Draft(Tag(id: first, name: "Patio", travelPartyID: w.party)) }.execute(db)
      try Tag.insert { Tag.Draft(Tag(id: second, name: "patio", travelPartyID: w.party)) }.execute(db)
      try IdeaTag.add(tagID: first, to: w.idea.id, in: db)
      return (first, second)
    }
    _ = try await w.ipad.database.write { db in
      try Idea.save(Idea.Draft(w.idea), tagNames: ["Patio"], opened: Idea.Draft(w.idea),
        openedTagIDs: ["Patio": [first]], in: db)
    }
    let ids = try await w.ipad.database.read { db in try Tag.all.fetchAll(db).map(\.id) }
    #expect(Set(ids) == [first, second])
  }

  @Test func removalOnlyRemovesNewlySyncedDuplicate() async throws {
    let w = try await Self.makeWorld()
    let first = try await w.ipad.database.write { db -> UUID in
      let tag = Tag(id: UUID(), name: "Patio", travelPartyID: w.party)
      try Tag.insert { Tag.Draft(tag) }.execute(db)
      try IdeaTag.add(tagID: tag.id, to: w.idea.id, in: db)
      return tag.id
    }
    try await Self.sync(w.ipad, w.phone)
    try await w.phone.database.write { db in
      let tag = Tag(id: UUID(), name: "patio", travelPartyID: w.party)
      try Tag.insert { Tag.Draft(tag) }.execute(db)
      try IdeaTag.add(tagID: tag.id, to: w.idea.id, in: db)
    }
    try await Self.sync(w.ipad, w.phone)
    _ = try await w.ipad.database.write { db in
      try Idea.save(Idea.Draft(w.idea), tagNames: [], opened: Idea.Draft(w.idea),
        openedTagIDs: ["Patio": [first]], in: db)
    }
    try await Self.sync(w.ipad, w.phone)
    let count = try await w.phone.database.read { db in
      try IdeaTag.where { $0.ideaID.eq(w.idea.id) }.fetchCount(db)
    }
    #expect(count == 0)
  }

  @Test func removingRenamedTagPreservesNewTagWithOldName() async throws {
    let w = try await Self.makeWorld()
    let original = try await w.ipad.database.write { db in
      let tag = try Tag.findOrCreate(named: "Patio", in: db)
      try IdeaTag.add(tagID: tag.id, to: w.idea.id, in: db)
      return tag
    }
    try await Self.sync(w.ipad, w.phone)
    let replacement = try await w.phone.database.write { db in
      _ = try Tag.rename(original.id, to: "Terrace", in: db)
      let tag = try Tag.findOrCreate(named: "Patio", in: db)
      try IdeaTag.add(tagID: tag.id, to: w.idea.id, in: db)
      return tag
    }
    try await Self.sync(w.ipad, w.phone)
    _ = try await w.ipad.database.write { db in
      try Idea.save(Idea.Draft(w.idea), tagNames: [], opened: Idea.Draft(w.idea),
        openedTagIDs: ["Patio": [original.id]], in: db)
    }
    let ids = try await w.ipad.database.read { db in
      try IdeaTag.where { $0.ideaID.eq(w.idea.id) }.fetchAll(db).map(\.tagID)
    }
    #expect(Set(ids) == [replacement.id])
  }

  @Test func removalHandlesOneRenamedAndOneMergedDuplicate() async throws {
    let w = try await Self.makeWorld()
    let (a, b) = try await w.ipad.database.write { db -> (UUID, UUID) in
      let a = Tag(id: UUID(), name: "Patio", travelPartyID: w.party)
      let b = Tag(id: UUID(), name: "Patio", travelPartyID: w.party)
      for tag in [a, b] {
        try Tag.insert { Tag.Draft(tag) }.execute(db)
        try IdeaTag.add(tagID: tag.id, to: w.idea.id, in: db)
      }
      return (a.id, b.id)
    }
    try await w.phone.database.write { db in
      try Tag.find(a).update { $0.name = "Terrace" }.execute(db)
      let c = Tag(id: UUID(), name: "Patio", travelPartyID: w.party)
      try Tag.insert { Tag.Draft(c) }.execute(db)
      try IdeaTag.where { $0.tagID.eq(b) }.update { $0.tagID = #bind(c.id) }.execute(db)
      try Tag.find(b).delete().execute(db)
    }
    try await Self.sync(w.ipad, w.phone)
    _ = try await w.ipad.database.write { db in
      try Idea.save(Idea.Draft(w.idea), tagNames: [], opened: Idea.Draft(w.idea),
        openedTagIDs: ["Patio": [a, b]], in: db)
    }
    let count = try await w.ipad.database.read { db in
      try IdeaTag.where { $0.ideaID.eq(w.idea.id) }.fetchCount(db)
    }
    #expect(count == 0)
  }

  // MARK: a day's region

  @Test func sameDayRegionSetOnTwoDevicesConverges() async throws {
    let w = try await Self.makeWorld()
    let (tripID, regions) = (w.trip.id, w.regions)
    // Both shape the trip before their changes reach each other (TripPlanningModel.persistSketch).
    for (device, region, time) in [(w.ipad, regions[0], Int64(30)), (w.phone, regions[1], 31)] {
      try await Self.at(time) {
        try await device.database.write { db in
          var sketch = TripSketch(lengthInDays: 5, dayRegions: [])
          sketch.assign(region.id, toDays: 1...2)
          try TripDayRegion.replaceAssignments(sketch.assignments(), forTrip: tripID, in: db)
        }
      }
    }
    try await Self.at(40) { try await Self.sync(w.ipad, w.phone) }
    func rows(_ device: Device) async throws -> [TripDayRegion] {
      try await device.database.read { db in try TripDayRegion.all.fetchAll(db).filter { $0.dayNumber == 1 } }
    }
    func shown(_ rows: [TripDayRegion]) -> (header: UUID?, sketch: UUID?) {
      let plan = TripPlan(entries: [], ideasByID: [:], lengthInDays: 5, dayRegions: rows,
        regionsByID: Dictionary(uniqueKeysWithValues: regions.map { ($0.id, $0) }))
      return (plan.region(forDay: 1)?.id, TripSketch(lengthInDays: 5, dayRegions: rows).dayRegionIDs[0])
    }
    let ipad = try await rows(w.ipad)
    let phone = try await rows(w.phone)
    #expect(ipad.count == 1)
    #expect(phone.count == 1)
    #expect(Set(ipad.map(\.id)) == Set(phone.map(\.id)), "fully synced: same rows on both")
    #expect(shown(ipad).header == shown(phone).header, "the two devices show different regions for day 1")
    #expect(shown(ipad).header == shown(ipad).sketch, "itinerary and Shape Trip disagree on one device")
  }

  /// One device edits day 1, the other day 5: both edits are kept, one row a day.
  @Test func editingDifferentDaysKeepsBothEdits() async throws {
    let w = try await Self.makeWorld()
    let (tripID, regions) = (w.trip.id, w.regions)
    try await Self.at(25) {
      try await w.ipad.database.write { db in
        var sketch = TripSketch(lengthInDays: 5, dayRegions: [])
        sketch.assign(regions[0].id, toDays: 1...5)
        try TripDayRegion.replaceAssignments(sketch.assignments(), forTrip: tripID, in: db)
      }
    }
    try await Self.at(26) { try await Self.sync(w.ipad, w.phone) }
    for (device, day, time) in [(w.ipad, 1, Int64(30)), (w.phone, 5, 31)] {
      try await Self.at(time) {
        try await device.database.write { db in
          let current = try TripDayRegion.where { $0.tripID.eq(tripID) }.fetchAll(db)
          var sketch = TripSketch(lengthInDays: 5, dayRegions: current)
          sketch.assign(regions[1].id, toDays: day...day)
          try TripDayRegion.replaceAssignments(sketch.assignments(), forTrip: tripID, in: db)
        }
      }
    }
    try await Self.at(40) { try await Self.sync(w.ipad, w.phone) }
    for (name, device) in [("iPad", w.ipad), ("phone", w.phone)] {
      let rows = try await device.database.read { db in try TripDayRegion.all.fetchAll(db) }
      let plan = TripPlan(entries: [], ideasByID: [:], lengthInDays: 5, dayRegions: rows,
        regionsByID: Dictionary(uniqueKeysWithValues: regions.map { ($0.id, $0) }))
      #expect(rows.count == 5, "\(name)")
      #expect((1...5).map { plan.region(forDay: $0)?.name } == ["South", "North", "North", "North", "South"], "\(name)")
    }
  }

  // MARK: region photo

  @Test func regionPhotoPickedOnTwoDevicesShowsTheSamePhoto() async throws {
    let w = try await Self.makeWorld()
    let regionID = w.regions[0].id
    for (device, url, time) in [(w.ipad, "ipad", Int64(30)), (w.phone, "phone", 31)] {
      try await Self.at(time) {
        _ = try await device.database.write { db in
          try RegionImage.set(regionID: regionID, display: Data(url.utf8), thumbnail: Data(url.utf8),
            sourceURL: url, in: db)
        }
      }
    }
    try await Self.at(40) { try await Self.sync(w.ipad, w.phone) }
    for device in [w.ipad, w.phone] {
      let rows = try await device.database.read { db in
        try RegionImage.where { $0.regionID.eq(regionID) }.fetchAll(db)
      }
      #expect(rows.count == 2, "each pick is a whole row until the next pick clears them")
    }
    let ipad = try await w.ipad.database.read { db in try RegionImage.image(forRegion: regionID, in: db)?.sourceURL }
    let phone = try await w.phone.database.read { db in try RegionImage.image(forRegion: regionID, in: db)?.sourceURL }
    #expect(ipad != nil)
    #expect(ipad == phone)
  }

  // MARK: pulled twice

  @Test func ideaPulledOnTwoDevicesIsOnTheTripOnce() async throws {
    let w = try await Self.makeWorld()
    let (tripID, ideaID) = (w.trip.id, w.idea.id)
    for (device, time) in [(w.ipad, Int64(30)), (w.phone, 31)] {
      try await Self.at(time) {
        _ = try await device.database.write { db in try TripIdea.pull(ideaID: ideaID, into: tripID, in: db) }
      }
    }
    try await Self.at(40) { try await Self.sync(w.ipad, w.phone) }
    let entries = try await w.ipad.database.read { db in try TripIdea.where { $0.tripID.eq(tripID) }.fetchAll(db) }
    #expect(TripIdea.considering(entries).count == 1)
    // Then one person removes it from the trip from Ideas ("Clear").
    try await Self.at(50) {
      try await w.ipad.database.write { db in try TripIdea.remove(ideaID: ideaID, from: tripID, in: db) }
    }
    let left = try await w.ipad.database.read { db in try TripIdea.where { $0.tripID.eq(tripID) }.fetchCount(db) }
    #expect(left == 0)
  }

  @Test func pulledIdeaCanBeRemovedAndPulledAgainOnTheOtherDevice() async throws {
    let w = try await Self.makeWorld()
    let (tripID, ideaID) = (w.trip.id, w.idea.id)
    _ = try await Self.at(30) {
      try await w.ipad.database.write { db in try TripIdea.pull(ideaID: ideaID, into: tripID, in: db) }
    }
    try await Self.at(31) { try await Self.sync(w.ipad, w.phone) }
    try await Self.at(40) {
      try await w.phone.database.write { db in try TripIdea.remove(ideaID: ideaID, from: tripID, in: db) }
    }
    try await Self.at(41) { try await Self.sync(w.ipad, w.phone) }
    _ = try await Self.at(50) {
      try await w.ipad.database.write { db in try TripIdea.pull(ideaID: ideaID, into: tripID, in: db) }
    }
    try await Self.at(51) { try await Self.sync(w.ipad, w.phone) }
    for device in [w.ipad, w.phone] {
      let count = try await device.database.read { db in
        try TripIdea.where { $0.tripID.eq(tripID) && $0.ideaID.eq(ideaID) }.fetchCount(db)
      }
      #expect(count == 1)
    }
  }

  @Test func clearedDayRegionCanBeAssignedOnTheOtherDevice() async throws {
    let w = try await Self.makeWorld()
    let tripID = w.trip.id
    let (north, south) = (w.regions[0].id, w.regions[1].id)
    try await Self.at(30) {
      try await w.ipad.database.write { db in try TripDayRegion.setRegion(north, forTrip: tripID, day: 1, in: db) }
    }
    try await Self.at(31) { try await Self.sync(w.ipad, w.phone) }
    try await Self.at(40) {
      try await w.phone.database.write { db in try TripDayRegion.setRegion(nil, forTrip: tripID, day: 1, in: db) }
    }
    try await Self.at(41) { try await Self.sync(w.ipad, w.phone) }
    try await Self.at(50) {
      try await w.ipad.database.write { db in try TripDayRegion.setRegion(south, forTrip: tripID, day: 1, in: db) }
    }
    try await Self.at(51) { try await Self.sync(w.ipad, w.phone) }
    for device in [w.ipad, w.phone] {
      let region = try await device.database.read { db in
        try TripDayRegion.regionID(forTrip: tripID, day: 1, in: db)
      }
      #expect(region == south)
    }
  }

  @Test func manualMichelinChangedOnTwoDevicesUsesOneRow() async throws {
    let w = try await Self.makeWorld()
    let ideaID = w.idea.id
    for (device, time) in [(w.ipad, Int64(30)), (w.phone, 31)] {
      try await Self.at(time) {
        try await device.database.write { db in
          try IdeaEvaluation.setManualMichelin(.stars(2), for: ideaID, in: db)
        }
      }
    }
    try await Self.at(40) { try await Self.sync(w.ipad, w.phone) }
    for device in [w.ipad, w.phone] {
      let rows = try await device.database.read { db in try IdeaEvaluation.manualMichelinRows(for: ideaID, in: db) }
      #expect(rows.count == 1)
      #expect(rows.first.flatMap(MichelinDistinction.init(evaluation:)) == .stars(2))
    }
  }

  // MARK: a pick stays whole

  /// Every order of two offline picks over an existing photo: the photo keeps its own credit, and
  /// the next pick leaves one row.
  @Test(arguments: [
    ["photos-a", "unsplash-b"], ["unsplash-b", "photos-a"], ["photos-a", "photos-b"],
    ["unsplash-a", "unsplash-b"], ["unsplash-same", "unsplash-b"],
  ], ["photos-old", "unsplash-same-old", nil])
  func concurrentPhotoPicksKeepTheirOwnCredit(picks: [String], before: String?) async throws {
    let w = try await Self.makeWorld()
    let regionID = w.regions[0].id
    @Sendable func credit(_ photo: String) -> String? {
      photo.hasPrefix("photos") ? nil : photo.hasPrefix("unsplash-same") ? "same" : photo
    }
    @Sendable func pick(_ photo: String, on device: Device) async throws {
      _ = try await device.database.write { db in
        try RegionImage.set(
          regionID: regionID, display: Data(photo.utf8), thumbnail: Data(photo.utf8),
          sourceURL: credit(photo) == nil ? nil : photo, photographerName: credit(photo),
          photographerUsername: credit(photo), in: db)
      }
    }
    if let before {
      try await Self.at(25) { try await pick(before, on: w.ipad) }
      try await Self.at(26) { try await Self.sync(w.ipad, w.phone) }
    }
    try await Self.at(30) { try await pick(picks[0], on: w.ipad) }
    try await Self.at(31) { try await pick(picks[1], on: w.phone) }
    try await Self.at(40) { try await Self.sync(w.ipad, w.phone) }
    var shown: [String] = []
    for device in [w.ipad, w.phone] {
      let image = try #require(
        try await device.database.read { db in try RegionImage.image(forRegion: regionID, in: db) })
      let photo = String(decoding: image.display, as: UTF8.self)
      #expect(image.photographerName == credit(photo))
      #expect(image.sourceURL == (credit(photo) == nil ? nil : photo))
      shown.append(photo)
    }
    #expect(shown[0] == shown[1])
    try await Self.at(50) { try await pick("photos-new", on: w.phone) }
    try await Self.at(51) { try await Self.sync(w.ipad, w.phone) }
    for device in [w.ipad, w.phone] {
      let rows = try await device.database.read { db in try RegionImage.all.fetchAll(db) }
      #expect(rows.map { String(decoding: $0.display, as: UTF8.self) } == ["photos-new"])
    }
  }

  /// Two different ratings picked offline: both devices show one of them, never a mix.
  @Test(arguments: [
    [MichelinDistinction.bibGourmand, .stars(2)], [.stars(2), .bibGourmand], [.guide, .stars(3)],
    [.stars(2), .stars(3)], [.keys(1), .stars(1)],
  ], [MichelinDistinction.stars(1), .bibGourmand, .none])
  func concurrentRatingsStayWhole(picks: [MichelinDistinction], before: MichelinDistinction) async throws {
    let w = try await Self.makeWorld()
    let ideaID = w.idea.id
    @Sendable func pick(_ rating: MichelinDistinction, on device: Device, at time: Double) async throws {
      try await device.database.write { db in
        try IdeaEvaluation.setManualMichelin(
          rating, for: ideaID, recordedAt: Date(timeIntervalSince1970: time), in: db)
      }
    }
    try await Self.at(25) { try await pick(before, on: w.ipad, at: 25) }
    try await Self.at(26) { try await Self.sync(w.ipad, w.phone) }
    try await Self.at(30) { try await pick(picks[0], on: w.ipad, at: 30) }
    try await Self.at(31) { try await pick(picks[1], on: w.phone, at: 31) }
    try await Self.at(40) { try await Self.sync(w.ipad, w.phone) }
    for device in [w.ipad, w.phone] {
      let rows = try await device.database.read { db in try IdeaEvaluation.all.fetchAll(db) }
      #expect(rows.allSatisfy { MichelinDistinction(evaluation: $0) != nil }, "a rating mixed two picks")
      let shown = IdeaEvaluation.evaluations(forIdea: ideaID, from: rows, knownIdeaIDs: [ideaID])
      // Picking the rating already stored writes nothing, so the other device's change wins.
      let expected = picks[1] == before ? picks[0] : picks[1]
      #expect(shown.map(MichelinDistinction.init(evaluation:)) == [expected], "the newer pick shows")
    }
    // Picking a value again after it was replaced brings its row back on both devices.
    try await Self.at(50) { try await pick(picks[0], on: w.phone, at: 50) }
    try await Self.at(51) { try await Self.sync(w.ipad, w.phone) }
    for device in [w.ipad, w.phone] {
      let rows = try await device.database.read { db in try IdeaEvaluation.all.fetchAll(db) }
      #expect(rows.map(MichelinDistinction.init(evaluation:)) == [picks[0]])
    }
  }

  @Test func reselectingAnExistingRatingConvergesAndEqualTimesUseLowestID() async throws {
    let w = try await Self.makeWorld()
    let ideaID = w.idea.id
    @Sendable func pick(_ rating: MichelinDistinction, on device: Device, time: Double) async throws {
      try await device.database.write { db in
        try IdeaEvaluation.setManualMichelin(rating, for: ideaID, recordedAt: Date(timeIntervalSince1970: time), in: db)
      }
    }
    try await Self.at(25) { try await pick(.stars(1), on: w.ipad, time: 25) }
    try await Self.at(26) { try await Self.sync(w.ipad, w.phone) }
    try await Self.at(30) { try await pick(.stars(2), on: w.ipad, time: 30) }
    try await Self.at(31) { try await pick(.stars(3), on: w.phone, time: 30) }
    try await Self.at(40) { try await Self.sync(w.ipad, w.phone) }
    let rows = try await w.ipad.database.read { db in try IdeaEvaluation.manualMichelinRows(for: ideaID, in: db) }
    #expect(rows.count == 2)
    #expect(rows.first?.id.uuidString == rows.map(\.id.uuidString).min())
    let winner = try #require(rows.first.flatMap(MichelinDistinction.init(evaluation:)))
    // Choosing the current winner leaves the other row alone.
    try await pick(winner, on: w.ipad, time: 41)
    let unchanged = try await w.ipad.database.read { db in try IdeaEvaluation.manualMichelinRows(for: ideaID, in: db) }
    #expect(unchanged == rows)
    for (device, time) in [(w.ipad, Int64(50)), (w.phone, 51)] {
      try await Self.at(time) { try await pick(.stars(1), on: device, time: 50) }
    }
    try await Self.at(60) { try await Self.sync(w.ipad, w.phone) }
    for device in [w.ipad, w.phone] {
      let saved = try await device.database.read { db in try IdeaEvaluation.manualMichelinRows(for: ideaID, in: db) }
      #expect(saved.map(MichelinDistinction.init(evaluation:)) == [.stars(1)])
    }
  }
}
