import Foundation
import Testing
@testable import GalavantSchema

@Suite struct BookingOpeningCheckTests {
  let zone = TimeZone(identifier: "America/Denver")!
  let oldMeal = LocalDate(year: 2027, month: 2, day: 9)
  let meal = LocalDate(year: 2027, month: 2, day: 7)
  let now = Date(timeIntervalSince1970: 0)

  @Test func movedAndManuallySettledDates() throws {
    let note = try #require(VisitNoteBookingRule.parse("30-day reservation release at 9 AM Mountain Time; target January 10 at 11 AM Eastern."))
    let rule = ResolvedBookingRule.note(note)
    let old = try #require(note.rule.opening(forMealOn: oldMeal, mealTime: nil, in: zone, now: now))
    let new = try #require(note.rule.opening(forMealOn: meal, mealTime: nil, in: zone, now: now))
    var denver = Calendar(identifier: .gregorian)
    denver.timeZone = zone
    #expect(old == denver.date(from: DateComponents(year: 2027, month: 1, day: 10, hour: 9)))
    #expect(new == denver.date(from: DateComponents(year: 2027, month: 1, day: 8, hour: 9)))
    func check(_ status: BookingStatus? = .toBook, _ stored: String? = nil, _ rule: ResolvedBookingRule? = nil, _ clock: Date? = nil) -> BookingOpeningCheck {
      .check(status: status, opensAt: old, setFor: stored, mealDate: meal, mealTime: nil,
        rule: rule, dayTimeZone: zone, now: clock ?? now)
    }
    #expect(check(.toBook, oldMeal.iso8601, rule) == .moved(from: old, to: new))
    #expect(check(.toBook, nil, rule) == .moved(from: old, to: new))
    #expect(BookingOpeningCheck.check(status: .toBook, opensAt: nil, setFor: oldMeal.iso8601,
      mealDate: meal, mealTime: nil, rule: rule, dayTimeZone: zone, now: now) == .current)
    #expect(BookingOpeningCheck.check(status: .toBook, opensAt: old, setFor: oldMeal.iso8601,
      mealDate: nil, mealTime: nil, rule: rule, dayTimeZone: zone, now: now) == .current)
    #expect(BookingOpeningCheck.check(status: .toBook, opensAt: new, setFor: nil,
      mealDate: meal, mealTime: nil, rule: rule, dayTimeZone: zone, now: now) == .current)
    #expect(check(.toBook, meal.iso8601, rule) == .current)
    #expect(check(.booked, oldMeal.iso8601, rule) == .current)
    #expect(check(.toBook, oldMeal.iso8601) == .recheck(setFor: oldMeal))
    #expect(check(.toBook, nil) == .current)
    #expect(check(.toBook, oldMeal.iso8601, rule, old.addingTimeInterval(1)) == .current)
    #expect(check(.toBook, oldMeal.iso8601, nil, old.addingTimeInterval(1)) == .current)
  }

  @Test func slidingTheTripStartFlagsAnUnmovedDayNumber() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
    let original = try #require(calendar.date(from: DateComponents(year: 2027, month: 2, day: 6)))
    let shifted = try #require(calendar.date(byAdding: .day, value: -2, to: original))
    let first = Trip(id: UUID(), startDate: original)
    let second = Trip(id: first.id, startDate: shifted)
    let old = try #require(first.localDate(forDay: 4, calendar: calendar))
    let new = try #require(second.localDate(forDay: 4, calendar: calendar))
    let note = try #require(VisitNoteBookingRule.parse("Reservations open 30 days ahead at 9 AM MT"))
    let opening = try #require(note.rule.opening(forMealOn: old, mealTime: nil, in: zone, now: now))
    let next = try #require(note.rule.opening(forMealOn: new, mealTime: nil, in: zone, now: now))
    #expect(BookingOpeningCheck.check(status: .toBook, opensAt: opening, setFor: old.iso8601,
      mealDate: new, mealTime: nil, rule: .note(note), dayTimeZone: zone, now: now) == .moved(from: opening, to: next))
  }

  @Test func parsesNotesConservatively() throws {
    let note = try #require(VisitNoteBookingRule.parse("reported 30-day reservation release at 9 AM Mountain Time"))
    #expect(note.rule == .daysAhead(30, releaseTime: LocalTime(hour: 9, minute: 0)))
    #expect(note.timeZoneID == "America/Denver")
    let opening = try #require(note.rule.opening(forMealOn: oldMeal, mealTime: nil, in: zone, now: now))
    var denver = Calendar(identifier: .gregorian)
    denver.timeZone = zone
    #expect(opening == denver.date(from: DateComponents(year: 2027, month: 1, day: 10, hour: 9)))
    #expect(VisitNoteBookingRule.parse("Reservations 30 to 60 days ahead") == nil)
    #expect(VisitNoteBookingRule.parse("Reservations open between 30 and 60 days ahead") == nil)
    #expect(VisitNoteBookingRule.parse("Reservations open 30 days to 60 days ahead") == nil)
    #expect(VisitNoteBookingRule.parse("30–60-day reservation release window at 9 AM MT") == nil)
    #expect(VisitNoteBookingRule.parse("Reservation release 30 to 60 days ahead. Book 30 days ahead.") == nil)
    #expect(VisitNoteBookingRule.parse("Lunch starts at 11 AM, but reservations open 30 days ahead at 9 AM MT") == nil)
    let sentence = try #require(VisitNoteBookingRule.parse("Reservations open 30 days ahead at 9 a.m. Cancel through Resy."))
    #expect(sentence.rule == .daysAhead(30, releaseTime: LocalTime(hour: 9, minute: 0)))
    #expect(sentence.clause == "Reservations open 30 days ahead at 9 a.m.")
    #expect(VisitNoteBookingRule.parse("Reservations open 30 days ahead at 9 A.M. Mountain Time")?.clause.contains("A.M.") == true)
    #expect(VisitNoteBookingRule.parse("Book 30 days ahead or 60 days ahead") == nil)
    #expect(VisitNoteBookingRule.parse("Cancel reservations 30 days ahead") == nil)
    #expect(VisitNoteBookingRule.parse("Book 30 days ahead. Book 60 days ahead.") == nil)
    #expect(VisitNoteBookingRule.parse("Reserve 2 months in advance at 9:00 a.m. ET")?.rule == .sameDayMonthsAhead(2, releaseTime: LocalTime(hour: 9, minute: 0)))
  }

  @Test func notesMentionOnlyOtherTripDates() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
    let start = try #require(calendar.date(from: DateComponents(year: 2027, month: 2, day: 6)))
    let trip = Trip(id: UUID(), startDate: start, lengthInDays: 7)
    #expect(VisitNoteDates.firstDifferentDate(in: "Book January 10 for February 9", trip: trip, stopDate: meal, calendar: calendar) == oldMeal)
    #expect(VisitNoteDates.firstDifferentDate(in: "February 9 or 7 February", trip: trip, stopDate: meal, calendar: calendar) == nil)
    #expect(VisitNoteDates.firstDifferentDate(in: "Tuesday", trip: trip, stopDate: meal, calendar: calendar) == nil)
  }
}
