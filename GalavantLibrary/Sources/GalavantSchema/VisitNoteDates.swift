import Foundation

public enum VisitNoteDates {
  /// The first explicitly mentioned month and day within the trip, if it is not this stop's day.
  public static func firstDifferentDate(
    in note: String, trip: Trip, stopDate: LocalDate?, calendar: Calendar = .current
  ) -> LocalDate? {
    guard let stopDate, trip.lengthInDays > 0 else { return nil }
    let pattern = #"(?i)\b(?:january|jan|february|feb|march|mar|april|apr|may|june|jun|july|jul|august|aug|september|sep|sept|october|oct|november|nov|december|dec)\.?\s+\d{1,2}\b|\b\d{1,2}\s+(?:january|jan|february|feb|march|mar|april|apr|may|june|jun|july|jul|august|aug|september|sep|sept|october|oct|november|nov|december|dec)\.?\b"#
    guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
    let dates = (1...trip.lengthInDays).compactMap { trip.localDate(forDay: $0, calendar: calendar) }
    let months = ["jan": 1, "feb": 2, "mar": 3, "apr": 4, "may": 5, "jun": 6,
      "jul": 7, "aug": 8, "sep": 9, "oct": 10, "nov": 11, "dec": 12]
    var mentioned: [LocalDate] = []
    for match in regex.matches(in: note, range: NSRange(note.startIndex..., in: note)) {
      guard let range = Range(match.range, in: note) else { continue }
      let words = note[range].lowercased().split { !$0.isLetter && !$0.isNumber }
      guard let monthWord = words.first(where: { $0.first?.isLetter == true }),
        let month = months[String(monthWord.prefix(3))],
        let day = words.first(where: { $0.first?.isNumber == true }).flatMap({ Int($0) }) else { continue }
      mentioned.append(contentsOf: dates.filter { $0.month == month && $0.day == day })
    }
    guard !mentioned.contains(stopDate) else { return nil }
    return mentioned.first
  }
}
