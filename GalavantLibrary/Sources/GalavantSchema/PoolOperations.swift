import Foundation
import SQLiteData

extension Idea {
  public var bookingWindowValue: BookingWindow? {
    get { BookingWindow.decode(bookingWindow) }
    set { bookingWindow = newValue?.encoded() }
  }

  public static func setBookingWindow(_ window: BookingWindow?, ideaID: Idea.ID, in db: Database) throws {
    guard let idea = try Idea.find(ideaID).fetchOne(db) else { return }
    if idea.bookingWindow == nil, window == nil { return }
    if let storedWindow = idea.bookingWindowValue, storedWindow == window { return }
    try Idea.find(ideaID).update { $0.bookingWindow = #bind(window?.encoded()) }.execute(db)
  }
}

extension Idea.Draft {
  public var bookingWindowValue: BookingWindow? {
    get { BookingWindow.decode(bookingWindow) }
    set { bookingWindow = newValue?.encoded() }
  }
}

extension Idea {
  /// Save the capture form's draft: default its id and travel party, upsert it,
  /// and reconcile its tags to exactly `tagNames` (reuse-or-create each by name,
  /// then add/remove only the join deltas). Returns the idea's id. The single
  /// save path for the New/Edit Idea form — the model just calls this.
  @discardableResult
  public static func save(
    _ draft: Idea.Draft,
    tagNames: [String],
    opened: Idea.Draft? = nil,
    openedTagNames: [String]? = nil,
    openedTagIDs: [String: Set<Tag.ID>]? = nil,
    in db: Database
  ) throws -> Idea.ID {
    var saving = draft
    if let opened, let id = draft.id, let current = try Idea.find(id).fetchOne(db) {
      saving = .merging(opened: opened, draft: draft, current: Idea.Draft(current))
      if saving.url != current.url, !saving.url.isEmpty { saving.enrichedAt = nil }
    }
    saving.travelPartyID = try TravelParty.ensureDefault(in: db).id
    // Upsert handles new-or-existing; RETURNING hands back the id (DB-generated
    // for a new row), so we never reconstruct the draft to inject one.
    guard let ideaID = try Idea.upsert(values: { saving }).returning(\.id).fetchOne(db) else {
      throw PoolError.ideaSaveFailed
    }

    let desired: Set<Tag.ID>
    if let openedTagIDs {
      let openedNames = Set(openedTagIDs.keys.map(Tag.selectionKey))
      let selectedNames = Set(tagNames.map(Tag.selectionKey))
      if openedNames == selectedNames { return ideaID }
      let addedNames = tagNames.filter { !openedNames.contains(Tag.selectionKey($0)) }
      let mapping = addedNames.isEmpty ? [:] : try Tag.convergeDuplicates(in: db)
      let removedNames = openedNames.subtracting(selectedNames)
      var removed = Set(openedTagIDs.filter { removedNames.contains(Tag.selectionKey($0.key)) }
        .values.flatMap { $0 }.map { mapping[$0] ?? $0 })
      var namesToRemove = removedNames
      for (name, ids) in openedTagIDs where removedNames.contains(Tag.selectionKey(name)) {
        let allRenamed = try ids.allSatisfy { id in
          guard let tag = try Tag.find(mapping[id] ?? id).fetchOne(db) else { return false }
          return Tag.selectionKey(tag.name) != Tag.selectionKey(name)
        }
        if allRenamed { namesToRemove.remove(Tag.selectionKey(name)) }
      }
      let linkedIDs = try IdeaTag.where { $0.ideaID.eq(ideaID) }.fetchAll(db).map(\.tagID)
      for id in linkedIDs {
        if let tag = try Tag.find(id).fetchOne(db), namesToRemove.contains(Tag.selectionKey(tag.name)) {
          removed.insert(id)
        }
      }
      let added = try Set(addedNames.map { try Tag.findOrCreate(named: $0, in: db).id })
      let existing = try Set(IdeaTag.where { $0.ideaID.eq(ideaID) }.fetchAll(db).map(\.tagID))
      desired = existing.subtracting(removed).union(added)
    } else if let openedTagNames {
      let existing = try Set(IdeaTag.where { $0.ideaID.eq(ideaID) }.fetchAll(db).map(\.tagID))
      let existingNames = try Set(existing.compactMap { try Tag.find($0).fetchOne(db)?.name })
      let names = mergeSelection(opened: Set(openedTagNames), draft: Set(tagNames), current: existingNames)
      desired = try Set(names.map { try Tag.findOrCreate(named: $0, in: db).id })
    } else {
      desired = try Set(tagNames.map { try Tag.findOrCreate(named: $0, in: db).id })
    }
    let existing = try Set(IdeaTag.where { $0.ideaID.eq(ideaID) }.fetchAll(db).map(\.tagID))
    for tagID in desired.subtracting(existing) {
      try IdeaTag.add(tagID: tagID, to: ideaID, in: db)
    }
    for tagID in existing.subtracting(desired) {
      try IdeaTag.remove(tagID: tagID, from: ideaID, in: db)
    }
    return ideaID
  }
}

extension Idea {
  /// Write supplemented opening hours onto an idea with their provenance and a
  /// verified-at stamp (ADR-0016 §2). Blank hours clear the field back to unknown.
  /// No-op on a missing idea.
  public static func setOpeningHours(
    ideaID: Idea.ID,
    hours: String?,
    provenance: FactProvenance,
    verifiedAt: Date,
    in db: Database
  ) throws {
    guard try Idea.find(ideaID).fetchOne(db) != nil else { return }
    let trimmed = hours?.trimmingCharacters(in: .whitespacesAndNewlines)
    let cleaned = (trimmed?.isEmpty ?? true) ? nil : trimmed
    try Idea.find(ideaID)
      .update {
        $0.openingHours = #bind(cleaned)
        $0.hoursProvenance = #bind(cleaned == nil ? nil : provenance)
        $0.hoursVerifiedAt = #bind(cleaned == nil ? nil : verifiedAt)
      }
      .execute(db)
  }
}

extension Idea {
  /// Replace an idea's website after the human has confirmed a better official
  /// page in the persistent browser. This is a direct field correction, not a
  /// second capture or ingestion path (ADR-0037 D5).
  public static func setWebsite(_ url: URL, for ideaID: Idea.ID, in db: Database) throws {
    guard try Idea.find(ideaID).fetchOne(db) != nil else { return }
    try Idea.find(ideaID)
      .update { $0.url = #bind(url.absoluteString) }
      .execute(db)
  }
}

extension Idea {
  /// The structured weekday hours behind the encoded `structuredHours` column
  /// (ADR-0029 §2). Reading decodes the JSON (malformed → `nil`); writing encodes it,
  /// clearing the column when nothing is asserted.
  public var weeklyHours: WeeklyHours? {
    get { WeeklyHours.decode(structuredHours) }
    set { structuredHours = newValue?.encoded() }
  }
}

extension Idea.Draft {
  /// The structured weekday hours behind the draft's encoded column — the Idea form
  /// edits this, and `Idea.save` persists it (the form stamps `.manual` on a hand
  /// edit). Mirrors `Idea.weeklyHours`.
  public var weeklyHours: WeeklyHours? {
    get { WeeklyHours.decode(structuredHours) }
    set { structuredHours = newValue?.encoded() }
  }
}

extension Idea {
  /// Write structured weekday hours onto an idea with their provenance + a
  /// verified-at stamp — the structured analogue of `setOpeningHours`. Enrichment
  /// calls this fill-blanks-only; the editor calls it with `.manual`, which then wins
  /// over re-enrichment (ADR-0029 §2/§3). An all-unknown value clears the column.
  /// No-op on a missing idea.
  public static func setStructuredHours(
    ideaID: Idea.ID,
    hours: WeeklyHours?,
    provenance: FactProvenance,
    verifiedAt: Date,
    in db: Database
  ) throws {
    guard try Idea.find(ideaID).fetchOne(db) != nil else { return }
    let encoded = hours?.encoded()
    try Idea.find(ideaID)
      .update {
        $0.structuredHours = #bind(encoded)
        // Structured + free-form hours share the one provenance/stamp pair (§2). Only
        // stamp when we actually stored something, so clearing doesn't forge a date.
        if encoded != nil {
          $0.hoursProvenance = #bind(provenance)
          $0.hoursVerifiedAt = #bind(verifiedAt)
        }
      }
      .execute(db)
  }
}

extension Planner {
  /// Rename a planner (the Settings planner manager, dogfood). Trims; a blank
  /// name is ignored so a voter never loses its label to an empty edit.
  public static func rename(id: Planner.ID, to displayName: String, in db: Database) throws {
    let trimmed = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return }
    try Planner.where { $0.id.eq(id) }
      .update { $0.displayName = #bind(trimmed) }
      .execute(db)
  }

  /// Delete a planner and everything authored under its identity — the ratings it
  /// left and any per-planner travel profile. Neither `ideaInterests.plannerID`
  /// nor `travelProfiles.plannerID` carries a DB foreign key to the planner, so
  /// they're removed explicitly here. Used by the Settings planner manager to
  /// prune stale/duplicate voters (dogfood).
  public static func deletePlanner(id: Planner.ID, in db: Database) throws {
    try IdeaInterest.where { $0.plannerID.eq(id) }.delete().execute(db)
    try TravelProfile.where { $0.plannerID.eq(id) }.delete().execute(db)
    try TasteNote.where { $0.plannerID.eq(id) }
      .update { $0.plannerID = #bind(nil as Planner.ID?) }
      .execute(db)
    try Planner.where { $0.id.eq(id) }.delete().execute(db)
  }

  /// Create a planner attached to the default travel party and return it.
  public static func create(displayName: String, in db: Database) throws -> Planner {
    let travelPartyID = try TravelParty.ensureDefault(in: db).id
    let id = UUID()
    try Planner.insert {
      Planner.Draft(Planner(id: id, displayName: displayName, travelPartyID: travelPartyID))
    }
    .execute(db)
    guard let created = try Planner.find(id).fetchOne(db) else {
      throw PoolError.plannerCreationFailed
    }
    return created
  }
}

extension IdeaInterest {
  /// Set (or clear) a planner's interest level for an idea — one row per
  /// (idea, planner). Passing `nil` level with an empty note removes the row.
  public static func set(
    level: Interest?,
    ideaID: Idea.ID,
    plannerID: Planner.ID,
    in db: Database
  ) throws {
    let matching = try IdeaInterest
      .where { $0.ideaID.eq(ideaID) && $0.plannerID.eq(plannerID) }
      .fetchAll(db)
    let converged = matching.convergingByKey { [$0.ideaID, $0.plannerID] }

    if let existing = converged.survivors.first {
      // Preserve every distinct non-empty note before deleting sync-race losers.
      // Lowest row id defines the stable merge order, matching survivor selection.
      let note = matching
        .sorted { $0.id.uuidString < $1.id.uuidString }
        .map(\.note)
        .filter { !$0.isEmpty }
        .reduce(into: [String]()) { notes, note in
          if !notes.contains(note) { notes.append(note) }
        }
        .joined(separator: "\n\n")

      for loser in converged.losers {
        try IdeaInterest.find(loser.id).delete().execute(db)
      }

      if level == nil, note.isEmpty {
        try IdeaInterest.find(existing.id).delete().execute(db)
      } else {
        try IdeaInterest.find(existing.id)
          .update {
            $0.level = #bind(level)
            $0.note = #bind(note)
          }
          .execute(db)
      }
    } else if level != nil {
      try IdeaInterest.insert {
        IdeaInterest.Draft(
          IdeaInterest(id: UUID(), ideaID: ideaID, plannerID: plannerID, level: level)
        )
      }
      .execute(db)
    }
  }
}

public enum PoolError: Error {
  case plannerCreationFailed
  case ideaSaveFailed
}
