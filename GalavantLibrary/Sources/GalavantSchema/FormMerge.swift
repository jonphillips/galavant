import Foundation
import SQLiteData

/// Apply only changes made since the editor opened to the latest stored value.
public func mergeField<Value: Equatable>(_ opened: Value, _ draft: Value, _ current: Value) -> Value {
  draft == opened ? current : draft
}

public func mergeSelection<Element: Hashable>(
  opened: Set<Element>, draft: Set<Element>, current: Set<Element>
) -> Set<Element> {
  current.union(draft.subtracting(opened)).subtracting(opened.subtracting(draft))
}

extension Idea.Draft {
  public static func merging(opened: Self, draft: Self, current: Self) -> Self {
    var result = current
    result.name = mergeField(opened.name, draft.name, current.name)
    result.description = mergeField(opened.description, draft.description, current.description)
    result.notes = mergeField(opened.notes, draft.notes, current.notes)
    result.kind = mergeField(opened.kind, draft.kind, current.kind)
    result.regionName = mergeField(opened.regionName, draft.regionName, current.regionName)
    result.address = mergeField(opened.address, draft.address, current.address)
    result.phone = mergeField(opened.phone, draft.phone, current.phone)
    result.url = mergeField(opened.url, draft.url, current.url)
    result.visited = mergeField(opened.visited, draft.visited, current.visited)
    result.enrichedAt = mergeField(opened.enrichedAt, draft.enrichedAt, current.enrichedAt)
    result.bookingWindow = mergeField(opened.bookingWindow, draft.bookingWindow, current.bookingWindow)
    result.mapItemIdentifier = mergeField(opened.mapItemIdentifier, draft.mapItemIdentifier, current.mapItemIdentifier)
    result.travelPartyID = mergeField(opened.travelPartyID, draft.travelPartyID, current.travelPartyID)
    if opened.latitude != draft.latitude || opened.longitude != draft.longitude {
      result.latitude = draft.latitude
      result.longitude = draft.longitude
    }
    if opened.openingHours != draft.openingHours || opened.structuredHours != draft.structuredHours
      || opened.hoursProvenance != draft.hoursProvenance || opened.hoursVerifiedAt != draft.hoursVerifiedAt
    {
      result.openingHours = draft.openingHours
      result.structuredHours = draft.structuredHours
      result.hoursProvenance = draft.hoursProvenance
      result.hoursVerifiedAt = draft.hoursVerifiedAt
    }
    return result
  }
}

extension Trip.Draft {
  public var certainty: Certainty {
    Certainty(stage: certaintyStage, somedayRank: somedayRank, targetYear: targetYear,
      targetQuarter: targetQuarter, startDate: startDate)
  }

  public static func merging(opened: Self, draft: Self, current: Self) -> Self {
    var result = current
    result.name = mergeField(opened.name, draft.name, current.name)
    result.notes = mergeField(opened.notes, draft.notes, current.notes)
    result.lengthInDays = mergeField(opened.lengthInDays, draft.lengthInDays, current.lengthInDays)
    result.mainTransportMode = mergeField(opened.mainTransportMode, draft.mainTransportMode, current.mainTransportMode)
    result.travelPartyID = mergeField(opened.travelPartyID, draft.travelPartyID, current.travelPartyID)
    result.apply(mergeField(opened.certainty, draft.certainty, current.certainty))
    return result
  }
}

extension TripIdea {
  /// Merge the fields shared by the stop and freeform editors.
  public static func saveEditor(opened: Self, draft: Self, editPin: Bool, in db: Database) throws {
    guard let current = try TripIdea.find(opened.id).fetchOne(db) else { return }
    let note = mergeField(opened.inlineNote, draft.inlineNote, current.inlineNote)
    let title = mergeField(opened.inlineTitle, draft.inlineTitle, current.inlineTitle)
    var latitude = current.inlineLatitude
    var longitude = current.inlineLongitude
    if opened.inlineLatitude != draft.inlineLatitude || opened.inlineLongitude != draft.inlineLongitude {
      latitude = draft.inlineLatitude
      longitude = draft.inlineLongitude
    }
    if current.ideaID == nil {
      try editFreeform(stopID: current.id, title: title ?? "", note: note,
        latitude: latitude, longitude: longitude, in: db)
    } else {
      try setInlineNote(stopID: current.id, note: note, in: db)
    }
    let details = BookingDetails(
      confirmationNumber: mergeField(opened.confirmationNumber, draft.confirmationNumber, current.confirmationNumber),
      bookingURL: mergeField(opened.bookingURL, draft.bookingURL, current.bookingURL),
      partySize: mergeField(opened.partySize, draft.partySize, current.partySize))
    try setBookingDetails(confirmationNumber: details.confirmationNumber, bookingURL: details.bookingURL,
      partySize: details.partySize, stopID: current.id, in: db)
    if opened.bookingStatus != draft.bookingStatus {
      try setBookingStatus(draft.bookingStatus, stopID: current.id, in: db)
    }
    if editPin, opened.pinnedDate != draft.pinnedDate {
      try setPinnedReservation(draft.pinnedDate.map { ReservationPin(date: $0) }, stopID: current.id, in: db)
    }
    if opened.bookingOpensAt != draft.bookingOpensAt {
      try TripIdea.find(current.id).update {
        $0.bookingOpensAt = #bind(draft.bookingOpensAt)
        $0.bookingOpensForDate = #bind(draft.bookingOpensForDate)
      }.execute(db)
    }
  }
}

extension TripStay {
  public static func saveEditor(opened: Self, draft: Self, in db: Database) throws {
    guard let current = try TripStay.find(opened.id).fetchOne(db) else { return }
    let identityChanged = opened.ideaID != draft.ideaID || opened.inlineTitle != draft.inlineTitle
    let daysChanged = opened.checkInDay != draft.checkInDay || opened.checkOutDay != draft.checkOutDay
    try edit(stayID: current.id,
      ideaID: identityChanged ? draft.ideaID : current.ideaID,
      title: identityChanged ? draft.inlineTitle : current.inlineTitle,
      note: mergeField(opened.inlineNote, draft.inlineNote, current.inlineNote),
      checkInDay: daysChanged ? draft.checkInDay : current.checkInDay,
      checkOutDay: daysChanged ? draft.checkOutDay : current.checkOutDay,
      checkInTime: mergeField(opened.checkInTime, draft.checkInTime, current.checkInTime),
      checkOutTime: mergeField(opened.checkOutTime, draft.checkOutTime, current.checkOutTime),
      plannedCheckInTime: mergeField(opened.plannedCheckInTime, draft.plannedCheckInTime, current.plannedCheckInTime),
      plannedCheckOutTime: mergeField(opened.plannedCheckOutTime, draft.plannedCheckOutTime, current.plannedCheckOutTime),
      in: db)
    try setBookingDetails(
      confirmationNumber: mergeField(opened.confirmationNumber, draft.confirmationNumber, current.confirmationNumber),
      bookingURL: mergeField(opened.bookingURL, draft.bookingURL, current.bookingURL),
      stayID: current.id, in: db)
    if opened.bookingStatus != draft.bookingStatus {
      try setBookingStatus(draft.bookingStatus, stayID: current.id, in: db)
    }
  }
}
