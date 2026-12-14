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

  public init?(
    item: TripBookingItem,
    tripName: String,
    mealDate: Date,
    timeZone: TimeZone,
    bookingWindow: BookingWindow?
  ) {
    guard case let .opensLater(moment)? = item.opening else { return nil }
    title = "Book \(item.title)"
    start = moment
    end = moment.addingTimeInterval(15 * 60)
    self.timeZone = timeZone
    alarmOffsets = Self.alarmOffsets
    let bookingURL = item.bookingURL?.trimmingCharacters(in: .whitespacesAndNewlines)
    url = bookingURL.flatMap(URL.init(string:))

    var lines = [tripName, "Dinner \(BookingOpeningFormat.mealDate(mealDate, timeZone: timeZone))"]
    if let bookingWindow {
      lines.append(BookingOpeningFormat.ruleString(bookingWindow.rule, timeZone: timeZone))
      lines.append(bookingWindow.sourceURL)
    }
    lines.append(Self.marker)
    notes = lines.joined(separator: "\n")
  }

  public static func isMarked(notes: String?) -> Bool {
    notes?.split(whereSeparator: { $0.isNewline })
      .contains { $0.trimmingCharacters(in: .whitespacesAndNewlines) == marker } ?? false
  }
}
