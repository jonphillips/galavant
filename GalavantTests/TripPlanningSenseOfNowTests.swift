import Dependencies
import DependenciesTestSupport
import Foundation
import GalavantAI
import GalavantSchema
import SQLiteData
import Synchronization
import Testing

@testable import Galavant

/// The planning surface's sense of *now* (the model half). `DayLensSeeding` and
/// the live-day derivation are tested purely in `GalavantSchema`; what this
/// covers is the wiring — that opening a trip that is underway actually moves the
/// canvas's day lens, and that a trip that isn't leaves it on "All".
@Suite(.dependencies { try $0.bootstrapDatabase() })
struct TripPlanningSenseOfNowTests {
  @Dependency(\.defaultDatabase) private var database

  private static let tripStart = Calendar.current.date(
    from: DateComponents(year: 2026, month: 8, day: 15))!

  /// Noon on a 1-based trip day, relative to `tripStart`.
  private static func noon(onDay day: Int) -> Date {
    let dayDate = Calendar.current.date(byAdding: .day, value: day - 1, to: tripStart)!
    return Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: dayDate)!
  }

  @Test
  func duplicateDayRegionsResolveTheSameTimeZoneInEitherOrder() async {
    let tripID = UUID()
    let north = MapRegion(id: UUID(), name: "North", centerLatitude: 1, centerLongitude: 1,
      latitudeDelta: 1, longitudeDelta: 1, travelPartyID: UUID())
    let south = MapRegion(id: UUID(), name: "South", centerLatitude: 2, centerLongitude: 1,
      latitudeDelta: 1, longitudeDelta: 1, travelPartyID: UUID())
    let winner = TripDayRegion(id: UUID(uuidString: "00000000-0000-4000-8000-000000000001")!,
      tripID: tripID, dayNumber: 1, regionID: north.id)
    let loser = TripDayRegion(id: UUID(uuidString: "FFFFFFFF-FFFF-4FFF-BFFF-FFFFFFFFFFFF")!,
      tripID: tripID, dayNumber: 1, regionID: south.id)
    for rows in [[winner, loser], [loser, winner]] {
      let zones = await TripDayTimeZoneResolution.resolve(
        days: [1], assignments: rows, overrides: [], regionsByID: [north.id: north, south.id: south],
        tripCentroid: nil, timeZoneAt: { latitude, _ in
          TimeZone(identifier: latitude == 1 ? "Europe/Paris" : "Europe/London")
        })
      #expect(zones[1]?.identifier == "Europe/Paris")
    }
  }

  /// The trip form shortens a trip without touching its day regions. Shape Trip shows a day it adds
  /// back as None, so the old region must not return under it.
  @Test @MainActor
  func lengtheningInShapeTripDoesNotBringBackAnOldRegion() async throws {
    let north = UUID()
    let tripID = try await database.write { db in
      let trip = try Trip.create(name: "Trip", lengthInDays: 5, in: db)
      try TripDayRegion.replaceAssignments([1: north, 5: north], forTrip: trip.id, in: db)
      try Trip.setLength(4, tripID: trip.id, in: db)
      return trip.id
    }
    let model = TripPlanningModel(tripID: tripID)
    let previous = TripSketch(
      lengthInDays: 4, dayRegions: try await database.read { db in try TripDayRegion.all.fetchAll(db) })
    var sketch = previous
    sketch.setLength(5)
    model.persistSketch(sketch, replacing: previous)
    let rows = try await database.read { db in try TripDayRegion.all.fetchAll(db) }
    #expect(rows.map(\.dayNumber) == [1])
  }

  /// Shape Trip is open while the other device's changes arrive: only what you edit is written.
  @Test @MainActor
  func shapeTripKeepsTheOtherDevicesDays() async throws {
    let (north, south) = (UUID(), UUID())
    let tripID = try await database.write { db in
      let trip = try Trip.create(name: "Trip", lengthInDays: 5, in: db)
      try TripDayRegion.replaceAssignments([1: north, 2: north], forTrip: trip.id, in: db)
      return trip.id
    }
    func days() async throws -> [Int: MapRegion.ID] {
      let rows = try await database.read { db in try TripDayRegion.all.fetchAll(db) }
      return Dictionary(uniqueKeysWithValues: rows.map { ($0.dayNumber, $0.regionID) })
    }
    let model = TripPlanningModel(tripID: tripID)
    var opened = TripSketch(
      lengthInDays: 5, dayRegions: try await database.read { db in try TripDayRegion.all.fetchAll(db) })
    // The other device makes it seven days and gives days 2 and 6 a region.
    try await database.write { db in
      try Trip.setLength(7, tripID: tripID, in: db)
      try TripDayRegion.replaceAssignments([1: north, 2: south, 6: south], forTrip: tripID, in: db)
    }
    var sketch = opened
    sketch.assign(south, toDays: 1...1)
    model.persistSketch(sketch, replacing: opened, assigning: 1...1)
    #expect(try await days() == [1: south, 2: south, 6: south])

    opened = sketch
    sketch.setLength(6)
    model.persistSketch(sketch, replacing: opened)
    #expect(try await days() == [1: south, 2: south, 6: south])

    opened = sketch
    sketch.setLength(5)
    model.persistSketch(sketch, replacing: opened)
    #expect(try await days() == [1: south, 2: south])
  }

  @Test
  func dayChipLabelsUseWeekdayAndAddMonthAtMonthBoundary() {
    let startDate = Calendar.current.date(
      from: DateComponents(year: 2026, month: 5, day: 30))!
    let trip = Trip(
      id: UUID(), name: "France", certaintyStage: .dated,
      startDate: startDate, lengthInDays: 5)

    #expect(dayChipLabel(1, trip: trip) == "Sat 30")
    #expect(dayChipLabel(3, trip: trip) == "Jun 1")
    #expect(dayAccessibilityLabel(1, trip: trip) == "Saturday May 30")
  }

  @Test
  @MainActor
  func repeatedDaySummaryCommitSurvivesObservationRefresh() async throws {
    let tripID = try await makeTrip(startDate: nil)
    let model = TripPlanningModel(tripID: tripID)
    try await model.$trips.load()
    try await model.$allTripDayNotes.load()

    model.setDayNote("Concert in Manchester", forDay: 3)
    model.setDayNote("Concert in Manchester", forDay: 3)

    let note = try await database.read { db in
      try TripDayNote.where { $0.tripID.eq(tripID) && $0.dayNumber.eq(3) }.fetchOne(db)?.note
    }
    #expect(note == "Concert in Manchester")
  }

  private func makeTrip(startDate: Date?, lengthInDays: Int = 5) async throws -> Trip.ID {
    let tripID = UUID()
    try await database.write { db in
      try Trip.insert {
        Trip.Draft(
          Trip(
            id: tripID,
            name: "Dolomites",
            certaintyStage: startDate == nil ? .someday : .dated,
            startDate: startDate,
            lengthInDays: lengthInDays))
      }
      .execute(db)
    }
    return tripID
  }

  @MainActor
  private func loadedModel(tripID: Trip.ID) async throws -> TripPlanningModel {
    let model = TripPlanningModel(tripID: tripID)
    try await model.$trips.load()
    return model
  }

  @MainActor
  private func loadPlanInputs(_ model: TripPlanningModel) async throws {
    try await model.$trips.load()
    try await model.$allTripIdeas.load()
    try await model.$ideas.load()
    try await model.$allTripStays.load()
    try await model.$allTripDayRegions.load()
    try await model.$regions.load()
    try await model.$allCalendarConstraints.load()
    try await model.$allAlternativeGroups.load()
  }

  @Test
  @MainActor
  func planSnapshotBuildsOnInputChangeAndIgnoresUnrelatedTags() async throws {
    let tripID = try await makeTrip(startDate: nil)
    let entry = TripIdea.freeform(
      id: UUID(), tripID: tripID, title: "Old stop", note: "First", shortlistRank: 0)
    try await database.write { db in
      try TripIdea.insert { TripIdea.Draft(entry) }.execute(db)
    }
    try await withDependencies {
      $0.date.now = Date(timeIntervalSince1970: 1_799_097_600)
    } operation: {
      let model = TripPlanningModel(tripID: tripID)
      try await loadPlanInputs(model)

      _ = model.plan
      _ = model.plan
      _ = model.itineraryList(focusedDay: nil)
      #expect(model.planBuildCount == 1)

      let changed = TripIdea.freeform(
        id: entry.id, tripID: tripID, title: "Old stop", note: "Updated", shortlistRank: 0)
      try await database.write { db in
        try TripIdea.find(entry.id).delete().execute(db)
        try TripIdea.insert { TripIdea.Draft(changed) }.execute(db)
      }
      try await model.$allTripIdeas.load()
      #expect(model.plan.entries.first?.inlineNote == "Updated")
      #expect(model.planBuildCount == 2)

      try await database.write { db in
        try Tag.insert { Tag.Draft(Tag(id: UUID(), name: "Unrelated")) }.execute(db)
      }
      try await loadPlanInputs(model)
      _ = model.plan
      #expect(model.planBuildCount == 2)
    }
  }

  @Test
  @MainActor
  func fetchAllReadsReuseTheirPublishedArrayBuffer() async throws {
    let tripID = try await makeTrip(startDate: nil)
    try await database.write { db in
      let entry = TripIdea.freeform(
        id: UUID(), tripID: tripID, title: "Stop", note: nil, shortlistRank: 0)
      try TripIdea.insert { TripIdea.Draft(entry) }.execute(db)
    }
    let model = TripPlanningModel(tripID: tripID)
    try await model.$allTripIdeas.load()
    let firstAddress = model.allTripIdeas.withUnsafeBufferPointer { $0.baseAddress }
    let secondAddress = model.allTripIdeas.withUnsafeBufferPointer { $0.baseAddress }
    #expect(firstAddress != nil)
    #expect(firstAddress == secondAddress)
  }

  @Test
  @MainActor
  func observationTracksInputsAfterSnapshotCacheHit() async throws {
    let tripID = try await makeTrip(startDate: nil)
    let entry = TripIdea.freeform(
      id: UUID(), tripID: tripID, title: "Old stop", note: "First", shortlistRank: 0)
    try await database.write { db in
      try TripIdea.insert { TripIdea.Draft(entry) }.execute(db)
    }
    let model = TripPlanningModel(tripID: tripID)
    try await loadPlanInputs(model)
    _ = model.plan
    _ = model.plan

    let changed = Mutex(false)
    withObservationTracking { _ = model.plan } onChange: { changed.withLock { $0 = true } }
    let updated = TripIdea.freeform(
      id: entry.id, tripID: tripID, title: "Old stop", note: "Observed", shortlistRank: 0)
    try await database.write { db in
      try TripIdea.find(entry.id).delete().execute(db)
      try TripIdea.insert { TripIdea.Draft(updated) }.execute(db)
    }
    try await model.$allTripIdeas.load()

    #expect(changed.withLock { $0 })
    #expect(model.plan.entries.first?.inlineNote == "Observed")
    #expect(model.planBuildCount == 2)
  }

  @Test
  @MainActor
  func observedPlanTracksIdeaRenameAndTripLength() async throws {
    let tripID = try await makeTrip(startDate: nil, lengthInDays: 2)
    let ideaID = UUID()
    try await database.write { db in
      try Idea.insert { Idea.Draft(Idea(id: ideaID, name: "Old name")) }.execute(db)
      let stop = try TripIdea.pull(ideaID: ideaID, into: tripID, status: .scheduled, in: db)
      try TripIdea.schedule(.day(1), stopID: stop.id, in: db)
    }
    let model = TripPlanningModel(tripID: tripID)
    try await loadPlanInputs(model)
    #expect(model.plan.itinerary[0].stops.first?.content.title == "Old name")
    #expect(model.plan.itinerary.count == 2)
    let changed = Mutex(false)
    withObservationTracking { _ = model.plan } onChange: { changed.withLock { $0 = true } }
    try await database.write { db in
      try Idea.find(ideaID).update { $0.name = #bind("New name") }.execute(db)
      try Trip.find(tripID).update { $0.lengthInDays = #bind(4) }.execute(db)
    }
    try await model.$ideas.load()
    try await model.$trips.load()
    #expect(changed.withLock { $0 })
    #expect(model.plan.itinerary[0].stops.first?.content.title == "New name")
    #expect(model.plan.itinerary.map(\.number) == [1, 2, 3, 4])
    try await database.write { db in
      try Trip.find(tripID).update { $0.lengthInDays = #bind(1) }.execute(db)
    }
    try await model.$trips.load()
    #expect(model.plan.itinerary.map(\.number) == [1])
  }

  @Test(.dependencies { $0.date = .constant(noon(onDay: 2)) })
  @MainActor
  func dayLensMovePersistsAndUpdatesMoveActions() async throws {
    let tripID = try await makeTrip(startDate: nil)
    let stops = (0..<3).map { index in
      var stop = TripIdea.freeform(id: UUID(), tripID: tripID, title: "Stop \(index)", shortlistRank: index)
      stop.apply(.day(1))
      stop.dayRank = Double(index)
      return stop
    }
    try await database.write { db in
      try TripIdea.insert { stops.map(TripIdea.Draft.init) }.execute(db)
    }
    let model = TripPlanningModel(tripID: tripID)
    try await loadPlanInputs(model)
    let initial = model.itineraryList(focusedDay: 1)
    #expect(initial.days[0].stops.map(\.id) == stops.map(\.id))
    #expect(!initial.facts(forStop: stops[0].id).canMoveEarlier)
    #expect(!initial.facts(forStop: stops[2].id).canMoveLater)

    let order = [stops[1].id, stops[2].id, stops[0].id]
    model.reorderDayStops(order, on: 1, moving: stops[0].id)
    let reloaded = TripPlanningModel(tripID: tripID)
    try await loadPlanInputs(reloaded)
    let moved = reloaded.itineraryList(focusedDay: 1)
    #expect(moved.days[0].stops.map(\.id) == order)
    #expect(!moved.facts(forStop: stops[1].id).canMoveEarlier)
    #expect(moved.facts(forStop: stops[1].id).canMoveLater)
    #expect(moved.facts(forStop: stops[0].id).canMoveEarlier)
    #expect(!moved.facts(forStop: stops[0].id).canMoveLater)
  }

  private func recommendationSession(tripID: Trip.ID) -> HandoffSession {
    HandoffSession(
      sourceType: "trip",
      sourceID: tripID,
      taskType: RecommendationHandoffTask.candidatePlaces,
      exportedPrompt: "")
  }

  @Test
  @MainActor
  func emptyRecommendationPasteShowsWarning() async throws {
    let tripID = try await makeTrip(startDate: nil)
    let model = try await loadedModel(tripID: tripID)

    model.pasteRecommendationResult(nil, for: recommendationSession(tripID: tripID), seedReviewModel: nil)

    #expect(model.recommendationHandoffPaste.warning?.contains("Clipboard is empty") == true)
  }

  @Test
  @MainActor
  func invalidRecommendationPasteShowsWarning() async throws {
    let tripID = try await makeTrip(startDate: nil)
    let model = try await loadedModel(tripID: tripID)

    model.pasteRecommendationResult(
      "this is not a recommendation result", for: recommendationSession(tripID: tripID), seedReviewModel: nil)

    #expect(model.recommendationHandoffPaste.warning?.contains("could not be imported") == true)
    #expect(model.recommendationHandoffError == nil)
  }

  @Test
  @MainActor
  func pasteRoutesSeedAndReusesItsSession() async throws {
    let tripID = try await makeTrip(startDate: nil)
    let session = HandoffSession(
      sourceType: "trip", sourceID: tripID, taskType: RecommendationHandoffTask.seedTrip, exportedPrompt: "")
    try await withDependencies {
      $0.handoffSessionStore.session = { $0 == session.id ? session : nil }
    } operation: {
      let model = try await loadedModel(tripID: tripID)
      model.pasteButtonTapped("GV-HANDOFF: \(session.id)\n{\"places\":[{\"name\":\"A place\"}]}")
      guard case let .recommendationHandoff(presentation) = model.destination else {
        Issue.record("Expected a handoff sheet")
        return
      }
      #expect(presentation.session.id == session.id)
      #expect(presentation.seedReview?.plan?.seed.places.count == 1)
      #expect(presentation.seedReview?.plan?.seed.warnings.contains(where: { $0.contains("different handoff") }) == false)
    }
  }

  @Test
  @MainActor
  func pasteClassifiesSeedWhenTokenBelongsToAnotherTrip() async throws {
    let tripID = try await makeTrip(startDate: nil)
    let session = HandoffSession(
      sourceType: "trip", sourceID: UUID(), taskType: RecommendationHandoffTask.seedTrip, exportedPrompt: "")
    try await withDependencies {
      $0.handoffSessionStore.session = { $0 == session.id ? session : nil }
    } operation: {
      let model = try await loadedModel(tripID: tripID)
      model.pasteButtonTapped("GV-HANDOFF: \(session.id)\n{\"places\":[{\"name\":\"A place\"}]}")
      guard case let .recommendationHandoff(presentation) = model.destination else {
        Issue.record("Expected a handoff sheet")
        return
      }
      #expect(presentation.session.id != session.id)
      #expect(presentation.session.sourceID == tripID)
      #expect(presentation.seedReview?.plan?.seed.warnings.contains(where: { $0.contains("different handoff") }) == true)
    }
  }

  @Test
  @MainActor
  func pasteCurlyQuotedSeedKeepsEveryPlace() async throws {
    let tripID = try await makeTrip(startDate: nil)
    let model = try await loadedModel(tripID: tripID)
    model.pasteButtonTapped("""
      {“bases”:[{“name”:“Aarhus”,“check_in_day”:1,“check_out_day”:2}],
       “places”:[{“name”:“First”},{“name”:“Second”}]}
      """)
    guard case let .recommendationHandoff(presentation) = model.destination else {
      Issue.record("Expected a handoff sheet")
      return
    }
    let seed = try #require(presentation.seedReview?.plan?.seed)
    #expect(seed.bases.map(\.name) == ["Aarhus"])
    #expect(seed.places.map(\.candidate.name) == ["First", "Second"])
  }

  @Test
  @MainActor
  func pasteSeedWithTypographicQuotesInsideStringsKeepsEveryPlace() async throws {
    let tripID = try await makeTrip(startDate: nil)
    let model = try await loadedModel(tripID: tripID)
    model.pasteButtonTapped("""
      {"summary":"The “northern” loop", "bases":[{"name":"Aarhus","check_in_day":1,"check_out_day":2}],
       "places":[{"name":"ARoS","why":"the “best” museum"},{"name":"Second"}]}
      """)
    guard case let .recommendationHandoff(presentation) = model.destination else {
      Issue.record("Expected a handoff sheet")
      return
    }
    let seed = try #require(presentation.seedReview?.plan?.seed)
    #expect(seed.bases.map(\.name) == ["Aarhus"])
    #expect(seed.places.map(\.candidate.name) == ["ARoS", "Second"])
    #expect(seed.places.first?.candidate.why == "the “best” museum")
  }

  @Test
  @MainActor
  func pasteCandidateArrayOpensRecommendationReview() async throws {
    let tripID = try await makeTrip(startDate: nil)
    let model = try await loadedModel(tripID: tripID)
    model.recommendationHandoffError = "Previous error"
    model.pasteButtonTapped("Try these [top picks]: [{\"name\":\"First\"},{\"name\":\"Second\"}]")
    guard case let .recommendationHandoff(presentation) = model.destination else {
      Issue.record("Expected a handoff sheet")
      return
    }
    #expect(presentation.session.taskType == RecommendationHandoffTask.candidatePlaces)
    #expect(presentation.seedReview == nil)
    #expect(model.recommendationReview.map(\.name) == ["First", "Second"])
    #expect(model.recommendationHandoffError == nil)
  }

  @Test(.dependencies { $0.date = .constant(noon(onDay: 3)) })
  @MainActor
  func anUnderwayTripOpensOnItsLiveDay() async throws {
    let tripID = try await makeTrip(startDate: Self.tripStart)
    let model = try await loadedModel(tripID: tripID)
    #expect(model.canvasSelectedDay == nil)

    model.seedDayLensIfNeeded()

    #expect(model.liveDay == 3)
    #expect(model.canvasSelectedDay == 3)
  }

  @Test(.dependencies { $0.date = .constant(noon(onDay: 9)) })
  @MainActor
  func aFinishedTripKeepsTheWholeTripLens() async throws {
    let tripID = try await makeTrip(startDate: Self.tripStart)
    let model = try await loadedModel(tripID: tripID)

    model.seedDayLensIfNeeded()

    #expect(model.liveDay == nil)
    #expect(model.canvasSelectedDay == nil)
  }

  @Test(.dependencies { $0.date = .constant(noon(onDay: 2)) })
  @MainActor
  func anUndatedTripKeepsTheWholeTripLens() async throws {
    let tripID = try await makeTrip(startDate: nil)
    let model = try await loadedModel(tripID: tripID)

    model.seedDayLensIfNeeded()

    #expect(model.liveDay == nil)
    #expect(model.canvasSelectedDay == nil)
  }

  @Test(.dependencies { $0.date = .constant(noon(onDay: 2)) })
  @MainActor
  func seedingNeverOverridesTheDayTheUserChose() async throws {
    let tripID = try await makeTrip(startDate: Self.tripStart)
    let model = try await loadedModel(tripID: tripID)
    model.seedDayLensIfNeeded()
    #expect(model.canvasSelectedDay == 2)

    model.selectCanvasDay(4)
    model.seedDayLensIfNeeded()

    #expect(model.canvasSelectedDay == 4)
  }

  @Test(.dependencies {
    $0.date = .constant(noon(onDay: 2))
    $0.uuid = .incrementing
  })
  @MainActor
  func savingRecommendationNoteCreatesOnePastedTripDocument() async throws {
    let tripID = try await makeTrip(startDate: nil)
    let model = try await loadedModel(tripID: tripID)
    model.startRecommendationHandoff()
    model.pasteButtonTapped("""
      {"summary":"Look north for the deferred places.","places":[{"name":"Plose"}]}
      """)
    #expect(model.recommendationReview.map(\.name) == ["Plose"])
    #expect(model.recommendationHandoffPaste.note == "summary: Look north for the deferred places.")

    model.saveRecommendationHandoffNote()
    model.saveRecommendationHandoffNote()

    let documents = try await database.read { db in
      try TripDocument.where { $0.tripID.eq(tripID) }.fetchAll(db)
    }
    #expect(documents.count == 1)
    #expect(documents.first?.origin == .pasted)
    #expect(documents.first?.body == "summary: Look north for the deferred places.")
    #expect(model.recommendationHandoffPaste.noteSaved)
  }

  @Test(.dependencies { $0.date = .constant(noon(onDay: 2)) })
  @MainActor
  func theItineraryFollowsTheSelectedStayRatherThanToday() async throws {
    let tripID = try await makeTrip(startDate: Self.tripStart)
    let stayID = UUID()
    try await database.write { db in
      try TripStay.insert {
        TripStay.Draft(
          TripStay(
            id: stayID, tripID: tripID, ideaID: nil, inlineTitle: "Forestis",
            checkInDay: 4, checkOutDay: 5))
      }
      .execute(db)
    }
    let model = try await loadedModel(tripID: tripID)
    try await model.$allTripStays.load()
    #expect(model.itineraryFocusDay == 2)

    model.toggleCanvasStay(stayID)

    // A stay is a span: the list keeps the whole trip and moves to its first day.
    #expect(model.canvasSelectedDay == nil)
    #expect(model.itineraryFocusDay == 4)
    #expect(model.sheetTab == .itinerary)

    model.toggleCanvasStay(stayID)

    #expect(model.itineraryFocusDay == 2)
  }
}
