import CoreLocation
import GalavantSchema
import SwiftUI

/// Edit entry-scoped fields for an idea-backed stop. The shared Idea's fields stay
/// behind the explicit link so this sheet cannot accidentally edit cross-trip data.
struct StopEditorSheet: View {
  let model: TripPlanningModel
  /// Off when the stop's card presents the editor: the alternatives sheets belong to the
  /// card's own host, which can't present them while the card is up.
  let offersAlternatives: Bool
  @State private var draft: StopEditorDraft
  @State private var editingIdea: Idea?
  @Environment(\.dismiss) private var dismiss

  init(model: TripPlanningModel, draft: StopEditorDraft, offersAlternatives: Bool = true) {
    self.model = model
    self.offersAlternatives = offersAlternatives
    _draft = State(initialValue: draft)
  }

  var body: some View {
    NavigationStack {
      Form {
        Section("Stop Note") {
          TextField("Optional details", text: $draft.note, axis: .vertical)
            .lineLimit(1...3)
        }
        Section {
          BookingFields(draft: $draft.booking)
        } header: {
          Text("Booking")
        } footer: {
          if let footer = draft.booking.footer { Text(footer) }
        }
        if offersAlternatives {
          Section {
            AlternativeAddMenu(model: model, targetStopID: draft.stopID)
          } header: {
            Text("Alternatives")
          } footer: {
            Text("Add another option to this itinerary slot.")
          }
        }
        if let idea = draft.idea {
          Section {
            Button {
              editingIdea = idea
            } label: {
              Label("Edit Shared Idea", systemImage: Icon.edit.systemName)
            }
          } footer: {
            Text("The stop title and pool details belong to the shared Idea.")
          }
        }
      }
      .navigationTitle(draft.stopTitle)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("Save") { model.saveStop(draft); dismiss() }
        }
      }
    }
    .presentationDetents([.medium, .large])
    .sheet(item: $editingIdea) { idea in
      IdeaFormView(draft: Idea.Draft(idea))
    }
  }
}

struct BookingFields: View {
  @Binding var draft: BookingFieldsDraft

  var body: some View {
    let booking = draft.resolvedBooking
    Picker("Status", selection: statusSelection) {
      ForEach(BookingStatus.allCases, id: \.self) { status in
        Text(status.label).tag(Optional(status))
      }
    }
    .pickerStyle(.segmented)
    .disabled(booking.source == .evidence)

    if booking.status == .toBook, draft.tracksOpening {
      Toggle("Booking opens", isOn: $draft.hasOpeningDate)
      if let rule = draft.suggestionRule {
        VStack(alignment: .leading, spacing: 6) {
          if case let .note(note) = draft.resolvedRule {
            Text("Chat’s note: “\(note.clause)”")
              .font(.subheadline).foregroundStyle(.secondary)
          }
          Text(BookingOpeningFormat.ruleString(rule, timeZone: draft.openingTimeZone))
            .font(.subheadline).foregroundStyle(.secondary)
          if let opening = draft.suggestedOpening {
            Text("Opens \(BookingOpeningFormat.string(moment: opening, timeZone: draft.openingTimeZone, deviceTimeZone: .current))")
              .font(.subheadline)
            Button("Use") { draft.useSuggestedOpening() }.buttonStyle(.bordered)
          }
          if let url = draft.bookingWindow.flatMap({ URL(string: $0.sourceURL) }) { BookingSourceButton(url: url) }
        }
      }
      if draft.hasOpeningDate {
        DatePicker("Date and time", selection: $draft.openingDate)
          .environment(\.timeZone, draft.openingTimeZone)
        if let label = BookingOpeningFormat.zoneLabel(
          moment: draft.openingDate, timeZone: draft.openingTimeZone, deviceTimeZone: .current)
        {
          Text(label).foregroundStyle(.secondary)
        }
        Button("Already open") { draft.alreadyOpenButtonTapped() }
      }
    }

    if let note = draft.visitNote, !note.isEmpty {
      DisclosureGroup("Visit note") {
        Text(note).font(.subheadline).foregroundStyle(.secondary)
        if let caption = draft.visitDateCaption { Text(caption).font(.caption).foregroundStyle(.secondary) }
      }
    }

    if booking.status == .booked {
      TextField("Confirmation number", text: $draft.confirmationNumber)
    }
    if booking.status == .toBook || booking.status == .booked {
      TextField("Booking URL", text: $draft.bookingURL)
        .keyboardType(.URL)
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
      if booking.status == .booked, draft.includesPin {
        TextField("Party size", text: $draft.partySize)
          .keyboardType(.numberPad)
      }
    }

    if draft.includesPin {
      Toggle("Pinned reservation", isOn: $draft.isPinned)
        .disabled(!draft.canEditPin)
      if draft.isPinned {
        DatePicker("Date", selection: $draft.date, displayedComponents: .date)
          .disabled(!draft.canEditPin)
      }
    }
  }

  private var statusSelection: Binding<BookingStatus?> {
    Binding(
      get: { draft.resolvedBooking.status },
      set: { draft.selectStatus($0) })
  }
}

/// Author or edit a freeform itinerary stop — a custom stop with no pool idea
/// ("lunch", "train to Aarhus", "check in"). One sheet for both. When creating,
/// a day picker (default: To Be Scheduled) lands it directly; when editing, the
/// content, note, and reservation change — day placement is the `StopMenu`'s job,
/// as for any stop (ADR-0010 Slice 3). The title is required; the note, location,
/// and reservation are optional.
struct FreeformStopSheet: View {
  let model: TripPlanningModel
  @State private var draft: FreeformStopDraft
  @Environment(\.dismiss) private var dismiss
  @FocusState private var titleFocused: Bool

  init(model: TripPlanningModel, draft: FreeformStopDraft) {
    self.model = model
    _draft = State(initialValue: draft)
  }

  private var isEditing: Bool { draft.stopID != nil }
  private var isAlternative: Bool { draft.alternativeToStopID != nil }
  private var canSave: Bool {
    !draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }

  var body: some View {
    NavigationStack {
      Form {
        Section("Stop") {
          TextField("Title", text: $draft.title)
            .focused($titleFocused)
        }
        Section("Note") {
          TextField("Optional details", text: $draft.note, axis: .vertical)
            .lineLimit(2...5)
        }
        Section {
          BookingFields(draft: $draft.booking)
        } header: {
          Text("Booking")
        } footer: {
          if let footer = draft.booking.footer { Text(footer) }
        }
        if isEditing && !isAlternative, let stopID = draft.stopID {
          Section {
            AlternativeAddMenu(model: model, targetStopID: stopID)
          } header: {
            Text("Alternatives")
          } footer: {
            Text("Add another option to this itinerary slot.")
          }
        }
        Section("Location") {
          if draft.coordinate == nil {
            FreeformStopLocationMap(
              coordinate: $draft.coordinate,
              title: draft.title,
              fallbackRegion: model.plan.framingCoordinates(forDay: nil).mapRegion)
              .frame(height: 220)
              .listRowInsets(EdgeInsets())
          }

          NavigationLink {
            FreeformStopLocationSearchView { place in
              draft.coordinate = CLLocationCoordinate2D(
                latitude: place.latitude, longitude: place.longitude)
              if draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                draft.title = place.name
              }
            }
          } label: {
            Label(
              draft.coordinate == nil ? "Search for a place" : "Choose a different place",
              systemImage: "magnifyingglass")
          }
          if draft.coordinate != nil {
            Button("Clear location", role: .destructive) {
              draft.coordinate = nil
            }
          }
        }
        // Placement is offered only at create time; editing leaves it to the
        // StopMenu, as for any stop.
        if !isEditing && !isAlternative {
          Section("When") {
            Picker("Day", selection: $draft.day) {
              Text("To Be Scheduled").tag(Int?.none)
              ForEach(1...(model.trip?.lengthInDays ?? 1), id: \.self) { n in
                Text(dayLabel(n, trip: model.trip)).tag(Int?.some(n))
              }
            }
          }
        }
      }
      .navigationTitle(isEditing ? "Edit Stop" : isAlternative ? "Add Alternative" : "Add Custom Stop")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") {
            model.destination = nil
            dismiss()
          }
        }
        ToolbarItem(placement: .confirmationAction) {
          Button(isEditing ? "Save" : "Add") { model.saveFreeform(draft) }.disabled(!canSave)
        }
      }
      .onAppear { titleFocused = !isEditing }
      .onChange(of: draft.coordinate?.latitude) { _, _ in model.updateFreeformDraftCoordinate(draft.coordinate) }
      .onChange(of: draft.coordinate?.longitude) { _, _ in model.updateFreeformDraftCoordinate(draft.coordinate) }
    }
    .presentationDetents([.large]).presentationDragIndicator(.visible)
  }
}

/// Author or edit an accommodation (ADR-0011). One sheet for both entry points:
/// **"Stay here"** seeds a pool hotel (`ideaID` set, name shown read-only) and
/// **"Add lodging"** is a freeform stay (title + note). Both pick the night span
/// (check-in day → check-out day, the latter always after the former) and an
/// optional check-in / check-out time; absent a time the rows sort to evening /
/// morning. The span pickers can't express an invalid range, so Save is gated only
/// on a freeform title being present. The Note field is always shown — it's the
/// trip party's own note about the stay, not the pool hotel's details, so it
/// applies whether or not the stay is idea-backed (ADR-0026).
struct StaySheet: View {
  let model: TripPlanningModel
  @State private var draft: StayDraft
  @Environment(\.dismiss) private var dismiss
  @FocusState private var titleFocused: Bool
  /// Lift the trip-region scope on the hotel picker for this visit.
  @State private var showingAllHotels = false

  init(model: TripPlanningModel, draft: StayDraft) {
    self.model = model
    _draft = State(initialValue: draft)
  }

  private var isEditing: Bool { draft.stayID != nil }
  private var tripLength: Int { max(2, model.trip?.lengthInDays ?? 2) }
  private var canSave: Bool {
    draft.isIdeaBacked
      || !draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }

  var body: some View {
    NavigationStack {
      Form {
        // A stay can tie to a pool hotel (so it gets a map pin, ADR-0011) or carry
        // a custom name. The picker offers both; a custom name reveals the text
        // fields.
        Section {
          Picker("Hotel", selection: $draft.ideaID) {
            Text("Custom name").tag(Idea.ID?.none)
            ForEach(hotels) { idea in
              Text(idea.name).tag(Idea.ID?.some(idea.id))
            }
          }
          if draft.ideaID == nil {
            TextField("Name (e.g. Airbnb — Old Town)", text: $draft.title)
              .focused($titleFocused)
          }
        } header: {
          Text("Hotel")
        } footer: {
          hotelScopeFooter
        }
        Section("Note") {
          TextField(
            draft.ideaID == nil ? "Optional details" : "Reservation details, room requests…",
            text: $draft.note, axis: .vertical)
            .lineLimit(2...5)
        }
        Section {
          BookingFields(draft: $draft.booking)
        } header: {
          Text("Booking")
        } footer: {
          if let footer = draft.booking.footer { Text(footer) }
        }
        Section("Check-in") {
          dayPicker(selection: $draft.checkInDay, range: 1...(tripLength - 1))
            .onChange(of: draft.checkInDay) { _, day in
              if draft.checkOutDay <= day { draft.checkOutDay = day + 1 }
            }
          timeRow(label: "Official", time: $draft.checkInTime, seed: "15:00")
          timeRow(
            label: "Planned", time: $draft.plannedCheckInTime,
            seed: draft.checkInTime ?? "15:00")
        }
        Section("Check-out") {
          dayPicker(selection: $draft.checkOutDay, range: (draft.checkInDay + 1)...tripLength)
          timeRow(label: "Official", time: $draft.checkOutTime, seed: "10:00")
          timeRow(
            label: "Planned", time: $draft.plannedCheckOutTime,
            seed: draft.checkOutTime ?? "10:00")
        }
        if isEditing {
          Section {
            Button("Remove Stay", systemImage: Icon.delete.systemName, role: .destructive) {
              if let id = draft.stayID { model.removeStay(id) }
              dismiss()
            }
          }
        }
      }
      .navigationTitle(isEditing ? "Edit Stay" : "Add Lodging")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
          Button(isEditing ? "Save" : "Add") { model.saveStay(draft) }.disabled(!canSave)
        }
      }
      .onAppear { titleFocused = !isEditing && !draft.isIdeaBacked }
    }
    .presentationDetents([.medium, .large])
  }

  private var hotels: [Idea] {
    model.lodgingIdeas(keeping: draft.ideaID, showingAll: showingAllHotels)
  }

  /// Pool hotels the trip-region scope is hiding — drives the "show all" escape.
  private var hiddenHotelCount: Int {
    guard !showingAllHotels else { return 0 }
    return model.lodgingIdeas(keeping: draft.ideaID, showingAll: true).count - hotels.count
  }

  @ViewBuilder private var hotelScopeFooter: some View {
    if hiddenHotelCount > 0 {
      Button("Showing hotels in this trip's regions · Show all") { showingAllHotels = true }
        .font(.footnote)
    }
  }

  private func dayPicker(selection: Binding<Int>, range: ClosedRange<Int>) -> some View {
    Picker("Day", selection: selection) {
      ForEach(Array(range), id: \.self) { n in
        Text(dayLabel(n, trip: model.trip)).tag(n)
      }
    }
  }

  /// An optional `"HH:mm"` time: a toggle to set one, then an hour-minute picker.
  /// Off ⇒ nil (sorts to the default evening/morning slot).
  @ViewBuilder private func timeRow(label: String, time: Binding<String?>, seed: String) -> some View {
    Toggle("Set \(label.lowercased())", isOn: Binding(
      get: { time.wrappedValue != nil },
      set: { time.wrappedValue = $0 ? (time.wrappedValue ?? seed) : nil }
    ))
    if time.wrappedValue != nil {
      DatePicker(
        label,
        selection: Binding(
          get: { Self.date(from: time.wrappedValue ?? seed) },
          set: { time.wrappedValue = Self.hhmm(from: $0) }
        ),
        displayedComponents: .hourAndMinute)
    }
  }

  private static func hhmm(from date: Date) -> String {
    let c = Calendar.current.dateComponents([.hour, .minute], from: date)
    return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
  }

  private static func date(from hhmm: String) -> Date {
    let parts = hhmm.split(separator: ":")
    var c = DateComponents()
    c.hour = parts.first.flatMap { Int($0) } ?? 12
    c.minute = parts.count > 1 ? Int(parts[1]) ?? 0 : 0
    return Calendar.current.date(from: c) ?? .now
  }
}

/// Give a placed stop an exact clock time (ADR-0033 Slice 4) — the app's first
/// stop time editor. `start` is required (a `.timed` stop has one); `end` is
/// optional via the same toggle idiom as the stay editor. The `start` field is
/// pre-filled by the caller from `Schedule.suggestedTime` over the day's
/// neighbors, so the common case is confirm-not-type. "Remove Time" drops back to
/// a bare "Anytime" placement on the same day.
struct StopTimeSheet: View {
  let model: TripPlanningModel
  @State private var draft: StopTimeDraft
  @Environment(\.dismiss) private var dismiss

  init(model: TripPlanningModel, draft: StopTimeDraft) {
    self.model = model
    _draft = State(initialValue: draft)
  }

  private var stopTitle: String? {
    model.orderedStops(onDay: draft.day).first { $0.id == draft.stopID }?.content.title
  }

  var body: some View {
    NavigationStack {
      Form {
        Section("Start") {
          DatePicker(
            "Time",
            selection: Binding(
              get: { Self.date(from: draft.start) },
              set: { draft.start = Self.hhmm(from: $0) }),
            displayedComponents: .hourAndMinute)
        }
        Section("End") {
          Toggle("Set end time", isOn: Binding(
            get: { draft.end != nil },
            set: { draft.end = $0 ? (draft.end ?? Self.hourAfter(draft.start)) : nil }))
          if draft.end != nil {
            DatePicker(
              "Time",
              selection: Binding(
                get: { Self.date(from: draft.end ?? draft.start) },
                set: { draft.end = Self.hhmm(from: $0) }),
              displayedComponents: .hourAndMinute)
          }
        }
        Section {
          Button("Remove Time", systemImage: Icon.timeOfDay.systemName, role: .destructive) {
            model.clearStopTime(draft)
          }
        } footer: {
          Text("Removing the time keeps the stop on the day as “Anytime.”")
        }
      }
      .navigationTitle(stopTitle ?? "Set Time")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("Save") { model.saveStopTime(draft) }
        }
      }
    }
    .presentationDetents([.medium])
  }

  private static func hhmm(from date: Date) -> String {
    let c = Calendar.current.dateComponents([.hour, .minute], from: date)
    return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
  }

  private static func date(from hhmm: String) -> Date {
    let parts = hhmm.split(separator: ":")
    var c = DateComponents()
    c.hour = parts.first.flatMap { Int($0) } ?? 12
    c.minute = parts.count > 1 ? Int(parts[1]) ?? 0 : 0
    return Calendar.current.date(from: c) ?? .now
  }

  /// One hour past `start` (clamped within the day) — the seed when the user first
  /// toggles an end time on.
  private static func hourAfter(_ hhmm: String) -> String {
    let parts = hhmm.split(separator: ":")
    let hour = parts.first.flatMap { Int($0) } ?? 12
    let minute = parts.count > 1 ? Int(parts[1]) ?? 0 : 0
    let clamped = Swift.min(hour * 60 + minute + 60, 24 * 60 - 1)
    return String(format: "%02d:%02d", clamped / 60, clamped % 60)
  }
}
