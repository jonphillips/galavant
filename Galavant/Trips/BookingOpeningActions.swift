import GalavantSchema
import SwiftUI

/// The same opening and actions appear on the itinerary card and in To Book.
struct BookingOpeningActions: View {
  @Environment(\.openURL) private var openURL
  let model: TripPlanningModel
  let item: TripBookingItem
  let now: Date
  let edit: () -> Void
  let addCalendar: () -> Void

  private var stop: ResolvedStop? {
    guard case let .stop(id) = item.row else { return nil }
    return model.plan.scheduled.first { $0.id == id }
  }

  private var zone: TimeZone { stop.map { model.bookingZone(for: $0) } ?? .current }
  private var check: BookingOpeningCheck { stop.map { model.bookingCheck(for: $0, now: now) } ?? .current }

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      switch check {
      case let .moved(from, to):
        if let stop, stop.entry.bookingOpensForDate != nil, let day = stop.entry.dayNumber {
          Text("\(subject(stop)) moved to \(mealDay(day)).")
        }
        Text("Booking was \(formatted(from)), now opens \(formatted(to))")
        HStack {
          Button("Update") { model.settleBooking(item, useNew: true, now: now) }.buttonStyle(.borderedProminent)
          Button("Keep \(shortDate(from))") { model.settleBooking(item, useNew: false, now: now) }.buttonStyle(.bordered)
        }
        calendarWarning
      case let .recheck(setFor):
        Text("This booking date was set for \(civilDate(setFor))")
        HStack {
          Button("Change date", action: edit).buttonStyle(.borderedProminent)
          Button("Keep") { model.settleBooking(item, useNew: false, now: now) }.buttonStyle(.bordered)
        }
        calendarWarning
      case .current:
        currentOpening
      }
    }
    .font(.subheadline)
  }

  @ViewBuilder private var currentOpening: some View {
    switch item.opening {
    case .needsDate:
      if let stop, let suggestion = model.bookingSuggestion(for: stop, now: now), let opening = suggestion.opensAt {
        if case let .note(note) = model.bookingRule(for: stop) {
          Text("Chat’s note: “\(note.clause)” → Opens \(formatted(opening))")
        } else {
          Text("Chat: \(BookingOpeningFormat.ruleString(suggestion.rule, timeZone: zone)) → Opens \(formatted(opening))")
        }
        HStack {
          Button("Use") { model.useBookingSuggestion(for: item, now: now) }.buttonStyle(.borderedProminent)
          Button("Add date", action: edit).buttonStyle(.bordered)
        }
      } else {
        if let note = stop?.entry.rationaleVisit, !note.isEmpty { Text(note).lineLimit(2).foregroundStyle(.secondary) }
        Button("Add date", action: edit).buttonStyle(.bordered)
      }
    case let .opensLater(moment):
      Text("Opens \(formatted(moment))").foregroundStyle(.secondary)
      bookingButtons(includeCalendar: true)
      Button("Change date", action: edit).buttonStyle(.bordered)
    case .openNow, .notTracked:
      bookingButtons(includeCalendar: false)
    case .none:
      EmptyView()
    }
  }

  private func bookingButtons(includeCalendar: Bool) -> some View {
    HStack {
      if let url = bookingURL { Button("Book") { openURL(url) }.buttonStyle(.bordered) }
      Button("Mark booked") { model.setBookingStatus(.booked, for: item.row) }.buttonStyle(.borderedProminent)
      if includeCalendar { Button("Add to Calendar", action: addCalendar).buttonStyle(.bordered) }
    }
  }

  private var calendarWarning: some View {
    Text("If you added this to Calendar, replace that event.").font(.caption).foregroundStyle(.secondary)
  }

  private var bookingURL: URL? {
    guard let value = item.bookingURL?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
    return URL(string: URLComponents(string: value)?.scheme == nil ? "https://\(value)" : value)
  }

  private func formatted(_ date: Date) -> String {
    BookingOpeningFormat.string(moment: date, timeZone: zone, deviceTimeZone: .current)
  }

  private func shortDate(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.timeZone = zone
    formatter.setLocalizedDateFormatFromTemplate("MMMd")
    return formatter.string(from: date)
  }

  private func civilDate(_ date: LocalDate) -> String {
    guard let moment = date.date(in: Calendar.current.timeZone) else { return date.iso8601 }
    return BookingOpeningFormat.mealDate(moment, timeZone: Calendar.current.timeZone)
  }

  private func mealDay(_ day: Int) -> String {
    guard let civilDate = model.trip?.localDate(forDay: day),
      let date = civilDate.date(in: Calendar.current.timeZone) else { return dayLabel(day, trip: model.trip) }
    return BookingOpeningFormat.mealDate(date, timeZone: Calendar.current.timeZone)
  }

  private func subject(_ stop: ResolvedStop) -> String {
    guard stop.idea?.kind == .food else { return "This stop" }
    switch stop.entry.schedule {
    case .daypart(_, .dinner): return "Dinner"
    case let .timed(_, start, _):
      if let time = LocalTime(iso8601: start), Meal.forClock(minute: time.hour * 60 + time.minute) == .dinner { return "Dinner" }
      return "This stop"
    default: return "This stop"
    }
  }
}
