import Dependencies
import DependenciesTestSupport
import Foundation
import GalavantSchema
import SQLiteData
import Testing

@testable import Galavant

@Suite(.serialized, .dependencies { try $0.bootstrapDatabase() })
struct IdeaRowLookupsTests {
  @Dependency(\.defaultDatabase) private var database

  @Test @MainActor
  func rowsPreserveRatingsEvaluationsAndTripModes() async throws {
    let partyID = UUID()
    let alex = Planner(id: UUID(), displayName: "Alex", travelPartyID: partyID)
    let sam = Planner(id: UUID(), displayName: "Sam", travelPartyID: partyID)
    let match = Idea(id: UUID(), name: "Match", travelPartyID: partyID)
    let rated = Idea(id: UUID(), name: "Rated", travelPartyID: partyID)
    let empty = Idea(id: UUID(), name: "Empty", travelPartyID: partyID)
    let firstTrip = Trip(id: UUID(), name: "First", travelPartyID: partyID)
    let secondTrip = Trip(id: UUID(), name: "Second", somedayRank: 1, travelPartyID: partyID)
    let star = IdeaEvaluation(
      id: UUID(), travelPartyID: partyID, ideaID: match.id, sourceName: "Guide",
      kind: .stars, nativeValueText: "1", nativeDisplay: "★",
      recordedAt: .distantPast, confidence: .manual, staleness: .current)
    let mention = IdeaEvaluation(
      id: UUID(), travelPartyID: partyID, ideaID: match.id, sourceName: "Article",
      kind: .mention, nativeValueText: "Mention", nativeDisplay: "Mention",
      recordedAt: .now, confidence: .manual, staleness: .current)
    let duplicates = [
      IdeaInterest(id: UUID(), ideaID: match.id, plannerID: alex.id, level: .mustDo),
      IdeaInterest(id: UUID(), ideaID: match.id, plannerID: alex.id, level: .wantToDo),
    ]
    try await database.write { db in
      try TravelParty.insert { TravelParty.Draft(TravelParty(id: partyID, name: "Test")) }.execute(db)
      for planner in [sam, alex] {
        try Planner.insert { Planner.Draft(planner) }.execute(db)
      }
      for idea in [match, rated, empty] {
        try Idea.insert { Idea.Draft(idea) }.execute(db)
      }
      for interest in duplicates + [
        IdeaInterest(id: UUID(), ideaID: match.id, plannerID: sam.id, level: .wantToDo),
        IdeaInterest(id: UUID(), ideaID: rated.id, plannerID: sam.id, level: .couldDo),
      ] {
        try IdeaInterest.insert { IdeaInterest.Draft(interest) }.execute(db)
      }
      for evaluation in [star, mention] {
        try IdeaEvaluation.insert { IdeaEvaluation.Draft(evaluation) }.execute(db)
      }
      for trip in [firstTrip, secondTrip] {
        try Trip.insert { Trip.Draft(trip) }.execute(db)
      }
      for entry in [
        TripIdea(id: UUID(), tripID: firstTrip.id, ideaID: match.id, status: .scheduled, dayNumber: 1),
        TripIdea(id: UUID(), tripID: secondTrip.id, ideaID: match.id, status: .considering),
      ] {
        try TripIdea.insert { TripIdea.Draft(entry) }.execute(db)
      }
    }

    let model = IdeasListModel()
    model.$currentPlannerIDString.withLock { $0 = alex.id.uuidString }
    try await model.$ideas.load()
    try await model.$planners.load()
    try await model.$interests.load()
    try await model.$evaluations.load()
    try await model.$trips.load()
    try await model.$tripIdeas.load()

    let rows = model.rowLookups.rows
    let matchRow = try #require(rows[match.id])
    let survivor = try #require(duplicates.convergingByKey { [$0.ideaID, $0.plannerID] }.survivors.first)
    #expect(matchRow.interests.map(\.planner.id) == [alex.id, sam.id])
    #expect(matchRow.interests.map(\.level) == [survivor.level, .wantToDo])
    #expect(matchRow.myInterest == survivor.level)
    #expect(matchRow.isMatch)
    #expect(matchRow.evaluation?.id == star.id)
    if case let .badge(badge) = matchRow.trip {
      #expect(badge == .scheduled(trip: firstTrip.name, dayNumber: 1))
    } else {
      Issue.record("Expected a trip badge")
    }
    let ratedRow = try #require(rows[rated.id])
    #expect(!ratedRow.isMatch)
    #expect(ratedRow.interests.map(\.level) == [nil, .couldDo])
    let emptyRow = try #require(rows[empty.id])
    #expect(emptyRow.interests.isEmpty)
    #expect(emptyRow.evaluation == nil)
    #expect(emptyRow.headerThumbnail == nil)

    model.activeTripID = secondTrip.id
    let activeRow = try #require(model.rowLookups.rows[match.id])
    if case let .stage(stage) = activeRow.trip {
      #expect(stage == .consider)
    } else {
      Issue.record("Expected a trip stage")
    }

    model.setMyInterest(.mustDo, for: rated)
    try await model.$interests.load()
    #expect(model.rowLookups.rows[rated.id]?.myInterest == .mustDo)
  }
}
