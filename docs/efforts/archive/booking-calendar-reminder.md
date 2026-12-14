# Effort — Booking reminders are a Calendar event you add

**Status:** Ready · **Summary:** The To Book sheet's *Opens later* rows get **Add to Calendar**, which opens Apple's
event editor filled in with the booking opening and a 30-minute alert. The local-notification reminders (booking-opens
S2) are removed. No schema, migration, sync-contract, or handoff-contract change.

**Implements:** [ADR-0056 D11](../../decisions/0056-booking-opens.md) (supersedes D3), within ADR-0034 §11 (a calendar
write happens only on a tap). Read D11 first.

## Read first

- `Galavant/Trips/TripPlanningSheets.swift`: `opensLaterRow`, `timeZone(for:)`, `bookingWindow(for:)`. The row already
  works out the opening moment and its zone; the new value uses the same zone (the window's `timeZoneID`, else the
  day's zone).
- `GalavantSchema/TripBookingRollup.swift` (`TripBookingItem`, `BookingOpening`) and `BookingOpeningFormat`.
- `Galavant/Calendar/CalendarExportClient.swift`: `CalendarObservedEvent.init?(event: EKEvent)` (line ~139) and the
  `CalendarIngestionClient` live value. This is where ingestion turns EventKit events into observed events.
- The S2 code to remove: `Galavant/Notifications/` (both files), `BookingReminderPlan.swift` and its tests,
  `BookingReminderTriggerTests.swift`, the `UNUserNotificationCenterDelegate` extension and `pendingBookingTripID` in
  `GalavantApp.swift`, the reminder model, tap route and reconcile tasks in `AppContainer.swift`, the **Booking
  reminders** section in `SettingsScreen.swift`, and the router method in `AppRouter.swift` that only the notification
  tap calls (check for other callers first).

## The work

### Pure, in `GalavantSchema`, test-first

1. **`BookingCalendarReminder`:** built from a `TripBookingItem` whose opening is `.opensLater(moment)`, plus the trip
   name, the meal's date, the zone, and the idea's `BookingWindow` if there is one. Its fields:
   - `title`: "Book <item title>"
   - `start`: the opening moment; `end`: 15 minutes later
   - `timeZone`
   - `alarmOffsets`: `[-30 * 60, 0]` (the 30-minute lead stays a core constant)
   - `url`: the item's `bookingURL` when it parses
   - `notes`: the trip name, the meal's date ("Dinner Thu Feb 9"), the rule in `BookingOpeningFormat.ruleString`
     when there's a window, and its source URL. The last line is always the marker below.

   `nil` for any other opening.
2. **The marker:** one fixed line, `Added by Galavant as a booking reminder.`, plus
   `BookingCalendarReminder.isMarked(notes:)`, which is true when any line of the notes equals it after trimming.
   Tests: built notes end with it, an edited note that keeps the line is still marked, and notes without it are not.

### The app

3. **Add to Calendar:** in `opensLaterRow`, a bordered **Add to Calendar** button next to **Book** and **Mark booked**.
   It presents `EKEventEditViewController` through a `UIViewControllerRepresentable`, over the To Book sheet, from an
   optional value on `TripPlanningModel` (the `BookingCalendarReminder` being added), not a Boolean. The To Book sheet
   is itself the model's `.booking` destination, so this isn't a second destination case. Fill an `EKEvent` from step 1's value. If this device has
   Full access and a reconcile calendar selected (`CalendarSelectionStore`), preselect that calendar; otherwise leave the
   editor's default. Since iOS 17 the editor needs no calendar permission, so don't ask for any. Cancel and Add both
   just dismiss. Galavant records nothing about the event.
4. **Reconciliation skips it:** `CalendarObservedEvent.init?(event: EKEvent)` returns `nil` when
   `BookingCalendarReminder.isMarked(notes: event.notes)`, so every ingestion path drops it. Add a test at whichever
   pure seam the ingestion already tests over observed events, or with an injected `CalendarIngestionClient`: a marked
   event in the trip window makes no row and no link.
5. **Remove S2:** everything listed above. No pending `booking-opens.*` notification ever got scheduled on Jon's iPhone
   (the switch was never on), but other devices may have had it on, so at launch remove pending requests whose
   identifiers start with `booking-opens.` once. A few lines in `AppDelegate`, no `UNUserNotificationCenter` delegate.
   Remove the `bookingRemindersEnabled` and `bookingRemindersNotifiedOpenings` app-storage keys' readers; the stale
   defaults are harmless.

**Out of scope:** an Add to Calendar in the stop editor; following a changed opening date; deleting the event when the
stop is marked booked; any automatic calendar write.

**Verification:** `scripts/check-drift.sh` and the headless `GalavantTests` run, per `docs/verification.md`.

**Done when:** the pure tests and the ingestion-skip test pass, nothing references `UNUserNotificationCenter` or
`BookingReminder` in the app, check-drift is green, and closeout runs (ADR-0005 D16), appending the device gate below.

## Device gate (Jon)

- **booking-calendar-reminder:** TestFlight, iPad then your iPhone. A trip → To Book → an *Opens later* dinner (set
  its Booking opens to 35 minutes from now if none has one) → **Add to Calendar** → the editor shows "Book <restaurant>"
  at the opening, in the restaurant's time zone, with alerts 30 minutes before and at the time, and the booking link →
  choose the shared calendar → Add. The event appears in Calendar on your iPhone, and the 30-minute alert fires there.
  Reconcile Calendar on that trip shows nothing for it. Settings has no Booking reminders section. Judge: is 30 minutes
  the right lead? Then delete the test event.

## Merge

This owes a gate, so Jon merges it (ADR-0005 D9).
