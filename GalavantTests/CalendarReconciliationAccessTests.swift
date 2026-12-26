import Dependencies
import EventKit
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

  @Test func exportingAllDayTwiceKeepsOneDayAndCanBecomeTimed() {
    let calendar = Calendar.current
    let start = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_850_000_000))
    let end = calendar.date(byAdding: .day, value: 1, to: start)!
    let event = EKEvent(eventStore: EKEventStore())
    let item = CalendarExportItem(id: UUID(), title: "Dinner", notes: nil, start: start, end: end, isAllDay: true)
    CalendarExportClient.apply(item, to: event)
    CalendarExportClient.apply(item, to: event)
    #expect(event.isAllDay)
    #expect(calendar.startOfDay(for: event.startDate) == start)
    #expect(CalendarEventTime.allDay(from: event.startDate, to: event.endDate, calendar: calendar)
      == .allDay(start: CalendarCivilDate(start, calendar: calendar),
        endExclusive: CalendarCivilDate(end, calendar: calendar)))

    var timed = item
    timed.isAllDay = false
    timed.start = start.addingTimeInterval(3600)
    timed.end = start.addingTimeInterval(7200)
    CalendarExportClient.apply(timed, to: event)
    #expect(!event.isAllDay)
    #expect(event.startDate == timed.start)
    #expect(event.endDate == timed.end)
  }

  @Test func freeEventHasCalendarDetail() throws {
    let start = Date(timeIntervalSince1970: 1_850_000_000)
    let commitment = try #require(CalendarCommitment(
      temporal: .absolute(start: start, end: start.addingTimeInterval(3_600),
        timeZone: TimeZone(secondsFromGMT: 0)!), availability: .free))
    let constraint = try #require(CalendarTripConstraint(
      id: UUID(), tripID: UUID(), sourceIdentityHash: "free", title: "Free event",
      dayNumber: 1, startTime: "10:00", endTime: "11:00", commitment: commitment))
    #expect(calendarConstraintDetail(constraint) == "Marked free in Calendar")
  }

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

  @Test(.dependencies {
    $0.date = .constant(Date(timeIntervalSince1970: 1_700_000_000))
    $0.uuid = .incrementing
  })
  @MainActor
  func unmatchedEventFollowsItsEditsAndTripBoundary() async throws {
    let start = Date(timeIntervalSince1970: 1_850_000_000)
    let trip = try await database.write { db in
      try Trip.create(name: "Rome", certainty: .dated(start: start), lengthInDays: 4, in: db)
    }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    let day1 = CalendarCivilDate(start, calendar: calendar)
    let day2 = try #require(day1.adding(days: 1))
    let day3 = try #require(day1.adding(days: 2))
    let outside = try #require(day1.adding(days: 10))
    func temporal(_ day: CalendarCivilDate, hour: Int) -> CalendarEventTime {
      .floating(start: CalendarCivilDateTime(date: day, hour: hour, minute: 0)!,
        end: CalendarCivilDateTime(date: day, hour: hour + 1, minute: 0)!)
    }
    let original = CalendarObservedEvent(
      id: "tax", eventIdentifier: "tax", externalIdentifier: "tax-server", title: "Call Tax Advisor",
      temporal: temporal(day2, hour: 10), calendarTitle: "Shared")
    let control = Mutex((event: original, outside: false, deleted: false, history: CalendarReconciliationLocalState()))
    try await withDependencies {
      $0.placeMatcher = PlaceMatcher(geocode: { _ in nil }, search: { _ in [] })
      $0.calendarSelectionStore = CalendarSelectionStore(calendarID: { "shared" }, setCalendarID: { _ in })
      $0.calendarReconciliationHistoryStore = CalendarReconciliationHistoryStore(
        state: { _ in control.withLock { $0.history } },
        setState: { _, state in control.withLock { $0.history = state } })
      $0.calendarIngestionClient = CalendarIngestionClient(
        requestFullAccess: { true }, hasFullAccess: { true },
        calendars: { [CalendarSource(id: "shared", title: "Shared")] },
        events: { _, _ in control.withLock { $0.outside || $0.deleted ? [] : [$0.event] } },
        event: { _ in control.withLock { $0.deleted ? nil : $0.event } },
        eventsWithExternalIdentifier: { _ in control.withLock { $0.deleted ? [] : [$0.event] } },
        hasCalendarItemsWithExternalIdentifier: { _ in control.withLock { !$0.deleted } })
    } operation: {
      @MainActor func refresh() async throws -> (CalendarReconciliationModel, [CalendarTripConstraint]) {
        let prior = try await database.read { db in
          try CalendarTripConstraint.where { $0.tripID.eq(trip.id) }.fetchAll(db)
        }
        let plan = TripPlan(entries: [], ideasByID: [:], lengthInDays: 4, calendarConstraints: prior)
        let model = CalendarReconciliationModel()
        await model.refresh(trip: trip, plan: plan)
        #expect(model.state == .loaded)
        let rows = try await database.read { db in
          try CalendarTripConstraint.where { $0.tripID.eq(trip.id) }.fetchAll(db)
        }
        return (model, rows)
      }
      let (first, initial) = try await refresh()
      #expect(first.candidates.first?.result == .unmatched)
      let row = try #require(initial.first)
      #expect(initial.count == 1)
      #expect(row.dayNumber == 2 && row.startTime == "10:00")
      let plan = TripPlan(entries: [], ideasByID: [:], lengthInDays: 4, calendarConstraints: initial)
      #expect(plan.itinerary[1].stops.isEmpty)
      #expect(plan.scheduledStopCoordinates.isEmpty)
      #expect(try await database.read { db in try Idea.all.fetchCount(db) } == 0)
      #expect(plan.itineraryItems(forDay: 2, travelTimes: [:], effectiveModes: [:])
        .contains(.calendarConstraint(row)))
      let lens = plan.itineraryList(focusedDay: 2, overrides: [:], mainMode: nil, travelTimes: [:],
        autoSwitchThreshold: 1_200, now: nil, tripStartDate: nil)
      #expect(lens.days[0].items.contains(.calendarConstraint(row)))

      control.withLock { $0.event.title = "Call Accountant"; $0.event.temporal = temporal(day2, hour: 13) }
      let (_, renamed) = try await refresh()
      #expect(renamed.count == 1 && renamed[0].id == row.id)
      #expect(renamed[0].title == "Call Accountant" && renamed[0].startTime == "13:00")
      control.withLock { $0.event.temporal = temporal(day3, hour: 9) }
      let (_, moved) = try await refresh()
      #expect(moved.count == 1 && moved[0].id == row.id && moved[0].dayNumber == 3)
      control.withLock { $0.event.temporal = temporal(outside, hour: 9); $0.outside = true }
      let (_, removed) = try await refresh()
      #expect(removed.isEmpty)
      control.withLock { $0.event.temporal = temporal(day2, hour: 10); $0.outside = false }
      let (_, returned) = try await refresh()
      #expect(returned.count == 1 && returned[0].id == row.id && returned[0].dayNumber == 2)
      control.withLock { $0.event.notes = "Bring the signed forms" }
      let (_, noted) = try await refresh()
      #expect(noted.first?.notes == "Bring the signed forms")
      control.withLock { $0.event.notes = "Updated forms" }
      let (_, edited) = try await refresh()
      #expect(edited.first?.notes == "Updated forms")
      control.withLock { $0.event.notes = " \n " }
      let (_, blank) = try await refresh()
      #expect(blank.first?.notes == nil)
      control.withLock { $0.deleted = true }
      let (deleted, remaining) = try await refresh()
      #expect(remaining.isEmpty)
      #expect(deleted.candidates.isEmpty && deleted.candidateForLink == nil)
    }
  }

  @Test(.dependencies {
    $0.date = .constant(Date(timeIntervalSince1970: 1_700_000_000))
    $0.uuid = .incrementing
  })
  @MainActor
  func linkedReservationMovesAndRepairResolutionPersists() async throws {
    let start = Date(timeIntervalSince1970: 1_850_000_000)
    let (trip, idea, stop) = try await database.write { db in
      let trip = try Trip.create(name: "Rome", certainty: .dated(start: start), lengthInDays: 4, in: db)
      let idea = Idea(id: UUID(), name: "Dinner reservation")
      try Idea.insert { Idea.Draft(idea) }.execute(db)
      let stop = try TripIdea.pull(ideaID: idea.id, into: trip.id, status: .scheduled, in: db)
      try TripIdea.schedule(.day(2), stopID: stop.id, in: db)
      return (trip, idea, stop)
    }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    let day1 = CalendarCivilDate(start, calendar: calendar)
    let day2 = try #require(day1.adding(days: 1))
    let day3 = try #require(day1.adding(days: 2))
    let outside = try #require(day1.adding(days: 10))
    func temporal(_ day: CalendarCivilDate, hour: Int) -> CalendarEventTime {
      .floating(start: CalendarCivilDateTime(date: day, hour: hour, minute: 0)!,
        end: CalendarCivilDateTime(date: day, hour: hour + 1, minute: 0)!)
    }
    let original = CalendarObservedEvent(
      id: "dinner", eventIdentifier: "dinner", externalIdentifier: "dinner-server", title: idea.name,
      temporal: temporal(day2, hour: 10), calendarTitle: "Shared")
    let control = Mutex((event: original, outside: false, history: CalendarReconciliationLocalState()))
    try await withDependencies {
      $0.placeMatcher = PlaceMatcher(geocode: { _ in nil }, search: { _ in [] })
      $0.calendarSelectionStore = CalendarSelectionStore(calendarID: { "shared" }, setCalendarID: { _ in })
      $0.calendarReconciliationHistoryStore = CalendarReconciliationHistoryStore(
        state: { _ in control.withLock { $0.history } },
        setState: { _, state in control.withLock { $0.history = state } })
      $0.calendarIngestionClient = CalendarIngestionClient(
        requestFullAccess: { true }, hasFullAccess: { true },
        calendars: { [CalendarSource(id: "shared", title: "Shared")] },
        events: { _, _ in control.withLock { $0.outside ? [] : [$0.event] } },
        event: { _ in control.withLock { $0.event } },
        eventsWithExternalIdentifier: { _ in control.withLock { [$0.event] } },
        hasCalendarItemsWithExternalIdentifier: { _ in true })
    } operation: {
      @MainActor func refresh() async throws -> CalendarReconciliationModel {
        let entries = try await database.read { db in try TripIdea.where { $0.tripID.eq(trip.id) }.fetchAll(db) }
        let plan = TripPlan(entries: entries, ideasByID: [idea.id: idea], lengthInDays: 4)
        let model = CalendarReconciliationModel()
        await model.refresh(trip: trip, plan: plan)
        #expect(model.state == .loaded)
        return model
      }
      _ = try await refresh()
      control.withLock { $0.event.temporal = temporal(day2, hour: 13) }
      _ = try await refresh()
      let sameDay = try await database.read { db in
        (try TripIdea.find(stop.id).fetchOne(db),
         try CalendarPlanRepair.where { $0.tripID.eq(trip.id) }.fetchAll(db))
      }
      #expect(sameDay.0?.schedule == .timed(2, start: "13:00", end: "14:00"))
      #expect(sameDay.1.isEmpty)
      control.withLock { $0.event.temporal = temporal(day3, hour: 9) }
      let movedModel = try await refresh()
      guard case .automatic(_, basis: .linkedEvent) = try #require(movedModel.candidates.first?.result) else {
        Issue.record("Expected the moved reservation to remain linked")
        return
      }
      let moved = try await database.read { db in
        (try TripIdea.find(stop.id).fetchOne(db),
         try CalendarPlanRepair.where { $0.tripID.eq(trip.id) }.fetchAll(db))
      }
      #expect(moved.0?.dayNumber == 3)
      let repair = try #require(moved.1.first { $0.kind == .movedDay })
      movedModel.resolvePlanRepair(repair)
      _ = try await refresh()
      let resolution = try await database.read { db in
        try CalendarPlanRepairResolution.find(repair.id).fetchOne(db)
      }
      #expect(repair.resolved(by: resolution).isResolved)
      control.withLock { $0.event.temporal = temporal(outside, hour: 9); $0.outside = true }
      _ = try await refresh()
      let final = try await database.read { db in
        (try TripIdea.find(stop.id).fetchOne(db), try Trip.find(trip.id).fetchOne(db),
         try CalendarPlanRepair.where { $0.tripID.eq(trip.id) }.fetchAll(db))
      }
      #expect(final.0?.dayNumber == 3)
      #expect(final.1?.startDate == trip.startDate)
      #expect(final.2.contains { $0.kind == .movedOutsideTrip })
    }
  }

  @Test(.dependencies {
    // Unlink beats the earlier link by being newer, so this clock has to move.
    let seconds = Mutex(1_700_000_000.0)
    $0.date = DateGenerator { Date(timeIntervalSince1970: seconds.withLock { $0 += 1; return $0 }) }
    $0.uuid = .incrementing
  })
  @MainActor
  func linkFollowsCalendarAndUnlinkReturnsTheStopToAnytime() async throws {
    let start = Date(timeIntervalSince1970: 1_850_000_000)
    let (trip, idea, stop) = try await database.write { db in
      let trip = try Trip.create(name: "Rome", certainty: .dated(start: start), lengthInDays: 3, in: db)
      let idea = Idea(id: UUID(), name: "Ikigai")
      try Idea.insert { Idea.Draft(idea) }.execute(db)
      let stop = try TripIdea.pull(ideaID: idea.id, into: trip.id, status: .scheduled, in: db)
      try TripIdea.schedule(.day(2), stopID: stop.id, in: db)
      return (trip, idea, stop)
    }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    let day2 = try #require(CalendarCivilDate(start, calendar: calendar).adding(days: 1))
    let event = CalendarObservedEvent(
      id: "ikigai", eventIdentifier: "ikigai", externalIdentifier: "ikigai-server", title: "Ikigai",
      temporal: .floating(
        start: CalendarCivilDateTime(date: day2, hour: 10, minute: 0)!,
        end: CalendarCivilDateTime(date: day2, hour: 11, minute: 0)!),
      calendarTitle: "Shared")
    let history = Mutex(CalendarReconciliationLocalState())
    try await withDependencies {
      $0.placeMatcher = PlaceMatcher(geocode: { _ in nil }, search: { _ in [] })
      $0.calendarSelectionStore = CalendarSelectionStore(calendarID: { "shared" }, setCalendarID: { _ in })
      $0.calendarReconciliationHistoryStore = CalendarReconciliationHistoryStore(
        state: { _ in history.withLock { $0 } },
        setState: { _, state in history.withLock { $0 = state } })
      $0.calendarIngestionClient = CalendarIngestionClient(
        requestFullAccess: { true }, hasFullAccess: { true },
        calendars: { [CalendarSource(id: "shared", title: "Shared")] },
        events: { _, _ in [event] },
        event: { _ in event }, eventsWithExternalIdentifier: { _ in [event] },
        hasCalendarItemsWithExternalIdentifier: { _ in true })
    } operation: {
      func currentPlan() async throws -> TripPlan {
        let entries = try await database.read { db in
          try TripIdea.where { $0.tripID.eq(trip.id) }.fetchAll(db)
        }
        return TripPlan(entries: entries, ideasByID: [idea.id: idea], lengthInDays: 3)
      }
      func schedule() async throws -> Schedule? {
        try await database.read { db in try TripIdea.find(stop.id).fetchOne(db)?.schedule }
      }
      let model = CalendarReconciliationModel()
      await model.refresh(trip: trip, plan: try await currentPlan())
      let candidate = try #require(model.candidates.first)
      // A unique title with no Maps result lands in High-Confidence (`.automatic`).
      guard case .automatic(_, basis: .exactName) = candidate.result else {
        Issue.record("Expected a High-Confidence name match, got \(candidate.result)")
        return
      }
      #expect(try await schedule() == .timed(2, start: "10:00", end: "11:00"))

      await model.unlink(candidate, trip: trip, plan: try await currentPlan())
      #expect(!model.isLinked(candidate))
      #expect(try await schedule() == .day(2))
      let fresh = CalendarReconciliationModel()
      await fresh.refresh(trip: trip, plan: try await currentPlan())
      #expect(try !fresh.isLinked(#require(fresh.candidates.first)))
      #expect(try await schedule() == .day(2))

      let resolved = try #require(try await currentPlan().itinerary[1].stops.first)
      await model.link(
        candidate, to: resolved, trip: trip, plan: try await currentPlan(), selectedCalendarID: "shared")
      #expect(model.isLinked(candidate))
      #expect(try await schedule() == .timed(2, start: "10:00", end: "11:00"))
    }
  }

  @Test(.dependencies {
    $0.date = .constant(Date(timeIntervalSince1970: 1_700_000_000))
    $0.uuid = .incrementing
  })
  @MainActor
  func ignoredEventStaysIgnoredUntilUnignoredOrDeleted() async throws {
    let start = Date(timeIntervalSince1970: 1_850_000_000)
    let trip = try await database.write { db in
      try Trip.create(name: "Rome", certainty: .dated(start: start), lengthInDays: 3, in: db)
    }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    let day2 = try #require(CalendarCivilDate(start, calendar: calendar).adding(days: 1))
    let event = CalendarObservedEvent(
      id: "tax", eventIdentifier: "tax", externalIdentifier: "tax-server", title: "Call Tax Advisor",
      temporal: .floating(
        start: CalendarCivilDateTime(date: day2, hour: 10, minute: 0)!,
        end: CalendarCivilDateTime(date: day2, hour: 11, minute: 0)!),
      calendarTitle: "Shared")
    let control = Mutex((
      granted: true, selected: Optional("shared"), deleted: false, reads: 0,
      history: CalendarReconciliationLocalState()))
    try await withDependencies {
      $0.placeMatcher = PlaceMatcher(geocode: { _ in nil }, search: { _ in [] })
      $0.calendarSelectionStore = CalendarSelectionStore(
        calendarID: { control.withLock { $0.selected } },
        setCalendarID: { id in control.withLock { $0.selected = id } })
      $0.calendarReconciliationHistoryStore = CalendarReconciliationHistoryStore(
        state: { _ in control.withLock { $0.history } },
        setState: { _, state in control.withLock { $0.history = state } })
      $0.calendarIngestionClient = CalendarIngestionClient(
        requestFullAccess: { control.withLock { $0.granted } },
        hasFullAccess: { control.withLock { $0.granted } },
        calendars: { [CalendarSource(id: "shared", title: "Shared")] },
        events: { _, _ in control.withLock { $0.reads += 1; return $0.deleted ? [] : [event] } },
        event: { _ in control.withLock { $0.deleted ? nil : event } },
        eventsWithExternalIdentifier: { _ in control.withLock { $0.deleted ? [] : [event] } },
        hasCalendarItemsWithExternalIdentifier: { _ in control.withLock { !$0.deleted } })
    } operation: {
      let empty = TripPlan(entries: [], ideasByID: [:], lengthInDays: 3)
      func saved() async throws -> (constraints: [String], ignored: [String]) {
        try await database.read { db in
          (
            try CalendarTripConstraint.where { $0.tripID.eq(trip.id) }.fetchAll(db).map(\.title),
            try CalendarIgnoredEvent.where { $0.tripID.eq(trip.id) }.fetchAll(db).map(\.title)
          )
        }
      }
      let model = CalendarReconciliationModel()
      await model.refresh(trip: trip, plan: empty)
      let candidate = try #require(model.candidates.first)
      #expect(try await saved().constraints == ["Call Tax Advisor"])

      await model.ignore(candidate, trip: trip, plan: empty)
      #expect(model.state == .loaded)
      #expect(model.candidates.isEmpty)
      #expect(try await saved() == ([], ["Call Tax Advisor"]))
      #expect(model.ignoredEvents.map(\.title) == ["Call Tax Advisor"])

      // Un-ignore reconciles the cached read: it comes back at once, with no new Calendar read.
      let reads = control.withLock { $0.reads }
      await model.unignore(try #require(model.ignoredEvents.first), trip: trip, plan: empty)
      #expect(model.candidates.map(\.input.event.title) == ["Call Tax Advisor"])
      #expect(try await saved() == (["Call Tax Advisor"], []))
      #expect(control.withLock { $0.reads } == reads)

      await model.ignore(try #require(model.candidates.first), trip: trip, plan: empty)
      control.withLock { $0.granted = false }
      await model.refresh(trip: trip, plan: empty)
      #expect(model.state == .accessDenied)
      #expect(try await saved().ignored == ["Call Tax Advisor"])
      control.withLock { $0.granted = true; $0.selected = nil }
      await model.refresh(trip: trip, plan: empty)
      #expect(model.state == .calendarSelectionRequired)
      #expect(try await saved().ignored == ["Call Tax Advisor"])

      control.withLock { $0.selected = "shared" }
      await model.refresh(trip: trip, plan: empty)
      control.withLock { $0.deleted = true }
      #expect(try await saved().ignored == ["Call Tax Advisor"])
      await model.refresh(trip: trip, plan: empty)
      #expect(try await saved() == ([], []))
    }
  }
}
