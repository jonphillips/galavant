import Foundation

public enum BookingOpeningCheck: Equatable, Sendable {
  case current
  case moved(from: Date, to: Date)
  case recheck(setFor: LocalDate)

  public static func check(
    status: BookingStatus?, opensAt: Date?, setFor: String?, mealDate: LocalDate?, mealTime: LocalTime?,
    rule: ResolvedBookingRule?, dayTimeZone: TimeZone, now: Date
  ) -> Self {
    guard status == .toBook, let opensAt, let mealDate else { return .current }
    let storedDate = setFor.flatMap(LocalDate.init(iso8601:))
    if storedDate == mealDate { return .current }
    let zone = rule?.timeZoneID.flatMap(TimeZone.init(identifier:)) ?? dayTimeZone
    if let computed = rule?.rule.opening(forMealOn: mealDate, mealTime: mealTime, in: zone, now: now) {
      if computed == opensAt || (computed <= now && opensAt <= now) { return .current }
      return .moved(from: opensAt, to: computed)
    }
    guard let storedDate else { return .current }
    if opensAt <= now && mealDate.iso8601 < storedDate.iso8601 { return .current }
    return .recheck(setFor: storedDate)
  }
}
