import Dependencies
import Foundation
import ImagingKit
import GalavantPlaces
import GalavantSchema
import SQLiteData

/// Owns an idea being created/edited: the draft, its tags, and all persistence
/// (party resolution, upsert, tag reconciliation). The view stays presentation.
@MainActor
@Observable
final class IdeaFormModel {
  @ObservationIgnored @Dependency(\.defaultDatabase) var database
  @ObservationIgnored @Dependency(\.date) var now
  @ObservationIgnored @Dependency(\.uuid) var uuid
  @ObservationIgnored @FetchAll(Tag.order(by: \.name)) var allTags

  var draft: Idea.Draft
  private var opened: Idea.Draft
  private var openedTagNames: [String] = []
  private var openedTagIDs: [String: Set<Tag.ID>] = [:]
  var tagNames: [String] = []
  /// The hand-editable structured weekday hours (ADR-0029 §5), decoded from the draft.
  /// The editor mutates this; `structuredHoursEdited()` writes it back to the draft
  /// and stamps `.manual` so the edit wins over re-enrichment.
  var weeklyHours: WeeklyHours = .unknown
  var newTag = ""
  /// True while the field-supplement ladder is running (ADR-0016 §2).
  var supplementingHours = false
  /// Set to present the human-in-the-loop browser (rung 3) when the cheaper rungs
  /// can't find hours — the page the user drives to grab them from.
  var hoursBrowserURL: URL?
  /// The optional presentation state for replacing hand-edited hours from the site.
  var pendingHoursRefresh: HoursRefreshConfirmation?
  /// A short result line shown after a refresh-hours attempt so the action isn't
  /// silent — a hit, an already-current no-op, or nothing found.
  var hoursStatus: String?
  /// True while the guide-rating fallback is running (ADR-0023).
  var findingGuideRating = false
  /// Set to present the in-app browser pointed at a guide-detail page whose plain
  /// fetch came back empty (the JS-heavy case) — the user renders it, then "Use This
  /// Page" reads the rating off the DOM (ADR-0023, the ADR-0021 HITL fallback).
  var guideBrowserURL: URL?
  /// A short result line for the guide-rating affordance, so it's never silent.
  var guideRatingStatus: String?
  /// The idea's stored images, header first (M4g/M4h). The user can re-pick the
  /// cover from here; the header the enrichment chose (Vision-recommended) is the
  /// default. Empty for a new idea or one without images.
  var images: [ImageAsset] = []
  /// True while the user-requested image refresh is running.
  var refetchingImages = false
  /// True while a user-supplied image is being processed and stored.
  var addingImage = false
  /// A short result line shown after an image refresh attempt.
  var imagesStatus: String?
  /// True while the on-open enrichment pass is fetching photos/facts, so the
  /// form can show a "finding photos…" hint before Save (dogfood).
  var enrichingOnOpen = false
  /// We persisted this idea on open purely so enrichment could fetch images the
  /// user can see and pick *before* saving (dogfood). If the user then abandons
  /// the sheet (Cancel / swipe-away) without a real Save, `discardIfAbandoned`
  /// deletes it so no orphan idea is left behind.
  var autoCreated = false
  /// Set true once the user commits with Save, so an auto-created idea survives
  /// dismissal instead of being discarded.
  var keepOnDismiss = false
  /// The hand-set Michelin rating (dogfood #3): 0 = none, 1–3 = stars (restaurants)
  /// or keys (stays), the glyph chosen by the idea's kind. Bound to the form's
  /// rating picker; persisted as a `.manual` `IdeaEvaluation` on save. Loaded from
  /// any existing manual rating so the picker reflects what's set.
  var manualRating: MichelinDistinction = .none

  enum HoursRefreshConfirmation: String, Equatable, Identifiable {
    case replaceManual
    var id: Self { self }
  }

  init(draft: Idea.Draft) {
    self.draft = draft
    self.opened = draft
    self.weeklyHours = draft.weeklyHours ?? .unknown
  }

  var isNew: Bool { draft.id == nil }
  var hasLocation: Bool { draft.latitude != nil && draft.longitude != nil }

  /// The idea's link as an openable URL, when it has a real scheme — drives the
  /// "open" button beside the Link field (dogfood). Nil for an empty or malformed
  /// entry so the button hides rather than opening nothing.
  var linkURL: URL? {
    let trimmed = draft.url.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty, let url = URL(string: trimmed), url.scheme != nil else { return nil }
    return url
  }
  var canSave: Bool { !draft.name.trimmingCharacters(in: .whitespaces).isEmpty }
  var trimmedNewTag: String { newTag.trimmingCharacters(in: .whitespacesAndNewlines) }

  /// Existing tags not yet on this idea, case-insensitively sorted.
  var unusedSuggestions: [String] {
    allTags.map(\.name)
      .filter { name in !tagNames.contains { $0.caseInsensitiveCompare(name) == .orderedSame } }
      .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
  }

  var matchingSuggestions: [String] {
    unusedSuggestions.filter { $0.localizedCaseInsensitiveContains(trimmedNewTag) }
  }

  var typedMatchesExisting: Bool {
    (allTags.map(\.name) + tagNames).contains {
      $0.caseInsensitiveCompare(trimmedNewTag) == .orderedSame
    }
  }

  func task() async {
    await loadTags()
    await reloadImages()
    await loadManualRating()
    await enrichOnOpenIfNeeded()
  }

  /// True when opening the sheet should kick off enrichment right away (dogfood):
  /// a brand-new idea that already has a website to fetch photos/facts from.
  var canEnrichOnOpen: Bool { isNew && !draft.url.isEmpty }

  /// Fire the enrichment hop as soon as the create sheet is viewed, so photos are
  /// fetched and pickable *before* Save (dogfood). Enrichment writes by idea id,
  /// so persist the draft first (auto-create), then fetch, then merge the fetched
  /// facts back into the draft so a later Save doesn't overwrite them. An
  /// abandoned auto-create is cleaned up by `discardIfAbandoned`.
  func enrichOnOpenIfNeeded() async {
    guard canEnrichOnOpen else { return }
    enrichingOnOpen = true
    defer { enrichingOnOpen = false }
    guard let id = saveButtonTapped() else { return }
    autoCreated = true
    draft.id = id
    opened = draft
    let savedTagNames = tagNames
    await loadTags(preservingEditsSince: savedTagNames)
    await reloadImages()
    await enrichSavedIdea(id)
    await mergeEnrichedFacts()
    await reloadImages()
    await loadManualRating()
  }

  /// Pull the facts enrichment just wrote onto the DB row back into the in-memory
  /// draft. User-facing text is filled only when still empty, so anything typed
  /// while the fetch was in flight wins; the derived facts (enrichment stamp,
  /// hours, map identity, place details) are taken outright so a subsequent Save
  /// never writes stale/empty values back over the enrichment.
  private func mergeEnrichedFacts() async {
    guard let id = draft.id else { return }
    await withErrorReporting {
      guard let idea = try await database.read({ db in try Idea.find(id).fetchOne(db) })
      else { return }
      let current = Idea.Draft(idea)
      draft = .merging(opened: opened, draft: draft, current: current)
      opened = current
      weeklyHours = draft.weeklyHours ?? .unknown
    }
  }

  /// Delete an idea that was auto-created on open only to preview photos, when the
  /// user leaves without a real Save (dogfood) — including any images enrichment
  /// fetched — so an abandoned create leaves nothing behind. A no-op for a real
  /// edit or a saved idea.
  func discardIfAbandoned() async {
    guard autoCreated, !keepOnDismiss, let id = draft.id else { return }
    await withErrorReporting {
      try await database.write { db in
        try ImageAsset.where { $0.ideaID.eq(id) }.delete().execute(db)
        try Idea.where { $0.id.eq(id) }.delete().execute(db)
      }
    }
  }

  // MARK: - Manual rating (dogfood #3)

  /// The kind-aware source name + rating unit — Michelin uses Keys for hotels,
  /// Stars for restaurants. A saved rating is stamped `.manual` so it never reads
  /// as fetched, but is otherwise a first-class `IdeaEvaluation` (ADR-0015).
  var ratingIsForStay: Bool { draft.kind == .stay }
  var ratingChoices: [MichelinDistinction] { MichelinDistinction.choices(isStay: ratingIsForStay) }

  func ratingKindChanged(to kind: IdeaKind?) {
    switch manualRating {
    case let .stars(count), let .keys(count):
      manualRating = kind == .stay ? .keys(count) : .stars(count)
    case .bibGourmand where kind == .stay:
      manualRating = .none
    default:
      break
    }
  }

  /// Whether the manual-rating affordance applies — a saved idea (it writes by id
  /// against the owning party), matching the other post-save supplements.
  var canRateManually: Bool { !isNew }

  private func loadManualRating() async {
    guard let id = draft.id else { return }
    await withErrorReporting {
      let existing = try await database.read { db in
        try IdeaEvaluation.where { $0.ideaID.eq(id) }.fetchAll(db)
      }
      // Reflect an existing hand-set rating; ignore fetched/official ones here.
      manualRating = existing.lazy.compactMap(MichelinDistinction.init(evaluation:)).first ?? .none
    }
  }

  /// Persist the hand-set rating for a just-saved idea: replace any prior manual
  /// rating (one per idea), and record the new one — or leave none when set to 0.
  /// Called from the save button once the idea has an id + owning party.
  func applyManualRating(ideaID: Idea.ID) async {
    let rating = manualRating
    await withErrorReporting {
      try await database.write { db in
        guard let idea = try Idea.find(ideaID).fetchOne(db), let partyID = idea.travelPartyID
        else { return }
        let priorManual = try IdeaEvaluation.where { $0.ideaID.eq(ideaID) }
          .fetchAll(db)
          .filter { evaluation in
            evaluation.confidence == .manual
              && ["Michelin", MichelinDistinction.sourceName].contains {
                $0.caseInsensitiveCompare(evaluation.sourceName) == .orderedSame
              }
              && [.stars, .badge, .recommendation].contains(evaluation.kind)
          }
        for evaluation in priorManual {
          try IdeaEvaluation.remove(evaluationID: evaluation.id, in: db)
        }
        guard let fields = rating.evaluationFields else { return }  // None clears the rating
        try IdeaEvaluation.create(
          travelPartyID: partyID,
          ideaID: ideaID,
          sourceName: MichelinDistinction.sourceName,
          kind: fields.kind,
          nativeValueText: fields.text,
          nativeDisplay: fields.display,
          nativeValueNumber: fields.number,
          nativeValueMax: fields.maximum,
          confidence: .manual,
          staleness: .current,
          in: db
        )
      }
    }
  }

  /// The chosen cover image's display bytes, when the idea has one — for a header
  /// preview at the top of the form.
  var coverImage: Data? { images.first(where: \.isHeader)?.display ?? images.first?.display }

  private func reloadImages() async {
    guard let id = draft.id else { return }
    await withErrorReporting {
      images = try await database.read { db in try ImageAsset.images(forIdea: id, in: db) }
    }
  }

  /// Re-pick the cover image (overrides the enrichment's Vision choice). Reloads so
  /// the header floats to the front and the preview updates.
  func setHeader(_ image: ImageAsset) async {
    guard let id = draft.id else { return }
    await withErrorReporting {
      try await database.write { db in
        try ImageAsset.setHeader(image.id, ideaID: id, in: db)
      }
    }
    await reloadImages()
  }

  /// Store a user-supplied image from Photos or the clipboard, then reload the
  /// gallery. The same display and thumbnail processing used by enrichment keeps
  /// manually added images within the canonical storage budgets.
  func addImage(_ data: Data) async {
    guard !isNew, !addingImage, let ideaID = draft.id else { return }
    addingImage = true
    imagesStatus = nil
    defer { addingImage = false }

    guard let processed = ImageProcessing.process(data) else {
      imagesStatus = "That image couldn't be read. Try another."
      return
    }

    do {
      let imageID = uuid()
      try await database.write { [ideaID, imageID] db in
        try ImageAsset.store(
          ideaID: ideaID,
          display: processed.display,
          thumbnail: processed.thumbnail,
          sourceURL: nil,
          id: imageID,
          in: db)
        return ()
      }
      await reloadImages()
      imagesStatus = nil
    } catch {
      imagesStatus = "Couldn't save that image. Try again."
    }
  }

  func addTagName(_ name: String) {
    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
    defer { newTag = "" }
    guard
      !trimmed.isEmpty,
      !tagNames.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame })
    else { return }
    tagNames.append(trimmed)
  }

  func removeTagName(_ name: String) {
    tagNames.removeAll { Tag.selectionKey($0) == Tag.selectionKey(name) }
  }

  /// Search-first fill: location drives the form, but never clobbers what the
  /// user already typed. Name/kind/link fill only when still empty (confirm-and-
  /// tweak); address/phone/region are facts about the place, so they refresh.
  func setLocation(_ place: Place) {
    if draft.name.trimmingCharacters(in: .whitespaces).isEmpty {
      draft.name = place.name
    }
    if draft.kind == nil { draft.kind = place.kind }
    if draft.url.isEmpty, let url = place.url { draft.url = url }
    draft.latitude = place.latitude
    draft.longitude = place.longitude
    draft.regionName = place.regionName
    draft.address = place.address
    draft.phone = place.phone
  }

  func clearLocation() {
    draft.latitude = nil
    draft.longitude = nil
    draft.address = nil
    draft.phone = nil
  }

  /// Whether the supplement affordance applies — only a saved idea (it writes by
  /// id) that has somewhere to look (a link or a location).
  var canSupplementHours: Bool {
    !isNew && (!draft.url.isEmpty || hasLocation)
  }

  /// Climb the cheapest-source ladder to fill opening hours (ADR-0016 §2). On a hit
  /// the form refreshes from the DB; when no cheap rung can, offer the in-app
  /// browser (rung 3) pointed at the idea's own link.
  func supplementHours() async {
    guard let id = draft.id else { return }
    if draft.openingHours != nil, draft.hoursProvenance == .manual {
      pendingHoursRefresh = .replaceManual
      return
    }
    await runHoursSupplement(ideaID: id, force: draft.openingHours != nil)
  }

  /// The user accepted replacing the hand-edited text and grid with the place's
  /// current hours.
  func confirmHoursRefresh() async {
    guard let id = draft.id else { return }
    pendingHoursRefresh = nil
    await runHoursSupplement(ideaID: id, force: true)
  }

  private func runHoursSupplement(ideaID: Idea.ID, force: Bool) async {
    supplementingHours = true
    hoursStatus = nil
    defer { supplementingHours = false }
    let outcome = await FieldSupplement().supplementHours(ideaID: ideaID, force: force)
    switch outcome {
    case .filled:
      await reloadHours()
      hoursStatus = "Hours updated."
    case .alreadyPresent:
      hoursStatus = "Already up to date."
    case .notFound:
      if !draft.url.isEmpty, let url = URL(string: draft.url) {
        hoursStatus = "No hours found — opening the page to check."
        hoursBrowserURL = url
      } else {
        hoursStatus = "No hours found, and no link to check."
      }
    }
  }

  /// Apply hours grabbed from the in-app browser's loaded page (rung 3), stamped
  /// `.unverified`, then refresh the form. Returns whether the page yielded any.
  @discardableResult
  func applyBrowsedHours(html: String, sourceURL: URL?) async -> Bool {
    guard let id = draft.id else { return false }
    let filled = await FieldSupplement().applyBrowsedHours(html: html, sourceURL: sourceURL, ideaID: id)
    if filled { await reloadHours() }
    return filled
  }

  /// Whether the guide-rating affordance applies — a saved idea (it writes by id) with
  /// a link to start the guide-link search from.
  var canFindGuideRating: Bool {
    !isNew && !draft.url.isEmpty
  }

  /// Whether the image gallery can be refreshed from the idea's own page.
  var canRefetchImages: Bool {
    !isNew && !draft.url.isEmpty
  }

  /// Explicitly re-run the image rung without re-enriching or overwriting any
  /// hand-edited idea facts or manually chosen cover image.
  func refetchImages() async {
    guard let id = draft.id, !draft.url.isEmpty else { return }
    refetchingImages = true
    imagesStatus = nil
    defer { refetchingImages = false }
    switch await PlaceEnricher().refetchImages(ideaID: id) {
    case .refreshed(let storedCount):
      await reloadImages()
      imagesStatus = storedCount == 1
        ? "1 image refreshed."
        : "\(storedCount) images refreshed."
    case .pageUnavailable:
      imagesStatus = "Couldn't load the linked page."
    case .noCandidates:
      imagesStatus = "No images found on the linked page."
    case .noneUsable:
      imagesStatus = "The linked page's images couldn't be used."
    case .storageFailed:
      imagesStatus = "Couldn't save the refreshed images."
    }
  }

  /// Re-run the automated guide-link rung on demand (ADR-0021/0023). On a hit the rating
  /// is recorded as a sibling `IdeaEvaluation`; when the guide page won't render to a
  /// plain fetch, open the in-app browser pointed straight at it.
  func supplementGuideRating() async {
    guard let id = draft.id else { return }
    findingGuideRating = true
    guideRatingStatus = nil
    defer { findingGuideRating = false }
    switch await GuideRatingSupplement().supplement(ideaID: id) {
    case .recorded(let count):
      guideRatingStatus =
        count > 0 ? Self.ratingCountMessage(count) : "No new ratings — already up to date."
    case .needsBrowser(let url):
      guideRatingStatus = "Couldn't read the guide page — opening it to check."
      guideBrowserURL = url
    case .noGuideLink:
      guideRatingStatus = "No guide link found on this page."
    case .notReady:
      guideRatingStatus = "Nothing to check — add a link first."
    }
  }

  /// Apply a rating read from the DOM the user rendered in the in-app browser (rung 3,
  /// stamped `.official` — a deterministic recognizer on the guide's own page; ADR-0023).
  /// Returns whether the page yielded any rating, mapping the browser's outcome.
  @discardableResult
  func applyBrowsedGuide(html: String, sourceURL: URL?) async -> Bool {
    guard let id = draft.id else { return false }
    let recorded = await GuideRatingSupplement()
      .applyBrowsedGuide(html: html, sourceURL: sourceURL, ideaID: id)
    guard let recorded else { return false }
    guideRatingStatus =
      recorded > 0 ? Self.ratingCountMessage(recorded) : "Found a rating you already had."
    return true
  }

  private static func ratingCountMessage(_ count: Int) -> String {
    "Recorded \(count) rating\(count == 1 ? "" : "s")."
  }

  /// Pull the persisted hours fields back into the draft after a supplement write.
  private func reloadHours() async {
    guard let id = draft.id else { return }
    await withErrorReporting {
      if let idea = try await database.read({ db in try Idea.find(id).fetchOne(db) }) {
        draft.openingHours = idea.openingHours
        draft.hoursProvenance = idea.hoursProvenance
        draft.hoursVerifiedAt = idea.hoursVerifiedAt
        draft.structuredHours = idea.structuredHours
        opened.openingHours = idea.openingHours
        opened.hoursProvenance = idea.hoursProvenance
        opened.hoursVerifiedAt = idea.hoursVerifiedAt
        opened.structuredHours = idea.structuredHours
        weeklyHours = idea.weeklyHours ?? .unknown
      }
    }
  }

  /// Commit a hand edit of the structured weekday hours (ADR-0029 §5): encode into the
  /// draft and stamp `hoursProvenance = .manual` + a fresh verified-at, so the edit wins
  /// over re-enrichment. Called by the editor on every change; `Idea.save` persists it.
  func structuredHoursEdited() {
    draft.weeklyHours = weeklyHours.hasAnyAssertion ? weeklyHours : nil
    draft.hoursProvenance = .manual
    draft.hoursVerifiedAt = now.now
  }

  @discardableResult
  func saveButtonTapped() -> Idea.ID? {
    let tagNames = tagNames
    let draft = draft
    return withErrorReporting {
      try database.write { db in
        try Idea.save(draft, tagNames: tagNames, opened: opened.id == nil ? nil : opened,
          openedTagNames: openedTagNames, openedTagIDs: openedTagIDs, in: db)
      }
    }
  }

  /// Take the deferred second enrichment hop for a just-saved idea (dogfood #2) —
  /// images, page facts, a guide rating, hours from its own website — right away,
  /// rather than making the user reopen the idea and tap Refresh. Fired from the
  /// save button so *every* add/edit path gets it, not only the call sites that
  /// wired an `onSave`. Idempotent and gated inside `enrichIfNeeded`: a no-op when
  /// the idea is already enriched or carries no website URL (a bare Maps pin has
  /// nothing to fetch — Refresh Images stays the fallback there).
  func enrichSavedIdea(_ ideaID: Idea.ID) async {
    await PlaceEnricher().enrichIfNeeded(ideaID: ideaID)
  }

}

extension IdeaFormModel {
  private func loadTags(preservingEditsSince savedNames: [String]? = nil) async {
    guard let id = draft.id else { return }
    await withErrorReporting {
      let tags = try await database.read { db in
        try IdeaTag.where { $0.ideaID.eq(id) }
          .fetchAll(db)
          .compactMap { try Tag.find($0.tagID).fetchOne(db) }
      }
      let groups = Dictionary(grouping: tags) { Tag.selectionKey($0.name) }
      let selections = groups.values.compactMap { group -> (String, Set<Tag.ID>)? in
        guard let name = group.map(\.name).sorted().first else { return nil }
        return (name, Set(group.map(\.id)))
      }
      let loadedNames = selections.map(\.0).sorted {
        $0.localizedCaseInsensitiveCompare($1) == .orderedAscending
      }
      if let savedNames {
        tagNames = Array(mergeSelection(opened: Set(savedNames), draft: Set(tagNames), current: Set(loadedNames)))
          .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
      } else {
        tagNames = loadedNames
      }
      openedTagIDs = Dictionary(uniqueKeysWithValues: selections)
      openedTagNames = loadedNames
    }
  }
}
