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

- **M5 real-device gate.** (risk) Phase 6 of PROD-CUTOVER.md. TestFlight on your phone and Wendy's, on Production. Wendy creates an idea, edits it, and deletes another → each shows on your phone; you do the same → each shows on hers. She adds a header image to an idea → it shows on yours; one you add shows on hers. The image round trip also closes ADR-0009 §4's M4 BLOB check.
- **Sync failure status and retry (with `sync-check-says-why`).** (risk) TestFlight. On both phones and the iPad, Settings → Sync reads "Up to date" on
  the real library (any count here is a finding: report it, don't retry it away). If your iPhone reads “Couldn’t check sync” → tap it → the Details line shows the whole error → Copy → send it to the architect. Then, in Airplane
  mode, edit an idea and wait past 30 minutes: the row reads "1 item hasn't synced" and the detail
  names the idea. Turn the network back on: it uploads and returns to "Up to date", with or without
  Retry. The not-applied count is zero, or the detail says what's stuck.
- **iCloud identity readings (ADR-0051 Slice 0), Wendy's phone:** (risk) Jon's phone (Production and Galavant Dev) was read 2026-12-13 and is recorded in ADR-0051. Still owed: on Wendy's phone, TestFlight → Settings → Planners → iCloud identity → Copy → send it to the architect. Wendy only reads; nothing here changes the share.
- **Launch-lock crash (`launch-lock-suspension`), the device half.** (risk) TestFlight, your iPhone and Wendy's. Leave Galavant in the background for several minutes while Wendy edits a trip, then open it → her edit arrives within a few seconds, and Settings → Sync reads "Up to date". Make an edit and leave at once → it reaches her phone without your reopening. Share two places in a row from the share sheet → both save. If Galavant ever closes by itself right after you open it → tell the architect (Console's "Bootstrap expired and database setup was interrupted" is expected only on a launch in the background). The files half is read: `testflight --feedback` on 2026-12-12 shows no crash since 2026-11-08.
- **Chat access, one pass (chat-access S2–S4, hand-off-purposes).** (risk) TestFlight, your iPhone and the iPad, then Wendy's phone. On the iPhone, a trip → AI → Hand off → Get Recommendations → paste the brief into a ChatGPT chat and ask it to stage options → ChatGPT asks first, then a From Chat row appears on the iPad too → tap it → the options are under Consider. On Wendy's phone → the same options are under Consider. AI → Hand off → Summarize Conversation → paste the brief into a planning chat and have it stage the seed → tap the row → Import → the trip has its founding document. Paste a reply with a summary as well as places → Save to Trip Documents → the document appears on the other device.
- **Plan snapshot (plan-snapshot).** (risk) TestFlight, iPad, on Eastern France and then Bavaria/Dolomites. Flick the whole-trip itinerary top to bottom and back → it keeps moving and never locks up. Tap a stay label, a day chip, then All → no freeze, and the list lands where it should. With VoiceOver on, a stop's actions include Move Earlier and Move Later. With the itinerary open, Wendy edits a stop on her phone → it arrives without reopening. If either trip hitches, record a Time Profiler trace on a Dev build and send it to the architect.
- **Filling slots from the guide (guide-slot-filling).** (risk) TestFlight, iPad, then your iPhone or Wendy's phone, on a real upcoming trip. In the Guide's Dining strip, add two restaurants to the same open lunch → the other device shows "2 options" for that lunch. Take them out again if you don't want them.
- **Trips match on every device (after the 2026-11-07 schema deploy).** (risk) `trips.visitedRolledUpAt`, `calendarPlanRepairs.resolvedAt` and `ideaEvaluations.lastVerifiedAt` were missing from both CloudKit environments until 2026-11-07, so TestFlight 0.2.0-486 and later may have blocked some `Trip` saves before then, and those edits sync only when the trip next changes. On the iPad, both iPhones → each trip's title, dates and stays read the same everywhere. For Eastern France and Bavaria/Dolomites, so do every day's summary and time zone. Re-save any trip that differs, from the device with the right version → the others match.
- **M7 calendar dogfood** (risk) (ADR-0034, still *proposed*). TestFlight, iPhone and iPad, a shared iCloud calendar you both see and a dated scratch trip; name the test events so Wendy ignores them, and delete them at the end. On the iPhone, the trip → Reconcile Calendar → allow Full access → choose that calendar. In Calendar add "Call Tax Advisor" on Day 2 at 10:00 → Refresh → it's under No Itinerary Match, and a clock row shows on Day 2. Add an event named for a restaurant already on Day 2, with its location → it links to that stop. Move that event to Day 3 → a Plan Repair → Mark Repair Resolved → Resolved on the iPad too. Add "Dentist 15:00" → Refresh on the iPhone, then on the iPad → exactly one Dentist row; delete it in Calendar → Refresh both → gone on both. Ignore "Call Tax Advisor" → it leaves the itinerary with no "Reading shared calendars…" flash. Set Galavant's calendar access below Full in iOS Settings → the sheet says Full access is unavailable, and the constraints stay. When this passes, ADR-0034 flips to accepted.
- **handoff-menu-adoption:** (feel) TestFlight, iPad then iPhone, on a trip: Open the AI menu → it shows AI with sparkles and the other trailing toolbar items remain. Open Hand off → both Get Recommendations and Summarize Conversation appear. Tap Ask now → chat opens and the item shows a checkmark; tap it again → chat closes. ([brief](efforts/archive/handoff-menu-adoption.md))
- **booking-calendar-reminder:** (risk) TestFlight, iPad then your iPhone. Open a trip → To Book → an Opens later dinner (set Booking opens to 35 minutes from now if none has one) → Add to Calendar → choose the shared calendar → Add → the event appears in Calendar on your iPhone, and its alert fires → delete the test event. Judge whether 30 minutes is the right lead. ([brief](efforts/archive/booking-calendar-reminder.md))
- **A wider dossier panel (`dossier-panel-width`).** (feel) On the iPad, TestFlight build. Open the Region guide and tap a card: the panel is visibly wider, and its name and Edit fit on one line. Tap a pin at the right of the map: it sits clear of the panel. Do the same in Ideas. **Then judge:** is it the right width, or should it go to 430? ([brief](efforts/archive/dossier-panel-width.md))
- **shared-package-adoption:** (risk) TestFlight, iPhone. Share L’Artusi’s website from Messages or Notes into Galavant → the capture sheet shows the place, and the name keeps its apostrophe; share the same page from Safari → it captures the same. Share a place from Apple Maps → it captures with its name and pin. In a trip, search for a place by name → results match Apple Maps. ([brief](efforts/archive/shared-package-adoption.md))
- **booking-date-follows-the-meal:** (risk) After the schema deploy, TestFlight on the iPad and your iPhone: in a dated trip, open a to-book dinner with a Chat booking rule → tap Use → the card shows the opening date. Move the dinner two days earlier → its ticket turns orange and the card shows old and new dates. Tap Update on the iPad → the iPhone shows the new date without a flag. In Vail, Mountain Standard’s To Book row offers a date from Chat’s note. Tap Add to Calendar on the card → Apple’s editor opens at the new date → Cancel. Judge whether the toolbar count reads clearly. ([brief](efforts/archive/booking-date-follows-the-meal.md))
- **forms-save-what-changed, one PR:** (risk) On TestFlight, open a booked dinner editor on the iPad → editor stays open. Add a confirmation number on the iPhone → wait for it to appear on the iPad itinerary or a minute to pass. Type a note and Save on the iPad → both devices show the note and confirmation number. ([brief](efforts/archive/forms-save-what-changed.md))
- **one-row-per-slot:** (risk) TestFlight, iPad and Wendy's phone, a scratch trip of five dated days. On the iPad, set a summary on every day and zones on days 2 and 4 → both appear on her phone. Put her phone in Airplane mode. On the iPad, set days 1–2 to one region in Shape Trip; on her phone, set days 4–5 to another. Turn the network back on → within a minute both devices show the same region on every day. Drag day 1 to day 4 on the iPad → the summaries, zones and regions follow on her phone. Give day 1 a region on the iPad → both devices agree again. Settings → Sync on both → Up to date and zero not-applied records. ([brief](efforts/archive/one-row-per-slot.md); the summaries and zones are from [day-design-writes-in-place](efforts/archive/day-design-writes-in-place.md))
- **capture-and-calendar-fixes:** (risk) TestFlight on both phones: open Settings → Travel Party → Wendy sees Shared by Jon and no Share button; Jon still has the button, and it opens the sharing sheet. Export a dated trip with an Anytime stop twice on Jon’s iPhone → the event covers one day. ([brief](efforts/archive/capture-and-calendar-fixes.md))
- **enrichment-duplicates-cleanup:** (risk) Before updating, open Galavant on your iPhone and iPad and wait until Settings → Sync says "Up to date" on both. On the iPhone, make a backup in Settings, write down its trip, idea and booking counts, and find an idea with doubled photos. Install the build on your iPhone, then the iPad → that idea shows each photo once with the same cover and its ratings once, the iPhone's counts match, and Settings → Sync returns to "Up to date" on both. Edit an idea on the iPhone → it appears on the iPad. ([brief](efforts/archive/enrichment-duplicates-cleanup.md); the counts and the edit are from [#288](https://github.com/jonphillips/galavant/pull/288))

## Held

Ops steps, run before the gates that need them.

None.

## Run sheet

The gates above in the order that saves the most time, as four sittings (updated 2026-12-27; it needs a TestFlight
build newer than 0.2.0-603, which has none of #305–#309). Each step names a gate to run as written above, and says only what the
order changes. Report a sitting as "all pass", or give the step numbers that didn't, with a screenshot. Steps are
paragraphs, not a list, so `jon-todo` counts only the gates.

### 1 · Your iPhone and the iPad (about an hour)

**1.1** Run **enrichment-duplicates-cleanup**, which starts before you update and does the updating. Then update Wendy's
phone. *(enrichment-duplicates-cleanup; Sync failure status and retry)*

**1.2** Run **forms-save-what-changed** and **booking-date-follows-the-meal** on the iPad and your iPhone.
*(forms-save-what-changed; booking-date-follows-the-meal)*

**1.3** Run **booking-calendar-reminder** up to Add. With the opening 35 minutes away, the first alert fires about 5
minutes after you add it, and the second at the opening, so leave the test event until both have. Do this before 1.5,
which takes the iPhone offline. *(booking-calendar-reminder)*

**1.4** On the iPhone, run **shared-package-adoption**, then the export step of **capture-and-calendar-fixes**.
*(shared-package-adoption; capture-and-calendar-fixes)*

**1.5** Put the iPhone in Airplane mode, edit an idea on it, and leave it for 30 minutes. *(Sync failure status and
retry)*

**1.6** On the iPad, run **Plan snapshot**, except Wendy's edit, which is 4.4. *(Plan snapshot)*

**1.7** Still on the iPad, look at the AI menu (**handoff-menu-adoption**) and the dossier panel (**A wider dossier
panel**). The AI menu needs a look on the iPhone too. *(handoff-menu-adoption; A wider dossier panel)*

**1.8** After the 30 minutes, the iPhone's Settings → Sync reads "1 item hasn't synced" and names the idea. Turn the
network back on → "Up to date". *(Sync failure status and retry)*

### 2 · ChatGPT (about 30 minutes)

**2.1** Run **Chat access, one pass**, except Wendy's phone, which is 4.6. *(Chat access, one pass)*

### 3 · The calendar (iPhone and iPad, about 15 minutes)

**3.1** Run **M7 calendar dogfood**. When it passes, ADR-0034 flips to accepted. *(M7 calendar dogfood)*

### 4 · With Wendy (both phones and the iPad, about 50 minutes)

**4.1** On her phone, Settings → Sync → "Up to date". Check Settings → Travel Party on both phones. Then run **Trips
match on every device**. *(Sync failure status and retry; capture-and-calendar-fixes; Trips match on every device)*

**4.2** Run **M5 real-device gate**. *(M5 real-device gate)*

**4.3** Run **Launch-lock crash, the device half**. *(Launch-lock crash)*

**4.4** With a trip's itinerary open on the iPad, she edits a stop → it arrives without reopening. *(Plan snapshot)*

**4.5** Run **Filling slots from the guide** and **one-row-per-slot** with her phone as the other device.
*(Filling slots from the guide; one-row-per-slot)*

**4.6** The options staged in sitting 2 are under Consider on her phone. Then run **iCloud identity readings**; she only
reads. *(Chat access, one pass; iCloud identity readings)*
