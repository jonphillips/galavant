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

private func normalizedNote(_ value: String?) -> String? {
  let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines)
  return trimmed?.isEmpty == false ? trimmed : nil
}

private func mergeNote(_ opened: String?, _ draft: String?, _ current: String?) -> String? {
  normalizedNote(opened) == normalizedNote(draft) ? current : normalizedNote(draft)
}

extension TripIdea {
  public static func merging(opened: Self, draft: Self, current: Self) -> Self {
    var result = current
    result.inlineNote = mergeNote(opened.inlineNote, draft.inlineNote, current.inlineNote)
    result.inlineTitle = mergeField(opened.inlineTitle, draft.inlineTitle, current.inlineTitle)
    if opened.inlineLatitude != draft.inlineLatitude || opened.inlineLongitude != draft.inlineLongitude {
      result.inlineLatitude = draft.inlineLatitude
      result.inlineLongitude = draft.inlineLongitude
    }
    result.confirmationNumber = mergeField(opened.confirmationNumber, draft.confirmationNumber, current.confirmationNumber)
    result.bookingURL = mergeField(opened.bookingURL, draft.bookingURL, current.bookingURL)
    result.partySize = mergeField(opened.partySize, draft.partySize, current.partySize)
    result.bookingStatus = mergeField(opened.bookingStatus, draft.bookingStatus, current.bookingStatus)
    result.pinnedDate = mergeField(opened.pinnedDate, draft.pinnedDate, current.pinnedDate)
    if opened.bookingOpensAt != draft.bookingOpensAt || opened.bookingOpensForDate != draft.bookingOpensForDate {
      result.bookingOpensAt = draft.bookingOpensAt
      result.bookingOpensForDate = draft.bookingOpensForDate
    }
    return result
  }

  /// Apply the merged fields through the operations that maintain the itinerary.
  public static func saveEditor(opened: Self, draft: Self, editPin: Bool, in db: Database) throws {
    guard let current = try TripIdea.find(opened.id).fetchOne(db) else { return }
    let merged = merging(opened: opened, draft: draft, current: current)
    if current.ideaID == nil {
      try editFreeform(stopID: current.id, title: merged.inlineTitle ?? "", note: merged.inlineNote,
        latitude: merged.inlineLatitude, longitude: merged.inlineLongitude, in: db)
    } else {
      try setInlineNote(stopID: current.id, note: merged.inlineNote, in: db)
    }
    try setBookingDetails(confirmationNumber: merged.confirmationNumber, bookingURL: merged.bookingURL,
      partySize: merged.partySize, stopID: current.id, in: db)
    if merged.bookingStatus != current.bookingStatus {
      try setBookingStatus(merged.bookingStatus, stopID: current.id, in: db)
    }
    if editPin, merged.pinnedDate != current.pinnedDate {
      try setPinnedReservation(merged.pinnedDate.map { ReservationPin(date: $0) }, stopID: current.id, in: db)
    }
    if merged.bookingOpensAt != current.bookingOpensAt || merged.bookingOpensForDate != current.bookingOpensForDate {
      try TripIdea.find(current.id).update {
        $0.bookingOpensAt = #bind(merged.bookingOpensAt)
        $0.bookingOpensForDate = #bind(merged.bookingOpensForDate)
      }.execute(db)
    }
  }
}

extension TripStay {
  public static func merging(opened: Self, draft: Self, current: Self) -> Self {
    var result = current
    if opened.ideaID != draft.ideaID || opened.inlineTitle != draft.inlineTitle {
      result.ideaID = draft.ideaID
      result.inlineTitle = draft.inlineTitle
    }
    if opened.checkInDay != draft.checkInDay || opened.checkOutDay != draft.checkOutDay {
      result.checkInDay = draft.checkInDay
      result.checkOutDay = draft.checkOutDay
    }
    result.inlineNote = mergeNote(opened.inlineNote, draft.inlineNote, current.inlineNote)
    result.checkInTime = mergeField(opened.checkInTime, draft.checkInTime, current.checkInTime)
    result.checkOutTime = mergeField(opened.checkOutTime, draft.checkOutTime, current.checkOutTime)
    result.plannedCheckInTime = mergeField(opened.plannedCheckInTime, draft.plannedCheckInTime, current.plannedCheckInTime)
    result.plannedCheckOutTime = mergeField(opened.plannedCheckOutTime, draft.plannedCheckOutTime, current.plannedCheckOutTime)
    result.confirmationNumber = mergeField(opened.confirmationNumber, draft.confirmationNumber, current.confirmationNumber)
    result.bookingURL = mergeField(opened.bookingURL, draft.bookingURL, current.bookingURL)
    result.bookingStatus = mergeField(opened.bookingStatus, draft.bookingStatus, current.bookingStatus)
    return result
  }

  public static func saveEditor(opened: Self, draft: Self, in db: Database) throws {
    guard let current = try TripStay.find(opened.id).fetchOne(db) else { return }
    let merged = merging(opened: opened, draft: draft, current: current)
    try edit(stayID: current.id, ideaID: merged.ideaID, title: merged.inlineTitle, note: merged.inlineNote,
      checkInDay: merged.checkInDay, checkOutDay: merged.checkOutDay,
      checkInTime: merged.checkInTime, checkOutTime: merged.checkOutTime,
      plannedCheckInTime: merged.plannedCheckInTime, plannedCheckOutTime: merged.plannedCheckOutTime, in: db)
    try setBookingDetails(confirmationNumber: merged.confirmationNumber, bookingURL: merged.bookingURL,
      stayID: current.id, in: db)
    if merged.bookingStatus != current.bookingStatus {
      try setBookingStatus(merged.bookingStatus, stayID: current.id, in: db)
    }
  }
}
