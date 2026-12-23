import Dependencies
import DependenciesTestSupport
import Foundation
import GalavantSchema
import SQLiteData
import Testing

@Suite(.dependencies { try $0.bootstrapDatabase() })
struct TripBookingTests {
  @Dependency(\.defaultDatabase) var database
  @Test func resolutionUsesEvidenceThenExplicitThenInference() {
    let cases: [(BookingStatus?, Bool, BookingStatus?, BookingStatus?, ResolvedBooking.Source)] = [
      (.toBook, true, .notNeeded, .booked, .evidence),
      (.notNeeded, false, .toBook, .notNeeded, .explicit),
      (nil, false, .toBook, .toBook, .inferred),
      (nil, false, nil, nil, .inferred),
    ]
    for (explicit, evidence, inferred, status, source) in cases {
      #expect(BookingStatus.resolve(
        explicit: explicit, hasEvidence: evidence, inferred: inferred
      ) == ResolvedBooking(status: status, source: source))
    }

    let stop = TripIdea(
      id: UUID(), tripID: UUID(), ideaID: nil,
      bookingStatus: .notNeeded, confirmationNumber: "  CONF-1  ")
    #expect(stop.resolvedBooking(idea: nil).status == .booked)
    #expect(stop.resolvedBooking(idea: nil).source == .evidence)
  }

  @Test func bookingQuickActionFollowsResolutionAndHidesForEvidence() {
    #expect(BookingStatus.quickAction(
      for: ResolvedBooking(status: .toBook, source: .inferred)) == .booked)
    #expect(BookingStatus.quickAction(
      for: ResolvedBooking(status: .booked, source: .explicit)) == .toBook)
    #expect(BookingStatus.quickAction(
      for: ResolvedBooking(status: .booked, source: .evidence)) == nil)
  }

  @Test func inferenceTableCoversEveryIdeaKindAndKindlessStops() {
    for kind in IdeaKind.allCases {
      let expected: BookingStatus? = switch kind {
      case .tour, .theater: .toBook
      case .food, .activity, .museum, .nightlife: nil
      default: .notNeeded
      }
      #expect(BookingStatus.inferred(for: kind) == expected)
    }
    #expect(BookingStatus.inferred(for: nil) == .notNeeded)
    #expect(TripStay(id: UUID(), tripID: UUID(), ideaID: nil).resolvedBooking.status == .toBook)
  }

  @Test func tripBookingRollupFiltersRowsAndSortsEachSection() {
    let food = Idea(id: UUID(), name: "Lunch", kind: .food, url: "https://food.example")
    let theater = Idea(id: UUID(), name: "Theater", kind: .theater)
    let other = Idea(id: UUID(), name: "Walk", kind: .sight)
    let hotel = Idea(id: UUID(), name: "Harbor Hotel", kind: .stay, url: "https://harbor.example")
    var rows = [
      stop(food, .scheduled, .timed(2, start: "19:00", end: nil)),
      stop(theater, .scheduled, .timed(2, start: "18:00", end: nil), status: .booked),
      stop(other, .scheduled, .day(2), status: .notNeeded),
      stop(food, .scheduled, .timed(3, start: "12:00", end: nil), status: .booked),
      stop(food, .scheduled, .unscheduled, status: .toBook),
      stop(food, .scheduled, .day(2), status: .toBook),
      stop(theater, .scheduled, .unscheduled),
      stop(other, .scheduled, .day(2), status: .toBook),
      stop(other, .scheduled, .timed(3, start: "13:00", end: nil), status: .toBook),
      stop(food, .scheduled, .day(1), status: .toBook),
    ]
    rows[4].completedAt = Date(timeIntervalSince1970: 1)
    rows[7].skippedAt = Date(timeIntervalSince1970: 2)
    rows[8].pinnedDate = Date(timeIntervalSince1970: 3)
    let ringID = UUID()
    rows[2].alternativeGroupID = ringID
    rows[2].isActive = true
    rows[5].alternativeGroupID = ringID
    rows[5].isActive = false
    let stays = [
      TripStay(id: UUID(), tripID: UUID(), ideaID: nil, inlineTitle: "Hotel", checkInDay: 2,
        checkOutDay: 4, plannedCheckInTime: "16:00", bookingURL: "https://stay.example"),
      TripStay(id: UUID(), tripID: UUID(), ideaID: hotel.id, checkInDay: 3, checkOutDay: 4),
      TripStay(id: UUID(), tripID: UUID(), ideaID: nil, inlineTitle: "Checkout today", checkInDay: 1,
        checkOutDay: 2),
    ]
    let plan = TripPlan(
      entries: rows,
      ideasByID: [food.id: food, theater.id: theater, other.id: other, hotel.id: hotel],
      lengthInDays: 4,
      tripStays: stays)
    let result = TripBookingRollup(plan: plan, currentDay: 2)

    #expect(result.toBookCount == 3)
    #expect(result.toBook.map(\.title) == ["Hotel", "Harbor Hotel", "Theater"])
    #expect(result.toBook[0].bookingURL == "https://stay.example")
    #expect(result.toBook[1].bookingURL == "https://harbor.example")
    #expect(result.toBook[2].day == nil)
    #expect(result.decide.map(\.title) == ["Lunch"])
    #expect(result.decide[0].bookingURL == "https://food.example")
    #expect(result.booked.map(\.title) == ["Theater", "Lunch", "Walk"])
    #expect(result.booked.map(\.sortTime) == [18 * 60, 12 * 60, 13 * 60])
    #expect(result.items.count == 12)
    #expect(result.items.first { $0.row == .stop(rows[0].id) }?.time == "19:00")
    #expect(result.items.first { $0.row == .stay(stays[0].id) }?.time == "16:00")
  }

  @Test func rollupKeepsPastStaysForDisplayButOnlyCountsCurrentOrFutureStays() {
    let currentStay = TripStay(
      id: UUID(), tripID: UUID(), ideaID: nil, inlineTitle: "Current stay",
      checkInDay: 1, checkOutDay: 4)
    let pastStay = TripStay(
      id: UUID(), tripID: UUID(), ideaID: nil, inlineTitle: "Checked-out stay",
      checkInDay: 1, checkOutDay: 2)
    let plan = TripPlan(entries: [], ideasByID: [:], lengthInDays: 4, tripStays: [currentStay, pastStay])
    let result = TripBookingRollup(plan: plan, currentDay: 3)

    #expect(result.items.contains { $0.row == .stay(currentStay.id) })
    #expect(result.items.contains { $0.row == .stay(pastStay.id) })
    #expect(result.toBook.map(\.title) == ["Current stay"])
  }

  @Test func rollupSplitsOpeningSectionsAndSortsFutureOpeningsFirst() {
    let now = Date(timeIntervalSince1970: 100)
    let food = Idea(id: UUID(), name: "Dinner", kind: .food)
    let walk = Idea(id: UUID(), name: "Walk", kind: .sight)
    let needsDate = stop(food, .scheduled, .day(3), status: .toBook)
    var later = stop(food, .scheduled, .day(1), status: .toBook)
    later.bookingOpensAt = Date(timeIntervalSince1970: 120)
    var soonerLater = stop(food, .scheduled, .day(4), status: .toBook)
    soonerLater.bookingOpensAt = Date(timeIntervalSince1970: 110)
    var sameMomentEarlierDay = stop(food, .scheduled, .day(1), status: .toBook)
    sameMomentEarlierDay.bookingOpensAt = Date(timeIntervalSince1970: 110)
    var open = stop(food, .scheduled, .day(2), status: .toBook)
    open.bookingOpensAt = Date(timeIntervalSince1970: 90)
    let untracked = stop(walk, .scheduled, .day(4), status: .toBook)
    let undecided = stop(food, .scheduled, .day(5))
    let plan = TripPlan(
      entries: [needsDate, later, soonerLater, sameMomentEarlierDay, open, untracked, undecided],
      ideasByID: [food.id: food, walk.id: walk],
      lengthInDays: 5)

    let result = TripBookingRollup(plan: plan, currentDay: nil, now: now)
    #expect(result.needsDateCount == 1)
    #expect(result.needsDate.map(\.row) == [.stop(needsDate.id)])
    #expect(result.opensLater.map(\.row) == [
      .stop(sameMomentEarlierDay.id), .stop(soonerLater.id), .stop(later.id),
    ])
    #expect(result.openNow.map(\.row) == [.stop(open.id), .stop(untracked.id)])
    #expect(!result.needsDate.contains { $0.row == .stop(undecided.id) })
  }

  @Test func flaggedOpeningStaysToBookButLeavesOtherOpeningSections() {
    let food = Idea(id: UUID(), name: "Dinner", kind: .food)
    var entry = stop(food, .scheduled, .day(1), status: .toBook)
    entry.bookingOpensAt = Date(timeIntervalSince1970: 100)
    let plan = TripPlan(entries: [entry], ideasByID: [food.id: food], lengthInDays: 2)
    let check = BookingOpeningCheck.recheck(setFor: LocalDate(year: 2027, month: 2, day: 9))
    let rollup = TripBookingRollup(plan: plan, currentDay: nil, now: Date(timeIntervalSince1970: 0), checks: [entry.id: check])
    #expect(rollup.toCheck.map(\.row) == [.stop(entry.id)])
    #expect(rollup.toBook.map(\.row) == [.stop(entry.id)])
    #expect(rollup.opensLater.isEmpty && rollup.openNow.isEmpty && rollup.needsDate.isEmpty)
  }

  @Test func openingMovesFromLaterToNowAsTheClockPassesIt() {
    let opensAt = Date(timeIntervalSince1970: 120)
    let food = Idea(id: UUID(), name: "Dinner", kind: .food)
    var entry = stop(food, .scheduled, .day(1), status: .toBook)
    entry.bookingOpensAt = opensAt
    let plan = TripPlan(entries: [entry], ideasByID: [food.id: food], lengthInDays: 1)

    let before = TripBookingRollup(
      plan: plan, currentDay: nil, now: opensAt.addingTimeInterval(-1))
    let after = TripBookingRollup(
      plan: plan, currentDay: nil, now: opensAt)

    #expect(before.opensLater.map(\.row) == [.stop(entry.id)])
    #expect(after.openNow.map(\.row) == [.stop(entry.id)])
    #expect(after.opensLater.isEmpty)
  }

  @Test func bookingColumnsRoundTripAndPinDetailsAreIndependent() async throws {
    let values = try await database.write { db -> (TripIdea, TripStay) in
      let trip = try Trip.create(name: "Booking", certainty: .dated(start: Date()), in: db)
      let idea = try TripIdea.createFreeform(tripID: trip.id, title: "Dinner", in: db)
      let stay = try TripStay.createFreeform(
        tripID: trip.id, title: "Hotel", checkInDay: 1, checkOutDay: 3, in: db)
      try TripIdea.setBookingStatus(.notNeeded, stopID: idea, in: db)
      try TripIdea.setBookingDetails(
        confirmationNumber: "CONF-2", bookingURL: "https://stop.example", partySize: 2,
        stopID: idea, in: db)
      let opening = Date(timeIntervalSince1970: 1_800_000_100)
      try TripIdea.setBookingOpensAt(opening, mealDate: nil, stopID: idea, in: db)
      try TripIdea.setPinnedReservation(
        ReservationPin(date: Date(timeIntervalSince1970: 1_800_000_000)), stopID: idea, in: db)
      try TripIdea.setPinnedReservation(nil, stopID: idea, in: db)
      try TripStay.setBookingStatus(.booked, stayID: stay, in: db)
      try TripStay.setBookingDetails(
        confirmationNumber: "HOTEL-8", bookingURL: "https://hotel.example", stayID: stay, in: db)
      return (
        try #require(try TripIdea.find(idea).fetchOne(db)),
        try #require(try TripStay.find(stay).fetchOne(db)))
    }
    #expect(values.0.pinnedDate == nil)
    #expect(values.0.confirmationNumber == "CONF-2")
    #expect(values.0.bookingURL == "https://stop.example")
    #expect(values.0.partySize == 2)
    #expect(values.0.bookingStatus == .notNeeded)
    #expect(values.0.bookingOpensAt == Date(timeIntervalSince1970: 1_800_000_100))
    #expect(values.1.bookingStatus == .booked)
    #expect(values.1.confirmationNumber == "HOTEL-8")
    #expect(values.1.bookingURL == "https://hotel.example")
  }

  @Test func openingAndMealDateAreWrittenAndClearedTogether() async throws {
    let id = try await database.write { db in
      let trip = try Trip.create(name: "Booking", in: db)
      return try TripIdea.createFreeform(tripID: trip.id, title: "Dinner", in: db)
    }
    let date = LocalDate(year: 2027, month: 2, day: 9)
    try await database.write { db in
      try TripIdea.setBookingOpensAt(Date(timeIntervalSince1970: 500), mealDate: date, stopID: id, in: db)
      let row = try #require(try TripIdea.find(id).fetchOne(db))
      #expect(row.bookingOpensForDate == date.iso8601)
      try TripIdea.setBookingOpensAt(nil, mealDate: date, stopID: id, in: db)
      let cleared = try #require(try TripIdea.find(id).fetchOne(db))
      #expect(cleared.bookingOpensAt == nil && cleared.bookingOpensForDate == nil)
    }
  }

  private func stop(
    _ idea: Idea,
    _ lifecycle: TripIdeaStatus,
    _ schedule: Schedule,
    status: BookingStatus? = nil
  ) -> TripIdea {
    var row = TripIdea(
      id: UUID(), tripID: UUID(), ideaID: idea.id,
      status: lifecycle, bookingStatus: status)
    row.apply(schedule)
    return row
  }
}
