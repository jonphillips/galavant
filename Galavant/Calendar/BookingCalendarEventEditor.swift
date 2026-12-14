import EventKit
import EventKitUI
import GalavantSchema
import SwiftUI
import UIKit

/// Apple's editor owns the final calendar choice and save action. The app only
/// supplies a draft event and optional preselection.
struct BookingCalendarEventEditor: UIViewControllerRepresentable {
  let reminder: BookingCalendarReminder
  let eventStore: EKEventStore
  let selectedCalendarID: String?
  let onFinish: () -> Void

  func makeCoordinator() -> Coordinator {
    Coordinator(onFinish: onFinish)
  }

  func makeUIViewController(context: Context) -> EKEventEditViewController {
    let controller = EKEventEditViewController()
    let event = EKEvent(eventStore: eventStore)
    event.title = reminder.title
    event.startDate = reminder.start
    event.endDate = reminder.end
    event.timeZone = reminder.timeZone
    event.url = reminder.url
    event.notes = reminder.notes
    event.alarms = reminder.alarmOffsets.map { EKAlarm(relativeOffset: $0) }
    if let selectedCalendarID,
      let calendar = eventStore.calendar(withIdentifier: selectedCalendarID)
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
