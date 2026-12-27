import SwiftUI

/// A numbered stop marker. Map pins use their day's color; itinerary badges use a
/// neutral fill with primary text. On the map it swells and lifts when selected.
struct SequencePin: View {
  enum Style { case day(Int), neutral }

  let number: Int
  let style: Style
  var selected: Bool = false

  var body: some View {
    Text("\(number)")
      .font(.caption.bold())
      .foregroundStyle(foreground)
      .frame(width: 26, height: 26)
      .background(Circle().fill(fill))
      .overlay {
        if case .day = style {
          Circle().strokeBorder(.white, lineWidth: 2)
        }
      }
      .scaleEffect(selected ? 1.35 : 1)
      .shadow(radius: selected ? 4 : 1)
      .animation(.spring(duration: 0.25), value: selected)
  }

  private var foreground: Color {
    switch style {
    case let .day(day): DayPalette.foreground(forDay: day)
    case .neutral: .primary
    }
  }

  private var fill: Color {
    switch style {
    case let .day(day): DayPalette.color(forDay: day)
    case .neutral: Color(.secondarySystemFill)
    }
  }
}
