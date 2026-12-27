import Foundation
import SQLiteData

/// Identity of a sourced judgment (ADR-0019). Source and value are case insensitive.
public struct EvaluationKey: Hashable, Sendable {
  public var source: String
  public var kind: EvaluationKind
  public var value: String

  public init(source: String, kind: EvaluationKind, value: String) {
    self.source = source.lowercased()
    self.kind = kind
    self.value = value.lowercased()
  }
}

public enum EnrichmentCleanup {
  @Selection
  public struct Photo: Identifiable, Equatable, Sendable {
    public var id: UUID
    public var ideaID: Idea.ID
    public var sourceURL: String?
    public var sortRank: Int
    public var isHeader: Bool

    public init(id: UUID, ideaID: Idea.ID, sourceURL: String?, sortRank: Int, isHeader: Bool) {
      self.id = id
      self.ideaID = ideaID
      self.sourceURL = sourceURL
      self.sortRank = sortRank
      self.isHeader = isHeader
    }
  }

  public struct Plan: Equatable, Sendable {
    public var photos: [Photo]
    public var deletedPhotos: [UUID]
    public var evaluations: [IdeaEvaluation]
    public var deletedEvaluations: [UUID]
  }

  private struct PhotoKey: Hashable {
    var ideaID: Idea.ID
    var url: String
  }

  private struct RatingKey: Hashable {
    var ideaID: Idea.ID
    var evaluation: EvaluationKey
  }

  public static func plan(photos: [Photo], evaluations: [IdeaEvaluation]) -> Plan {
    let sourcedPhotos = photos.filter { $0.sourceURL != nil }
    let photoGroups = Dictionary(grouping: sourcedPhotos) {
      PhotoKey(ideaID: $0.ideaID, url: $0.sourceURL!)
    }
    var remainingPhotos = Dictionary(uniqueKeysWithValues: photos.map { ($0.id, $0) })
    var deletedPhotos: [UUID] = []
    var photoSurvivors: [UUID: UUID] = [:]
    for group in photoGroups.values {
      let converged = group.convergingByKey { _ in true }
      guard var kept = converged.survivors.first, !converged.losers.isEmpty else { continue }
      kept.sortRank = group.map(\.sortRank).min() ?? kept.sortRank
      kept.isHeader = group.contains(where: \.isHeader)
      remainingPhotos[kept.id] = kept
      for loser in converged.losers {
        photoSurvivors[loser.id] = kept.id
        remainingPhotos[loser.id] = nil
        deletedPhotos.append(loser.id)
      }
    }
    // Preserve the cover currently shown before changing ranks on duplicate groups.
    for group in Dictionary(grouping: photos, by: \.ideaID).values {
      let headers = group.filter(\.isHeader).sorted {
        $0.sortRank == $1.sortRank ? $0.id.uuidString < $1.id.uuidString : $0.sortRank < $1.sortRank
      }
      guard let first = headers.first else { continue }
      let headerID = photoSurvivors[first.id] ?? first.id
      for header in headers.dropFirst() {
        let survivorID = photoSurvivors[header.id] ?? header.id
        if survivorID != headerID, var changed = remainingPhotos[survivorID] {
          changed.isHeader = false
          remainingPhotos[survivorID] = changed
        }
      }
    }

    let ratingGroups = Dictionary(grouping: evaluations.filter { $0.confidence != .manual }) {
      RatingKey(ideaID: $0.ideaID, evaluation: EvaluationKey(
        source: $0.sourceName, kind: $0.kind, value: $0.nativeValueText))
    }
    var updatedRatings: [IdeaEvaluation] = []
    var deletedRatings: [UUID] = []
    for group in ratingGroups.values {
      let converged = group.convergingByKey { _ in true }
      guard var kept = converged.survivors.first, !converged.losers.isEmpty else { continue }
      let original = kept
      for loser in converged.losers.sorted(by: { $0.id.uuidString < $1.id.uuidString }) {
        kept.evaluationDate = kept.evaluationDate ?? loser.evaluationDate
        kept.guideYear = kept.guideYear ?? loser.guideYear
        kept.lastVerifiedAt = kept.lastVerifiedAt ?? loser.lastVerifiedAt
        kept.sourceURL = kept.sourceURL ?? loser.sourceURL
        kept.summary = kept.summary ?? loser.summary
        deletedRatings.append(loser.id)
      }
      if kept != original { updatedRatings.append(kept) }
    }
    let originals = Dictionary(uniqueKeysWithValues: photos.map { ($0.id, $0) })
    return Plan(
      photos: remainingPhotos.values.filter { originals[$0.id] != $0 }.sorted { $0.id.uuidString < $1.id.uuidString },
      deletedPhotos: deletedPhotos.sorted { $0.uuidString < $1.uuidString },
      evaluations: updatedRatings.sorted { $0.id.uuidString < $1.id.uuidString },
      deletedEvaluations: deletedRatings.sorted { $0.uuidString < $1.uuidString })
  }

  /// Apply in the caller's write transaction. Never replace a synced row.
  public static func run(in db: Database) throws -> (photos: Int, evaluations: Int) {
    let photos = try ImageAsset.all.select {
      Photo.Columns(id: $0.id, ideaID: $0.ideaID, sourceURL: $0.sourceURL, sortRank: $0.sortRank, isHeader: $0.isHeader)
    }.fetchAll(db)
    let evaluations = try IdeaEvaluation.all.fetchAll(db)
    let plan = plan(photos: photos, evaluations: evaluations)
    for photo in plan.photos {
      try ImageAsset.find(photo.id).update {
        $0.sortRank = #bind(photo.sortRank)
        $0.isHeader = #bind(photo.isHeader)
      }.execute(db)
    }
    for rating in plan.evaluations {
      try IdeaEvaluation.find(rating.id).update {
        $0.evaluationDate = #bind(rating.evaluationDate)
        $0.guideYear = #bind(rating.guideYear)
        $0.lastVerifiedAt = #bind(rating.lastVerifiedAt)
        $0.sourceURL = #bind(rating.sourceURL)
        $0.summary = #bind(rating.summary)
      }.execute(db)
    }
    // Foreign keys are enabled. Carry metadata over before deleting the losing rows.
    for id in plan.deletedPhotos { try ImageAsset.find(id).delete().execute(db) }
    for id in plan.deletedEvaluations { try IdeaEvaluation.find(id).delete().execute(db) }
    return (plan.deletedPhotos.count, plan.deletedEvaluations.count)
  }
}
