import Foundation
import SQLiteData

extension IdeaEvaluation {
  /// A rating set by hand, whatever its value. An idea shows one: the newest.
  var isManualMichelin: Bool {
    confidence == .manual && canonicalSourceName == MichelinDistinction.sourceName
      && [.stars, .badge, .recommendation].contains(kind)
  }

  /// An idea's hand-set ratings, the one to show first. Two devices can each add one before syncing.
  static func manualMichelinWinnerFirst(_ rows: [Self]) -> [Self] {
    rows.filter(\.isManualMichelin).sorted {
      $0.recordedAt != $1.recordedAt
        ? $0.recordedAt > $1.recordedAt : $0.id.uuidString < $1.id.uuidString
    }
  }

  public static func manualMichelinRows(for ideaID: Idea.ID, in db: Database) throws -> [Self] {
    try manualMichelinWinnerFirst(Self.where { $0.ideaID.eq(ideaID) }.fetchAll(db))
  }

  /// Replace the hand-set rating. A pick is always a whole row, its ID derived from the value: sync
  /// merges a row field by field, so editing one in place could mix two devices' picks.
  public static func setManualMichelin(
    _ rating: MichelinDistinction, for ideaID: Idea.ID, recordedAt: Date = Date(), in db: Database
  ) throws {
    guard let idea = try Idea.find(ideaID).fetchOne(db), let partyID = idea.travelPartyID
    else { return }
    let rows = try manualMichelinRows(for: ideaID, in: db)
    let fields = rating.evaluationFields
    if let winner = rows.first, MichelinDistinction(evaluation: winner) == rating { return }
    // Reuse a whole existing row when reselecting its value. This also lets two
    // devices remove the same competing rows without creating random IDs.
    let kept = rows.first { MichelinDistinction(evaluation: $0) == rating }
    for row in rows where row.id != kept?.id { try remove(evaluationID: row.id, in: db) }
    guard let fields, kept == nil else { return }
    let derived = CalendarReconciliationFingerprint.manualMichelinID(ideaID: ideaID, value: fields.text)
    let occupied = try find(derived).fetchOne(db) != nil
    let id = rows.contains { $0.id == derived } || occupied ? UUID() : derived
    try create(
      travelPartyID: partyID, ideaID: ideaID, sourceName: MichelinDistinction.sourceName,
      kind: fields.kind, nativeValueText: fields.text, nativeDisplay: fields.display,
      nativeValueNumber: fields.number, nativeValueMax: fields.maximum,
      confidence: .manual, staleness: .current, recordedAt: recordedAt, id: id, in: db)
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
    recordedAt: Date = Date(),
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
          recordedAt: recordedAt,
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
    let rows = all.filter { $0.ideaID == ideaID }
    let losers = Set(manualMichelinWinnerFirst(rows).dropFirst().map(\.id))
    return rows
      .filter { !losers.contains($0.id) }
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
