import Dependencies
import DependenciesTestSupport
import Foundation
import GalavantSchema
import SQLiteData
import Testing

@Suite struct DayMoveTests {
  @Test("A move maps every intervening day and leaves a self-move empty")
  func mapping() {
    #expect(DayMove(from: 2, to: 5).mapping() == [2: 5, 3: 2, 4: 3, 5: 4])
    #expect(DayMove(from: 5, to: 2).mapping() == [5: 2, 4: 5, 3: 4, 2: 3])
    #expect(DayMove(from: 1, to: 2).mapping() == [1: 2, 2: 1])
    #expect(DayMove(from: 1, to: 5).mapping() == [1: 5, 2: 1, 3: 2, 4: 3, 5: 4])
    #expect(DayMove(from: 3, to: 3).mapping().isEmpty)
    #expect(DayMove(from: 3, to: 3).affectedDays == 3...3)
  }

  @Test("Validation refuses a lock in the affected range, but ignores outside locks and self-moves")
  func validation() {
    let move = DayMove(from: 2, to: 4)
    #expect(move.validate(locks: [3: .past], dayLabel: { "Day \($0)" }) == .locked(
      day: 3, label: "Day 3", .past))
    #expect(move.validate(locks: [1: .past, 5: .past], dayLabel: { "Day \($0)" }) == nil)
    #expect(DayMove(from: 3, to: 3).validate(
      locks: [3: .booking(title: "Erst")], dayLabel: { "Day \($0)" }) == nil)
    #expect(DayMoveRefusal.locked(day: 2, label: "Thu 15 Jul", .booking(title: "Erst"))
      .localizedDescription == "Thu 15 Jul has a booking: Erst")
  }
}

@Suite struct TripDayDesignLockTests {
  @Test("Pinned and booked stops lock their day; skipped bookings stay locked")
  func bookingsLockDays() {
    let trip = Trip(id: UUID(), name: "France", certaintyStage: .dated,
      startDate: date(2027, 7, 14), lengthInDays: 3)
    let pinned = stop(tripID: trip.id, day: 1, title: "Dinner", pinnedDate: date(2027, 7, 14))
    let booked = stop(tripID: trip.id, day: 2, title: "Museum", bookingStatus: .booked)
    var skippedBooking = stop(tripID: trip.id, day: 3, title: "Train", bookingStatus: .booked)
    skippedBooking.skippedAt = date(2027, 7, 1)
    let rows = TripDayDesign.rows(
      trip: trip, dayRegions: [], dayTimeZones: [], dayNotes: [], stays: [],
      stops: [pinned, booked, skippedBooking], ideas: [], now: date(2027, 7, 14))

    #expect(rows.map(\.lock) == [
      .booking(title: "Dinner"), .booking(title: "Museum"), .booking(title: "Train")
    ])
  }

  @Test("A non-scheduled stop with a day locks that day in the row projection")
  func nonScheduledBookingLocksItsDay() {
    let trip = Trip(id: UUID(), name: "France", lengthInDays: 3)
    var alternative = stop(tripID: trip.id, day: 2, title: "Booked alternative", bookingStatus: .booked)
    alternative.status = .considering
    let rows = TripDayDesign.rows(
      trip: trip, dayRegions: [], dayTimeZones: [], dayNotes: [], stays: [],
      stops: [alternative], ideas: [], now: date(2027, 7, 14))
    #expect(rows[1].lock == .booking(title: "Booked alternative"))
  }

  @Test("Past days lock only when the trip is dated")
  func pastAndUndatedLocks() {
    let start = date(2027, 7, 10)
    let dated = Trip(id: UUID(), name: "France", certaintyStage: .dated,
      startDate: start, lengthInDays: 3)
    let datedRows = TripDayDesign.rows(
      trip: dated, dayRegions: [], dayTimeZones: [], dayNotes: [], stays: [], stops: [], ideas: [],
      now: date(2027, 7, 12))
    #expect(datedRows.map(\.lock) == [.past, .past, nil])

    let undated = Trip(id: UUID(), name: "Someday", lengthInDays: 3)
    let undatedRows = TripDayDesign.rows(
      trip: undated, dayRegions: [], dayTimeZones: [], dayNotes: [], stays: [], stops: [], ideas: [],
      now: date(2027, 7, 12))
    #expect(undatedRows.map(\.lock) == [nil, nil, nil])
  }
}

@Suite(.dependencies { try $0.bootstrapDatabase() })
struct TripMoveDayDatabaseTests {
  @Test func movedRegionsKeepTheirDaySlotsAndHandleLegacyIDs() async throws {
    try await database.write { db in
      let party = try TravelParty.ensureDefault(in: db)
      let regions = ["North", "South", "West"].map {
        MapRegion(id: UUID(), name: $0, centerLatitude: 1, centerLongitude: 1,
          latitudeDelta: 1, longitudeDelta: 1, travelPartyID: party.id)
      }
      for region in regions { try MapRegion.insert { region }.execute(db) }
      let trip = try Trip.create(name: "Trip", lengthInDays: 4, in: db)
      try TripDayRegion.replaceAssignments(
        [1: regions[0].id, 2: regions[1].id, 3: regions[2].id], forTrip: trip.id, in: db)
      let legacyID = try #require(try TripDayRegion.where { $0.tripID.eq(trip.id) && $0.dayNumber.eq(1) }.fetchOne(db)?.id)
      try Trip.moveDay(DayMove(from: 1, to: 3), tripID: trip.id, now: date(2027, 1, 1), in: db)
      let moved = try TripDayRegion.where { $0.tripID.eq(trip.id) && $0.dayNumber.eq(1) }.fetchOne(db)
      #expect(moved?.id == legacyID)
      try TripDayRegion.setRegion(regions[0].id, forTrip: trip.id, day: 1, in: db)
      #expect(try TripDayRegion.regionID(forTrip: trip.id, day: 2, in: db) == regions[2].id)
      #expect(try TripDayRegion.regionID(forTrip: trip.id, day: 3, in: db) == regions[0].id)
      // Simulate an older build moving the derived day-one row to day four.
      try TripDayRegion.find(legacyID).update { $0.dayNumber = 4 }.execute(db)
      try TripDayRegion.setRegion(regions[1].id, forTrip: trip.id, day: 1, in: db)
      #expect(try TripDayRegion.regionID(forTrip: trip.id, day: 4, in: db) == regions[0].id)
      #expect(try TripDayRegion.regionID(forTrip: trip.id, day: 1, in: db) == regions[1].id)
    }
  }

  @Test func clearingLegacySlotAndReusingItsDayDoesNotReuseItsID() async throws {
    try await database.write { db in
      let trip = try Trip.create(name: "Trip", lengthInDays: 4, in: db)
      let region = UUID()
      try TripDayRegion.setRegion(region, forTrip: trip.id, day: 1, in: db)
      let original = try #require(try TripDayRegion.where { $0.tripID.eq(trip.id) }.fetchOne(db))
      try TripDayRegion.find(original.id).update { $0.dayNumber = 4 }.execute(db)
      try TripDayRegion.replaceAssignments([1: region], forTrip: trip.id, in: db)
      let replacement = try #require(try TripDayRegion.where { $0.tripID.eq(trip.id) }.fetchOne(db))
      #expect(replacement.id != original.id)
      #expect(replacement.dayNumber == 1)
    }
  }

  @Dependency(\.defaultDatabase) var database

  @Test("Moving a day carries stops and design rows, keeps derived ids, and leaves stays alone")
  func moveCarriesDayData() async throws {
    let zonesByDay = [1: "Europe/Paris", 2: "Europe/London", 3: "Europe/Rome", 4: "Europe/Madrid"]
    let result = try await database.write { db -> (
      Trip.ID, [TripIdea], [TripDayNote], [TripDayTimeZone], [TripDayRegion], TripStay,
      [Int: UUID], [String]
    ) in
      let trip = try Trip.create(name: "France", lengthInDays: 4, in: db)
      var stops: [TripIdea] = []
      var assignments: [TripDayRegion] = []
      for day in 1...4 {
        var stop = TripIdea.freeform(
          id: UUID(), tripID: trip.id, title: "Stop \(day)", shortlistRank: day)
        stop.apply(.timed(day, start: "09:00", end: "10:00"))
        stop.dayRank = Double(day) + 0.5
        try TripIdea.insert { TripIdea.Draft(stop) }.execute(db)
        stops.append(stop)
        try TripDayNote.set("Summary \(day)", forTrip: trip.id, day: day, in: db)
        try TripDayTimeZone.set(zonesByDay[day]!, forTrip: trip.id, day: day, in: db)
        assignments.append(TripDayRegion(
          id: UUID(), tripID: trip.id, dayNumber: day, regionID: UUID()))
      }
      try TripDayRegion.insert { assignments.map(TripDayRegion.Draft.init) }.execute(db)
      let stay = TripStay.freeform(
        id: UUID(), tripID: trip.id, title: "Hotel", checkInDay: 1, checkOutDay: 3)
      try TripStay.insert { TripStay.Draft(stay) }.execute(db)

      try installDayDesignDeleteTracking(in: db)
      try Trip.moveDay(DayMove(from: 1, to: 3), tripID: trip.id, now: date(2027, 1, 1), in: db)
      return (
        trip.id,
        try TripIdea.where { $0.tripID.eq(trip.id) }.fetchAll(db),
        try TripDayNote.where { $0.tripID.eq(trip.id) }.fetchAll(db),
        try TripDayTimeZone.where { $0.tripID.eq(trip.id) }.fetchAll(db),
        try TripDayRegion.where { $0.tripID.eq(trip.id) }.fetchAll(db),
        try TripStay.find(stay.id).fetchOne(db)!,
        Dictionary(uniqueKeysWithValues: assignments.map { ($0.dayNumber, $0.regionID) }),
        try dayDesignDeleteIDs(in: db)
      )
    }
    let (tripID, stops, notes, zones, regions, stay, originalRegions, deletedIDs) = result
    #expect(deletedIDs.isEmpty)
    #expect(Dictionary(uniqueKeysWithValues: stops.map { ($0.inlineTitle!, $0.dayNumber!) }) == [
      "Stop 1": 3, "Stop 2": 1, "Stop 3": 2, "Stop 4": 4
    ])
    #expect(Dictionary(uniqueKeysWithValues: stops.map { ($0.inlineTitle!, $0.dayRank) }) == [
      "Stop 1": 1.5, "Stop 2": 2.5, "Stop 3": 3.5, "Stop 4": 4.5
    ])
    #expect(Dictionary(uniqueKeysWithValues: notes.map { ($0.dayNumber, $0.note) }) == [
      1: "Summary 2", 2: "Summary 3", 3: "Summary 1", 4: "Summary 4"
    ])
    #expect(notes.allSatisfy { $0.id == TripDayNote.id(tripID: tripID, day: $0.dayNumber) })
    let actualZones = Dictionary(uniqueKeysWithValues: zones.map { ($0.dayNumber, $0.timeZoneIdentifier!) })
    #expect(actualZones == [
      1: "Europe/London", 2: "Europe/Rome", 3: "Europe/Paris", 4: "Europe/Madrid"
    ])
    let zoneIDsMatch = zones.allSatisfy { zone in
      zone.id == TripDayTimeZone(
        tripID: tripID, dayNumber: zone.dayNumber,
        timeZoneIdentifier: zone.timeZoneIdentifier ?? "").id
    }
    #expect(zoneIDsMatch)
    let actualRegions = Dictionary(uniqueKeysWithValues: regions.map { ($0.dayNumber, $0.regionID) })
    let expectedRegions: [Int: UUID] = [
      1: originalRegions[2]!, 2: originalRegions[3]!, 3: originalRegions[1]!, 4: originalRegions[4]!
    ]
    #expect(actualRegions == expectedRegions)
    #expect(stay.checkInDay == 1)
    #expect(stay.checkOutDay == 3)

    let restored = try await database.write {
      db -> ([TripIdea], [TripDayNote], [TripDayRegion], [TripDayTimeZone]) in
      try Trip.moveDay(DayMove(from: 3, to: 1), tripID: tripID, now: date(2027, 1, 1), in: db)
      return (
        try TripIdea.where { $0.tripID.eq(tripID) }.fetchAll(db),
        try TripDayNote.where { $0.tripID.eq(tripID) }.fetchAll(db),
        try TripDayRegion.where { $0.tripID.eq(tripID) }.fetchAll(db),
        try TripDayTimeZone.where { $0.tripID.eq(tripID) }.fetchAll(db))
    }
    let restoredStops = Dictionary(uniqueKeysWithValues: restored.0.map { ($0.inlineTitle!, $0.dayNumber!) })
    #expect(restoredStops == ["Stop 1": 1, "Stop 2": 2, "Stop 3": 3, "Stop 4": 4])
    let restoredNotes = Dictionary(uniqueKeysWithValues: restored.1.map { ($0.dayNumber, $0.note) })
    #expect(restoredNotes == [
      1: "Summary 1", 2: "Summary 2", 3: "Summary 3", 4: "Summary 4"
    ])
    let restoredRegions = Dictionary(uniqueKeysWithValues: restored.2.map { ($0.dayNumber, $0.regionID) })
    #expect(restoredRegions == originalRegions)
    let restoredZones = Dictionary(uniqueKeysWithValues: restored.3.map { ($0.dayNumber, $0.timeZoneIdentifier!) })
    #expect(restoredZones == zonesByDay)
  }

  @Test("A lock added before the write refuses the move without changing any rows")
  func lockRefusesWithoutChanges() async throws {
    let result = try await database.write { db -> (Trip.ID, [TripIdea], [TripDayNote], DayLock?) in
      let trip = try Trip.create(name: "France", lengthInDays: 3, in: db)
      var first = TripIdea.freeform(id: UUID(), tripID: trip.id, title: "One")
      first.apply(.day(1))
      var booked = TripIdea.freeform(id: UUID(), tripID: trip.id, title: "Reservation")
      booked.apply(.day(2))
      booked.bookingStatus = .booked
      booked.status = .considering
      try TripIdea.insert { TripIdea.Draft(first) }.execute(db)
      try TripIdea.insert { TripIdea.Draft(booked) }.execute(db)
      try TripDayNote.set("First", forTrip: trip.id, day: 1, in: db)
      try TripDayNote.set("Second", forTrip: trip.id, day: 2, in: db)
      let stops = try TripIdea.where { $0.tripID.eq(trip.id) }.fetchAll(db)
      let rowLock = TripDayDesign.rows(
        trip: trip, dayRegions: [], dayTimeZones: [], dayNotes: [], stays: [],
        stops: stops, ideas: [], now: date(2027, 1, 1))[1].lock
      return (trip.id, stops, try TripDayNote.where { $0.tripID.eq(trip.id) }.fetchAll(db), rowLock)
    }
    let originalStops = result.1
    let originalNotes = result.2
    #expect(result.3 == .booking(title: "Reservation"))
    await #expect(throws: DayMoveRefusal.locked(day: 2, label: "Day 2", .booking(title: "Reservation"))) {
      try await database.write { db in
        try Trip.moveDay(DayMove(from: 1, to: 3), tripID: result.0, now: date(2027, 1, 1), in: db)
      }
    }
    let unchanged = try await database.read { db in
      (
        try TripIdea.where { $0.tripID.eq(result.0) }.fetchAll(db),
        try TripDayNote.where { $0.tripID.eq(result.0) }.fetchAll(db)
      )
    }
    #expect(unchanged.0 == originalStops)
    #expect(unchanged.1 == originalNotes)
  }

  @Test("Moving empty design content onto a populated day deletes only that day's note")
  func moveClearsDestinationWhenSourceHasNoNote() async throws {
    let (tripID, deletedIDs) = try await database.write { db -> (Trip.ID, [String]) in
      let trip = try Trip.create(name: "France", lengthInDays: 3, in: db)
      try TripDayNote.set("Keep on day three", forTrip: trip.id, day: 3, in: db)
      try installDayDesignDeleteTracking(in: db)
      try Trip.moveDay(DayMove(from: 1, to: 3), tripID: trip.id, now: date(2027, 1, 1), in: db)
      return (trip.id, try dayDesignDeleteIDs(in: db))
    }
    #expect(deletedIDs == [
      "tripDayNotes:\(TripDayNote.id(tripID: tripID, day: 3).uuidString.lowercased())"
    ])
    let remaining = try await database.read { db in
      try TripDayNote.where { $0.tripID.eq(tripID) }.fetchAll(db)
    }
    #expect(remaining.map(\.dayNumber) == [2])
    #expect(remaining.map(\.note) == ["Keep on day three"])
  }

  @Test("A synced duplicate design row on one day doesn't stop a move")
  func moveToleratesDuplicateDayRows() async throws {
    let zones = try await database.write { db -> [TripDayTimeZone] in
      let trip = try Trip.create(name: "France", lengthInDays: 3, in: db)
      try TripDayTimeZone.set("Europe/Paris", forTrip: trip.id, day: 1, in: db)
      try TripDayTimeZone.insert {
        TripDayTimeZone.Draft(TripDayTimeZone(
          id: UUID(), tripID: trip.id, dayNumber: 1, timeZoneIdentifier: "Europe/Paris"))
      }.execute(db)
      try Trip.moveDay(DayMove(from: 1, to: 3), tripID: trip.id, now: date(2027, 1, 1), in: db)
      return try TripDayTimeZone.where { $0.tripID.eq(trip.id) && $0.dayNumber.eq(3) }.fetchAll(db)
    }
    #expect(zones.map(\.timeZoneIdentifier) == ["Europe/Paris"])
  }
}

@Suite(.dependencies { try $0.bootstrapDatabase() })
struct TripDayDesignWriteInPlaceTests {
  @Dependency(\.defaultDatabase) var database

  @Test("Changing day notes and zones preserves rows; clearing deletes only the cleared day")
  func settersPreserveExistingRows() async throws {
    let result = try await database.write { db -> ([String], [String], UUID, UUID) in
      let trip = try Trip.create(name: "Burgundy", lengthInDays: 2, in: db)
      try TripDayNote.set("Old note", forTrip: trip.id, day: 1, in: db)
      try TripDayNote.set("Other note", forTrip: trip.id, day: 2, in: db)
      try TripDayTimeZone.set("Europe/Paris", forTrip: trip.id, day: 1, in: db)
      try TripDayTimeZone.set("Europe/Rome", forTrip: trip.id, day: 2, in: db)
      try installDayDesignDeleteTracking(in: db)

      try TripDayNote.set("New note", forTrip: trip.id, day: 1, in: db)
      try TripDayTimeZone.set("Europe/London", forTrip: trip.id, day: 1, in: db)
      let changedDeletes = try dayDesignDeleteIDs(in: db)

      try TripDayNote.set("  ", forTrip: trip.id, day: 1, in: db)
      try TripDayTimeZone.set(nil, forTrip: trip.id, day: 1, in: db)
      let clearedDeletes = try dayDesignDeleteIDs(in: db)
      return (
        changedDeletes, clearedDeletes,
        TripDayNote.id(tripID: trip.id, day: 1),
        TripDayTimeZone(tripID: trip.id, dayNumber: 1, timeZoneIdentifier: "Europe/Paris").id)
    }
    #expect(result.0.isEmpty)
    #expect(result.1.sorted() == [
      "tripDayNotes:\(result.2.uuidString.lowercased())",
      "tripDayTimeZones:\(result.3.uuidString.lowercased())"
    ].sorted())
    let remaining = try await database.read { db in
      (
        try TripDayNote.where { $0.dayNumber.eq(2) }.fetchAll(db),
        try TripDayTimeZone.where { $0.dayNumber.eq(2) }.fetchAll(db)
      )
    }
    #expect(remaining.0.map(\.note) == ["Other note"])
    #expect(remaining.1.map(\.timeZoneIdentifier) == ["Europe/Rome"])
  }

  @Test("Five dated days retain their design through a move and edits")
  func datedDayDesignPersistsThroughMoveAndEdits() async throws {
    let tripID = try await database.write { db in
      let trip = try Trip.create(
        name: "Scratch", certainty: .dated(start: date(2028, 1, 1)), lengthInDays: 5, in: db)
      for day in 1...5 {
        try TripDayNote.set("Summary \(day)", forTrip: trip.id, day: day, in: db)
      }
      try TripDayTimeZone.set("Europe/Paris", forTrip: trip.id, day: 2, in: db)
      try TripDayTimeZone.set("Europe/Rome", forTrip: trip.id, day: 4, in: db)
      try Trip.moveDay(DayMove(from: 1, to: 4), tripID: trip.id, now: date(2027, 1, 1), in: db)
      return trip.id
    }
    let moved = try await database.read { db in
      (try TripDayNote.where { $0.tripID.eq(tripID) }.fetchAll(db),
       try TripDayTimeZone.where { $0.tripID.eq(tripID) }.fetchAll(db))
    }
    #expect(Dictionary(uniqueKeysWithValues: moved.0.map { ($0.dayNumber, $0.note) }) == [
      1: "Summary 2", 2: "Summary 3", 3: "Summary 4", 4: "Summary 1", 5: "Summary 5"
    ])
    #expect(Dictionary(uniqueKeysWithValues: moved.1.map { ($0.dayNumber, $0.timeZoneIdentifier!) }) == [
      1: "Europe/Paris", 3: "Europe/Rome"
    ])
    try await database.write { db in
      try TripDayNote.set("Changed", forTrip: tripID, day: 1, in: db)
      try TripDayNote.set("", forTrip: tripID, day: 2, in: db)
    }
    let edited = try await database.read { db in
      try TripDayNote.where { $0.tripID.eq(tripID) }.fetchAll(db)
    }
    #expect(Dictionary(uniqueKeysWithValues: edited.map { ($0.dayNumber, $0.note) }) == [
      1: "Changed", 3: "Summary 4", 4: "Summary 1", 5: "Summary 5"
    ])
  }
}

private func stop(
  tripID: Trip.ID, day: Int, title: String,
  pinnedDate: Date? = nil, bookingStatus: BookingStatus? = nil
) -> TripIdea {
  var entry = TripIdea.freeform(id: UUID(), tripID: tripID, title: title)
  entry.apply(.day(day))
  entry.pinnedDate = pinnedDate
  entry.bookingStatus = bookingStatus
  return entry
}

private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(secondsFromGMT: 0)!
  return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
}

private func installDayDesignDeleteTracking(in db: Database) throws {
  try db.execute(sql: "CREATE TEMP TABLE IF NOT EXISTS dayDesignDeleteLog (tableName TEXT NOT NULL, rowID TEXT NOT NULL)")
  try db.execute(sql: "DELETE FROM temp.dayDesignDeleteLog")
  for table in ["tripDayNotes", "tripDayTimeZones"] {
    try db.execute(sql: "DROP TRIGGER IF EXISTS temp.record_\(table)_delete")
    try db.execute(sql: """
      CREATE TEMP TRIGGER record_\(table)_delete AFTER DELETE ON main."\(table)"
      BEGIN
        INSERT INTO dayDesignDeleteLog (tableName, rowID) VALUES ('\(table)', OLD.id);
      END
      """)
  }
}

private func dayDesignDeleteIDs(in db: Database) throws -> [String] {
  try #sql(
    "SELECT \"tableName\" || ':' || lower(\"rowID\") FROM temp.\"dayDesignDeleteLog\" ORDER BY 1",
    as: String.self
  ).fetchAll(db)
}
