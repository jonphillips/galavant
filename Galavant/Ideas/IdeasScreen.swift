import Dependencies
import GalavantSchema
import MapKit
import SQLiteData
import SwiftUI
import SwiftUINavigation

struct IdeasScreen: View {
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.horizontalSizeClass) private var horizontalSizeClass
  @Environment(AppRouter.self) private var router
  @State private var model = IdeasListModel()
  @State private var mode: Mode = .list
  @State private var visibleRegion: MKCoordinateRegion?
  @State private var namingRegion = false
  @State private var regionNameDraft = ""
  @State private var managingRegions = false
  /// The idea whose map pin was last tapped — the list scrolls to and highlights
  /// its row, so the pin and the row read as one selection.
  @State private var focusedIdeaID: Idea.ID?

  enum Mode: String, CaseIterable {
    case list, map
    var systemImage: String { self == .list ? "list.bullet" : "map" }
  }

  var body: some View {
    VStack(spacing: 0) {
      if !isRegularGuidePresented, !model.capsules.isEmpty {
        capsuleBar
      }
      if !isRegularGuidePresented { quickFilterBar }
      content
    }
    .navigationTitle("Ideas")
    // Consume an itinerary "Browse ideas for this day" hand-off (ADR-0013): scope to
    // the trip, pre-toggle the day's region, and show the map. `initial: true` covers
    // the split-view case where this screen is freshly built on selection.
    .onChange(of: router.ideasScope?.id, initial: true) { applyIdeasScope() }
    .toolbar {
      // Regular width shows list + map together (ADR-0013); the list/map toggle is
      // only for compact, where they swap.
      if horizontalSizeClass == .compact {
        ToolbarItem(placement: .principal) {
          Picker("View", selection: $mode) {
            ForEach(Mode.allCases, id: \.self) { mode in
              Image(systemName: mode.systemImage).tag(mode)
            }
          }
          .pickerStyle(.segmented)
        }
      }
      if !isRegularGuidePresented {
        ToolbarItem {
          IdeasFilterMenu(model: model, managingRegions: $managingRegions)
        }
        // Define Region whenever a map is on screen (always on regular, map mode on compact).
        if horizontalSizeClass == .regular || mode == .map {
          ToolbarItem {
            Button {
              namingRegion = true
            } label: {
              Icon.defineRegion.label("Define Region")
            }
            .disabled(visibleRegion == nil)
          }
        }
        ToolbarItem {
          Button(action: model.guideButtonTapped) {
            Label("Guide", systemImage: "book.and.wrench")
          }
        }
        ToolbarItem {
          Button {
            model.addIdeaButtonTapped()
          } label: {
            Icon.add.label("Add Idea")
          }
        }
      }
    }
    .alert("Name this area", isPresented: $namingRegion) {
      TextField("Region name", text: $regionNameDraft)
      Button("Save") {
        if let region = visibleRegion {
          model.saveRegion(named: regionNameDraft, center: region.center, span: region.span)
        }
        regionNameDraft = ""
      }
      Button("Cancel", role: .cancel) { regionNameDraft = "" }
    } message: {
      Text("Save the current map area as a region you can filter by.")
    }
    .task { await model.task() }
    .onAppear {
      Task { await model.reloadAfterExternalWrite() }
    }
    .task {
      // Take the deferred second enrichment hop for freshly captured ideas (M4g).
      await model.enrichPendingIdeas()
    }
    .task {
      // A share-extension capture commits in another process; pick it up live, then
      // enrich the new arrival.
      for await _ in DatabaseChange.notifications {
        await model.reloadAfterExternalWrite()
        await model.enrichPendingIdeas()
      }
    }
    .onChange(of: scenePhase) { _, phase in
      // And whenever we return to the foreground (the common path: app was
      // backgrounded while the share sheet was up).
      if phase == .active {
        Task {
          await model.reloadAfterExternalWrite()
          await model.enrichPendingIdeas()
        }
      }
    }
    .sheet(item: $model.destination.form) { presentation in
      IdeaFormView(
        draft: presentation.draft,
        searchRegions: presentation.searchRegions
      )
    }
    .sheet(isPresented: Binding($model.destination.identity)) {
      IdentityView(model: model)
        .interactiveDismissDisabled()
    }
    .sheet(isPresented: $managingRegions) {
      RegionManagerView(model: model)
    }
  }

  /// The browse body: list + map side-by-side on iPad (regular width, ADR-0013 —
  /// the cavern fix; Jon wants pins always in view), the list/map toggle on iPhone.
  @ViewBuilder private var content: some View {
    if case let .guide(scope) = model.destination, horizontalSizeClass == .regular {
      RegionGuideScreen(scope: scope, onClose: { model.destination = nil })
    } else if horizontalSizeClass == .regular {
      IdeaMapSplitView(
        ideaID: model.dossierID,
        onClose: {
          focusedIdeaID = nil
          model.closeDossier()
        },
        column: { ideasList },
        map: { poolMap }
      )
    } else {
      Group {
        switch mode {
        case .list: ideasList
        case .map: poolMap
        }
      }
      .sheet(isPresented: Binding($model.destination.dossier)) {
        if let ideaID = model.dossierID {
          IdeaDetailView(
            ideaID: ideaID,
            canEdit: true,
            chrome: .panel(onClose: closeDossier)
          )
          .id(ideaID)
          .presentationDetents([.medium, .large])
          .presentationBackgroundInteraction(.enabled(upThrough: .medium))
        }
      }
      .navigationDestination(item: $model.destination.guide) { scope in
        RegionGuideScreen(scope: scope)
      }
    }
  }

  /// Apply a pending itinerary hand-off (ADR-0013): select the trip's capsule,
  /// pre-toggle the day's region, surface the map, then clear the request.
  private func applyIdeasScope() {
    guard let request = router.ideasScope else { return }
    switch request.handoff {
    case let .browse(tripID, regionID):
      applyBrowseScope(tripID: tripID, regionID: regionID)
    case let .guide(tripID, regionID):
      if let region = model.regions.first(where: { $0.id == regionID }) {
        model.destination = .guide(RegionGuideScope(
          region: region, category: .dining, preferredTripID: tripID))
      } else {
        applyBrowseScope(tripID: tripID, regionID: regionID)
      }
    }
    router.ideasScope = nil
  }

  private func applyBrowseScope(tripID: Trip.ID, regionID: MapRegion.ID?) {
    model.selectCapsule(tripID)
    if let regionID { model.selectedSubregionIDs = [regionID] }
    mode = .map
  }

  private var poolMap: some View {
    PoolMapView(
      ideas: model.filteredIdeas,
      framingRegions: model.framingRegions,
      pulledIDs: model.activeTripIdeaIDs,
      placeSelectionPolicy: horizontalSizeClass == .regular
        ? .exploreFirst(.popover)
        : .exploreFirst(.sheet),
      selectedIdeaID: focusedIdeaID,
      onSelect: pinTapped,
      onSelectMapPlace: { place in await model.mapPlaceTapped(place) },
      visibleRegion: $visibleRegion
    )
  }

  /// A pin tap finds the idea in the list (scrolled to and highlighted, beside the
  /// map on iPad) and opens its detail, the same as tapping the row.
  private func pinTapped(_ idea: Idea) {
    focusedIdeaID = idea.id
    model.ideaTapped(idea)
  }

  private var isRegularGuidePresented: Bool {
    guard horizontalSizeClass == .regular else { return false }
    if case .guide = model.destination { return true }
    return false
  }

  private func closeDossier() {
    focusedIdeaID = nil
    model.closeDossier()
  }

  /// The one-tap browse filters and the active trip's optional region narrowing.
  private var quickFilterBar: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      HStack(spacing: 8) {
        if model.activeTripID != nil, model.tripSubregions.count >= 2 {
          ForEach(model.tripSubregions) { region in
            IdeasQuickFilterChip(
              label: region.name,
              systemImage: Icon.map.systemName,
              isSelected: model.selectedSubregionIDs.contains(region.id)
            ) {
              model.toggleSubregion(region.id)
            }
          }
          quickFilterDivider
        }
        ForEach(IdeaKindGroup.allCases, id: \.self) { group in
          IdeasQuickFilterChip(
            label: group.label,
            systemImage: group.systemImage,
            isSelected: model.selectedKindGroups.contains(group)
          ) {
            model.toggleKindGroup(group)
          }
        }
        if model.activeTripID != nil {
          quickFilterDivider
          IdeasQuickFilterChip(
            label: IdeasListModel.ScheduleFilter.scheduled.label,
            systemImage: "calendar",
            isSelected: model.scheduleFilter == .scheduled
          ) {
            model.toggleScheduleFilter(.scheduled)
          }
          IdeasQuickFilterChip(
            label: IdeasListModel.ScheduleFilter.notScheduled.label,
            systemImage: "calendar.badge.clock",
            isSelected: model.scheduleFilter == .notScheduled
          ) {
            model.toggleScheduleFilter(.notScheduled)
          }
        }
      }
      .padding(.horizontal)
      .padding(.vertical, 8)
    }
  }

  private var quickFilterDivider: some View {
    Divider()
      .frame(height: 20)
      .padding(.horizontal, 2)
  }

  /// The eternal pool shows each idea's derived trip badge; an active-trip
  /// capsule turns the row into a pull/shortlist surface for that trip.
  private func tripAccessory(_ trip: IdeaRowLookups.Trip, for idea: Idea) -> IdeaRow.TripAccessory {
    switch trip {
    case let .badge(badge):
      return .badge(badge)
    case let .stage(stage):
      return .pull(
        stage: stage,
        onConsider: { model.considerOnActiveTrip(idea) },
        onSchedule: { model.scheduleOnActiveTrip(idea) },
        onUnschedule: { model.unscheduleOnActiveTrip(idea) },
        onClear: { model.clearFromActiveTrip(idea) }
      )
    }
  }

  /// The active-trip launchpad: "All" (the eternal pool) plus a pill per in-play
  /// trip. Tapping a trip scopes the pool to its lens and turns rows into a
  /// pull/rate surface for it.
  private var capsuleBar: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      HStack(spacing: 8) {
        capsule(label: "All", tint: nil, selected: model.activeTripID == nil) {
          model.selectCapsule(nil)
        }
        ForEach(model.capsules) { trip in
          capsule(
            label: trip.name.isEmpty ? "Untitled Trip" : trip.name,
            tint: trip.certaintyStage.tint,
            selected: model.activeTripID == trip.id
          ) {
            model.selectCapsule(trip.id)
          }
        }
      }
      .padding(.horizontal)
      .padding(.vertical, 8)
    }
  }

  private func capsule(
    label: String,
    tint: Color?,
    selected: Bool,
    action: @escaping () -> Void
  ) -> some View {
    Button(action: action) {
      HStack(spacing: 6) {
        if let tint {
          Circle().fill(tint).frame(width: 8, height: 8)
        }
        Text(label).lineLimit(1)
      }
      .font(.subheadline)
      .padding(.horizontal, 12)
      .padding(.vertical, 6)
      .background(
        Capsule().fill(selected ? AnyShapeStyle(.tint) : AnyShapeStyle(.thinMaterial))
      )
      .foregroundStyle(selected ? Color.white : Color.primary)
    }
    .buttonStyle(.plain)
  }

  private var filterSummaryBar: some View {
    HStack(spacing: 6) {
      Icon.filterActive.image
        .foregroundStyle(.tint)
      Text("Showing \(model.filteredIdeas.count) of \(model.ideas.count) · \(model.filterSummary)")
        .font(.footnote)
        .foregroundStyle(.secondary)
        .lineLimit(1)
      Spacer()
      Button("Clear") { model.clearFilters() }
        .font(.footnote)
    }
    .padding(.horizontal)
    .padding(.vertical, 6)
    .background(.bar)
  }

  private var ideasList: some View {
    ScrollViewReader { proxy in
      ideaRows
        .onChange(of: focusedIdeaID) { _, id in scroll(proxy, to: id) }
        // iPhone swaps list and map, so the list may appear after the pin tap.
        .onAppear { scroll(proxy, to: focusedIdeaID) }
    }
  }

  private func scroll(_ proxy: ScrollViewProxy, to id: Idea.ID?) {
    guard let id else { return }
    withAnimation { proxy.scrollTo(id, anchor: .center) }
  }

  private var ideaRows: some View {
    let tagIndex = model.tagIndex
    let lookups = model.rowLookups
    return List {
      ForEach(model.filteredIdeas(using: tagIndex)) { idea in
        // No `if let` here: a row that might be missing makes List build every row to count them.
        let row = lookups.rows[idea.id] ?? IdeaRowLookups.Row()
        IdeaRow(
          idea: idea,
          headerThumbnail: row.headerThumbnail,
          evaluation: row.evaluation,
          tagNames: tagIndex.names(for: idea.id),
          interests: row.interests,
          isMatch: row.isMatch,
          myInterest: row.myInterest,
          tripAccessory: tripAccessory(row.trip, for: idea),
          onTap: {
            focusedIdeaID = idea.id
            model.ideaTapped(idea)
          },
          onSetInterest: { model.setMyInterest($0, for: idea) }
        )
        .id(idea.id)
        .listRowBackground(
          focusedIdeaID == idea.id ? Color.accentColor.opacity(0.15) : nil)
      }
      .onDelete { model.deleteIdeas(model.filteredIdeas(using: tagIndex), at: $0) }
    }
    .safeAreaInset(edge: .top, spacing: 0) {
      if model.isFiltering {
        filterSummaryBar
      }
    }
    .overlay {
      if model.ideas.isEmpty {
        ContentUnavailableView(
          "No ideas yet",
          systemImage: Icon.ideas.systemName,
          description: Text("Tap + to capture your first travel idea.")
        )
      }
    }
  }
}

private struct IdeasQuickFilterChip: View {
  let label: String
  let systemImage: String
  let isSelected: Bool
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      HStack(spacing: 5) {
        Image(systemName: systemImage)
          .imageScale(.small)
          .accessibilityHidden(true)
        Text(label).lineLimit(1)
      }
      .font(.subheadline)
      .padding(.horizontal, 11)
      .padding(.vertical, 6)
      .background(
        Capsule().fill(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.thinMaterial))
      )
      .foregroundStyle(isSelected ? Color.white : Color.primary)
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }
}

#Preview {
  let _ = prepareDependencies {
    try! $0.bootstrapDatabase()
  }
  NavigationStack {
    IdeasScreen()
  }
  .environment(AppRouter())
}
