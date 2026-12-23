import CustomDump
import Foundation
import Testing
@testable import GalavantSchema

@Suite struct BookingWindowTests {
  @Test func tripMealDateUsesTheCalendarThatCreatedIt() throws {
    var eastern = Calendar(identifier: .gregorian)
    eastern.timeZone = try #require(TimeZone(identifier: "America/New_York"))
    let now = Date(timeIntervalSince1970: 0)
    for hour in [0, 23] {
      let start = try #require(eastern.date(from: DateComponents(year: 2027, month: 2, day: 6, hour: hour)))
      let trip = Trip(id: UUID(), startDate: start)
      let meal = try #require(trip.localDate(forDay: 2, calendar: eastern))
      #expect(meal == LocalDate(year: 2027, month: 2, day: 7))
      for identifier in ["America/Denver", "Asia/Tokyo"] {
        let zone = try #require(TimeZone(identifier: identifier))
        let opening = try #require(BookingWindowRule.daysAhead(30, releaseTime: LocalTime(hour: 9, minute: 0))
          .opening(forMealOn: meal, mealTime: nil, in: zone, now: now))
        let components = Calendar(identifier: .gregorian).dateComponents(in: zone, from: opening)
        #expect(components.year == 2027 && components.month == 1 && components.day == 8 && components.hour == 9)
      }
    }
    #expect(Trip(id: UUID()).localDate(forDay: 1, calendar: eastern) == nil)
  }

  @Test func nonGregorianCalendarStillProducesGregorianCivilDates() throws {
    var buddhist = Calendar(identifier: .buddhist)
    buddhist.timeZone = try #require(TimeZone(identifier: "America/New_York"))
    var gregorian = Calendar(identifier: .gregorian)
    gregorian.timeZone = buddhist.timeZone
    let start = try #require(gregorian.date(from: DateComponents(year: 2027, month: 2, day: 6)))
    let trip = Trip(id: UUID(), startDate: start)
    #expect(trip.localDate(forDay: 2, calendar: buddhist) == LocalDate(year: 2027, month: 2, day: 7))
  }

  @Test func windowRoundTripsAndMalformedHandoffIsDropped() throws {
    let window = BookingWindow(
      rule: .daysAhead(30, releaseTime: LocalTime(hour: 9, minute: 0)), timeZoneID: "America/Denver",
      sourceURL: "https://example.com/reservations", quote: "Reservations open 30 days ahead.", foundAt: Date(timeIntervalSince1970: 10))
    #expect(BookingWindow.decode(window.encoded()) == window)
    #expect(BookingWindow.fromHandoff(["kind": "unknown"], now: .now) == nil)
    #expect(BookingWindow.fromHandoff(["kind": "days_ahead", "source_url": "https://x.test", "quote": "x"], now: .now) == nil)
    #expect(BookingWindow.fromHandoff(["kind": "days_ahead", "days": 30, "release_time": "bad", "source_url": "https://x.test", "quote": "x"], now: .now) == nil)
  }

  @Test func sameDayMonthsAheadRoundTripsAndRejectsNegativeCount() throws {
    let window = BookingWindow(
      rule: .sameDayMonthsAhead(1, releaseTime: LocalTime(hour: 9, minute: 0)),
      timeZoneID: "America/Denver", sourceURL: "https://example.com", quote: "Reservations open one month to the day.",
      foundAt: Date(timeIntervalSince1970: 1))
    let handoff = BookingWindowHandoff(from: window)
    #expect(handoff.kind == "same_day_months_ahead")
    #expect(handoff.monthsAhead == 1)
    #expect(handoff.bookingWindow(foundAt: .now) == window)
    #expect(BookingWindow.fromHandoff([
      "kind": "same_day_months_ahead", "months_ahead": -1,
      "source_url": "https://example.com", "quote": "x",
    ], now: .now) == nil)
  }

  @Test func suggestionUsesWindowTimeZoneAndAllowsRuleOnlyWithoutMealDate() throws {
    let bookingZone = try #require(TimeZone(identifier: "Pacific/Kiritimati"))
    let dayZone = try #require(TimeZone(identifier: "UTC"))
    let window = BookingWindow(
      rule: .daysAhead(30, releaseTime: LocalTime(hour: 9, minute: 0)), timeZoneID: bookingZone.identifier,
      sourceURL: "https://example.com", quote: "Thirty days", foundAt: Date(timeIntervalSince1970: 1))
    let mealDate = LocalDate(year: 2027, month: 6, day: 30)
    let suggestion = try #require(BookingSuggestion.make(
      status: .toBook, kind: .food, hasOpeningDate: false, mealDate: mealDate,
      mealTime: nil, dayTimeZone: dayZone, window: window, now: Date(timeIntervalSince1970: 0)))
    let opening = try #require(suggestion.opensAt)
    let parts = Calendar(identifier: .gregorian).dateComponents(in: bookingZone, from: opening)
    #expect(parts.hour == 9)
    #expect(parts.minute == 0)

    let dayZoneWindow = BookingWindow(
      rule: .daysAhead(30, releaseTime: LocalTime(hour: 9, minute: 0)), timeZoneID: nil,
      sourceURL: "https://example.com", quote: "Thirty days", foundAt: Date(timeIntervalSince1970: 1))
    let dayZoneSuggestion = try #require(BookingSuggestion.make(
      status: .toBook, kind: .food, hasOpeningDate: false, mealDate: mealDate,
      mealTime: nil, dayTimeZone: dayZone, window: dayZoneWindow, now: Date(timeIntervalSince1970: 0)))
    let dayZoneOpening = try #require(dayZoneSuggestion.opensAt)
    let dayZoneParts = Calendar(identifier: .gregorian).dateComponents(in: dayZone, from: dayZoneOpening)
    #expect(dayZoneParts.hour == 9)
    #expect(dayZoneParts.minute == 0)

    let ruleOnly = try #require(BookingSuggestion.make(
      status: .toBook, kind: .food, hasOpeningDate: false, mealDate: nil,
      mealTime: nil, dayTimeZone: dayZone, window: window, now: Date(timeIntervalSince1970: 0)))
    #expect(ruleOnly.opensAt == nil)
    #expect(ruleOnly.rule == window.rule)
  }

  @Test func suggestionRequiresAnUnscheduledFoodIdeaMarkedToBook() throws {
    let zone = try #require(TimeZone(identifier: "UTC"))
    let window = BookingWindow(
      rule: .anyTime, timeZoneID: nil, sourceURL: "https://example.com", quote: "Any time",
      foundAt: Date(timeIntervalSince1970: 1))
    let args: [(BookingStatus?, IdeaKind?, Bool)] = [
      (.booked, .food, false), (.notNeeded, .food, false), (nil, .food, false),
      (.toBook, .activity, false), (.toBook, .stay, false), (.toBook, .food, true),
    ]
    for (status, kind, hasOpeningDate) in args {
      #expect(BookingSuggestion.make(
        status: status, kind: kind, hasOpeningDate: hasOpeningDate, mealDate: nil,
        mealTime: nil, dayTimeZone: zone, window: window, now: Date(timeIntervalSince1970: 0)) == nil)
    }
    #expect(BookingSuggestion.make(
      status: .toBook, kind: .food, hasOpeningDate: false, mealDate: nil,
      mealTime: nil, dayTimeZone: zone, window: nil, now: Date(timeIntervalSince1970: 0)) == nil)
  }

  @Test func movedNonFoodStopCanOfferItsExistingRule() throws {
    let note = try #require(VisitNoteBookingRule.parse("Booking opens 30 days ahead at 9 AM MT"))
    let arguments = ResolvedBookingRule.note(note)
    let meal = LocalDate(year: 2027, month: 2, day: 7)
    let zone = try #require(TimeZone(identifier: "America/Denver"))
    #expect(BookingSuggestion.make(status: .toBook, kind: .drink, mealDate: meal, mealTime: nil,
      dayTimeZone: zone, resolvedRule: arguments, now: Date(timeIntervalSince1970: 0)) == nil)
    #expect(BookingSuggestion.make(status: .toBook, kind: .drink, mealDate: meal, mealTime: nil,
      dayTimeZone: zone, resolvedRule: arguments, now: Date(timeIntervalSince1970: 0), allowNonFood: true)?.opensAt != nil)
  }

  @Test func ruleFormattingUsesSuppliedTimeZoneAndHumanizesDateAndCounts() throws {
    let kiritimati = try #require(TimeZone(identifier: "Pacific/Kiritimati"))
    let formatted = BookingOpeningFormat.ruleString(
      .daysAhead(1, releaseTime: LocalTime(hour: 9, minute: 0)), timeZone: kiritimati,
      locale: Locale(identifier: "en_US"))
    #expect(formatted.contains("1 day ahead"))
    #expect(formatted.contains("9:00"))
    #expect(formatted.contains("AM"))
    #expect(BookingOpeningFormat.ruleString(
      .monthly(dayOfMonth: 1, monthsAhead: 1, releaseTime: nil), timeZone: kiritimati
    ).contains("1 month ahead"))
    #expect(BookingOpeningFormat.ruleString(
      .sameDayMonthsAhead(1, releaseTime: nil), timeZone: kiritimati
    ).contains("same day, 1 month ahead"))
    let fixed = BookingOpeningFormat.ruleString(
      .fixedDate(LocalDateTime(date: LocalDate(year: 2027, month: 2, day: 1), time: LocalTime(hour: 10, minute: 0)!)),
      timeZone: kiritimati, locale: Locale(identifier: "en_US"))
    #expect(!fixed.contains("2027-02-01"))
  }
}
