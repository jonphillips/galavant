import EventKit
import EventKitUI
import GalavantSchema
import SwiftUI
import UIKit

/// Apple's editor owns the final calendar choice and save action. The app only
/// supplies a draft event and optional preselection. It owns its own store, so the
/// read-only `CalendarIngestionClient` never hands out a store that could write.
struct BookingCalendarEventEditor: UIViewControllerRepresentable {
  let reminder: BookingCalendarReminder
  let selectedCalendarID: String?
  let onFinish: () -> Void

  func makeCoordinator() -> Coordinator {
    Coordinator(onFinish: onFinish)
  }

  func makeUIViewController(context: Context) -> EKEventEditViewController {
    let controller = EKEventEditViewController()
    let eventStore = EKEventStore()
    let event = EKEvent(eventStore: eventStore)
    event.title = reminder.title
    event.startDate = reminder.start
    event.endDate = reminder.end
    event.timeZone = reminder.timeZone
    event.url = reminder.url
    event.notes = reminder.notes
    event.alarms = reminder.alarmOffsets.map { EKAlarm(relativeOffset: $0) }
    if let selectedCalendarID,
      let calendar = eventStore.calendar(withIdentifier: selectedCalendarID),
      calendar.allowsContentModifications
    {
      event.calendar = calendar
    }
    controller.eventStore = eventStore
    controller.event = event
    controller.editViewDelegate = context.coordinator
    return controller
  }

  func updateUIViewController(_ controller: EKEventEditViewController, context: Context) {}

  final class Coordinator: NSObject, EKEventEditViewDelegate {
    private let onFinish: () -> Void

    init(onFinish: @escaping () -> Void) {
      self.onFinish = onFinish
    }

    func eventEditViewController(
      _ controller: EKEventEditViewController,
      didCompleteWith action: EKEventEditViewAction
    ) {
      onFinish()
    }
  }
}
