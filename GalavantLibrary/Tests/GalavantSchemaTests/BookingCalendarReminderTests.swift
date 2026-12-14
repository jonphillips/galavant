import Foundation
import GalavantSchema
import Testing

@Suite struct BookingCalendarReminderTests {
  private let opening = Date(timeIntervalSince1970: 1_800_000_000)
  private let zone = TimeZone(identifier: "Asia/Tokyo")!

  @Test func reminderUsesOpeningAndAddsMarkerAfterBookingContext() throws {
    let reminder = try #require(BookingCalendarReminder(
      item: item(opening: opening, bookingURL: "https://example.com/reserve"),
      tripName: "Kyoto",
      mealDate: opening.addingTimeInterval(86_400),
      calendarTimeZone: zone,
      timeZone: zone,
      bookingWindow: nil
    ))

    #expect(reminder.title == "Book Kikunoi")
    #expect(reminder.start == opening)
    #expect(reminder.end == opening.addingTimeInterval(15 * 60))
    #expect(reminder.timeZone == zone)
    #expect(reminder.alarmOffsets == [-1_800, 0])
    #expect(reminder.url == URL(string: "https://example.com/reserve"))
    #expect(reminder.notes.hasSuffix(BookingCalendarReminder.marker))
    #expect(BookingCalendarReminder.isMarked(notes: reminder.notes))
  }

  @Test func reminderIncludesBookingRuleAndItsSource() throws {
    let window = BookingWindow(
      rule: .daysAhead(30, releaseTime: nil),
      timeZoneID: zone.identifier,
      sourceURL: "https://example.com/policy",
      quote: "Reservations open 30 days ahead.",
      foundAt: opening)
    let reminder = try #require(BookingCalendarReminder(
      item: item(opening: opening),
      tripName: "Kyoto",
      mealDate: opening,
      calendarTimeZone: zone,
      timeZone: zone,
      bookingWindow: window))

    #expect(reminder.notes.contains("30 days ahead"))
    #expect(reminder.notes.contains("https://example.com/policy"))
    #expect(reminder.notes.hasSuffix("\n\(BookingCalendarReminder.marker)"))
  }

  @Test func mealDayIsTheTripDayInTheDeviceCalendarNotTheOpeningZone() throws {
    // Device in Tokyo, restaurant in New York: day 1 starts at Tokyo midnight on
    // Feb 9, which is still Feb 8 in New York.
    var tokyoCalendar = Calendar(identifier: .gregorian)
    tokyoCalendar.timeZone = zone
    let tripDay = try #require(tokyoCalendar.date(from: DateComponents(year: 2027, month: 2, day: 9)))
    let newYork = try #require(TimeZone(identifier: "America/New_York"))
    let reminder = try #require(BookingCalendarReminder(
      item: item(opening: opening),
      tripName: "New York",
      mealDate: tripDay,
      calendarTimeZone: zone,
      timeZone: newYork,
      bookingWindow: nil))
    let expected = BookingOpeningFormat.mealDate(tripDay, timeZone: zone)

    #expect(expected != BookingOpeningFormat.mealDate(tripDay, timeZone: newYork))
    #expect(reminder.notes.contains("\(expected) at 19:00"))
    #expect(!reminder.notes.contains("Dinner"))
  }

  @Test func otherOpeningsDoNotProduceEvents() {
    #expect(BookingCalendarReminder(
      item: item(opening: nil), tripName: "Kyoto", mealDate: opening, calendarTimeZone: zone, timeZone: zone, bookingWindow: nil
    ) == nil)
  }

  @Test func markerSurvivesEditedNotesAndRequiresAnExactTrimmedLine() {
    #expect(BookingCalendarReminder.isMarked(notes: "edited note\n  \(BookingCalendarReminder.marker)  \nmore"))
    #expect(!BookingCalendarReminder.isMarked(notes: "\(BookingCalendarReminder.marker) plus text"))
    #expect(!BookingCalendarReminder.isMarked(notes: "ordinary calendar note"))
    #expect(!BookingCalendarReminder.isMarked(notes: nil))
  }

  private func item(opening: Date?, bookingURL: String? = nil) -> TripBookingItem {
    TripBookingItem(
      row: .stop(UUID()), title: "Kikunoi", day: 1, sortTime: 720, time: "19:00",
      bookingURL: bookingURL, confirmationNumber: nil,
      booking: ResolvedBooking(status: .toBook, source: .explicit),
      opening: opening.map(BookingOpening.opensLater))
  }
}
