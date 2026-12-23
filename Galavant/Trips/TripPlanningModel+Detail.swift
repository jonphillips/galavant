import GalavantSchema

extension TripPlanningModel {
  /// Present a pulled idea's read-only detail from the visible planning surface.
  func showDetail(_ idea: Idea, stopID: TripIdea.ID? = nil) {
    detailIdeaID = idea.id
    detailStopID = stopID
    routeIdeaDetailDay = nil
    routeIdeaDetailAction = nil
  }

  /// Resolve the presented detail's idea by ID, or nil if it was deleted while open
  /// (ADR-0007 read-time reconciliation).
  func ideaForDetail(_ id: Idea.ID) -> Idea? { ideas.first { $0.id == id } }

  func rationaleForDetail() -> TripRationale? {
    if let detailStopID { return entries.first { $0.id == detailStopID }?.rationale }
    guard let detailIdeaID, let idea = ideaForDetail(detailIdeaID) else { return nil }
    return detailStop(for: idea)?.entry.rationale
  }

  func detailStop(for idea: Idea) -> ResolvedStop? {
    if let detailStopID, let stop = plan.scheduled.first(where: { $0.id == detailStopID && $0.idea?.id == idea.id }) {
      return stop
    }
    return plan.scheduled.first { $0.idea?.id == idea.id }
  }

  /// The stop's itinerary placement, when the idea is a scheduled stop on the trip.
  /// A plain pool idea has no stop row, so its detail remains placement-free.
  func stopContext(for idea: Idea) -> StopDetailContext? {
    guard let entry = detailStopID.flatMap({ id in entries.first { $0.id == id && $0.ideaID == idea.id && $0.status == .scheduled } })
      ?? entries.first(where: { $0.ideaID == idea.id && $0.status == .scheduled })
    else { return nil }
    let schedule = entry.schedule
    let label = schedule.dayNumber.map { dayLabel($0, trip: trip) } ?? "To Be Scheduled"
    return StopDetailContext(
      dayLabel: label, schedule: schedule, calendarNotes: entry.calendarNotes)
  }
}
