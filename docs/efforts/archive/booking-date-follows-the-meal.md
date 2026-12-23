# Effort — A booking date follows its meal

**Status:** Ready · **Summary:** Moving a dinner to another day flags its booking date and offers the new one in a tap, the stop's card gets a Booking section you can act on, a booking rule that Chat wrote only in its Visit note is offered as a date, and suggested openings no longer land a day off. Adds one synced column, `tripIdeas.bookingOpensForDate`, so it owes a Production schema deploy.

**Implements:** [ADR-0056 D12–D15](../../decisions/0056-booking-opens.md). Read those and D9, D11 first.

Origin: Jon, 2026-12-22, on Sweet Basil in Vail. He moved the dinner from Tue, Feb 9 to Sun, Feb 7. The To Book row then
read "Day 2 · Sun, Feb 7 / Opens Jan 10 at 9:00 AM MST", and Add to Calendar would have put the reminder two days late
(30 days before Feb 7 is Jan 8). The stop's card still told him to book on January 10, and nothing on it could set or
change the date: "I also don't know how to set a booking date so I get a notification on my calendar."

Minutes later, on Mountain Standard (Tue, Feb 9): its card says "reported 30-day reservation release at 9 AM Mountain
Time", while To Book lists it under Needs an opening date with only **Add date**. The rule is in the Visit note, and the
app computes only from the structured `booking_window`, which Chat has been asked for since 2026-11-28 (#261).

## Read first

- `Galavant/Trips/TripPlanningModel+Booking.swift`: `bookingSuggestion(for:now:)` (the zone bug, item 1),
  `useBookingSuggestion`, `addBookingCalendarReminder`.
- `GalavantSchema`: `BookingWindow.swift` (`BookingSuggestion.make`), `BookingOpening.swift`, `TripBookingRollup.swift`,
  `BookingCalendarReminder.swift` (its comment on which zone a trip day is in), `TripOperations.swift`
  (`Trip.date(forDay:)`, `setBookingOpensAt`), `DatabaseMigrationRegistrationsC.swift`.
- `Galavant/Trips/TripPlanningSheets.swift` (`ToBookSheet`), `TripPlanningStaySheets.swift` (`BookingFields`),
  `TripPlanningModel+Scheduling.swift` (`saveStop`).
- `Galavant/Ideas/IdeaDetailView.swift`, `Galavant/Trips/TripPlanningModel+Detail.swift`, and `detailView` in
  `Galavant/Trips/TripDetailContent.swift`: the card is a popover on iPad and a sheet on iPhone.

## The work

### Pure, in `GalavantSchema`, test-first

1. **A trip day's calendar date is read in the zone it was made in** (a bug fix). `bookingSuggestion` turns
   `Trip.date(forDay:)`, a date in the device's calendar, into a `LocalDate` in the restaurant's zone. A Vail trip
   starting at midnight Eastern reads as the day before, so the suggested opening is a day early; a Tokyo trip can be a
   day late. The form stores a start with whatever time it was created at, so only some trips show it.
   - Add `Trip.localDate(forDay:calendar:) -> LocalDate?`, with `calendar` defaulting to `.current`. It does the day
     arithmetic and the reading in that one calendar.
   - Every meal date in this brief comes from it. The restaurant's zone is used only for the opening moment.
   - Test with an injected Eastern calendar: a trip starting Feb 6, 2027 at 00:00, dinner on day 2, `daysAhead(30, 9:00)`
     in `America/Denver` → Jan 8, 9:00 MST. Repeat with a 23:00 start, and with a Tokyo restaurant.
   - Bright Lights has had this right since its #120: `BookingOpening.all` in `BrightLightsPlaces` reads the day in the
     zone it was made in. Same rule, no shared code.
2. **The column.** `TripIdea.bookingOpensForDate: String?`, a yyyy-MM-dd date, nullable: the meal date the opening was
   set for (D12). `setBookingOpensAt` takes the meal date and writes both columns in one update; a nil opening clears
   both. It's the only writer. Add the migration, and the new fields to `cloudkit-expected-fields.txt`.
3. **`BookingOpeningCheck`**, a pure function of the stop's resolved status, `bookingOpensAt`, `bookingOpensForDate`, the
   meal's date and time, the stop's rule (item 6), the day's zone, and `now`:

   ```swift
   public enum BookingOpeningCheck: Equatable, Sendable {
     case current
     case moved(from: Date, to: Date)     // the rule gives a different opening for this meal date
     case recheck(setFor: LocalDate)      // the meal moved and there's no rule to compute from
   }
   ```

   In order:
   - Not to-book, no opening, or no meal date → `current`.
   - Set for this meal date → `current`, even when the rule disagrees: a date you set by hand stands.
   - The rule gives an opening → `current` if it equals the stored one or both have passed; otherwise `moved`.
   - No computed opening → `current` if no set-for date is stored, or if the opening has passed and the meal moved
     earlier; otherwise `recheck`.

   A row from before this column has no set-for date, so it's checked against the rule alone. Test each branch, the
   Sweet Basil move (Jan 10 → Jan 8), and a trip whose start date slides while the stop's day number stays the same.
4. **`TripBookingRollup`** takes the checks by stop ID and gains `toCheck`. A flagged stop appears there and in none of
   `openNow`, `opensLater` or `needsDate`. It stays in `toBook`.
5. **`VisitNoteDates`** finds explicit month-and-day dates in a Visit note ("February 9", "Feb 9", "9 February"; not a
   bare weekday; ignore the year). When at least one falls inside the trip's dates and none is the stop's own date, it
   returns the first. Sweet Basil's note gives Feb 9; its January 10 is outside the trip and is ignored.
6. **`VisitNoteBookingRule`** reads a rule out of a Visit note, with no model (D15). It returns the `BookingWindowRule`, a
   time zone if the note names one, and the clause it read.
   - Split the note at sentence ends and semicolons, without breaking "a.m.". A clause counts only if it has a booking
     word (reserve, reservation, book, booking, table, release) and one lead: "30-day", "30 days ahead / in advance /
     out / before", or the same with months (`sameDayMonthsAhead`).
   - The release time is the clock time in that same clause: "9 AM", "9:00 a.m.", "10:00". None → the rule has no time.
   - Zones: Eastern, Central, Mountain and Pacific, and ET, CT, MT, PT with their standard and daylight forms. None →
     the day's zone.
   - Return nil when unsure: a clause about cancelling, a range ("30 to 60 days"), or two clauses with different rules.
   - Test both real notes: Sweet Basil's gives 30 days at 9:00 Mountain, not the 11 AM Eastern in its next clause;
     Mountain Standard's gives the same, and Jan 10 at 9:00 MST for Feb 9. Test each nil case.

   **The stop's rule** is the idea's `bookingWindow` when it has one, else this. Resolve it in one place, as a value that
   says which it is, and use it for `BookingSuggestion`, `BookingOpeningCheck`, the row's zone, and the Calendar event's
   notes (the note's clause stands in for the source link).

### The app

7. **One view for a stop's opening,** used by the To Book sheet and the card, so both offer the same thing:

   | State | Shows | Actions |
   | --- | --- | --- |
   | `moved` | "Dinner moved to Sun, Feb 7. Booking was Jan 10, now opens Jan 8 at 9:00 AM MST" | **Update** · **Keep Jan 10** |
   | `recheck` | "This booking date was set for Tue, Feb 9" | **Change date** · **Keep** |
   | needs a date, Chat's rule | as today | **Use** · **Add date** |
   | needs a date, a rule from the note | "Chat's note: “reported 30-day reservation release at 9 AM Mountain Time” → Opens Jan 10 at 9:00 AM MST" | **Use** · **Add date** |
   | needs a date, no rule | the Visit note, two lines, if there is one | **Add date** |
   | opens later | "Opens Jan 8 at 9:00 AM MST" | **Book** · **Mark booked** · **Add to Calendar** · **Change date** |
   | open now | as today | **Book** · **Mark booked** |

   - With no set-for date, the `moved` text leaves out "Dinner moved to …". Say "Dinner" only for a dinner; otherwise
     say "This stop".
   - **Update** writes the new opening and **Keep** keeps the old one. Both store the current meal date, which clears
     the flag.
   - Both flagged states also say "If you added this to Calendar, replace that event." Galavant doesn't know whether you
     did (D11).
   - A flagged row has no Add to Calendar until it's settled.
8. **To Book sheet:** a **Check the date** section, first, for `toCheck`.
9. **The card gets a Booking section** right under the name and address, above On this trip, for a scheduled stop that's
   to book. Under the actions it shows the rule and its source, replacing today's read-only Booking section there. A
   booked or not-needed stop, Today's card, and a pool idea keep the read-only section.
   - Resolve the stop from `detailStopID`, falling back to the idea's scheduled entry. Today `stopContext(for:)` takes
     the first entry, which is the wrong one when a restaurant is on the trip twice.
   - Present the stop editor and the Calendar editor **from inside the card**, from one optional enum. The outer
     host is already presenting the card, so a second presentation there is dropped (see `showToday()` in
     `TripPlanningView.swift`).
     Saving or cancelling returns to the card.
10. **The stop editor** shows the `moved` suggestion with **Use** under a date that's already set, and a rule read
    from the note with its clause quoted. Today a suggestion appears only when there's no date and Chat sent a
    `booking_window`.
11. **The Visit note** in the card and the editor gets a caption when item 5 finds a date: "Mentions Feb 9. This stop is
    now Sun, Feb 7." Don't edit Chat's text.
12. **The flag shows where you moved it.** A flagged stop's ticket glyph on the itinerary turns orange, with the
    accessibility label "Booking date to check".
13. **The toolbar ticket shows a count.** ADR-0056 D2 promised "5 to book · 2 need a date", but the iPad toolbar shows
    only the icon. Badge it with `toCheck` + `needsDate`, hidden at zero, and add "1 to check" to the label VoiceOver
    reads. Keep the single `ToolbarItemGroup` (`docs/KNOWN-ISSUES.md`). If `.badge` doesn't render there, put the number
    beside the icon.

## Out of scope

- Changing a date without a tap (D9), and editing, deleting or finding Calendar events (D11).
- Saving a rule read from a note onto the pool idea. It has no source; `bookingWindow` stays what Chat sourced (D8).
- Using a model to read the note, or reading Why, Fit, or the idea's own notes.
- Moving any of this into `BookingWindowKit`: see jon-platform `SEAM-LEDGER.md`, "From a planned meal to its booking opening".
- Opening dates for stays, and booking actions on Today's card.

## Tests

- Package tests for items 1–6.
- `BookingEditorMappingTests`: move a stop with `moveToDay` and see it flagged; Update, Keep, Use and Save each store the
  meal date; a Save that doesn't touch the opening writes neither column; a restaurant on the trip twice shows each
  stop's own booking; a stop with only a note rule gets a suggestion, and Use leaves the idea's `bookingWindow` nil.
- A new `TripBookingUITests` on `GalavantUITestCase`: open a to-book dinner's card, see Booking and **Add date**, set a
  date, and return to the card showing **Add to Calendar**. If the scratch store can't reach that state through the UI,
  add one to-book dinner to the fixtures.

**Verification:** `scripts/verify`, per `docs/verification.md`.

**Done when:** the tests above pass, `setBookingOpensAt` is the only writer of either column, and closeout has run,
appending the device gate below.

## Schema deploy

One field, `tripIdeas.bookingOpensForDate`, plus its modification-time field. The architect imports it to Development at
this PR's review, and Jon deploys it to Production before the next TestFlight build (jon-platform
`docs/ios/persistence-and-sync.md` § Adding a synced table or column).

## Device gate (Jon)

- **booking-date-follows-the-meal:** (risk) After the schema deploy, TestFlight on the iPad and your iPhone. In a dated trip, open a to-book dinner that has a booking rule from Chat → tap Use → the card shows the opening date. Move the dinner two days earlier → its ticket turns orange, and the card shows the old and new dates. Tap Update on the iPad → the iPhone shows the new date with no flag. In Vail, Mountain Standard's To Book row offers a date from Chat's note. Tap Add to Calendar on the card → Apple's editor opens at the new date → Cancel. Judge whether the toolbar count reads clearly.
