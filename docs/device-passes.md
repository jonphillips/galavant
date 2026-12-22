# Device passes & held gates

Jon's checklist: real-device passes owed by merged work, plus held ops steps and decision gates. `NEXT_UP.md`'s
**Owed** line points here. The executor never reads this file; it only appends its own gate through `closeout`.

- **Adding:** `closeout` puts a new gate at the end of **Owed now**, so that list runs oldest to newest. Don't add
  at the top. A gate written before its work lands goes in **Held**.
- **Clearing:** when a pass clears, the architect or Jon deletes its line and adds a note to `DONE-LOG.md`. Telling
  the architect what cleared is enough.
- **Held:** waiting on an ops step or on other work. Move a line to **Owed now** when it can be run.
- **Keeping it short:** jon-platform `agent-collaboration.md` § Device gates. Risk gates stay; feel gates lapse after
  21 days; a later gate replaces an earlier one when it lands; steps that read files are the architect's.

**Standing state (not a task):** Galavant runs from TestFlight on CloudKit Production. Phases 1–5 of
[`PROD-CUTOVER.md`](PROD-CUTOVER.md) finished on 2026-10-08, and Wendy installed from TestFlight and accepted Jon's
share (she joined 2026-10-18, per the share sheet). What's left of Phase 6 is the M5 gate below. Debug builds install
as Galavant Dev, on CloudKit Development.

**Standing rule (schema deploy before TestFlight):** a build that adds a synced table or column, or first writes one,
goes out only after it's imported to Development with `cktool` and the schema is deployed to Production (jon-platform
`docs/ios/persistence-and-sync.md` § Adding a synced table or column). A development build isn't enough: it creates only
the fields its rows fill. `testflight`'s schema gate refuses to archive unless Development and Production match, but it
passes when both lack a field.

## Owed now

- **M5 real-device gate.** Phase 6 of `PROD-CUTOVER.md`. TestFlight on both phones, on Production:
  share acceptance passed (Wendy joined 2026-10-18). Still owed: two-way CloudKit changes (Wendy creates, edits and
  deletes; Jon sees it, and back), image/BLOB round-trips, pinned-reservation behavior.
  Checklist: `docs/milestones/archive/M5-EXECUTION.md`. (The old "manual Calendar export on both devices"
  check was dropped per ADR-0034.) The image round trip also closes ADR-0009 §4's M4 BLOB check, whose
  one-way half passed 2026-10-08 when the fresh iPad pulled the library's images from Production.
- **Sync failure status and retry.** On both phones and the iPad, Settings → Sync reads "Up to date" on
  the real library (any count here is a finding: report it, don't retry it away). Then, in Airplane
  mode, edit an idea and wait past 30 minutes: the row reads "1 item hasn't synced" and the detail
  names the idea. Turn the network back on: it uploads and returns to "Up to date", with or without
  Retry. The not-applied count is zero, or the detail says what's stuck.
- **iCloud identity readings (ADR-0051 Slice 0), Wendy's phone:** Jon's phone (Production and Galavant Dev) was read 2026-12-13 and is recorded in ADR-0051. Still owed: on Wendy's phone, TestFlight → Settings → Planners → iCloud identity → Copy → send it to the architect. Wendy only reads; nothing here changes the share.
- **Launch-lock crash (`launch-lock-suspension`), the device half.** TestFlight, your iPhone and Wendy's. Leave Galavant in the background for several minutes while Wendy edits a trip, then open it → her edit arrives within a few seconds, and Settings → Sync reads "Up to date". Make an edit and leave at once → it reaches her phone without your reopening. Share two places in a row from the share sheet → both save. If Galavant ever closes by itself right after you open it → tell the architect (Console's "Bootstrap expired and database setup was interrupted" is expected only on a launch in the background). The files half is read: `testflight --feedback` on 2026-12-12 shows no crash since 2026-11-08.
- **Chat access, one pass (`chat-access` S2–S4, `hand-off-purposes`, Chat also said).** TestFlight, iPad and your iPhone, then Wendy's phone. (The helper was reinstalled and the plugin refreshed on 2026-12-13.) On the iPhone, a trip → AI → Hand off → Get Recommendations → paste the brief into a ChatGPT chat and ask it to stage options → ChatGPT asks first, then a From Chat row reaches both devices with the trip name, the count, and a badge on Evaluate. On the iPad, tap it → the options are under Consider. Stage a second round from the same chat → it joins the same set, no duplicates. On Wendy's phone → the options are under Consider, and her Evaluate has no From Chat section. AI → Hand off → Summarize Conversation → paste the brief into a planning chat and have it stage the seed → tap the row → seed review opens; Import → the row goes, and the trip has its founding document and stays. In a new chat with no brief, give a made-up trip UUID with no GV-HANDOFF token and ask it to stage → refused, and it's sent to `list_trips`. Paste a reply wrapped as `{"summary": …, "places": […]}` → the review shows **Chat also said**; **Save to Trip Documents** → the document appears on the other device.
- **Plan snapshot (`plan-snapshot`).** On the iPad, TestFlight build, on Eastern France and then Bavaria/Dolemites. Flick the whole-trip itinerary from top to bottom and back: it keeps moving and never locks up. Tap a stay label, a day chip, then All: no freeze, and the list lands where it should. Rows still show what they did: sequence numbers, connectors filling in their times, the "N options" title and controls on an alternatives stop, and the warning triangle on a home base that overlaps another stay. Under a day lens, drag an Anytime stop to a new position and it stays there. From a stop's menu, use Move Earlier and Move Later: they're disabled on the first and last Anytime stop and update after a move, and VoiceOver's actions on the row agree. Rename a stop's idea: the itinerary shows the new name without reopening. Edit a stop on Wendy's phone: it arrives without reopening. Change the trip's length: days appear or go. If either trip still hitches, record a Time Profiler trace on a Dev build and send it to the architect. Don't add scroll tracking to test it.
- **Filling slots from the guide, the data half (`guide-slot-filling`).** TestFlight, iPad, then your iPhone or Wendy's phone, on a real upcoming trip. In the Guide's Dining strip, open a restaurant → Add to Trip → an open lunch → the trip's itinerary shows it that day, and so does the other device. Add a second restaurant to the same slot → "2 options" on both devices, and the route doesn't change. Take them out again if you don't want them.
- **Trips match on every device (after the 2026-11-07 schema deploy).** `trips.visitedRolledUpAt`, `calendarPlanRepairs.resolvedAt` and `ideaEvaluations.lastVerifiedAt` were missing from both CloudKit environments until 2026-11-07, so TestFlight 0.2.0-486 and later may have blocked some `Trip` saves before then, and those edits sync only when the trip next changes. On the iPad, both iPhones → each trip's title, dates and stays read the same everywhere. Re-save any trip that differs, from the device with the right version → the others match.
- **M7 calendar dogfood** (ADR-0034, still *proposed*; ADR-0041 amendments implemented, pending device
  verification). TestFlight, iPhone and iPad, a shared iCloud calendar → the steps are the run sheet's sitting 4 (from
  [`M7-DOGFOOD.md`](milestones/archive/M7-DOGFOOD.md) Parts 1–3, without Part 3 E). When it passes, ADR-0034 flips
  to accepted.
- **day-design-writes-in-place:** On TestFlight, use an iPad and the other phone with a scratch trip of five dated days: set a summary on every day and zones on days 2 and 4 on iPad → both appear on phone; drag day 1 to day 4 → summaries and zones follow the same content on phone; change one summary and clear another → both changes appear on phone; open Settings → Sync on both → Up to date and zero not-applied records; compare every summary and time zone for Eastern France and Bavaria/Dolomites on both devices → report any differences. ([brief](efforts/archive/day-design-writes-in-place.md))
- **handoff-menu-adoption:** TestFlight, iPad then iPhone, on a trip: Open the AI menu → it shows AI with sparkles and the other trailing toolbar items remain. Open Hand off → both Get Recommendations and Summarize Conversation appear. Tap Ask now → chat opens and the item shows a checkmark; tap it again → chat closes. ([brief](efforts/archive/handoff-menu-adoption.md))
- **hours-refresh-fills-weekly-grid:** TestFlight, iPad. Open the idea from the 2026-12-13 screenshot → Edit → Refresh hours → Weekly hours fills Wednesday–Sunday with lunch and Monday–Sunday with the afternoon and dinner sittings, without closing the form. Hand-edit one weekday, Save, Edit again → Refresh hours asks first; Cancel keeps your edit. ([brief](efforts/archive/hours-refresh-fills-weekly-grid.md))
- **sync-check-says-why:** TestFlight, your iPhone. Settings → Sync. If the row reads “Couldn’t check sync” → tap it → the Details line shows the whole error → Copy → send it to the architect. If it reads “Up to date”, say so. ([brief](efforts/archive/sync-check-says-why.md))
- **booking-calendar-reminder:** TestFlight, iPad then your iPhone. Open a trip → To Book → an Opens later dinner (set Booking opens to 35 minutes from now if none has one) → Add to Calendar → the editor shows Book <restaurant> at the opening in the restaurant time zone, with the booking link and alerts 30 minutes before and at the time → choose the shared calendar → Add → the event appears in Calendar on your iPhone and its alert fires → Reconcile Calendar on that trip shows nothing for it → Settings has no Booking reminders section → delete the test event. Judge whether 30 minutes is the right lead. ([brief](efforts/archive/booking-calendar-reminder.md))
- **CloudSyncKit SQLiteData upgrade:** Before installing the new build on Jon’s iPhone, record trip, idea, and booking counts. After launch, Settings → Sync reads Up to date and the counts match; an edit made on the phone appears on another device. ([Galavant #288](https://github.com/jonphillips/galavant/pull/288))
- **A wider dossier panel (`dossier-panel-width`).** (feel) On the iPad, TestFlight build. Open the Region guide and tap a card: the panel is visibly wider, and its name and Edit fit on one line. Tap a pin at the right of the map: it sits clear of the panel. Do the same in Ideas. **Then judge:** is it the right width, or should it go to 430? ([brief](efforts/archive/dossier-panel-width.md))
- **shared-package-adoption S1:** (risk) TestFlight, iPhone. Share a restaurant page link from Messages or Notes into Galavant → the capture sheet shows the place; share the same page from Safari → it captures as before. ([brief](efforts/archive/shared-package-adoption.md))
- **shared-package-adoption S2:** (risk) TestFlight, iPhone. Share a place from Apple Maps into Galavant → it captures with its name and pin; in a trip, search for a place by name → results match Apple Maps. ([brief](efforts/archive/shared-package-adoption.md))

## Held

Ops steps, run before the gates that need them.

None.

## Run sheet

The gates above as four sittings, rewritten 2026-12-12 after jon-platform's device-pass triage
([2026-12-12-device-pass-triage.md](../../jon-platform/docs/reviews/2026-12-12-device-pass-triage.md)), against `main`
at 15de9e4. Each step ends with the gates it serves, and a gate clears once every step that names it passes. Report a
sitting as "all pass", or give the step numbers that didn't, with a screenshot. Steps are paragraphs, not a list, so
`jon-todo` counts only the gates.

**Already done:** Production's schema matches Development (checked 2026-12-09), and TestFlight 0.2.0 (576) is current.
Install it on the iPad, your iPhone and Wendy's phone first.

### 1 · Your iPhone and the iPad (about 45 minutes)

**1.1** Finding 2026-12-13: your iPhone read **Sync error**, "Couldn't check which records have synced."
`sync-check-says-why` makes it show the real error; rerun 1.1 and 1.6–1.7 after it ships. On the iPad and your iPhone,
Settings → Sync → "Up to date". Any count is a finding: screenshot it, and don't
retry it away. *(Sync failure status and retry)*

**1.2** Retired 2026-12-13: booking reminders become a Calendar event you add (ADR-0056 D11), and that slice brings
its own gate. *(booking-opens S2, retired)*

**1.3** Done 2026-12-13 (your phone, Production and Galavant Dev). *(iCloud identity readings)*

**1.4** Passed 2026-12-13. *(backup-variant)*

**1.5** On the iPad, Eastern France → flick the whole-trip itinerary top to bottom and back → it never locks up. Tap
a stay label, a day chip, then All → no freeze, and the list lands where it should. Rows show sequence numbers,
connector times, the "N options" controls, and the overlap triangle. Under a day lens, drag an Anytime stop → it stays;
Move Earlier and Move Later are disabled at the ends. Rename a stop's idea → the itinerary shows it without
reopening. Lengthen the trip and shorten it back → days appear and go. Flick Bavaria/Dolemites too. If either hitches,
record a Time Profiler trace on a Dev build. *(Plan snapshot)*

**1.6** Put the iPhone in Airplane mode, edit an idea on it, and leave it. *(Sync failure status and retry)*

**1.7** At least 30 minutes later → the iPhone's Settings → Sync reads "1 item hasn't synced", naming the idea. Turn
the network back on → "Up to date", with or without Retry; the not-applied count is zero, or the detail says what's
stuck. *(Sync failure status and retry)*

### 2 · ChatGPT (about 30 minutes)

**2.1** Run **Chat access, one pass** as written above, up to Wendy's phone; her part is 3.6. *(Chat access, one pass)*

### 3 · With Wendy (both phones side by side, about 30 minutes)

**3.1** On her phone, Settings → Sync → "Up to date". Each trip's title, dates and stays read the same on her phone,
yours and the iPad; re-save any that differ from the device with the right version. *(Sync failure status and retry,
Trips match on every device)*

**3.2** She creates an idea, edits it, and deletes another → each shows on your phone; you do the same → each shows on
hers. She adds a header image to an idea → it shows on yours; one you add shows on hers. On a dated trip, pin a dated
reservation and move the trip's start date → it keeps its calendar date on both phones; move the start back. *(M5
real-device gate)*

**3.3** Run **Launch-lock crash, the device half** as written above. *(Launch-lock crash)*

**3.4** With a trip's itinerary open on your phone, she edits a stop → it arrives without reopening. *(Plan snapshot)*

**3.5** Run **Filling slots from the guide, the data half** with her phone as the other device. *(Filling slots
from the guide)*

**3.6** The options staged in sitting 2 are under Consider on her phone, and her Evaluate has no From Chat section.
Then Settings → Planners → iCloud identity → **Copy** on her phone → send it to the architect. She only reads.
*(Chat access, one pass; iCloud identity readings)*

**3.7** When `day-design-writes-in-place` lands, its gate belongs in this sitting too: it checks day summaries and
time zones reach her phone after a day drag.

### 4 · The calendar (iPhone and iPad, about 75 minutes)

Use a shared iCloud calendar you both see, not On My iPhone, and a dated scratch trip with a region in Central
Europe, say Rome next month. Name the test events so Wendy knows to ignore them, and delete them at the end. On the
iPhone, the trip → **Reconcile Calendar** → allow Full access → choose that calendar under Calendar to Read.
*(every step here: M7 calendar dogfood)*

**4.1** In Calendar, add "Call Tax Advisor", Day 2, 10:00–11:00, no location → Refresh → it's under No Itinerary
Match, and a clock row shows on Day 2 in the itinerary and the day lens, not as an idea or pin. Rename it "Call
Accountant" at 13:00–14:00 → the same row updates. Move it to Day 3 at 09:00 → it moves, still one row. Move it two
weeks past the trip → it leaves the itinerary and stays in Calendar; move it back → it returns on the right day.

**4.2** Add an all-day "Tax filing deadline" on Day 1, and a timed 10:00 event shown as Free → the all-day row is at
the top of Day 1, and the free one reads "Marked free in Calendar". Add a daily all-day "Morning check-in" across the
trip → one row a day; give the series a time → one timed row a day, no all-day leftovers.

**4.3** Add an event named for a restaurant already on Day 2, with its location → it links to that stop and makes
no No Itinerary Match row. Delete "Call Accountant" in Calendar → Refresh → its row goes, with no keep-or-remove
question.

**4.4** On the iPhone add "Dentist 15:00" → Refresh; on the iPad, the same sheet → Refresh → exactly one Dentist row.
Delete it on the iPhone → Refresh both → gone on both. Force-quit and relaunch → the constraints are still there.

**4.5** Set Galavant's calendar access below Full in iOS Settings → the sheet says Full access is unavailable and
nothing was deleted, and the constraints stay; restore it → they're back. Deselect the calendar → the "Select the one
shared calendar" prompt, no deletions. An event on another calendar → it doesn't appear.

**4.6** On the 4.3 linked reservation: change its time the same day → the stop's time updates, with no Plan Repair.
Move it to another trip day → the stop moves on its own, shows as a linked match rather than No Itinerary Match, and
a Plan Repair at the top of the sheet offers **Mark Repair Resolved**. Tap it → a green Resolved that survives Refresh,
a relaunch, and the iPad. Move the event past the trip's end → the stop stays put, a Plan Repair says it moved
outside the trip, and there's no separate "Moved Outside This Trip" section. If it's easy, open the Start Day panel
→ "Calendar anchors suggest …", and a second reservation implying a different Day 1 → "disagree", listing each; the
start never moves by itself.

**4.7** An event titled exactly like one stop, whose Maps lookup finds nothing → High-Confidence. A title matching two
stops → Potential Match until you pick one. **Link** → the stop follows Calendar; **Unlink** → it returns to Anytime
on the same day, and Refresh doesn't relink; link and unlink once more. **Ignore** an unmatched event → it leaves the
proposals and itinerary, its Ignored row stays, and there's no "Reading shared calendars…" flash; **Un-ignore** → it
comes back at once. While one is ignored, revoke access or deselect the calendar → the Ignored row stays; restore,
then delete that event in Calendar and Refresh → only now may it go.

**4.8** A timed Eastern-time event (a flight, say) → its row shows its own clock, like "6:00P EDT–7:00P EDT". Add
the note "Bring the signed forms" to an unmatched event → Refresh → tap its row → a sheet with the title, time,
location and notes. Edit the note, Refresh → updated. A whitespace-only note → no notes control. (Skip Part 3 E: a
day's time zone moved to Shape Trip.)

**4.9** A real trip whose end date has passed → Reconcile Calendar → a last reconcile, then "Calendar Reconciliation
Frozen". Edit one of its Calendar events → Refresh → not applied. Its stops weren't marked visited by the freeze, and
the iPad reads it as frozen too. Then delete the test events and the scratch trip. When 4.1–4.9 pass, ADR-0034 flips
to accepted.
