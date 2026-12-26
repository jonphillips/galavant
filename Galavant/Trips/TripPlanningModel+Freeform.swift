import CoreLocation
import Foundation
import GalavantSchema
import SQLiteData

extension TripPlanningModel {
  /// Mirrors a coordinate edit from the sheet into the presentation destination
  /// so the canvas can show the unsaved pin while the editor remains open.
  func updateFreeformDraftCoordinate(_ coordinate: CLLocationCoordinate2D?) {
    guard case let .freeformStop(current) = destination else { return }
    var draft = current
    draft.coordinate = coordinate
    destination = .freeformStop(draft)
  }

  /// Commit the custom-stop editor: create a new stop (placed on its chosen day,
  /// or left in the bucket), or update the edited one's content. A blank title
  /// is dropped (the sheet's Save is disabled, but guard anyway).
  func saveFreeform(_ draft: FreeformStopDraft) {
    let title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !title.isEmpty, let tripID = trip?.id else { return }
    let trimmedNote = draft.note.trimmingCharacters(in: .whitespacesAndNewlines)
    let note = trimmedNote.isEmpty ? nil : trimmedNote
    let canEditPin = draft.stopID.map {
      calendarTimeAuthority(for: $0) == .manual
    } ?? draft.booking.canEditPin
    if let opened = draft.opened {
      saveEditedFreeform(draft, opened: opened, title: title, note: note, canEditPin: canEditPin)
      destination = nil
      return
    }
    var savedStopID: TripIdea.ID?
    withErrorReporting {
      try database.write { db in
        if let stopID = draft.stopID {
          savedStopID = stopID
          try TripIdea.editFreeform(
            stopID: stopID,
            title: title,
            note: note,
            latitude: draft.coordinate?.latitude,
            longitude: draft.coordinate?.longitude,
            in: db)
        } else if let targetStopID = draft.alternativeToStopID {
          savedStopID = try TripIdea.addFreeformAlternative(
            title: title,
            note: note,
            latitude: draft.coordinate?.latitude,
            longitude: draft.coordinate?.longitude,
            to: targetStopID,
            in: db)
        } else {
          let id = try TripIdea.createFreeform(
            tripID: tripID,
            title: title,
            note: note,
            latitude: draft.coordinate?.latitude,
            longitude: draft.coordinate?.longitude,
            in: db)
          savedStopID = id
          if let day = draft.day {
            try TripIdea.schedule(.day(day), stopID: id, in: db)
          }
        }
        if let savedStopID {
          try saveNewFreeformBooking(draft.booking, stopID: savedStopID, canEditPin: canEditPin, in: db)
        }
      }
    }
    destination = nil
  }
  private func saveEditedFreeform(
    _ draft: FreeformStopDraft, opened: TripIdea, title: String, note: String?, canEditPin: Bool
  ) {
    withErrorReporting {
      try database.write { db in
        var edited = opened
        edited.inlineTitle = title
        edited.inlineNote = note
        edited.inlineLatitude = draft.coordinate?.latitude
        edited.inlineLongitude = draft.coordinate?.longitude
        draft.booking.applyEdits(to: &edited)
        try TripIdea.saveEditor(opened: opened, draft: edited, editPin: canEditPin, in: db)
      }
    }
  }

  private func saveNewFreeformBooking(
    _ booking: BookingFieldsDraft, stopID: TripIdea.ID, canEditPin: Bool, in db: Database
  ) throws {
    if let status = booking.statusToWrite {
      try TripIdea.setBookingStatus(status, stopID: stopID, in: db)
    }
    if canEditPin {
      try TripIdea.setPinnedReservation(booking.reservationPin, stopID: stopID, in: db)
    }
    let details = booking.bookingDetails
    try TripIdea.setBookingDetails(confirmationNumber: details.confirmationNumber,
      bookingURL: details.bookingURL, partySize: details.partySize, stopID: stopID, in: db)
  }

}
