# Effort — A form saves only what you changed

Status: Ready
Summary: Saving an open idea, trip, stop, stay or taste profile no longer puts back old values over what the other person changed meanwhile, and changing an idea's link gets the new page read. No schema change.

Takes `docs/bugs.md` **stale-forms** and **enrichment-of-old-link**.
Related: [2026-12-24 bug hunt](../../reviews/2026-12-24-bug-hunt.md) (failing tests and the two-device harness), ADR-0026
(notes are yours), ADR-0056 (booking fields), jon-platform `docs/ios/persistence-and-sync.md`.

## Why

Sync merges column by column, and a column counts as edited when its value changes. Each form writes every field from
the copy it opened with. So if Wendy adds a confirmation number while your stop editor is open, your Save changes it
back to blank, and sync sends that blank to her as your newest edit.

## Decisions

1. **One rule for every editor.** Keep the values the form opened with beside the draft. Inside the write transaction,
   read the row again: a field you changed takes the draft's value, and every other field keeps the row's.
   `BookingFieldsDraft.loadedOpeningDate` / `openingWasChanged` already does this for one field.
2. **Start from the current row and lay your edits over it**, never the reverse. A column someone forgets to list then
   loses an edit at once, on the device in your hand, instead of silently reverting someone else's.
3. **The merge lives in `GalavantSchema`**, so the two-device harness can test it, as pure functions of (opened, draft,
   current). `Idea.save` and `Trip.update` take the opened copy; a new row has none. Move the stop, freeform and stay
   writes out of `TripPlanningModel` into package operations with the same shape.
4. **Some fields move together.** If either half changed, both come from the draft:
   - an idea's latitude and longitude;
   - an idea's `openingHours`, `structuredHours`, `hoursProvenance`, `hoursVerifiedAt`;
   - a trip's certainty (stage, year, quarter, start date, someday rank), compared as a `Certainty`;
   - a freeform stop's coordinate;
   - a stay's check-in and check-out day, and its `ideaID` with its title.
5. **Lists merge as adds and removes.** An idea's tags and a trip's regions apply what you added and removed since the
   form opened, not the whole set. `loadTags()` and `TripFormModel.task()` load them, so they also set the opened copy.
6. **When the form pulls newer values from the database, the opened copy moves too.** Otherwise the pulled values look
   like your edits.
   - `mergeEnrichedFacts()` becomes the same merge: `draft = merge(opened, draft, row)`, then `opened = row`. A field
     you typed in during the fetch wins, hours included. Reset `weeklyHours` from the result.
   - `reloadHours()` follows a lookup you asked for, so it still takes the row's hours outright, into both copies.
   - `headerPhotoDidChange()` keeps only `hasHeaderPhoto`. The form never edits the header columns, so D2 leaves them alone.
7. **A trip's pinned stops are re-derived only when you changed the start date.** `Trip.update` compares against the row
   it read inside the write.
8. **A row the other person deleted meanwhile behaves as it does today.** Don't add handling for it.
9. **Changing a link gets the new page read.**
   - `PlaceEnricher.store` writes nothing, and doesn't stamp `enrichedAt`, when the row's `url` is no longer the one it
     fetched.
   - `Idea.save` clears `enrichedAt` when it changes an existing row's link to another non-empty one. The form already
     calls `enrichSavedIdea` after every save, and that reads the new page, filling blanks only.
   - What the old page filled in before you saved stays. You can see it in the form.

## The editors

| Editor | Write | Fields |
| --- | --- | --- |
| Idea form | `Idea.save` | every column, tags |
| Trip form | `Trip.update`, `TripRegion.setRegions` | name, notes, length, transport, certainty, regions |
| Stop editor | `TripPlanningModel.saveStop` | note, pin, confirmation number, booking URL, party size |
| Freeform stop | `saveFreeform` | title, note, coordinate, the same booking fields |
| Stay | `saveStay` | title, note, days, the four times, confirmation number, booking URL |
| Taste profile | `TravelProfileEditModel.saveButtonTapped` | shared text and your own text, each written only if changed |

- An unchanged pin isn't written: `setPinnedReservation(nil)` would clear one the other person just set.
- `selectStatus` blanks the confirmation number and party size. That counts as an edit only if the editor opened with one.
- Compare the note and booking text after the trimming the save already does.

## Tests

- **Two devices** (`GalavantSchemaTests`): copy the harness and `control_columnMerge…`, `staleIdeaForm…`,
  `staleTripForm…` and `staleStopEditor…` from the review into `TwoDeviceSyncTests.swift`, passing the opened copy
  through the new operations. If jon-platform's `sync-updates-first` companion PR has already landed the harness, add to
  that file. Add: a tag added on the phone and one removed on the iPad both hold; a pin set on the phone survives a note
  saved on the iPad; same for a stay's confirmation number.
- **No forgotten column:** for `Idea.Draft` and `Trip.Draft`, merge a fully edited draft over a blank row, and a blank
  unedited draft over a full row. Both give the full row (for a trip, except `visitedRolledUpAt`,
  `calendarReconciliationFrozenAt` and the four header columns, which the form never edits). Use `Mirror` to assert the full fixture differs from the blank
  one in every property, so a new column fails this test until it's handled.
- **Trip:** saving a name change while the other device moved the start date keeps the new date and leaves its pinned
  stops' days alone.
- **Enricher** (`PlaceEnricherTests`): a link changed mid-fetch → nothing from the old page is written and `enrichedAt`
  stays nil; a saved link change clears `enrichedAt`, and the next pass reads the new page.
- **App** (`BookingEditorMappingTests`): `saveStop` with only a note changed leaves the booking columns alone.

**Verification:** `scripts/verify`, per `docs/verification.md`.

**Done when:** the tests above pass, no editor in the table writes a field that wasn't changed, and closeout has run.

## Out of scope

- The Michelin picker in the idea form, which [one-row-per-slot](../one-row-per-slot.md) takes.
- Taste notes and settings with one writer.
- Telling you that the other person changed something while you were editing.

## Device gate (Jon)

- **forms-save-what-changed:** (risk) TestFlight on the iPad and your iPhone. On the iPad, open a booked dinner's editor and leave it open. On the iPhone, add a confirmation number to the same dinner → wait until it shows on the iPad's itinerary or a minute passes → on the iPad, type a note and Save → both devices show the note and the number.
