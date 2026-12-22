import Dependencies
import DependenciesTestSupport
import Foundation
import GalavantPlaces
import GalavantSchema
import SQLiteData
import Synchronization
import Testing

@testable import Galavant

@Suite(.dependencies { try $0.bootstrapDatabase() })
struct CalendarReconciliationAccessTests {
  @Dependency(\.defaultDatabase) private var database

  @Test(.dependencies {
    $0.date = .constant(Date(timeIntervalSince1970: 1_700_000_000))
    $0.uuid = .incrementing
  })
  @MainActor
  func deniedAndUnselectedCalendarPreserveConstraints() async throws {
    let start = Date(timeIntervalSince1970: 1_850_000_000)
    let (trip, constraint) = try await database.write { db in
      let trip = try Trip.create(name: "Rome", certainty: .dated(start: start), lengthInDays: 3, in: db)
      let commitment = try #require(CalendarCommitment(
        temporal: .absolute(start: start, end: start.addingTimeInterval(3_600),
          timeZone: TimeZone(secondsFromGMT: 0)!), availability: .busy))
      let constraint = try #require(CalendarTripConstraint(
        id: UUID(), tripID: trip.id, sourceIdentityHash: "existing", title: "Call Tax Advisor",
        dayNumber: 1, startTime: "10:00", endTime: "11:00", commitment: commitment))
      try CalendarTripConstraint.upsert(constraint, in: db)
      return (trip, constraint)
    }
    let control = Mutex((granted: false, selected: Optional<String>.none, requested: Set<String>()))
    let otherEvent = CalendarObservedEvent(
      id: "other-event", eventIdentifier: "other-event", externalIdentifier: "other-server-event",
      title: "Other calendar", startDate: start, endDate: start.addingTimeInterval(3_600),
      isAllDay: false, calendarTitle: "Other")
    try await withDependencies {
      $0.calendarSelectionStore = CalendarSelectionStore(
        calendarID: { control.withLock { $0.selected } },
        setCalendarID: { id in control.withLock { $0.selected = id } })
      $0.calendarIngestionClient = CalendarIngestionClient(
        requestFullAccess: { control.withLock { $0.granted } },
        hasFullAccess: { control.withLock { $0.granted } },
        calendars: { [CalendarSource(id: "shared", title: "Shared"), CalendarSource(id: "other", title: "Other")] },
        events: { _, ids in
          control.withLock { $0.requested = ids }
          return ids.contains("other") ? [otherEvent] : []
        },
        event: { _ in nil }, eventsWithExternalIdentifier: { _ in [] },
        hasCalendarItemsWithExternalIdentifier: { _ in false })
    } operation: {
      let model = CalendarReconciliationModel()
      let plan = TripPlan(entries: [], ideasByID: [:], lengthInDays: 3, calendarConstraints: [constraint])
      await model.refresh(trip: trip, plan: plan)
      #expect(model.state == .accessDenied)
      let afterDenial = try await database.read { db in try CalendarTripConstraint.find(constraint.id).fetchOne(db) }
      #expect(afterDenial != nil)
      control.withLock { $0.granted = true }
      await model.refresh(trip: trip, plan: plan)
      #expect(model.state == .calendarSelectionRequired)
      let afterDeselection = try await database.read { db in try CalendarTripConstraint.find(constraint.id).fetchOne(db) }
      #expect(afterDeselection != nil)
      control.withLock { $0.selected = "shared" }
      await model.refresh(trip: trip, plan: plan)
      #expect(model.state == .loaded)
      #expect(control.withLock { $0.requested } == ["shared"])
      #expect(model.candidates.isEmpty)
      let saved = try await database.read { db in
        try CalendarTripConstraint.where { $0.tripID.eq(trip.id) }.fetchAll(db)
      }
      #expect(saved.map(\.id) == [constraint.id])
      let restored = TripPlan(entries: [], ideasByID: [:], lengthInDays: 3, calendarConstraints: saved)
      #expect(restored.itineraryItems(forDay: 1, travelTimes: [:], effectiveModes: [:])
        .contains(.calendarConstraint(constraint)))
    }
  }

  @Test(.dependencies {
    $0.date = .constant(Date(timeIntervalSince1970: 1_800_000_000))
    $0.uuid = .incrementing
  })
  @MainActor
  func pastTripReconcilesOnceThenFreezesWithoutVisitingStops() async throws {
    let start = Date(timeIntervalSince1970: 1_700_000_000)
    let (trip, stop) = try await database.write { db in
      let trip = try Trip.create(name: "Rome", certainty: .dated(start: start), lengthInDays: 2, in: db)
      let stop = TripIdea.freeform(id: UUID(), tripID: trip.id, title: "Train")
      try TripIdea.insert { TripIdea.Draft(stop) }.execute(db)
      return (trip, stop)
    }
    let day = try #require(CalendarCivilDate(year: 2023, month: 11, day: 15))
    let eventStart = try #require(CalendarCivilDateTime(date: day, hour: 15, minute: 0))
    let eventEnd = try #require(CalendarCivilDateTime(date: day, hour: 16, minute: 0))
    let original = CalendarObservedEvent(
      id: "dentist", eventIdentifier: "dentist", externalIdentifier: "dentist-server",
      title: "Dentist 15:00", temporal: .floating(start: eventStart, end: eventEnd),
      calendarTitle: "Shared")
    let control = Mutex((event: original, reads: 0))
    try await withDependencies {
      $0.placeMatcher = PlaceMatcher(geocode: { _ in nil }, search: { _ in [] })
      $0.calendarSelectionStore = CalendarSelectionStore(calendarID: { "shared" }, setCalendarID: { _ in })
      $0.calendarIngestionClient = CalendarIngestionClient(
        requestFullAccess: { true }, hasFullAccess: { true },
        calendars: { [CalendarSource(id: "shared", title: "Shared")] },
        events: { _, _ in control.withLock { $0.reads += 1; return [$0.event] } },
        event: { _ in nil }, eventsWithExternalIdentifier: { _ in [] },
        hasCalendarItemsWithExternalIdentifier: { _ in false })
    } operation: {
      let plan = TripPlan(entries: [stop], ideasByID: [:], lengthInDays: 2)
      let first = CalendarReconciliationModel()
      await first.refresh(trip: trip, plan: plan)
      #expect(first.state == .loaded)
      let before = try await database.read { db in
        (try #require(try Trip.find(trip.id).fetchOne(db)),
         try CalendarTripConstraint.where { $0.tripID.eq(trip.id) }.fetchAll(db))
      }
      #expect(before.0.calendarReconciliationFrozenAt != nil)
      #expect(before.1.map(\.title) == ["Dentist 15:00"])
      control.withLock { $0.event.title = "Changed after freeze" }
      let fresh = CalendarReconciliationModel()
      await fresh.refresh(trip: before.0, plan: plan)
      #expect(fresh.state == .frozen)
      #expect(control.withLock { $0.reads } == 1)
      let after = try await database.read { db in
        (try CalendarTripConstraint.where { $0.tripID.eq(trip.id) }.fetchAll(db),
         try TripIdea.find(stop.id).fetchOne(db))
      }
      #expect(after.0 == before.1)
      #expect(after.1?.status == .scheduled)
    }
  }

  @Test(.dependencies {
    $0.date = .constant(Date(timeIntervalSince1970: 1_700_000_000))
    $0.uuid = .incrementing
  })
  @MainActor
  func twoDeviceReadsShareOneConstraintAcrossFreshModels() async throws {
    let start = Date(timeIntervalSince1970: 1_850_000_000)
    let trip = try await database.write { db in
      try Trip.create(name: "Rome", certainty: .dated(start: start), lengthInDays: 3, in: db)
    }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    let day = CalendarCivilDate(start, calendar: calendar)
    let eventStart = try #require(CalendarCivilDateTime(date: day, hour: 15, minute: 0))
    let eventEnd = try #require(CalendarCivilDateTime(date: day, hour: 16, minute: 0))
    let device = Mutex("device-a")
    try await withDependencies {
      $0.placeMatcher = PlaceMatcher(geocode: { _ in nil }, search: { _ in [] })
      $0.calendarSelectionStore = CalendarSelectionStore(calendarID: { "shared" }, setCalendarID: { _ in })
      $0.calendarIngestionClient = CalendarIngestionClient(
        requestFullAccess: { true }, hasFullAccess: { true },
        calendars: { [CalendarSource(id: "shared", title: "Shared")] },
        events: { _, _ in
          let id = device.withLock { $0 }
          return [CalendarObservedEvent(
            id: id, eventIdentifier: id, externalIdentifier: "dentist-server", title: "Dentist 15:00",
            temporal: .floating(start: eventStart, end: eventEnd), calendarTitle: "Shared")]
        },
        event: { _ in nil }, eventsWithExternalIdentifier: { _ in [] },
        hasCalendarItemsWithExternalIdentifier: { _ in false })
    } operation: {
      let empty = TripPlan(entries: [], ideasByID: [:], lengthInDays: 3)
      let first = CalendarReconciliationModel()
      await first.refresh(trip: trip, plan: empty)
      #expect(first.state == .loaded)
      let firstRows = try await database.read { db in
        try CalendarTripConstraint.where { $0.tripID.eq(trip.id) }.fetchAll(db)
      }
      #expect(firstRows.map(\.title) == ["Dentist 15:00"])
      device.withLock { $0 = "device-b" }
      let second = CalendarReconciliationModel()
      let plan = TripPlan(entries: [], ideasByID: [:], lengthInDays: 3, calendarConstraints: firstRows)
      await second.refresh(trip: trip, plan: plan)
      #expect(second.state == .loaded)
      let secondRows = try await database.read { db in
        try CalendarTripConstraint.where { $0.tripID.eq(trip.id) }.fetchAll(db)
      }
      #expect(secondRows == firstRows)
      let fresh = CalendarReconciliationModel()
      await fresh.refresh(trip: trip, plan: plan)
      let finalRows = try await database.read { db in
        try CalendarTripConstraint.where { $0.tripID.eq(trip.id) }.fetchAll(db)
      }
      #expect(fresh.state == .loaded)
      #expect(finalRows == firstRows)
    }
  }
}
