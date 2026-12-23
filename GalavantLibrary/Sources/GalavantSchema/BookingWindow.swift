import Foundation
import BookingWindowKit

public enum BookingWindowSource: String, Codable, Equatable, Sendable {
  case chat, scout

  public var displayName: String {
    switch self {
    case .chat: "Chat"
    case .scout: "Scout"
    }
  }
}

public struct BookingWindow: Codable, Equatable, Sendable {
  public var rule: BookingWindowRule
  public var timeZoneID: String?
  public var sourceURL: String
  public var quote: String
  public var source: BookingWindowSource
  public var foundAt: Date

  public init(rule: BookingWindowRule, timeZoneID: String?, sourceURL: String, quote: String, source: BookingWindowSource = .chat, foundAt: Date) {
    self.rule = rule; self.timeZoneID = timeZoneID; self.sourceURL = sourceURL; self.quote = quote; self.source = source; self.foundAt = foundAt
  }

  public static func decode(_ encoded: String?) -> BookingWindow? {
    guard let encoded, let data = encoded.data(using: .utf8) else { return nil }
    return try? JSONDecoder().decode(Self.self, from: data)
  }

  public func encoded() -> String? {
    guard let data = try? JSONEncoder().encode(self) else { return nil }
    return String(data: data, encoding: .utf8)
  }

  public static func fromHandoff(_ object: [String: Any], now: Date) -> BookingWindow? {
    guard let kind = object["kind"] as? String,
      let sourceURL = object["source_url"] as? String,
      let quote = object["quote"] as? String,
      let url = URL(string: sourceURL), url.scheme != nil
    else { return nil }
    let time = (object["release_time"] as? String).flatMap(LocalTime.init(iso8601:))
    let rule: BookingWindowRule
    switch kind {
    case "days_ahead":
      guard let days = object["days"] as? Int, days >= 0 else { return nil }
      if object["release_time"] != nil && time == nil { return nil }
      rule = .daysAhead(days, releaseTime: time)
    case "monthly":
      guard let day = object["day_of_month"] as? Int, let months = object["months_ahead"] as? Int,
        (1...31).contains(day), months >= 0 else { return nil }
      if object["release_time"] != nil && time == nil { return nil }
      rule = .monthly(dayOfMonth: day, monthsAhead: months, releaseTime: time)
    case "same_day_months_ahead":
      guard let months = object["months_ahead"] as? Int, months >= 0 else { return nil }
      if object["release_time"] != nil && time == nil { return nil }
      rule = .sameDayMonthsAhead(months, releaseTime: time)
    case "fixed_date":
      guard let dateText = object["date"] as? String, let date = LocalDate(iso8601: dateText),
        let time else { return nil }
      rule = .fixedDate(LocalDateTime(date: date, time: time))
    case "any_time": rule = .anyTime
    default: return nil
    }
    return BookingWindow(rule: rule, timeZoneID: object["time_zone"] as? String, sourceURL: sourceURL, quote: quote, foundAt: now)
  }
}

public struct BookingWindowHandoff: Codable, Equatable, Sendable {
  public var kind: String
  public var days: Int?
  public var dayOfMonth: Int?
  public var monthsAhead: Int?
  public var date: String?
  public var releaseTime: String?
  public var timeZone: String?
  public var sourceURL: String
  public var quote: String
  public var source: BookingWindowSource?
  public var foundAt: Date?

  enum CodingKeys: String, CodingKey {
    case kind, days, date, quote, source
    case dayOfMonth = "day_of_month"
    case monthsAhead = "months_ahead"
    case releaseTime = "release_time"
    case timeZone = "time_zone"
    case sourceURL = "source_url"
    case foundAt = "found_at"
  }

  public init(from window: BookingWindow) {
    switch window.rule {
    case let .daysAhead(days, time):
      kind = "days_ahead"; self.days = days; dayOfMonth = nil; monthsAhead = nil; date = nil; releaseTime = time?.iso8601
    case let .monthly(day, months, time):
      kind = "monthly"; days = nil; dayOfMonth = day; monthsAhead = months; date = nil; releaseTime = time?.iso8601
    case let .sameDayMonthsAhead(months, time):
      kind = "same_day_months_ahead"; days = nil; dayOfMonth = nil; monthsAhead = months; date = nil; releaseTime = time?.iso8601
    case let .fixedDate(value):
      kind = "fixed_date"; days = nil; dayOfMonth = nil; monthsAhead = nil; date = value.date.iso8601; releaseTime = value.time.iso8601
    case .anyTime:
      kind = "any_time"; days = nil; dayOfMonth = nil; monthsAhead = nil; date = nil; releaseTime = nil
    }
    timeZone = window.timeZoneID
    sourceURL = window.sourceURL
    quote = window.quote
    source = window.source
    foundAt = window.foundAt
  }

  public init(from decoder: any Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    kind = try values.decode(String.self, forKey: .kind)
    days = try values.decodeIfPresent(Int.self, forKey: .days)
    dayOfMonth = try values.decodeIfPresent(Int.self, forKey: .dayOfMonth)
    monthsAhead = try values.decodeIfPresent(Int.self, forKey: .monthsAhead)
    date = try values.decodeIfPresent(String.self, forKey: .date)
    releaseTime = try values.decodeIfPresent(String.self, forKey: .releaseTime)
    timeZone = try values.decodeIfPresent(String.self, forKey: .timeZone)
    sourceURL = try values.decode(String.self, forKey: .sourceURL)
    quote = try values.decode(String.self, forKey: .quote)
    source = try values.decodeIfPresent(BookingWindowSource.self, forKey: .source)
    foundAt = try values.decodeIfPresent(Date.self, forKey: .foundAt)
  }

  public func bookingWindow(foundAt fallbackFoundAt: @autoclosure () -> Date) -> BookingWindow? {
    var object: [String: Any] = ["kind": kind, "source_url": sourceURL, "quote": quote]
    if let days { object["days"] = days }
    if let dayOfMonth { object["day_of_month"] = dayOfMonth }
    if let monthsAhead { object["months_ahead"] = monthsAhead }
    if let date { object["date"] = date }
    if let releaseTime { object["release_time"] = releaseTime }
    if let timeZone { object["time_zone"] = timeZone }
    guard var window = BookingWindow.fromHandoff(object, now: foundAt ?? fallbackFoundAt()) else { return nil }
    window.source = source ?? .chat
    return window
  }
}

public struct BookingSuggestion: Equatable, Sendable {
  public var opensAt: Date?
  public var rule: BookingWindowRule

  public static func make(
    status: BookingStatus?, kind: IdeaKind?, mealDate: LocalDate?, mealTime: LocalTime?,
    dayTimeZone: TimeZone, resolvedRule: ResolvedBookingRule?, now: Date, allowNonFood: Bool = false
  ) -> BookingSuggestion? {
    guard status == .toBook, kind == .food || allowNonFood, let resolvedRule else { return nil }
    let zone = resolvedRule.timeZoneID.flatMap(TimeZone.init(identifier:)) ?? dayTimeZone
    let opening = mealDate.flatMap { resolvedRule.rule.opening(forMealOn: $0, mealTime: mealTime, in: zone, now: now) }
    return BookingSuggestion(opensAt: opening, rule: resolvedRule.rule)
  }

  public static func make(
    status: BookingStatus?, kind: IdeaKind?, hasOpeningDate: Bool, mealDate: LocalDate?, mealTime: LocalTime?,
    dayTimeZone: TimeZone, window: BookingWindow?, now: Date
  ) -> BookingSuggestion? {
    guard status == .toBook, kind == .food, !hasOpeningDate, let window else { return nil }
    let zone = window.timeZoneID.flatMap(TimeZone.init(identifier:)) ?? dayTimeZone
    let opening = mealDate.flatMap { window.rule.opening(forMealOn: $0, mealTime: mealTime, in: zone, now: now) }
    return BookingSuggestion(opensAt: opening, rule: window.rule)
  }
}
