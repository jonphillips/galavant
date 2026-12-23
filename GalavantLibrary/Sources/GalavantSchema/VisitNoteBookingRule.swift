import Foundation

/// A rule's origin remains visible: note text is weaker than a sourced window.
public enum ResolvedBookingRule: Equatable, Sendable {
  case window(BookingWindow)
  case note(VisitNoteBookingRule)

  public static func resolve(window: BookingWindow?, visitNote: String?) -> Self? {
    if let window { return .window(window) }
    return visitNote.flatMap(VisitNoteBookingRule.parse).map(Self.note)
  }

  public var rule: BookingWindowRule {
    switch self {
    case let .window(window): window.rule
    case let .note(note): note.rule
    }
  }

  public var timeZoneID: String? {
    switch self {
    case let .window(window): window.timeZoneID
    case let .note(note): note.timeZoneID
    }
  }
}

public struct VisitNoteBookingRule: Equatable, Sendable {
  public let rule: BookingWindowRule
  public let timeZoneID: String?
  public let clause: String

  /// Review-dependent: retain the source clause so the user can judge the inferred rule.
  public static func parse(_ note: String) -> Self? {
    // Protect the periods in clock abbreviations before splitting sentences.
    let protected = note.replacingOccurrences(of: #"(?i)\b([ap])\.(m)\."#, with: "$1∎$2∎", options: .regularExpression)
    // An abbreviation can also end a sentence. Keep a following named zone in
    // the clause; a new capitalized sentence starts a new clause.
    let separated = protected.replacingOccurrences(
      of: #"∎\s+(?=[A-Z])(?!Eastern\b|Central\b|Mountain\b|Pacific\b|Time\b|[ECMP][SD]?T\b)"#,
      with: "∎; ", options: .regularExpression)
    let clauses = separated.components(separatedBy: CharacterSet(charactersIn: ".;!?"))
    var found: [Self] = []
    for raw in clauses {
      let clause = raw.replacingOccurrences(of: "∎", with: ".").trimmingCharacters(in: .whitespacesAndNewlines)
      guard clause.matches(#"(?i)\b(reserv\w*|book\w*|table\w*|release\w*)\b"#) else { continue }
      if clause.matches(#"(?i)\b\d+\s*-?\s*(?:days?|months?)?\s*(?:to|or|and|[-–])\s*\d+\s*-?\s*(?:days?|months?)\b"#) { return nil }
      guard !clause.matches(#"(?i)\bcancel\w*\b"#) else { continue }
      let lead = #"(?i)\b(\d+)\s*(?:-\s*(day|month)s?\b|\s+(day|month)s?\s+(?:ahead|in\s+advance|out|before)\b)"#
      guard let regex = try? NSRegularExpression(pattern: lead) else { return nil }
      let countOfLeads = regex.numberOfMatches(in: clause, range: NSRange(clause.startIndex..., in: clause))
      guard countOfLeads <= 1 else { return nil }
      guard let match = clause.firstMatch(lead), let countText = match[1],
        let count = Int(countText), count > 0 else { continue }
      let unit = (match[2] ?? match[3] ?? "").lowercased()
      var time: LocalTime?
      let clockPattern = #"(?i)\b(?:at\s+)?(\d{1,2})(?::(\d{2}))?\s*(a\.?m\.?|p\.?m\.?)\b|\b(?:at\s+)?(\d{1,2}):(\d{2})\b"#
      guard let clockRegex = try? NSRegularExpression(pattern: clockPattern) else { return nil }
      let clockCount = clockRegex.numberOfMatches(in: clause, range: NSRange(clause.startIndex..., in: clause))
      guard clockCount <= 1 else { return nil }
      if let clock = clause.firstMatch(clockPattern) {
        let hourText = clock[1] ?? clock[4]
        let minuteText = clock[2] ?? clock[5] ?? "0"
        if var hour = hourText.flatMap(Int.init), let minute = Int(minuteText) {
          let meridiem = (clock[3] ?? "").lowercased()
          if !meridiem.isEmpty {
            guard (1...12).contains(hour) else { return nil }
            hour = hour % 12 + (meridiem.hasPrefix("p") ? 12 : 0)
          }
          guard let parsed = LocalTime(hour: hour, minute: minute) else { return nil }
          time = parsed
        }
      }
      let rule: BookingWindowRule = unit == "day"
        ? .daysAhead(count, releaseTime: time) : .sameDayMonthsAhead(count, releaseTime: time)
      let zones: [(String, String)] = [
        (#"(?i)\b(eastern|e[sd]?t)\b"#, "America/New_York"),
        (#"(?i)\b(central|c[sd]?t)\b"#, "America/Chicago"),
        (#"(?i)\b(mountain|m[sd]?t)\b"#, "America/Denver"),
        (#"(?i)\b(pacific|p[sd]?t)\b"#, "America/Los_Angeles"),
      ]
      let matches = zones.filter { clause.matches($0.0) }
      guard matches.count <= 1 else { return nil }
      found.append(Self(rule: rule, timeZoneID: matches.first?.1, clause: clause))
    }
    guard let first = found.first, found.allSatisfy({ $0.rule == first.rule && $0.timeZoneID == first.timeZoneID }) else { return nil }
    return first
  }
}

extension String {
  fileprivate func firstMatch(_ pattern: String) -> [String?]? {
    guard let regex = try? NSRegularExpression(pattern: pattern),
      let result = regex.firstMatch(in: self, range: NSRange(startIndex..., in: self)) else { return nil }
    return (0..<result.numberOfRanges).map { index in
      Range(result.range(at: index), in: self).map { String(self[$0]) }
    }
  }

  fileprivate func matches(_ pattern: String) -> Bool { firstMatch(pattern) != nil }
}
