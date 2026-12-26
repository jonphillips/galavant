import Foundation
import SQLiteData

/// A move of one day to another position in a trip's day sequence.
public struct DayMove: Equatable, Sendable {
  public var from: Int
  public var to: Int

  public init(from: Int, to: Int) {
    self.from = from
    self.to = to
  }

  /// Old day → new day, for every day whose position changes.
  public func mapping() -> [Int: Int] {
    guard from != to else { return [:] }
    return Dictionary(uniqueKeysWithValues: affectedDays.compactMap { day in
      guard day != from else { return (day, to) }
      return (day, from < to ? day - 1 : day + 1)
    })
  }

  public var affectedDays: ClosedRange<Int> { min(from, to)...max(from, to) }

  public func validate(locks: [Int: DayLock], dayLabel: (Int) -> String) -> DayMoveRefusal? {
    guard from != to else { return nil }
    for day in affectedDays {
      guard let lock = locks[day] else { continue }
      return .locked(day: day, label: dayLabel(day), lock)
    }
    return nil
  }
}

public enum DayLock: Equatable, Sendable {
  case booking(title: String)
  case past

  var reason: String {
    switch self {
    case let .booking(title): "has a booking: \(title)"
    case .past: "has already happened"
    }
  }
}

public enum DayMoveRefusal: Equatable, Sendable, LocalizedError {
  case locked(day: Int, label: String, DayLock)

  public var errorDescription: String? {
    switch self {
    case let .locked(_, label, lock): "\(label) \(lock.reason)"
    }
  }
}

extension Trip {
  /// Move the day and its design data as one transaction. Stops retain their
  /// stable ids, so the calendar export reconciliation moves their existing events.
  public static func moveDay(
    _ move: DayMove,
    tripID: Trip.ID,
    now: Date,
    in db: Database
  ) throws {
    guard move.from != move.to else { return }
    guard let trip = try Trip.find(tripID).fetchOne(db) else { return }
    guard trip.lengthInDays > 0 else { return }
    guard (1...trip.lengthInDays).contains(move.from),
      (1...trip.lengthInDays).contains(move.to)
    else { return }

    let stops = try TripIdea.where { $0.tripID.eq(tripID) }.fetchAll(db)
    let locks = try TripDayDesign.locks(trip: trip, stops: stops, now: now) { stop in
      if let title = stop.inlineTitle { return title }
      guard let ideaID = stop.ideaID else { return nil }
      return try Idea.find(ideaID).fetchOne(db)?.name
    }
    if let refusal = move.validate(locks: locks, dayLabel: { day in
      guard let date = trip.date(forDay: day) else { return "Day \(day)" }
      return date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
    }) {
      throw refusal
    }

    let mapping = move.mapping()
    let dayRegions = try TripDayRegion.where { $0.tripID.eq(tripID) }.fetchAll(db)
    let dayTimeZones = try TripDayTimeZone.where { $0.tripID.eq(tripID) }.fetchAll(db)
    let dayNotes = try TripDayNote.where { $0.tripID.eq(tripID) }.fetchAll(db)
    for stop in stops where mapping[stop.dayNumber ?? 0] != nil {
      guard let oldDay = stop.dayNumber, let newDay = mapping[oldDay] else { continue }
      try TripIdea.find(stop.id).update { $0.dayNumber = #bind(newDay) }.execute(db)
    }
    let regionsByDay = Dictionary(uniqueKeysWithValues: TripDayRegion.converged(dayRegions)
      .map { ($0.dayNumber, $0.regionID) })
    var movedRegions = regionsByDay
    for source in mapping.keys { movedRegions[source] = nil }
    for (source, destination) in mapping { movedRegions[destination] = regionsByDay[source] }
    try TripDayRegion.replaceAssignments(movedRegions, forTrip: tripID, in: db)

    try moveDesignRows(
      mapping: mapping, tripID: tripID, notes: dayNotes, timeZones: dayTimeZones, in: db)
  }

  private static func moveDesignRows(
    mapping: [Int: Int], tripID: Trip.ID, notes: [TripDayNote],
    timeZones: [TripDayTimeZone], in db: Database
  ) throws {
    // No unique index on (tripID, dayNumber): a synced duplicate must not trap the move.
    let notesByDay = Dictionary(
      notes.map { ($0.dayNumber, $0) }, uniquingKeysWith: { first, _ in first })
    let timeZonesByDay = Dictionary(
      timeZones.map { ($0.dayNumber, $0) }, uniquingKeysWith: { first, _ in first })
    for (sourceDay, destinationDay) in mapping {
      try TripDayNote.set(
        notesByDay[sourceDay]?.note ?? "", forTrip: tripID, day: destinationDay, in: db)
      try TripDayTimeZone.set(
        timeZonesByDay[sourceDay]?.timeZoneIdentifier,
        forTrip: tripID, day: destinationDay, in: db)
    }
  }
}
