import Foundation
import GalavantSchema
import SQLiteData

extension TripPlanningModel {
  func addBookingCalendarReminder(for item: TripBookingItem) {
    bookingCalendarReminder = makeBookingCalendarReminder(for: item)
  }

  func makeBookingCalendarReminder(for item: TripBookingItem) -> BookingCalendarReminder? {
    guard case let .stop(id) = item.row,
      let stop = plan.scheduled.first(where: { $0.id == id }),
      let day = stop.entry.dayNumber,
      let civilDate = trip?.localDate(forDay: day),
      let mealDate = civilDate.date(in: Calendar.current.timeZone)
    else { return nil }
    let rule = bookingRule(for: stop)
    let timeZone = bookingZone(for: stop)
    return BookingCalendarReminder(
      item: item,
      tripName: trip?.name ?? "Trip",
      mealDate: mealDate,
      calendarTimeZone: Calendar.current.timeZone,
      timeZone: timeZone,
      bookingWindow: stop.idea?.bookingWindowValue, noteRule: rule)
  }

  var selectedBookingCalendarID: String? {
    guard calendarIngestionClient.hasFullAccess(),
      let selectedID = calendarSelectionStore.calendarID(),
      calendarIngestionClient.calendars().contains(where: { $0.id == selectedID })
    else { return nil }
    return selectedID
  }

  func bookingFields(for stop: ResolvedStop) -> BookingFieldsDraft {
    return BookingFieldsDraft(
      subject: .stop(canEditPin: calendarTimeAuthority(for: stop.id) == .manual),
      explicitStatus: stop.entry.bookingStatus,
      inferredStatus: BookingStatus.inferred(for: stop.idea?.kind),
      isPinned: stop.entry.pinnedDate != nil,
      date: stop.entry.pinnedDate
        ?? stop.entry.schedule.dayNumber.flatMap { trip?.date(forDay: $0) }
        ?? date(),
      now: date(),
      tracksOpening: stop.idea != nil,
      openingDate: stop.entry.bookingOpensAt,
      openingTimeZone: bookingZone(for: stop),
      bookingWindow: stop.idea?.bookingWindowValue,
      suggestion: stop.entry.bookingOpensAt == nil || bookingCheck(for: stop, now: date()) != .current
        ? bookingSuggestion(for: stop, now: date()) : nil,
      visitNote: stop.entry.rationaleVisit,
      resolvedRule: bookingRule(for: stop),
      visitDateCaption: visitDateCaption(for: stop),
      mealDate: stop.entry.dayNumber.flatMap { trip?.localDate(forDay: $0) },
      confirmationNumber: stop.entry.confirmationNumber ?? "",
      bookingURL: stop.entry.bookingURL ?? "",
      partySize: stop.entry.partySize.map(String.init) ?? "")
  }

  func bookingSuggestion(for item: TripBookingItem, now: Date) -> BookingSuggestion? {
    guard case let .stop(id) = item.row,
      let stop = plan.scheduled.first(where: { $0.id == id })
    else { return nil }
    return bookingSuggestion(for: stop, now: now)
  }

  func visitDateCaption(for stop: ResolvedStop) -> String? {
    guard let trip, let note = stop.entry.rationaleVisit, let day = stop.entry.dayNumber,
      let meal = trip.localDate(forDay: day),
      let mentioned = VisitNoteDates.firstDifferentDate(in: note, trip: trip, stopDate: meal),
      let mentionedDate = mentioned.date(in: Calendar.current.timeZone),
      let actualDate = meal.date(in: Calendar.current.timeZone) else { return nil }
    let formatter = DateFormatter()
    formatter.setLocalizedDateFormatFromTemplate("MMMd")
    return "Mentions \(formatter.string(from: mentionedDate)). This stop is now \(BookingOpeningFormat.mealDate(actualDate, timeZone: Calendar.current.timeZone))."
  }

  func bookingItem(for stopID: TripIdea.ID, now: Date) -> TripBookingItem? {
    TripBookingRollup(plan: plan, currentDay: liveDay, now: now, checks: bookingChecks(now: now))
      .items.first { $0.row == .stop(stopID) }
  }

  func bookingRule(for stop: ResolvedStop) -> ResolvedBookingRule? {
    ResolvedBookingRule.resolve(window: stop.idea?.bookingWindowValue, visitNote: stop.entry.rationaleVisit)
  }

  func bookingZone(for stop: ResolvedStop) -> TimeZone {
    bookingRule(for: stop)?.timeZoneID.flatMap(TimeZone.init(identifier:))
      ?? stop.entry.dayNumber.flatMap { dayTimeZone(forDay: $0) } ?? .current
  }

  func bookingCheck(for stop: ResolvedStop, now: Date) -> BookingOpeningCheck {
    // Every itinerary row asks on each render, so only a stop with an opening parses its note.
    guard stop.entry.bookingOpensAt != nil else { return .current }
    let day = stop.entry.dayNumber
    let mealTime: LocalTime? = {
      guard case let .timed(_, start, _) = stop.entry.schedule else { return nil }
      return LocalTime(iso8601: start)
    }()
    return .check(
      status: stop.entry.resolvedBooking(idea: stop.idea).status,
      opensAt: stop.entry.bookingOpensAt, setFor: stop.entry.bookingOpensForDate,
      mealDate: day.flatMap { trip?.localDate(forDay: $0) }, mealTime: mealTime,
      rule: bookingRule(for: stop), dayTimeZone: day.flatMap { dayTimeZone(forDay: $0) } ?? .current, now: now)
  }

  func bookingChecks(now: Date) -> [TripIdea.ID: BookingOpeningCheck] {
    Dictionary(plan.scheduled.map { ($0.id, bookingCheck(for: $0, now: now)) }, uniquingKeysWith: { first, _ in first })
  }

  func bookingSuggestion(for stop: ResolvedStop, now: Date) -> BookingSuggestion? {
    let day = stop.entry.dayNumber
    let zone = day.flatMap { dayTimeZone(forDay: $0) } ?? .current
    let mealTime: LocalTime? = {
      guard case let .timed(_, start, _) = stop.entry.schedule else { return nil }
      return LocalTime(iso8601: start)
    }()
    return BookingSuggestion.make(
      status: stop.entry.resolvedBooking(idea: stop.idea).status, kind: stop.idea?.kind,
      mealDate: day.flatMap { trip?.localDate(forDay: $0) }, mealTime: mealTime,
      dayTimeZone: zone, resolvedRule: bookingRule(for: stop), now: now,
      allowNonFood: {
        if case .moved = bookingCheck(for: stop, now: now) { return true }
        return false
      }())
  }

  func settleBooking(_ item: TripBookingItem, useNew: Bool, now: Date) {
    guard case let .stop(id) = item.row,
      let stop = plan.scheduled.first(where: { $0.id == id }),
      let old = stop.entry.bookingOpensAt else { return }
    let opening: Date
    if useNew, case let .moved(_, new) = bookingCheck(for: stop, now: now) { opening = new }
    else { opening = old }
    let mealDate = stop.entry.dayNumber.flatMap { trip?.localDate(forDay: $0) }
    withErrorReporting {
      try database.write { db in
        try TripIdea.setBookingOpensAt(opening, mealDate: mealDate, stopID: id, in: db)
      }
    }
  }

  func useBookingSuggestion(for item: TripBookingItem, now: Date) {
    guard case let .stop(id) = item.row,
      let stop = plan.scheduled.first(where: { $0.id == id }),
      let suggestion = bookingSuggestion(for: stop, now: now), let opensAt = suggestion.opensAt
    else { return }
    withErrorReporting {
      try database.write { db in try TripIdea.setBookingOpensAt(opensAt, mealDate: stop.entry.dayNumber.flatMap { trip?.localDate(forDay: $0) }, stopID: id, in: db) }
    }
  }

  func bookingFields(for stay: TripStay) -> BookingFieldsDraft {
    return BookingFieldsDraft(
      subject: .stay,
      explicitStatus: stay.bookingStatus,
      inferredStatus: .toBook,
      confirmationNumber: stay.confirmationNumber ?? "",
      bookingURL: stay.bookingURL ?? "")
  }

  func toggleBookingStatus(for stop: ResolvedStop) {
    let resolved = stop.entry.resolvedBooking(idea: stop.idea)
    guard let status = BookingStatus.quickAction(for: resolved) else { return }
    withErrorReporting {
      try database.write { db in
        try TripIdea.setBookingStatus(status, stopID: stop.id, in: db)
      }
    }
  }

  /// The To Book sheet's deliberately small writes use the same Slice 1 status
  /// operations as the editors; resolution remains entirely in `TripBookingRollup`.
  func setBookingStatus(_ status: BookingStatus, for row: TripBookingRow) {
    withErrorReporting {
      try database.write { db in
        switch row {
        case let .stop(id):
          try TripIdea.setBookingStatus(status, stopID: id, in: db)
        case let .stay(id):
          try TripStay.setBookingStatus(status, stayID: id, in: db)
        }
      }
    }
  }

  /// Dismiss the booking review before presenting the selected row's established
  /// editor — changing two sheet destinations in one transaction is unreliable.
  func editBookingItem(_ item: TripBookingItem) {
    switch item.row {
    case let .stop(id):
      guard let stop = plan.scheduled.first(where: { $0.id == id }) else { return }
      if stop.idea == nil {
        editFreeform(stop)
      } else {
        editStop(stop)
      }
    case let .stay(id):
      guard let stay = plan.stays.first(where: { $0.id == id }) else { return }
      editStay(stay)
    }
    queuedDestination = destination
    destination = nil
  }

  /// The booking review has fully dismissed, so its selected editor can appear.
  func bookingSheetDismissed() {
    guard let next = queuedDestination else { return }
    queuedDestination = nil
    destination = next
  }
}
