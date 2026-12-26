import Foundation
import SQLiteData

/// Assigns one of a trip's `MapRegion`s to a specific day (ADR-0012) — the
/// planning unit that scopes the day's idea pool (slice B), labels the day, and
/// frames the day's map *while it has no located stops yet*. A multi-sub-region
/// trip (Provence / Loire / Normandy) names which days sit in which sub-region,
/// independent of where any hotel geocoded.
///
/// Single real foreign key to `Trip` (rides the trip, cascade-deletes with it);
/// `regionID` is a loose UUID, not a SQL FK, per the single-FK sharing rule
/// (ADR-0007). Orphans (region deleted) are tolerated — a missing region just drops
/// out on read, the same as `TripRegion`. At most one row per `(tripID, dayNumber)`:
/// the write path replaces any existing assignment for the day.
@Table
public struct TripDayRegion: Identifiable, Equatable, Sendable {
  public let id: UUID
  public var tripID: Trip.ID
  public var dayNumber: Int
  public var regionID: MapRegion.ID

  public init(id: UUID, tripID: Trip.ID, dayNumber: Int, regionID: MapRegion.ID) {
    self.id = id
    self.tripID = tripID
    self.dayNumber = dayNumber
    self.regionID = regionID
  }
}

extension TripDayRegion {
  /// Intentionally lossy projection that drops duplicate assignments, keeping the lowest ID.
  public static func converged(_ rows: [Self]) -> [Self] {
    rows.convergingByKey { DayKey(tripID: $0.tripID, day: $0.dayNumber) }.survivors
  }

  public static func regionID(forTrip tripID: Trip.ID, day: Int, in db: Database) throws -> MapRegion.ID? {
    let rows = try Self.where { $0.tripID.eq(tripID) && $0.dayNumber.eq(day) }.fetchAll(db)
    return converged(rows).first?.regionID
  }

  public static func setRegion(
    _ regionID: MapRegion.ID?, forTrip tripID: Trip.ID, day: Int, in db: Database
  ) throws {
    var assignments = Dictionary(uniqueKeysWithValues: converged(
      try Self.where { $0.tripID.eq(tripID) }.fetchAll(db)
    ).map { ($0.dayNumber, $0.regionID) })
    assignments[day] = regionID
    try replaceAssignments(assignments, forTrip: tripID, in: db)
  }

  /// Reconcile the layout, preserving unchanged rows and existing identities.
  public static func replaceAssignments(
    _ assignments: [Int: MapRegion.ID], forTrip tripID: Trip.ID, in db: Database
  ) throws {
    let rows = try Self.where { $0.tripID.eq(tripID) }.fetchAll(db)
    let occupiedIDs = Set(try Self.all.fetchAll(db).map(\.id))
    let converged = rows.convergingByKey(\.dayNumber)
    for loser in converged.losers {
      try Self.find(loser.id).delete().execute(db)
    }
    let existing = Dictionary(uniqueKeysWithValues: converged.survivors.map { ($0.dayNumber, $0) })
    for (day, row) in existing {
      guard let regionID = assignments[day] else {
        try Self.find(row.id).delete().execute(db)
        continue
      }
      if row.regionID != regionID {
        try Self.find(row.id).update { $0.regionID = #bind(regionID) }.execute(db)
      }
    }
    for day in assignments.keys.sorted() where existing[day] == nil {
      guard let regionID = assignments[day] else { continue }
      let derived = CalendarReconciliationFingerprint.dayRegionID(tripID: tripID, day: day)
      // Older builds could move an assignment while retaining its original ID.
      let id = occupiedIDs.contains(derived) ? UUID() : derived
      try Self.insert {
        Self.Draft(Self(id: id, tripID: tripID, dayNumber: day, regionID: regionID))
      }.execute(db)
    }
  }
}

private struct DayKey: Hashable {
  var tripID: Trip.ID
  var day: Int
}
