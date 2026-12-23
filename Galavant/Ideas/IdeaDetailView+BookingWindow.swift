import GalavantSchema
import SwiftUI

extension IdeaDetailView {
  @ViewBuilder func bookingWindowSection(_ idea: Idea) -> some View {
    if let window = idea.bookingWindowValue {
      let zone = window.timeZoneID.flatMap(TimeZone.init(identifier:)) ?? .current
      Section("Booking") {
        Text("\(BookingOpeningFormat.ruleString(window.rule, timeZone: zone)) · From \(window.source.displayName)")
        if let url = URL(string: window.sourceURL) { BookingSourceButton(url: url) }
      }
    }
  }

}
