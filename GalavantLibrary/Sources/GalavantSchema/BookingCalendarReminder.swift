import Foundation
import BookingWindowKit

/// Calendar event content for a person-chosen reminder that a booking window is opening.
public struct BookingCalendarReminder: Equatable, Identifiable, Sendable {
  public static let marker = "Added by Galavant as a booking reminder."
  public static let alarmOffsets: [TimeInterval] = [-30 * 60, 0]

  public var id: String { "\(title)|\(start.timeIntervalSince1970)" }
  public let title: String
  public let start: Date
  public let end: Date
  public let timeZone: TimeZone
  public let alarmOffsets: [TimeInterval]
  public let url: URL?
  public let notes: String

  /// `mealDate` is the trip's civil day represented in `calendarTimeZone`,
  /// so it's formatted there; `timeZone` is the
  /// opening's zone. Formatting the day in the restaurant's zone can land on the day
  /// before when the device is east of it.
  public init?(
    item: TripBookingItem,
    tripName: String,
    mealDate: Date,
    calendarTimeZone: TimeZone,
    timeZone: TimeZone,
    bookingWindow: BookingWindow?,
    noteRule: ResolvedBookingRule? = nil
  ) {
    guard case let .opensLater(moment)? = item.opening else { return nil }
    title = "Book \(item.title)"
    start = moment
    end = moment.addingTimeInterval(15 * 60)
    self.timeZone = timeZone
    alarmOffsets = Self.alarmOffsets
    let bookingURL = item.bookingURL?.trimmingCharacters(in: .whitespacesAndNewlines)
    url = bookingURL.flatMap(URL.init(string:))

    // Not "Dinner": a tour or a show can carry an opening date by hand (ADR-0056).
    let day = BookingOpeningFormat.mealDate(mealDate, timeZone: calendarTimeZone)
    var lines = [tripName, item.time.map { "\(day) at \($0)" } ?? day]
    if let bookingWindow {
      lines.append(BookingOpeningFormat.ruleString(bookingWindow.rule, timeZone: timeZone))
      lines.append(bookingWindow.sourceURL)
    }
    if case let .note(note) = noteRule {
      lines.append(BookingOpeningFormat.ruleString(note.rule, timeZone: timeZone))
      lines.append(note.clause)
    }
    lines.append(Self.marker)
    notes = lines.joined(separator: "\n")
  }

  public static func isMarked(notes: String?) -> Bool {
    notes?.split(whereSeparator: { $0.isNewline })
      .contains { $0.trimmingCharacters(in: .whitespacesAndNewlines) == marker } ?? false
  }
}
