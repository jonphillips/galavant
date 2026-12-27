import Foundation
import Testing

@testable import GalavantSchema

struct EnrichmentCleanupTests {
  private func id(_ n: Int) -> UUID {
    UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", n))!
  }

  @Test func plansConvergentCleanup() {
    let idea = id(100)
    func photo(_ n: Int, _ url: String?, _ rank: Int, _ header: Bool) -> EnrichmentCleanup.Photo {
      .init(id: id(n), ideaID: idea, sourceURL: url, sortRank: rank, isHeader: header)
    }
    func rating(_ n: Int, _ source: String, _ confidence: EvaluationConfidence = .official) -> IdeaEvaluation {
      IdeaEvaluation(
        id: id(n), travelPartyID: id(101), ideaID: idea, sourceName: source,
        kind: .stars, nativeValueText: "Three Stars", nativeDisplay: "★★★",
        recordedAt: Date(timeIntervalSince1970: 0), confidence: confidence, staleness: .current)
    }
    var third = rating(13, "GUIDE")
    third.summary = "Summary"
    var second = rating(12, "guide")
    second.guideYear = 2025
    let photos = [
      photo(3, "a", 1, true), photo(1, "a", 5, false), photo(2, "a", 3, false),
      photo(4, "b", 2, true), photo(5, nil, 6, false), photo(6, nil, 7, false),
    ]
    let ratings = [third, second, rating(11, "Guide"), rating(14, "Guide", .manual)]
    let plan = EnrichmentCleanup.plan(photos: photos, evaluations: ratings)
    #expect(plan.deletedPhotos == [id(2), id(3)])
    #expect(plan.deletedEvaluations == [id(12), id(13)])
    #expect(plan.photos.first(where: { $0.id == id(1) })?.sortRank == 1)
    #expect(plan.photos.first(where: { $0.id == id(1) })?.isHeader == true)
    #expect(plan.photos.first(where: { $0.id == id(4) })?.isHeader == false)
    #expect(plan.evaluations.first?.guideYear == 2025)
    #expect(plan.evaluations.first?.summary == "Summary")
    #expect(plan == EnrichmentCleanup.plan(photos: photos.reversed(), evaluations: ratings.reversed()))
    let changedPhotos = Dictionary(uniqueKeysWithValues: plan.photos.map { ($0.id, $0) })
    let changedRatings = Dictionary(uniqueKeysWithValues: plan.evaluations.map { ($0.id, $0) })
    let again = EnrichmentCleanup.plan(
      photos: photos.filter { !plan.deletedPhotos.contains($0.id) }.map { changedPhotos[$0.id] ?? $0 },
      evaluations: ratings.filter { !plan.deletedEvaluations.contains($0.id) }.map { changedRatings[$0.id] ?? $0 })
    #expect(again.photos.isEmpty)
    #expect(again.deletedPhotos.isEmpty)
    #expect(again.evaluations.isEmpty)
    #expect(again.deletedEvaluations.isEmpty)
    let empty = EnrichmentCleanup.plan(photos: [], evaluations: [])
    #expect(empty.photos.isEmpty && empty.deletedPhotos.isEmpty)
    #expect(empty.evaluations.isEmpty && empty.deletedEvaluations.isEmpty)
  }
  @Test func preservesPickedCoverWhenDuplicateRankChanges() {
    let idea = id(100)
    let photos: [EnrichmentCleanup.Photo] = [
      .init(id: id(1), ideaID: idea, sourceURL: nil, sortRank: 1, isHeader: true),
      .init(id: id(2), ideaID: idea, sourceURL: "a", sortRank: 3, isHeader: true),
      .init(id: id(3), ideaID: idea, sourceURL: "a", sortRank: 0, isHeader: false),
    ]
    let plan = EnrichmentCleanup.plan(photos: photos, evaluations: [])
    #expect(plan.deletedPhotos == [id(3)])
    #expect(plan.photos.first(where: { $0.id == id(1) }) == nil)
    #expect(plan.photos.first(where: { $0.id == id(2) })?.isHeader == false)
    #expect(plan.photos.first(where: { $0.id == id(2) })?.sortRank == 0)
  }

  @Test func collapsesTwoCopies() {
    let photos: [EnrichmentCleanup.Photo] = [
      .init(id: id(2), ideaID: id(100), sourceURL: "a", sortRank: 1, isHeader: false),
      .init(id: id(1), ideaID: id(100), sourceURL: "a", sortRank: 0, isHeader: false),
    ]
    let plan = EnrichmentCleanup.plan(photos: photos, evaluations: [])
    #expect(plan.deletedPhotos == [id(2)])
    #expect(plan.photos.isEmpty)
  }

}
