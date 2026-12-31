import Foundation
import GalavantSchema

struct IdeaRowLookups {
  enum Trip {
    case badge(IdeaTripBadge?)
    case stage(TripPullStage?)
  }

  struct Row {
    var headerThumbnail: Data?
    var evaluation: IdeaEvaluation?
    var interests: [(planner: Planner, level: Interest?)] = []
    var isMatch = false
    var myInterest: Interest?
    var trip = Trip.badge(nil)
  }

  var rows: [Idea.ID: Row]
}

extension IdeasListModel {
  var rowLookups: IdeaRowLookups {
    let known = Set(ideas.map(\.id))
    let thumbnails = Dictionary(
      headerThumbs.map { ($0.ideaID, $0.thumbnail) }, uniquingKeysWith: { first, _ in first }
    )
    let evaluationsByIdea = Dictionary(grouping: evaluations, by: \.ideaID)
    let sortedPlanners = planners.sorted { $0.displayName < $1.displayName }
    let currentID = currentPlanner?.id
    let interestsByIdea = Dictionary(grouping: convergedInterests, by: \.ideaID)
    let activeID = activeTripID
    let tripLookup = activeID == nil
      ? Dictionary(trips.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first }) : [:]
    var entriesByIdea: [Idea.ID: [TripIdea]] = [:]
    var activeEntries: [Idea.ID: TripIdea] = [:]
    for entry in tripIdeas {
      guard let ideaID = entry.ideaID else { continue }
      if let activeID {
        if entry.tripID == activeID, activeEntries[ideaID] == nil {
          activeEntries[ideaID] = entry
        }
      } else {
        entriesByIdea[ideaID, default: []].append(entry)
      }
    }

    var rows: [Idea.ID: IdeaRowLookups.Row] = [:]
    for idea in ideas {
      let interests = interestsByIdea[idea.id] ?? []
      let levels = Dictionary(uniqueKeysWithValues: interests.map { ($0.plannerID, $0.level) })
      let hasRating = sortedPlanners.contains { (levels[$0.id] ?? nil) != nil }
      let ratingRow: [(planner: Planner, level: Interest?)] = hasRating
        ? sortedPlanners.map { ($0, levels[$0.id] ?? nil) } : []
      let standing = Interest.standing(interests.map(\.level))
      let trip: IdeaRowLookups.Trip
      if activeID != nil {
        let entry = activeEntries[idea.id]
        trip = .stage(entry.flatMap { TripPullStage(status: $0.status, dayNumber: $0.dayNumber) })
      } else {
        trip = .badge(
          IdeaTripBadge.badge(forIdea: idea, entries: entriesByIdea[idea.id] ?? [], tripsByID: tripLookup)
        )
      }
      rows[idea.id] = IdeaRowLookups.Row(
        headerThumbnail: thumbnails[idea.id],
        evaluation: IdeaEvaluation.headline(
          forIdea: idea.id, from: evaluationsByIdea[idea.id] ?? [], knownIdeaIDs: known
        ),
        interests: ratingRow,
        isMatch: standing == .match,
        myInterest: currentID.flatMap { levels[$0] ?? nil },
        trip: trip
      )
    }
    return IdeaRowLookups(rows: rows)
  }
}
