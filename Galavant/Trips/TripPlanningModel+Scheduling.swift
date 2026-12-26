import CoreLocation
import Dependencies
import Foundation
import GalavantSchema
import SQLiteData

/// Scheduling, freeform-stop, accommodation (ADR-0011), and per-day region
/// (ADR-0012) write actions — the itinerary-mutating half of the planning model.
/// Split out of `TripPlanningModel` so the core file stays focused on state and the
/// derived read-model; the operations themselves live in the tested schema core.
extension TripPlanningModel {
  /// The local EventKit binding governs time edits on this device. The applied
  /// reservation cache is still in the synced trip row; Slice 3 supplies the
  /// shared review ledger and cross-device reconciliation identity.
  func calendarTimeAuthority(for stopID: TripIdea.ID) -> CalendarTimeAuthority {
    calendarLocalState.authority(for: stopID)
  }

  func reloadCalendarTimeAuthority() {
    calendarLocalState = calendarHistoryStore.state(tripID)
  }

  // MARK: - Scheduling actions

  /// Present the per-section idea picker — pick a shortlisted idea to drop into
  /// `day` (nil = the To Be Scheduled bucket). Driven by a section header's "+".
  func addToSectionTapped(day: Int?) {
    destination = .placeIdea(PlaceIdeaTarget(day: day))
  }

  /// Commit the per-section picker: place a shortlisted idea onto its target
  /// day (anytime — refine the time later via `StopMenu`) or into the bucket.
  func placeIdea(_ stopID: TripIdea.ID, on day: Int?) {
    if let day {
      setSchedule(.day(day), for: stopID)
    } else {
      sendToBeScheduled(stopID)
    }
    destination = nil
  }

  /// Places a fresh occurrence of an already-scheduled idea. This deliberately
  /// does not turn `pull` into a duplicate-producing operation: the repeat is a
  /// user-authored itinerary fact, not a second shortlist membership.
  func placeRepeat(of stop: ResolvedStop, on day: Int?) {
    guard let day, let ideaID = stop.idea?.id else { return }
    _ = withErrorReporting {
      try database.write { db in
        try TripIdea.repeatScheduled(ideaID: ideaID, into: tripID, on: .day(day), in: db)
      }
    }
    destination = nil
  }

  /// Re-open the editor seeded from an existing freeform stop. No-op on an
  /// idea-backed stop (those use the entry-scoped stop editor).
  func editFreeform(_ stop: ResolvedStop) {
    guard case let .freeform(title, note, coordinate) = stop.content else { return }
    destination = .freeformStop(
      FreeformStopDraft(
        stopID: stop.id,
        opened: stop.entry,
        title: title,
        note: note ?? "",
        coordinate: coordinate.map {
          CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude)
        },
        day: stop.entry.dayNumber,
        booking: bookingFields(for: stop)))
  }

  /// Open the entry-scoped editor for an idea-backed stop. The note and booking
  /// fields belong to this trip's `TripIdea` row; the shared Idea is linked from
  /// the editor rather than duplicated here.
  func editStop(_ stop: ResolvedStop) {
    guard let draft = stopEditorDraft(for: stop) else { return }
    destination = .stopEditor(draft)
  }

  func stopEditorDraft(for stop: ResolvedStop) -> StopEditorDraft? {
    guard let idea = stop.idea else { return nil }
    return StopEditorDraft(
      stopID: stop.id, opened: stop.entry, stopTitle: stop.content.title, idea: idea,
      note: stop.entry.inlineNote ?? "", booking: bookingFields(for: stop))
  }

  /// Commit entry fields without assigning the stop's hand-set schedule.
  func saveStop(_ draft: StopEditorDraft) {
    let note = draft.note.trimmingCharacters(in: .whitespacesAndNewlines)
    withErrorReporting {
      try database.write { db in
        if let opened = draft.opened {
          var edited = opened
          edited.inlineNote = note.isEmpty ? nil : note
          draft.booking.applyEdits(to: &edited)
          try TripIdea.saveEditor(opened: opened, draft: edited,
            editPin: calendarTimeAuthority(for: draft.stopID) == .manual, in: db)
          return
        }
        try TripIdea.setInlineNote(stopID: draft.stopID, note: note, in: db)
        if let status = draft.booking.statusToWrite {
          try TripIdea.setBookingStatus(status, stopID: draft.stopID, in: db)
        }
        if calendarTimeAuthority(for: draft.stopID) == .manual {
          try TripIdea.setPinnedReservation(
            draft.booking.reservationPin, stopID: draft.stopID, in: db)
        }
        let details = draft.booking.bookingDetails
        try TripIdea.setBookingDetails(
          confirmationNumber: details.confirmationNumber,
          bookingURL: details.bookingURL,
          partySize: details.partySize,
          stopID: draft.stopID,
          in: db)
        if draft.booking.openingWasChanged {
          try TripIdea.setBookingOpensAt(
            draft.booking.bookingOpeningDate,
            mealDate: draft.booking.mealDate,
            stopID: draft.stopID, in: db)
        }
      }
    }
    destination = nil
  }

  // MARK: - Stays (accommodations, ADR-0011)

  /// "Stay here" — present the lodging editor seeded from a pool hotel. The span
  /// defaults to the whole trip (a reasonable first guess for the one place you're
  /// staying); the user trims it.
  func stayHere(_ idea: Idea) {
    let last = max(2, trip?.lengthInDays ?? 2)
    destination = .stay(StayDraft(
      ideaID: idea.id, checkInDay: 1, checkOutDay: last))
  }

  /// Re-open the lodging editor seeded from an existing stay. The title is only
  /// meaningful for a freeform stay (an idea-backed one takes its name from the
  /// pool hotel); the note applies to either kind.
  func editStay(_ resolved: ResolvedStay) {
    let stay = resolved.stay
    var title = ""
    if case let .stay(t, _) = resolved.content {
      title = t
    }
    destination = .stay(StayDraft(
      stayID: stay.id, opened: stay, ideaID: stay.ideaID,
      title: title, note: resolved.note ?? "",
      checkInDay: stay.checkInDay, checkOutDay: stay.checkOutDay,
      checkInTime: stay.checkInTime, checkOutTime: stay.checkOutTime,
      plannedCheckInTime: stay.plannedCheckInTime,
      plannedCheckOutTime: stay.plannedCheckOutTime,
      booking: bookingFields(for: stay)))
  }

  /// Commit the lodging editor: create or update the stay. A freeform stay needs a
  /// non-empty title (the sheet's Save is gated, but guard anyway); the span is
  /// coerced valid by the write op.
  func saveStay(_ draft: StayDraft) {
    guard let tripID = trip?.id else { return }
    let title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
    let trimmedNote = draft.note.trimmingCharacters(in: .whitespacesAndNewlines)
    let note = trimmedNote.isEmpty ? nil : trimmedNote
    if let opened = draft.opened {
      saveEditedStay(draft, opened: opened, title: title, note: note)
      destination = nil
      return
    }
    withErrorReporting {
      try database.write { db in
        var savedStayID: TripStay.ID?
        if let stayID = draft.stayID {
          savedStayID = stayID
          try TripStay.edit(
            stayID: stayID, ideaID: draft.ideaID,
            title: title.isEmpty ? nil : title, note: note,
            checkInDay: draft.checkInDay, checkOutDay: draft.checkOutDay,
            checkInTime: draft.checkInTime, checkOutTime: draft.checkOutTime,
            plannedCheckInTime: draft.plannedCheckInTime,
            plannedCheckOutTime: draft.plannedCheckOutTime, in: db)
        } else if let ideaID = draft.ideaID {
          let stayID = try TripStay.create(
            tripID: tripID, ideaID: ideaID, note: note,
            checkInDay: draft.checkInDay, checkOutDay: draft.checkOutDay,
            checkInTime: draft.checkInTime, checkOutTime: draft.checkOutTime,
            plannedCheckInTime: draft.plannedCheckInTime,
            plannedCheckOutTime: draft.plannedCheckOutTime, in: db)
          savedStayID = stayID
          // A hotel is represented by its stay, not as an extra ordinary stop
          // in the shortlist/timeline. Keep the reusable pool idea intact.
          try TripIdea
            .where { $0.tripID.eq(tripID) && $0.ideaID.eq(ideaID) }
            .delete()
            .execute(db)
        } else {
          guard !title.isEmpty else { return }
          savedStayID = try TripStay.createFreeform(
            tripID: tripID, title: title, note: note,
            checkInDay: draft.checkInDay, checkOutDay: draft.checkOutDay,
            checkInTime: draft.checkInTime, checkOutTime: draft.checkOutTime,
            plannedCheckInTime: draft.plannedCheckInTime,
            plannedCheckOutTime: draft.plannedCheckOutTime, in: db)
        }
        if let stayID = savedStayID {
          if let status = draft.booking.statusToWrite {
            try TripStay.setBookingStatus(status, stayID: stayID, in: db)
          }
          let details = draft.booking.bookingDetails
          try TripStay.setBookingDetails(
            confirmationNumber: details.confirmationNumber,
            bookingURL: details.bookingURL,
            stayID: stayID,
            in: db)
        }
      }
    }
    destination = nil
  }

  private func saveEditedStay(_ draft: StayDraft, opened: TripStay, title: String, note: String?) {
    withErrorReporting {
      try database.write { db in
        var edited = opened
        edited.ideaID = draft.ideaID
        edited.inlineTitle = draft.ideaID == nil ? title : nil
        edited.inlineNote = note
        edited.checkInDay = draft.checkInDay
        edited.checkOutDay = draft.checkOutDay
        edited.checkInTime = draft.checkInTime
        edited.checkOutTime = draft.checkOutTime
        edited.plannedCheckInTime = draft.plannedCheckInTime
        edited.plannedCheckOutTime = draft.plannedCheckOutTime
        draft.booking.applyEdits(to: &edited)
        try TripStay.saveEditor(opened: opened, draft: edited, in: db)
      }
    }
  }

  /// Delete a stay from the trip.
  func removeStay(_ stayID: TripStay.ID) {
    withErrorReporting {
      try database.write { db in
        try TripStay.remove(stayID: stayID, in: db)
      }
    }
  }

  /// The region currently assigned to a day, if any — displayed in the day header.
  func dayRegion(forDay day: Int) -> MapRegion? { plan.region(forDay: day) }

  /// A trip with no regions attached has nothing for the day-header region chip
  /// to offer — route straight to where regions are attached (Edit Trip's
  /// Regions picker) rather than opening an empty menu.
  func regionChipTapped() {
    guard let trip else { return }
    destination = .editTripRegions(Trip.Draft(trip))
  }

  func setDayTimeZone(_ identifier: String?, forDay day: Int) {
    let tripID = tripID
    withErrorReporting {
      try database.write { db in
        try TripDayTimeZone.set(identifier, forTrip: tripID, day: day, in: db)
      }
    }
  }

  /// Commit a stop to the itinerary without a day — it lands in the "To Be
  /// Scheduled" bucket, where the user assigns it a day.
  func sendToBeScheduled(_ stopID: TripIdea.ID) {
    withErrorReporting {
      try database.write { db in
        try TripIdea.scheduleUnplaced(stopID: stopID, in: db)
      }
    }
  }

  /// Set a stop's day-relative placement (move it between days, add/clear a
  /// daypart or time). Marks it `scheduled`.
  func setSchedule(_ schedule: Schedule, for stopID: TripIdea.ID) {
    guard calendarTimeAuthority(for: stopID) == .manual else { return }
    withErrorReporting {
      try database.write { db in
        try TripIdea.schedule(schedule, stopID: stopID, in: db)
      }
    }
  }

  /// Move a stop's schedule and then carry its outgoing mode onto the new
  /// successor, using stable endpoint identities captured before and after the
  /// database write.
  private func moveSchedule(_ schedule: Schedule, for stop: ResolvedStop) {
    guard calendarTimeAuthority(for: stop.id) == .manual else { return }
    let beforePlan = plan
    let beforeLegs = Array(beforePlan.legIdentities.values)
    let afterLegs = withErrorReporting {
      try database.write { db -> [LegIdentity] in
        try TripIdea.schedule(schedule, stopID: stop.id, in: db)
        let entries = try TripIdea.where { $0.tripID.eq(tripID) }.fetchAll(db)
        return legIdentities(for: entries, basedOn: beforePlan)
      }
    }
    carryOutgoingMode(
      for: stop, beforeLegs: beforeLegs, afterLegs: afterLegs ?? beforeLegs)
  }

  private func carryOutgoingMode(
    for stop: ResolvedStop,
    beforeLegs: [LegIdentity],
    afterLegs: [LegIdentity]
  ) {
    let writes = TripPlan.carryOutgoingOnMove(
      movedEndpointID: stop.travelEndpointID,
      overrides: currentModeOverrides,
      beforeLegs: beforeLegs,
      afterLegs: afterLegs)
    guard !writes.isEmpty else { return }
    let tripID = tripID
    for write in writes {
      modeOverrides[write.leg] = write.mode
    }
    withErrorReporting {
      try database.write { db in
        for write in writes {
          try TripTravelModeOverride.setMode(
            write.mode, for: write.leg, tripID: tripID, in: db)
        }
      }
    }
  }

  /// Build a post-write read model from rows fetched inside the same transaction.
  /// `@FetchAll` refreshes asynchronously after the write returns, so the move
  /// heuristic must not use `plan` as its after-snapshot.
  private func legIdentities(for entries: [TripIdea], basedOn base: TripPlan) -> [LegIdentity] {
    Array(TripPlan(
      entries: entries,
      ideasByID: base.ideasByID,
      lengthInDays: base.lengthInDays,
      tripStays: base.tripStays,
      dayRegions: base.dayRegions,
      regionsByID: base.regionsByID,
      calendarConstraints: base.calendarConstraints,
      alternativeGroups: base.alternativeGroups
    ).legIdentities.values)
  }

  // MARK: - Stop clock-time editor (ADR-0033 Slice 4)

  /// Present the clock-time editor for a placed stop, pre-filled from
  /// `Schedule.suggestedTime` over the stop's ordered-day neighbors (ADR-0033 §3)
  /// — or, when the stop is already `.timed`, from its own start/end so a re-edit
  /// starts where it is. No-op for an unplaced stop (nothing to time). The write
  /// stays on the human tap: the sheet's Save calls `saveStopTime`.
  func editStopTime(_ stop: ResolvedStop) {
    guard calendarTimeAuthority(for: stop.id) == .manual else { return }
    let schedule = stop.entry.schedule
    guard let day = schedule.dayNumber else { return }
    let seededStart: String
    var seededEnd: String?
    if case let .timed(_, start, end) = schedule {
      seededStart = start
      seededEnd = end
    } else {
      let (previous, next) = bracketingSchedules(for: stop.id, onDay: day)
      seededStart = Schedule.suggestedTime(after: previous, before: next) ?? "12:00"
    }
    destination = .stopTime(
      StopTimeDraft(stopID: stop.id, day: day, start: seededStart, end: seededEnd))
  }

  /// Commit the clock-time editor: give the stop an exact `.timed` placement.
  func saveStopTime(_ draft: StopTimeDraft) {
    guard calendarTimeAuthority(for: draft.stopID) == .manual else { return }
    setSchedule(.timed(draft.day, start: draft.start, end: draft.end), for: draft.stopID)
    destination = nil
  }

  /// Drop a stop's clock time, returning it to a bare "Anytime" placement on the
  /// same day (the editor's "Remove Time" affordance — mirrors StopMenu's Anytime).
  func clearStopTime(_ draft: StopTimeDraft) {
    guard calendarTimeAuthority(for: draft.stopID) == .manual else { return }
    setSchedule(.day(draft.day), for: draft.stopID)
    destination = nil
  }

  /// Move a stop to another day — StopMenu's Move-to-Day. A `.timed` stop seeds its
  /// clock time from the **destination** day's neighbors rather than carrying the
  /// old day's time blindly (ADR-0033 §3): it appends after that day's last timed
  /// stop, preserving its duration. Falls back to a straight day change (keeping
  /// granularity) for Anytime/dayparted stops, or when the new day has no timed
  /// stop to reason from.
  func moveToDay(_ stop: ResolvedStop, day: Int) {
    let schedule = stop.entry.schedule
    guard day != schedule.dayNumber else {
      setSchedule(schedule.onDay(day), for: stop.id)
      return
    }
    guard case let .timed(_, start, end) = schedule else {
      moveSchedule(schedule.onDay(day), for: stop)
      return
    }
    let destTimed = orderedStops(onDay: day)
      .last { if case .timed = $0.entry.schedule { return true } else { return false } }
    guard let suggestion = Schedule.suggestedTime(after: destTimed?.entry.schedule, before: nil) else {
      moveSchedule(schedule.onDay(day), for: stop)
      return
    }
    moveSchedule(
      .timed(day, start: suggestion, end: Self.shiftedEnd(start: start, end: end, to: suggestion)),
      for: stop)
  }

  // MARK: - Non-drag intra-day reorder (ADR-0033 Slice 4)

  /// Move a bare Anytime stop one slot earlier in its day, writing the day's new
  /// order to `dayRank` (ADR-0033). No-op when the move isn't expressible.
  func moveStopEarlier(_ stop: ResolvedStop) { reorderDay(stop, earlier: true) }

  /// Move a bare Anytime stop one slot later in its day (see `moveStopEarlier`).
  func moveStopLater(_ stop: ResolvedStop) { reorderDay(stop, earlier: false) }

  private func reorderDay(_ stop: ResolvedStop, earlier: Bool) {
    guard let day = stop.entry.dayNumber else { return }
    let stops = orderedStops(onDay: day)
    guard let ids = TripPlan.reorderedIDs(moving: stop, in: stops, earlier: earlier) else { return }
    reorderDayStops(ids, on: day, moving: stop.id)
  }

  /// Persist a complete intra-day order produced by the focused day-lens drag.
  /// Only a bare Anytime stop may be the moved source; timed/dayparted stops are
  /// pinned by their schedule and the drag container excludes them as well.
  func reorderDayStops(
    _ orderedIDs: [TripIdea.ID], on day: Int, moving sourceID: TripIdea.ID
  ) {
    let stops = orderedStops(onDay: day)
    guard
      orderedIDs.count == stops.count,
      Set(orderedIDs) == Set(stops.map(\.id)),
      let source = stops.first(where: { $0.id == sourceID }),
      case .day = source.entry.schedule
    else { return }

    let entries = stops.map(\.entry)
    let leadingAnytimeIDs = TripIdea.leadingAnytimeIDs(for: orderedIDs, entries: entries)
    let beforePlan = plan
    let beforeLegs = Array(beforePlan.legIdentities.values)
    let afterLegs = withErrorReporting {
      try database.write { db -> [LegIdentity] in
        try TripIdea.reorderDayStops(orderedIDs, leadingAnytimeIDs: leadingAnytimeIDs, in: db)
        let entries = try TripIdea.where { $0.tripID.eq(tripID) }.fetchAll(db)
        return legIdentities(for: entries, basedOn: beforePlan)
      }
    }
    carryOutgoingMode(
      for: source, beforeLegs: beforeLegs, afterLegs: afterLegs ?? beforeLegs)
  }

  // MARK: - Ordered-day helpers

  /// One day's stops in itinerary order (the pure `TripPlan` core does the
  /// ADR-0033 ordering); empty when the day has none.
  func orderedStops(onDay day: Int) -> [ResolvedStop] {
    plan.itinerary.first { $0.number == day }?.stops ?? []
  }

  /// The schedules of the stops bracketing `stopID` in its day's order — the two
  /// neighbors `Schedule.suggestedTime` reasons from. Nil on either side at a day
  /// edge or when the stop isn't found.
  private func bracketingSchedules(
    for stopID: TripIdea.ID, onDay day: Int
  ) -> (previous: Schedule?, next: Schedule?) {
    let stops = orderedStops(onDay: day)
    guard let i = stops.firstIndex(where: { $0.id == stopID }) else { return (nil, nil) }
    let previous = i > stops.startIndex ? stops[i - 1].entry.schedule : nil
    let next = i < stops.index(before: stops.endIndex) ? stops[i + 1].entry.schedule : nil
    return (previous, next)
  }

  /// A new `"HH:mm"` end that preserves an original `start…end` duration when the
  /// start shifts to `newStart` (cross-day seed). Nil when there was no end or a
  /// time won't parse — the stop keeps an open-ended `.timed`.
  private static func shiftedEnd(start: String, end: String?, to newStart: String) -> String? {
    guard let end,
          let startMin = clockMinutes(start),
          let endMin = clockMinutes(end),
          let newStartMin = clockMinutes(newStart)
    else { return nil }
    let shifted = min(newStartMin + max(0, endMin - startMin), 24 * 60 - 1)
    return String(format: "%02d:%02d", shifted / 60, shifted % 60)
  }

  /// Minutes-from-midnight for a `"HH:mm"` string; nil when malformed.
  private static func clockMinutes(_ hhmm: String) -> Int? {
    let parts = hhmm.split(separator: ":")
    guard parts.count == 2, let hour = Int(parts[0]), let minute = Int(parts[1]) else { return nil }
    return hour * 60 + minute
  }

  // MARK: - Today execution (ADR-0039)

  /// Mark a scheduled stop done. The async write lets the live fetch refresh the
  /// plan after the operation without a second, manually-maintained state copy.
  func completeStop(_ stopID: TripIdea.ID) async {
    let now = date()
    await withErrorReporting {
      try await database.write { db in
        try TripIdea.complete(stopID: stopID, at: now, in: db)
      }
    }
  }

  /// Clear a stop's done outcome.
  func uncompleteStop(_ stopID: TripIdea.ID) async {
    await withErrorReporting {
      try await database.write { db in
        try TripIdea.uncomplete(stopID: stopID, in: db)
      }
    }
  }

  /// Mark a scheduled stop skipped.
  func skipStop(_ stopID: TripIdea.ID) async {
    let now = date()
    await withErrorReporting {
      try await database.write { db in
        try TripIdea.skip(stopID: stopID, at: now, in: db)
      }
    }
  }

  /// Clear a stop's skipped outcome.
  func unskipStop(_ stopID: TripIdea.ID) async {
    await withErrorReporting {
      try await database.write { db in
        try TripIdea.unskip(stopID: stopID, in: db)
      }
    }
  }

  /// Move a stop to the following itinerary day.
  func deferStopToTomorrow(_ stopID: TripIdea.ID) async {
    guard let day = allTripIdeas.first(where: { $0.id == stopID })?.dayNumber else { return }
    await withErrorReporting {
      try await database.write { db in
        try TripIdea.schedule(.day(day + 1), stopID: stopID, in: db)
      }
    }
  }

  /// Move a stop behind the current last stop on its day.
  func deferStopToLaterToday(_ stopID: TripIdea.ID) async {
    await withErrorReporting {
      try await database.write { db in
        try TripIdea.moveToEndOfDay(stopID: stopID, in: db)
      }
    }
  }

  /// Pull a stop back to the shortlist. Freeform stops skip the shortlist per
  /// ADR-0010 — call `remove` instead.
  func unschedule(_ stopID: TripIdea.ID) {
    withErrorReporting {
      try database.write { db in
        try TripIdea.unschedule(stopID: stopID, in: db)
      }
    }
  }

  /// Mark a stop done after the trip. For idea-backed stops also flips the pool
  /// idea's `visited` flag (ADR-0004 feedback-to-pool).
  func markDone(_ stopID: TripIdea.ID) {
    withErrorReporting {
      try database.write { db in
        try TripIdea.markDone(stopID: stopID, in: db)
      }
    }
  }

  /// Mark a stop skipped — leaves any associated pool idea's `visited` flag untouched.
  func markSkipped(_ stopID: TripIdea.ID) {
    setStatus(.skipped, for: stopID)
  }
}
