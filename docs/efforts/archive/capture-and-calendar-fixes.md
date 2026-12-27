# Effort — Captured names, all-day events, and three small fixes

Status: Ready
Summary: Captured names keep their apostrophes and ampersands, all-day calendar events keep the right length in both directions, a second visit from Calendar gets its own stop, only the owner sees Share Travel Party, and day 10's pin is readable. No schema change.

Takes `docs/bugs.md` **curly-quotes**, **json-ld-entities**, **guide-rating-charset**, **all-day-last-day**,
**calendar-place-moves-visit**, **share-button-participant** and **day-10-pin**.
Related: [2026-12-24 bug hunt](../../reviews/2026-12-24-bug-hunt.md), ADR-0023 (guide ratings), ADR-0004 (repeat visits).

Seven small fixes that share no code. One commit each.

## Capture

1. **Parse JSON-LD as it arrives; clean it only if that fails.** `JSONLDExtractor` and `EvaluationRecognizers` each strip
   curly quotes before parsing, which turns `L’Artusi` into `LArtusi`. Give them one shared function in
   `GalavantCapture` that returns a page's parsed JSON-LD. It tries the raw text first and falls back to today's strip
   only when that isn't valid JSON. Delete both `cleanedJSON` copies.
2. **The same function decodes HTML entities in every string value**, after parsing, once. Use SwiftSoup's
   `Entities.unescape(string:strict:)` with `strict: true`: the loose form also rewrites `&copy=` inside a URL. If it
   throws, keep the string.
3. **`PlaceMatching.words` treats `’`, `‘` and `'` as one character**, so `L’Artusi` matches `L'Artusi`.
4. **`PageFetcher` decodes pages the way the share sheet does.** Make `SharedWebPage.decodedHTML(data:response:)` in
   jon-platform's `WebExtractorKit` public and call it in place of the UTF-8-only read. That fixes the guide-rating
   lookup and enrichment together. `GuideRatingSupplement` itself doesn't change: opening the browser when a page has no
   rating is ADR-0023's design.
   - The jon-platform PR comes first (`start-dispatch --platform`). jon-platform's `sync-updates-first` also edits that
     function; whichever lands second rebases.

## Calendar

5. **Reading: an all-day event keeps its last day.** EventKit ends one at 23:59:59 on its last day, and
   `CalendarObservedEvent.temporal` reads that date as the exclusive end. Copy CalendarKit's
   `CalendarEventTime.allDay(from:to:calendar:)` (jon-platform #399) into `GalavantSchema` beside `CalendarEventTime`,
   with its tests, and call it. Adopting CalendarKit whole stays in jon-platform's `SEAM-LEDGER.md`.
   - A longer all-day event then differs from the commitment stored for it, so the next refresh updates its constraint or
     linked stop once. Test that a linked stop keeps its day and that a second refresh changes nothing.
6. **Writing: exporting twice doesn't stretch an "Anytime" stop to two days.** Found while writing this brief. `apply`
   sets the dates and then `isAllDay`. On an event that's already all-day, EventKit reads the next midnight as another
   whole day. Checked on 2026-12-25 with an in-memory event: Dec 25 only after the first `apply`, Dec 25–26 after the
   second.
   - Set `event.isAllDay = false` before the dates, then `item.isAllDay`. The same check gives one day every time.
   - Make `apply` reachable from `GalavantTests` and pin it with an unsaved `EKEvent`: apply twice, still one day; an
     all-day event changed to a timed one gets its times. Events already stretched are corrected by the next export.
7. **"Give this a place" adds a visit instead of moving one.** `TripIdea.add` picks, in order:
   1. a stop for that idea already on the event's day, unless it's linked to another Calendar event;
   2. a stop for that idea with no day, a declined one included, through `pull` and `schedule` as today;
   3. otherwise a new stop from `repeatScheduled`.

   The caller passes in the linked stop IDs from `localState.linkedStops`. Test each case, and that a dinner on day 2
   stays on day 2 when the event is on day 5.

## Settings and map

8. **Share Travel Party is the owner's.** The travel party's `SyncMetadata.ownerName` is `CKCurrentUserDefaultName` on
   the owner's device and someone else's record name on a participant's. No metadata yet counts as owner. A participant
   sees "Shared by <name>" in place of the button, from the stored share's owner, or "Shared with you" when there's no
   name. Put the decision in a pure function and test it. `shareTravelPartyButtonTapped` returns early for a participant.
   This changes who sees the button, not the share.
9. **Pin numbers are black on light days.** Add `DayPalette.foreground(forDay:)` with Bright Lights' rule (#220): black on
   orange, green, cyan and yellow, white on the rest. Replace `SequencePin`'s `color` and `style` with one enum,
   `.day(Int)` or `.neutral`, so a neutral pin no longer passes `.clear`. The palettes match, so copy the four cases.

## Tests

- `curlyApostropheSurvivesValidJSONLD` and `jsonLDNamesDecodeHTMLEntities` from the review; the existing broken-JSON test
  still passes through the fallback, and if there is none, add one; a URL with `&copy=` in it is unchanged.
- An `EvaluationRecognizers` page whose source name has a curly apostrophe keeps it.
- `PageFetcher`'s live path has no test today. Test the decode in `WebExtractorKit`, not over the network.
- Items 5–9 as described above.

**Verification:** `scripts/verify`, per `docs/verification.md`. For the jon-platform PR, `WebExtractorKit`'s list in its
`docs/verification.md`, and `scripts/build` for each app that uses the package.

**Done when:** the tests above pass, neither `cleanedJSON` is left, and closeout has run.

## Out of scope

- Names already saved without their apostrophes. Nothing recorded what they were; fix them in the idea form.
- Adopting CalendarKit.

## Device gate (Jon)

- **capture-and-calendar-fixes:** (risk) TestFlight. On Wendy's phone, Settings → Travel Party says it's shared by you, with no Share button; on yours the button is still there and opens the sharing sheet. On your iPhone, export a dated trip that has an Anytime stop to Calendar twice → that stop's event covers one day. Share L'Artusi's website into Galavant → the name keeps its apostrophe.
