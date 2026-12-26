import CoreLocation
import Foundation
import GalavantSchema

/// The editable state of the custom-stop sheet — author a new freeform stop or
/// edit an existing one. `stopID == nil` means creating; a set id means editing
/// that stop in place (ADR-0010 Slice 3). `day` (nil = To Be Scheduled) is the
/// landing day chosen at create time; on edit, placement is the `StopMenu`'s job
/// and the picker is hidden. Identifiable so it drives a `.sheet(item:)` like
/// `Trip.Draft` does.
struct FreeformStopDraft: Identifiable {
  let id = UUID()
  /// The stop as the editor opened it, or nil when creating one.
  var opened: TripIdea?
  var alternativeToStopID: TripIdea.ID?
  var title = ""
  var note = ""
  var coordinate: CLLocationCoordinate2D?
  var day: Int?
  var booking = BookingFieldsDraft()

  var stopID: TripIdea.ID? { opened?.id }
}

/// Presents Shape Trip, optionally opened on a specific day from its itinerary header.
struct TripSketchPresentation: Identifiable {
  let id = UUID()
  var focusDay: Int?
}

struct AlternativeSourceTarget: Identifiable {
  let id = UUID()
  let targetStopID: TripIdea.ID
}

struct AlternativeSlotTarget: Identifiable {
  let id = UUID()
  let sourceStopID: TripIdea.ID
}

/// Which itinerary section a per-section "+" is adding into — a day, or the To
/// Be Scheduled bucket (`day == nil`). Identifiable so each tap drives a fresh
/// `.sheet(item:)` (ADR-0010 Slice 3).
struct PlaceIdeaTarget: Identifiable {
  let id = UUID()
  let day: Int?
}

/// A place selected directly from the Apple Maps canvas, awaiting the normal
/// confirm-and-tweak idea form. The UUID gives every tap its own sheet identity.
struct MapPlaceIdea: Identifiable {
  let id = UUID()
  let draft: Idea.Draft
}

/// An existing pool idea opened from an itinerary row. The draft is wrapped so
/// presentation has stable identity even before a new idea has been persisted.
struct TripIdeaEditPresentation: Identifiable {
  let id: UUID
  let draft: Idea.Draft

  init(_ idea: Idea) {
    id = idea.id
    draft = Idea.Draft(idea)
  }
}

/// The editable state of the stop clock-time editor (ADR-0033 Slice 4) — give a
/// placed stop an exact `.timed` start (and optional end) on its `day`. `start`
/// is pre-filled from `Schedule.suggestedTime` over the stop's ordered-day
/// neighbors (or its own start when already timed); `end` mirrors the stay
/// editor's optional-time toggle. Identifiable (keyed on the stop) so it drives a
/// `.sheet(item:)`.
struct StopTimeDraft: Identifiable {
  var stopID: TripIdea.ID
  var day: Int
  var start: String
  var end: String?
  var id: TripIdea.ID { stopID }
}

/// The editable state of the lodging sheet — author a new stay or edit one in
/// place (ADR-0011). `stayID == nil` means creating. `ideaID` set means the stay
/// is backed by a pool hotel (chosen in the sheet's Hotel picker, or seeded by
/// "Stay here") and `title` is unused (the name comes from the pool hotel);
/// `ideaID == nil` is a freeform stay whose `title` carries its name. `note` is
/// the trip party's own note about the stay and applies either way. `checkInDay`/
/// `checkOutDay` are the span; optional `"HH:mm"` times default to evening /
/// morning ordering. Identifiable so each presentation drives a fresh
/// `.sheet(item:)`.
struct StayDraft: Identifiable {
  let id = UUID()
  /// The stay as the editor opened it, or nil when creating one.
  var opened: TripStay?
  var ideaID: Idea.ID?
  var title = ""
  var note = ""
  var checkInDay = 1
  var checkOutDay = 2
  var checkInTime: String?
  var checkOutTime: String?
  var plannedCheckInTime: String?
  var plannedCheckOutTime: String?
  var booking = BookingFieldsDraft(subject: .stay, inferredStatus: .toBook)

  /// Backed by a pool hotel (vs. a freeform stay) — the sheet hides the title
  /// field and shows the hotel name instead.
  var isIdeaBacked: Bool { ideaID != nil }
  var stayID: TripStay.ID? { opened?.id }
}

/// Entry-scoped reservation fields shared by the idea-backed stop editor and the
/// freeform stop editor. A pin is optional; blank booking metadata is stored as nil.
struct BookingFieldsDraft {
  enum Subject {
    case stop(canEditPin: Bool)
    case stay
  }

  var subject: Subject
  var explicitStatus: BookingStatus?
  var inferredStatus: BookingStatus?
  var statusWasChanged = false
  var isPinned = false
  var date = Date.now
  var tracksOpening = false
  var hasOpeningDate = false
  var openingDate = Date.now
  var openingTimeZone = TimeZone.current
  var bookingWindow: BookingWindow?
  var suggestedOpening: Date?
  var suggestionRule: BookingWindowRule?
  var visitNote: String?
  var resolvedRule: ResolvedBookingRule?
  var visitDateCaption: String?
  var mealDate: LocalDate?
  var suggestionWasUsed = false
  /// The opening the editor was loaded with. Save writes the field only when it changed,
  /// so an untouched row never overwrites a peer's newer value (per-field sync).
  private(set) var loadedOpeningDate: Date?
  private let loadedConfirmationNumber: String
  private let loadedBookingURL: String
  private let loadedPartySize: String
  private let loadedPin: Date?
  var confirmationNumber = ""
  var bookingURL = ""
  var partySize = ""

  init(
    subject: Subject = .stop(canEditPin: true),
    explicitStatus: BookingStatus? = nil,
    inferredStatus: BookingStatus? = .notNeeded,
    isPinned: Bool = false,
    date: Date = .now,
    now: Date = .now,
    tracksOpening: Bool = false,
    openingDate: Date? = nil,
    openingTimeZone: TimeZone = .current,
    bookingWindow: BookingWindow? = nil,
    suggestion: BookingSuggestion? = nil,
    visitNote: String? = nil,
    resolvedRule: ResolvedBookingRule? = nil,
    visitDateCaption: String? = nil,
    mealDate: LocalDate? = nil,
    confirmationNumber: String = "",
    bookingURL: String = "",
    partySize: String = ""
  ) {
    self.loadedConfirmationNumber = confirmationNumber
    self.loadedBookingURL = bookingURL
    self.loadedPartySize = partySize
    self.loadedPin = isPinned ? date : nil
    self.subject = subject
    self.explicitStatus = explicitStatus
    self.inferredStatus = inferredStatus
    self.isPinned = isPinned
    self.date = date
    self.tracksOpening = tracksOpening
    self.hasOpeningDate = openingDate != nil
    self.loadedOpeningDate = openingDate
    self.openingDate = openingDate
      ?? Self.defaultOpeningDate(after: now, in: openingTimeZone)
    self.openingTimeZone = openingTimeZone
    self.bookingWindow = bookingWindow
    self.suggestedOpening = suggestion?.opensAt
    self.suggestionRule = suggestion?.rule
    self.visitNote = visitNote
    self.resolvedRule = resolvedRule
    self.visitDateCaption = visitDateCaption
    self.mealDate = mealDate
    self.confirmationNumber = confirmationNumber
    self.bookingURL = bookingURL
    self.partySize = partySize
  }

  var resolvedBooking: ResolvedBooking {
    BookingStatus.resolve(
      explicit: explicitStatus,
      pinnedDate: includesPin && isPinned ? date : nil,
      confirmationNumber: confirmationNumber,
      inferred: inferredStatus)
  }

  mutating func selectStatus(_ status: BookingStatus?) {
    guard resolvedBooking.source != .evidence else { return }
    explicitStatus = status
    statusWasChanged = true
    if status != .booked {
      confirmationNumber = ""
      partySize = ""
    }
  }

  var statusToWrite: BookingStatus? {
    statusWasChanged ? explicitStatus : nil
  }

  var includesPin: Bool {
    if case .stop = subject { return true }
    return false
  }

  var canEditPin: Bool {
    guard case let .stop(canEditPin) = subject else { return false }
    return canEditPin
  }

  var reservationPin: ReservationPin? {
    guard includesPin, isPinned else { return nil }
    return ReservationPin(date: date)
  }

  var bookingOpeningDate: Date? {
    guard tracksOpening, hasOpeningDate else { return nil }
    return openingDate
  }

  mutating func useSuggestedOpening() {
    guard let suggestedOpening else { return }
    hasOpeningDate = true
    suggestionWasUsed = true
    openingDate = suggestedOpening
  }

  /// Never true when the editor doesn't show an opening: a stored one isn't an edit.
  var openingWasChanged: Bool {
    tracksOpening && (suggestionWasUsed || bookingOpeningDate != loadedOpeningDate)
  }

  /// The picker's starting value when no opening is stored: tomorrow at 10:00 in the
  /// opening's zone. A future moment, so turning the row on and saving without picking
  /// keeps the stop in Opens later. Only Already open records a past moment (ADR-0056 D1).
  static func defaultOpeningDate(after now: Date, in timeZone: TimeZone) -> Date {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))
      ?? now
    return calendar.date(bySettingHour: 10, minute: 0, second: 0, of: tomorrow) ?? tomorrow
  }

  mutating func alreadyOpenButtonTapped(now: Date = .now) {
    hasOpeningDate = true
    openingDate = now
  }

  var bookingDetails: BookingDetails {
    let confirmation = confirmationNumber.trimmingCharacters(in: .whitespacesAndNewlines)
    let url = bookingURL.trimmingCharacters(in: .whitespacesAndNewlines)
    return BookingDetails(
      confirmationNumber: confirmation.isEmpty ? nil : confirmation,
      bookingURL: url.isEmpty ? nil : url,
      partySize: includesPin
        ? Int(partySize.trimmingCharacters(in: .whitespacesAndNewlines))
        : nil)
  }

  func applyEdits(to stop: inout TripIdea) {
    let details = bookingDetails
    if confirmationNumber.trimmingCharacters(in: .whitespacesAndNewlines)
      != loadedConfirmationNumber.trimmingCharacters(in: .whitespacesAndNewlines) {
      stop.confirmationNumber = details.confirmationNumber
    }
    if bookingURL.trimmingCharacters(in: .whitespacesAndNewlines)
      != loadedBookingURL.trimmingCharacters(in: .whitespacesAndNewlines) {
      stop.bookingURL = details.bookingURL
    }
    if partySize.trimmingCharacters(in: .whitespacesAndNewlines)
      != loadedPartySize.trimmingCharacters(in: .whitespacesAndNewlines) {
      stop.partySize = details.partySize
    }
    if statusWasChanged { stop.bookingStatus = explicitStatus }
    if reservationPin?.date != loadedPin { stop.pinnedDate = reservationPin?.date }
    if openingWasChanged {
      stop.bookingOpensAt = bookingOpeningDate
      stop.bookingOpensForDate = bookingOpeningDate == nil ? nil : mealDate?.iso8601
    }
  }

  func applyEdits(to stay: inout TripStay) {
    let details = bookingDetails
    if confirmationNumber.trimmingCharacters(in: .whitespacesAndNewlines)
      != loadedConfirmationNumber.trimmingCharacters(in: .whitespacesAndNewlines) {
      stay.confirmationNumber = details.confirmationNumber
    }
    if bookingURL.trimmingCharacters(in: .whitespacesAndNewlines)
      != loadedBookingURL.trimmingCharacters(in: .whitespacesAndNewlines) {
      stay.bookingURL = details.bookingURL
    }
    if statusWasChanged { stay.bookingStatus = explicitStatus }
  }

  var footer: String? {
    let booking = resolvedBooking
    if booking.source == .evidence {
      return "Booked: has a confirmation number or pinned date"
    }
    if explicitStatus == nil, inferredStatus != nil {
      if case .stay = subject { return "Stays usually need booking" }
      return "Suggested from the place type"
    }
    if resolvedBooking.status == nil { return "Decide whether this needs booking" }
    return nil
  }
}

/// The entry-scoped editor for an idea-backed itinerary stop. The optional idea is
/// only a link to the shared Idea editor; the note and booking fields belong to the
/// TripIdea entry and are saved here.
struct StopEditorDraft: Identifiable {
  /// The stop as the editor opened it.
  let opened: TripIdea
  var stopTitle: String
  var idea: Idea?
  var note: String
  var booking: BookingFieldsDraft
  var stopID: TripIdea.ID { opened.id }
  var id: TripIdea.ID { stopID }
}
