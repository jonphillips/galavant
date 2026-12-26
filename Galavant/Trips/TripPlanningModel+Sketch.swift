import Foundation
import GalavantSchema
import SQLiteData

/// The trip-sketch surface's state and write actions (ADR-0012,
/// docs/efforts/archive/trip-sketch-design.md): the shape of a trip — how many days, and
/// which region each part sits in — decided before any stop exists.
///
/// The span math is the pure `TripSketch` value type in `GalavantSchema`; what lives
/// here is presentation and persistence. Edits persist **live** (as the rest of the
/// planning surface does — the day-header region chip, the canvas lenses), so a
/// per-span "Add lodging" or "Attach regions…" can hand off to those editors without
/// stranding half-made region assignments behind an unconfirmed sheet.
extension TripPlanningModel {
  /// The current sketch as a pure value — the sheet's working seed. Reads the
  /// trip's length and its per-day region rows directly rather than through `plan`,
  /// which rebuilds the whole join graph.
  var sketch: TripSketch {
    TripSketch(
      lengthInDays: trip?.lengthInDays ?? 1,
      dayRegions: allTripDayRegions.filter { $0.tripID == tripID })
  }

  /// Present the trip-sketch sheet (the "···" menu and the empty-itinerary CTA).
  func sketchTapped(focusingDay day: Int? = nil) {
    destination = .sketch(TripSketchPresentation(focusDay: day))
  }

  /// The `MapRegion` for a span's assigned id, resolved live against the region pool
  /// (ADR-0007 read-time reconciliation — a since-deleted region drops out).
  func region(_ id: MapRegion.ID?) -> MapRegion? {
    guard let id else { return nil }
    return regions.first { $0.id == id }
  }

  /// Apply the days edited in the sketch to the current stored layout. Regions left past the trip's
  /// end by the trip form are dropped, so a day the sketch adds back starts unassigned.
  func persistSketch(_ sketch: TripSketch, replacing previous: TripSketch, assigning days: ClosedRange<Int>? = nil) {
    let tripID = tripID
    let length = sketch.lengthInDays
    let before = previous.assignments()
    let after = sketch.assignments()
    withErrorReporting {
      try database.write { db in
        guard let storedLength = try Trip.find(tripID).fetchOne(db)?.lengthInDays else { return }
        let currentLength = length == previous.lengthInDays ? storedLength : length
        if currentLength != storedLength {
          try Trip.setLength(currentLength, tripID: tripID, in: db)
        }
        let rows = try TripDayRegion.where { $0.tripID.eq(tripID) }.fetchAll(db)
        var current = Dictionary(uniqueKeysWithValues: TripDayRegion.converged(rows)
          .map { ($0.dayNumber, $0.regionID) })
          .filter { $0.key <= min(storedLength, currentLength) }
        for day in Set(before.keys).union(after.keys) where day >= 1 && day <= currentLength && before[day] != after[day] {
          current[day] = after[day]
        }
        if let days {
          for day in days where day >= 1 && day <= currentLength { current[day] = after[day] }
        }
        try TripDayRegion.replaceAssignments(current, forTrip: tripID, in: db)
      }
    }
  }

  /// Move a day and its design facts in the schema transaction. A lock discovered
  /// at write time is returned for the sheet's refusal alert.
  func moveDay(_ move: DayMove) -> DayMoveRefusal? {
    do {
      try database.write { db in
        try Trip.moveDay(move, tripID: tripID, now: now, in: db)
      }
      return nil
    } catch let refusal as DayMoveRefusal {
      return refusal
    } catch {
      withErrorReporting { throw error }
      return nil
    }
  }

  /// "Add lodging for these nights" — seed the existing lodging editor to the span
  /// (check-in on its first day, check-out the morning after its last). Reuses the
  /// tested `StaySheet` write path; this only seeds the draft (Q2 of the design
  /// note). Replaces the sketch presentation with the stay editor.
  func addLodging(forSpan span: DaySpan) {
    let length = max(2, trip?.lengthInDays ?? 2)
    let checkIn = min(max(1, span.startDay), length - 1)
    let checkOut = min(max(checkIn + 1, span.endDay + 1), length)
    destination = .stay(StayDraft(checkInDay: checkIn, checkOutDay: checkOut))
  }
}
