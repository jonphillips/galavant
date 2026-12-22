# Effort — Owed device passes become tests where no device is needed

**Status:** Ready · **Summary:** Ten of the 17 owed device passes include steps that pass or fail on one device
with local data. Each such step gets a test that asserts it, or cites one that already does. As each line's steps
are covered, that line shrinks to what only a device in Jon's hand proves, or goes. No app code changes. Expected
result: 17 lines become 16, and 9 of the 16 are shorter. The M7 calendar dogfood, a 75-minute sitting, becomes
about 15 minutes.

**Implements:** jon-platform `docs/agent-collaboration.md` § Device gates, Keeping the list short ("A step a test
can prove leaves the gate", jon-platform #381). Branch `effort/gates-to-tests`. One PR.
**Origin:** Jon, 2026-12-22: "plan device pruning efforts for Galavant and Vinyl Fever", after Yes Chef's
`gates-to-tests` (Yes Chef #605). Jon, 2026-12-21: "I don't want us to artificially prune device passes that need
doing … let's see how many passes we can eliminate with tests."

## Why

Every slice adds a gate, and before jon-platform #251 a slice's pass/fail check on the running app went to Jon's
gate instead of a test. Those checks stay owed until Jon has two hours, both phones and Wendy. A test proves the
same claim tonight and every night after, because `scripts/verify --full` runs on the mini. Steps that need sync
between devices, Wendy, a real ChatGPT round trip, a real calendar or share sheet, background timing, or a look stay
Jon's.

This plan's own edits to `device-passes.md`, made before the dispatch: every line now carries `(risk)` or `(feel)`,
and `sync-check-says-why` is folded into **Sync failure status and retry**, whose first step it repeated (its
Couldn't-check step is now in that line). No step was dropped.

## Decisions pinned in this plan

1. **Model, package and MCP tests first; a UI test only for what lives only on screen.** Put each test where
   jon-platform `docs/verification.md` § Where a test goes says: `GalavantLibrary/Tests/` by default,
   `GalavantMCP/Tests/` for a tool's behavior, `GalavantTests/` when the claim lives in a model and its bindings.
   Galavant already has `GalavantUITests`, so a claim that exists only on screen (a menu's items, a Settings
   section) gets a UI test there, launched through `GalavantUITestCase` with its own store. A UI test seeds what it
   needs through the UI. Layout, scroll feel and icons stay in Jon's lines.
2. **Cite or write, claim by claim.** For each lettered claim in the table, either cite an existing test whose
   assertion is that claim (file and line), or write one. A test that covers the area but doesn't assert the claim
   doesn't count. Galavant's suites already cover much of this: start with `CalendarReconciliationTests`,
   `CalendarPlanRepairTests`, `CalendarIgnoredEventTests`, `CalendarTemporalTests`, `TripPlanSnapshotTests`,
   `SyncFailureDisplayRowsTests`, `SyncHealthModelTests`, `BookingCalendarReminderTests`, `GuideSlotActionTests`,
   `TripDayDesignTests`, `DayMoveTests`, `IdeaFormHoursRefreshTests`, `RecommendationSetImportTests` and
   `SeedReturnTests`. Use the gate's own names where it gives some (Call Tax Advisor, Dentist 15:00, Morning
   check-in, Bring the signed forms). A seeded trip shaped like the gate's stands in for Jon's data.
3. **A claim the code fails is a finding, not a fix.** If a new test fails against `main`, the behavior the gate
   checks is broken. Don't change app code. Leave that test out of the diff, keep the whole gate line unchanged,
   and list the claim under **Findings** in the PR body with the failure. The architect briefs the fix.
4. **A line changes only when all of its claims are covered.** Then replace it with the **Remaining** text below,
   exactly, or delete it where the table says **retire**. A line with any uncovered claim stays exactly as it is.
   Add one `DONE-LOG.md` entry that lists each retired or shortened line and the tests that cover it.
5. **Seeding stays small.** If reaching a claim's state needs more than test-local seeding (a new launch argument
   or `-GalavantUITestScreen` value, a fixture importer, a change to app code), treat that claim as uncovered. Keep
   its line and say why in the PR. For **hours-refresh-fills-weekly-grid**, the hours text comes from the archived
   brief or its PR; if neither holds the 2026-12-13 page's hours, that claim is uncovered.
6. **The run sheet is the architect's.** Don't edit `device-passes.md` § Run sheet. The architect rewrites it
   against the new lines after merge.

## The lines

Numbers are positions in **Owed now** on `main` at this plan's merge. Match lines by their bold name, not their
number.

| # | Line | Claims a test must assert | Result |
| --- | --- | --- | --- |
| 1 | M5 real-device gate | (a) Moving a dated trip's start date keeps a pinned dated reservation on its calendar date, so its trip day changes. | Remaining A |
| 2 | Sync failure status and retry | (a) One pending change older than 30 minutes makes the row read "1 item hasn't synced", and the detail names the idea. (b) A pending change younger than 30 minutes doesn't. (c) When the change uploads, the row returns to "Up to date" without Retry. (d) A not-applied record makes the detail say what's stuck. (e) A failed sync check reads "Couldn't check sync", its Details line holds the whole error, and Copy copies it. | Remaining B |
| 3 | iCloud identity readings | — (Wendy's phone) | unchanged |
| 4 | Launch-lock crash | — (background, Wendy, the share sheet) | unchanged |
| 5 | Chat access, one pass | (a) A From Chat row shows the trip name and option count, and badges Evaluate. (b) A second staged round from the same hand-off joins the same set, with no duplicate options. (c) With Chat Access off, as on Wendy's phone, Evaluate has no From Chat section. (d) Importing a staged seed removes its From Chat row, gives the trip its founding document, and the trip stays. (e) Staging with a trip UUID that matches no trip and no GV-HANDOFF token is refused, and the refusal points to `list_trips`. (f) A reply wrapped as `{"summary": …, "places": […]}` shows its summary as Chat also said, and Save to Trip Documents makes a trip document of it. | Remaining C |
| 6 | Plan snapshot | On a seeded trip with stays, an alternatives stop and an overlapping home base: (a) the snapshot's rows carry sequence numbers, connector times, the "N options" title and controls, and the overlap warning. (b) Under a day lens, an Anytime stop moved to a new position keeps it after a reload. (c) Move Earlier is disabled on the first Anytime stop and Move Later on the last, and both update after a move. (d) Renaming a stop's idea updates the observed snapshot's stop name. (e) Lengthening the trip adds days to the snapshot, and shortening it removes them. | Remaining D |
| 7 | Filling slots from the guide | (a) Add to Trip on a restaurant into an open lunch puts it on that day's itinerary. (b) A second restaurant into the same slot makes a "2 options" stop and leaves the route unchanged. | Remaining E |
| 8 | Trips match on every device | — (real data, every device) | unchanged |
| 9 | M7 calendar dogfood | Run sheet sitting 4's steps, on a seeded dated trip and fake calendar events. (a) 4.1: an unmatched timed Day 2 event is under No Itinerary Match and projects one clock row on Day 2 in the itinerary and the day lens, not an idea or pin; a rename and retime update the same row; a move to Day 3 moves it; a move past the trip removes it from the itinerary, and moving it back returns it on its day. (b) 4.2: an all-day event leads its day; a Free event reads "Marked free in Calendar"; a daily all-day series gives one row a day, and timing the series gives one timed row a day with no all-day rows left. (c) 4.3: an event named for a stop on its day, with its location, links to that stop and makes no No Itinerary Match row; deleting an unlinked event removes its row with no keep-or-remove question. (d) 4.4: the same event read by two devices yields one shared outcome, and the constraints survive a fresh model over the same database. (e) 4.5: access below Full gives the unavailable state, deletes nothing and keeps the constraints, and restoring access brings them back; no selected calendar gives the select-one prompt with no deletions; an event on an unselected calendar doesn't appear. (f) 4.6: a same-day time change on a linked reservation updates the stop with no Plan Repair; a day move moves the stop, keeps it a linked match, and makes a Plan Repair that Mark Repair Resolved resolves, durably across a refresh and a fresh model; a move past the trip's end leaves the stop and makes a Plan Repair saying it moved outside the trip; the anchor assessment suggests a start or lists the disagreement and never moves the start. (g) 4.7: a title matching exactly one stop with no Maps result is High-Confidence; one matching two stops is a Potential Match; Link makes the stop follow Calendar; Unlink returns it to Anytime on its day and a refresh doesn't relink; Ignore removes the event from proposals and the itinerary and keeps its Ignored row; Un-ignore brings it back; while ignored, revoked access or a deselected calendar keeps the Ignored row; deleting the ignored event removes it only on the next refresh. (h) 4.8: a timed event in another zone shows its own clock, as "6:00P EDT–7:00P EDT"; an event's notes show in its detail and update after an edit; a whitespace-only note gives no notes control. (i) 4.9: a trip past its end gets one final reconcile, then is frozen; a later event edit isn't applied; the freeze marks no stop visited. | Remaining F |
| 10 | day-design-writes-in-place | On a scratch trip of five dated days: (a) setting a summary on every day and zones on days 2 and 4 writes them in place. (b) Moving day 1 to day 4 moves the summaries and zones with their content. (c) Changing one summary and clearing another persists both. | Remaining G |
| 11 | handoff-menu-adoption | UI test: (a) on a trip, the AI menu is in the toolbar beside the other trailing items. (b) Hand off lists Get Recommendations and Summarize Conversation. (c) Ask now opens chat and shows a checkmark, and tapping it again closes chat. | Remaining H |
| 12 | hours-refresh-fills-weekly-grid | (a) Refresh hours on the 2026-12-13 page's hours fills Wednesday–Sunday with lunch and Monday–Sunday with the afternoon and dinner sittings, and the form stays open. (b) After a hand-edited weekday is saved, Refresh hours asks first, and Cancel keeps the edit. | retire |
| 13 | booking-calendar-reminder | (a) Add to Calendar on an Opens later dinner drafts an event titled Book <restaurant> at the opening, in the restaurant's time zone, with the booking link and alerts 30 minutes before and at the time. (b) Reconcile Calendar makes no candidate or link for that event. (c) Settings has no Booking reminders section. | Remaining I |
| 14 | CloudSyncKit SQLiteData upgrade | — (Jon's real data) | unchanged |
| 15 | A wider dossier panel | — (a look) | unchanged |
| 16 | shared-package-adoption S1 | — (the real share sheet) | unchanged |
| 17 | shared-package-adoption S2 | — (the real share sheet and Apple Maps search) | unchanged |

## Remaining text

Each replaces its whole line. Where the original line ends with a brief link, keep that link as the last part, as
written in the original line.

- **A:** `- **M5 real-device gate.** (risk) Phase 6 of PROD-CUTOVER.md. TestFlight on your phone and Wendy's, on Production. Wendy creates an idea, edits it, and deletes another → each shows on your phone; you do the same → each shows on hers. She adds a header image to an idea → it shows on yours; one you add shows on hers. The image round trip also closes ADR-0009 §4's M4 BLOB check.`
- **B:** `- **Sync failure status and retry (with sync-check-says-why).** (risk) TestFlight, both phones and the iPad. Settings → Sync on each → "Up to date" on the real library; any count is a finding (screenshot it, don't retry it away). If your iPhone reads “Couldn’t check sync” → tap it → Copy → send it to the architect. Then put your iPhone in Airplane mode, edit an idea, and wait past 30 minutes → the row reads "1 item hasn't synced". Turn the network back on → it returns to "Up to date".`
- **C:** `- **Chat access, one pass (chat-access S2–S4, hand-off-purposes).** (risk) TestFlight, your iPhone and the iPad, then Wendy's phone. On the iPhone, a trip → AI → Hand off → Get Recommendations → paste the brief into a ChatGPT chat and ask it to stage options → ChatGPT asks first, then a From Chat row appears on the iPad too → tap it → the options are under Consider. On Wendy's phone → the same options are under Consider. AI → Hand off → Summarize Conversation → paste the brief into a planning chat and have it stage the seed → tap the row → Import → the trip has its founding document. Paste a reply with a summary as well as places → Save to Trip Documents → the document appears on the other device.`
- **D:** `- **Plan snapshot (plan-snapshot).** (risk) TestFlight, iPad, on Eastern France and then Bavaria/Dolomites. Flick the whole-trip itinerary top to bottom and back → it keeps moving and never locks up. Tap a stay label, a day chip, then All → no freeze, and the list lands where it should. With VoiceOver on, a stop's actions include Move Earlier and Move Later. With the itinerary open, Wendy edits a stop on her phone → it arrives without reopening. If either trip hitches, record a Time Profiler trace on a Dev build and send it to the architect.`
- **E:** `- **Filling slots from the guide (guide-slot-filling).** (risk) TestFlight, iPad, then your iPhone or Wendy's phone, on a real upcoming trip. In the Guide's Dining strip, add two restaurants to the same open lunch → the other device shows "2 options" for that lunch. Take them out again if you don't want them.`
- **F:** `- **M7 calendar dogfood** (risk) (ADR-0034, still *proposed*). TestFlight, iPhone and iPad, a shared iCloud calendar you both see and a dated scratch trip; name the test events so Wendy ignores them, and delete them at the end. On the iPhone, the trip → Reconcile Calendar → allow Full access → choose that calendar. In Calendar add "Call Tax Advisor" on Day 2 at 10:00 → Refresh → it's under No Itinerary Match, and a clock row shows on Day 2. Add an event named for a restaurant already on Day 2, with its location → it links to that stop. Move that event to Day 3 → a Plan Repair → Mark Repair Resolved → Resolved on the iPad too. Add "Dentist 15:00" → Refresh on the iPhone, then on the iPad → exactly one Dentist row; delete it in Calendar → Refresh both → gone on both. Ignore "Call Tax Advisor" → it leaves the itinerary with no "Reading shared calendars…" flash. Set Galavant's calendar access below Full in iOS Settings → the sheet says Full access is unavailable, and the constraints stay. When this passes, ADR-0034 flips to accepted.`
- **G:** `- **day-design-writes-in-place:** (risk) TestFlight, iPad and the other phone, a scratch trip of five dated days. Set a summary on every day and zones on days 2 and 4 on the iPad → both appear on the phone. Drag day 1 to day 4 → the summaries and zones follow on the phone. Settings → Sync on both → Up to date and zero not-applied records. Compare every summary and time zone for Eastern France and Bavaria/Dolomites on both devices → report any differences. ([brief](efforts/archive/day-design-writes-in-place.md))`
- **H:** `- **handoff-menu-adoption:** (feel) TestFlight, iPad then iPhone, on a trip → the toolbar's AI button shows sparkles and sits comfortably beside the other items. ([brief](efforts/archive/handoff-menu-adoption.md))`
- **I:** `- **booking-calendar-reminder:** (risk) TestFlight, iPad then your iPhone. Open a trip → To Book → an Opens later dinner (set Booking opens to 35 minutes from now if none has one) → Add to Calendar → choose the shared calendar → Add → the event appears in Calendar on your iPhone, and its alert fires → delete the test event. Judge whether 30 minutes is the right lead. ([brief](efforts/archive/booking-calendar-reminder.md))`

## Done when

- The PR body has a table with one row per lettered claim: the line, the claim, the test (`file:line`), and
  **existing** or **new**. Uncovered claims and **Findings** (D3) follow it.
- `device-passes.md` § Owed now reflects D4 exactly, the run sheet is untouched (D6), and `DONE-LOG.md` has the
  entry.
- `scripts/verify` passed, and `ran --required` passes (closeout runs it).
- No file under `Galavant/`, `GalavantShare/`, `GalavantLibrary/Sources/` or `GalavantMCP/Sources/` changed.

## Out of scope

- Fixing anything a finding exposes. That gets its own brief.
- Lapsing feel lines by age. Jon wants passes that need doing kept, so this effort removes only steps a test now
  proves.
- New UI-test launch hooks (D5).
