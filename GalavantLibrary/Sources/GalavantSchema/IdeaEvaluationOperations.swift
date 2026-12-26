import Foundation
import SQLiteData

extension IdeaEvaluation {
  /// Manual Michelin rows share one slot, including the legacy source name.
  public static func manualMichelinRows(for ideaID: Idea.ID, in db: Database) throws -> [Self] {
    try Self.where { $0.ideaID.eq(ideaID) }.fetchAll(db)
      .filter {
        $0.confidence == .manual && $0.canonicalSourceName == MichelinDistinction.sourceName
          && [.stars, .badge, .recommendation].contains($0.kind)
      }
      .sorted { $0.id.uuidString < $1.id.uuidString }
  }

  public static func setManualMichelin(
    _ rating: MichelinDistinction, for ideaID: Idea.ID, in db: Database
  ) throws {
    guard let idea = try Idea.find(ideaID).fetchOne(db), let partyID = idea.travelPartyID
    else { return }
    let rows = try manualMichelinRows(for: ideaID, in: db)
    guard let fields = rating.evaluationFields else {
      for row in rows { try remove(evaluationID: row.id, in: db) }
      return
    }
    if let existing = rows.first {
      for row in rows.dropFirst() { try remove(evaluationID: row.id, in: db) }
      try IdeaEvaluation.find(existing.id).update {
        $0.sourceName = #bind(MichelinDistinction.sourceName)
        $0.kind = #bind(fields.kind)
        $0.nativeValueText = #bind(fields.text)
        $0.nativeDisplay = #bind(fields.display)
        $0.nativeValueNumber = #bind(fields.number)
        $0.nativeValueMax = #bind(fields.maximum)
        $0.staleness = #bind(EvaluationStaleness.current)
      }.execute(db)
    } else {
      let derived = CalendarReconciliationFingerprint.manualMichelinID(ideaID: ideaID)
      let id = try find(derived).fetchOne(db) == nil ? derived : UUID()
      try create(
        travelPartyID: partyID, ideaID: ideaID, sourceName: MichelinDistinction.sourceName,
        kind: fields.kind, nativeValueText: fields.text, nativeDisplay: fields.display,
        nativeValueNumber: fields.number, nativeValueMax: fields.maximum,
        confidence: .manual, staleness: .current, id: id, in: db)
    }
  }

  // MARK: - Write ops (ADR-0015)

  /// The record ID of a judgment read off a source, derived from the idea and what the
  /// source said, so two devices reading the same page write one CloudKit record.
  public static func sourcedID(
    ideaID: Idea.ID, sourceName: String, kind: EvaluationKind, value: String
  ) -> UUID {
    CalendarReconciliationFingerprint.sourcedEvaluationID(
      ideaID: ideaID, sourceName: sourceName, kind: kind, value: value)
  }

  /// Record a source's judgment about an idea. `recordedAt` stamps the moment of
  /// capture; `evaluationDate` is when the *source* made the judgment (e.g. a 2018
  /// Harper review). Returns the new evaluation's id.
  @discardableResult
  public static func create(
    travelPartyID: TravelParty.ID,
    ideaID: Idea.ID,
    sourceName: String,
    kind: EvaluationKind,
    nativeValueText: String,
    nativeDisplay: String,
    nativeValueNumber: Double? = nil,
    nativeValueMax: Double? = nil,
    evaluationDate: Date? = nil,
    guideYear: Int? = nil,
    confidence: EvaluationConfidence = .unverified,
    staleness: EvaluationStaleness = .unknown,
    sourceURL: String? = nil,
    summary: String? = nil,
    id: IdeaEvaluation.ID = UUID(),
    in db: Database
  ) throws -> IdeaEvaluation.ID {
    try IdeaEvaluation.insert {
      IdeaEvaluation.Draft(
        IdeaEvaluation(
          id: id,
          travelPartyID: travelPartyID,
          ideaID: ideaID,
          sourceName: sourceName,
          kind: kind,
          nativeValueText: nativeValueText,
          nativeValueNumber: nativeValueNumber,
          nativeValueMax: nativeValueMax,
          nativeDisplay: nativeDisplay,
          evaluationDate: evaluationDate,
          guideYear: guideYear,
          recordedAt: Date(),
          confidence: confidence,
          staleness: staleness,
          sourceURL: sourceURL,
          summary: summary
        )
      )
    }
    .execute(db)
    return id
  }

  /// Revise a captured evaluation's mutable fields. `recordedAt` and identity
  /// columns (`id`, `travelPartyID`, `ideaID`) are immutable once created.
  /// No-op on a missing evaluation.
  public static func edit(
    evaluationID: IdeaEvaluation.ID,
    sourceName: String,
    kind: EvaluationKind,
    nativeValueText: String,
    nativeDisplay: String,
    nativeValueNumber: Double? = nil,
    nativeValueMax: Double? = nil,
    evaluationDate: Date? = nil,
    guideYear: Int? = nil,
    lastVerifiedAt: Date? = nil,
    confidence: EvaluationConfidence,
    staleness: EvaluationStaleness,
    sourceURL: String? = nil,
    summary: String? = nil,
    in db: Database
  ) throws {
    guard try IdeaEvaluation.find(evaluationID).fetchOne(db) != nil else { return }
    try IdeaEvaluation.find(evaluationID)
      .update {
        $0.sourceName = #bind(sourceName)
        $0.kind = #bind(kind)
        $0.nativeValueText = #bind(nativeValueText)
        $0.nativeValueNumber = #bind(nativeValueNumber)
        $0.nativeValueMax = #bind(nativeValueMax)
        $0.nativeDisplay = #bind(nativeDisplay)
        $0.evaluationDate = #bind(evaluationDate)
        $0.guideYear = #bind(guideYear)
        $0.lastVerifiedAt = #bind(lastVerifiedAt)
        $0.confidence = #bind(confidence)
        $0.staleness = #bind(staleness)
        $0.sourceURL = #bind(sourceURL)
        $0.summary = #bind(summary)
      }
      .execute(db)
  }

  /// Delete an evaluation from the pool.
  public static func remove(evaluationID: IdeaEvaluation.ID, in db: Database) throws {
    try IdeaEvaluation.find(evaluationID).delete().execute(db)
  }
}

extension IdeaEvaluation {
  // MARK: - Read-model helpers (pure, ADR-0015)

  /// Source grouping key: the old hand-set Michelin label and captured label
  /// refer to the same guide.
  public var canonicalSourceName: String {
    ["Michelin", "Michelin Guide"].contains { $0.caseInsensitiveCompare(sourceName) == .orderedSame }
      ? "Michelin Guide"
      : sourceName
  }

  /// Evaluations for an idea from a pre-fetched array, with orphan-drop: if the
  /// idea's id is not in `knownIdeaIDs` the evaluation is excluded (the idea was
  /// deleted). Results are ordered most-recently-recorded first.
  public static func evaluations(
    forIdea ideaID: Idea.ID,
    from all: [IdeaEvaluation],
    knownIdeaIDs: Set<Idea.ID>
  ) -> [IdeaEvaluation] {
    guard knownIdeaIDs.contains(ideaID) else { return [] }
    return all
      .filter { $0.ideaID == ideaID }
      .sorted { $0.recordedAt > $1.recordedAt }
  }

  /// The single evaluation to headline on a compact idea row (dogfood #3) — the
  /// accolade a planner scans for when comparing ideas. Prefers a *current*
  /// judgment, then a tiered kind (a Michelin ★/🗝 or a score over a soft
  /// recommendation/mention), then recency. Reuses the orphan-drop reconciliation.
  /// `nil` when the idea carries no evaluation. Pure.
  public static func headline(
    forIdea ideaID: Idea.ID,
    from all: [IdeaEvaluation],
    knownIdeaIDs: Set<Idea.ID>
  ) -> IdeaEvaluation? {
    evaluations(forIdea: ideaID, from: all, knownIdeaIDs: knownIdeaIDs)
      .min { lhs, rhs in
        let l = headlineRank(lhs)
        let r = headlineRank(rhs)
        if l != r { return l < r }
        return lhs.recordedAt > rhs.recordedAt  // newest wins the tie
      }
  }

  /// Row-headline precedence, lower = shown first. A current judgment beats a stale
  /// one; within that, a tiered accolade beats a soft mention (see `EvaluationKind`).
  package static func headlineRank(_ evaluation: IdeaEvaluation) -> Int {
    let stalenessRank = evaluation.staleness == .current ? 0 : 1
    let kindRank: Int
    switch evaluation.kind {
    case .stars: kindRank = 0
    case .numericScore: kindRank = 1
    case .rank: kindRank = 2
    case .badge: kindRank = 3
    case .recommendation: kindRank = 4
    case .personal: kindRank = 5
    case .mention: kindRank = 6
    case .text: kindRank = 7
    }
    return stalenessRank * 10 + kindRank
  }

  /// Split evaluations for an idea into current (`.current` staleness) and
  /// everything else (historical / stale / unknown), most-recently-recorded first
  /// within each bucket. Reuses the orphan-drop reconciliation from
  /// `evaluations(forIdea:from:knownIdeaIDs:)`.
  public static func currentAndHistorical(
    forIdea ideaID: Idea.ID,
    from all: [IdeaEvaluation],
    knownIdeaIDs: Set<Idea.ID>
  ) -> (current: [IdeaEvaluation], historical: [IdeaEvaluation]) {
    let resolved = evaluations(forIdea: ideaID, from: all, knownIdeaIDs: knownIdeaIDs)
    return (
      current: resolved.filter { $0.staleness == .current },
      historical: resolved.filter { $0.staleness != .current }
    )
  }
}
