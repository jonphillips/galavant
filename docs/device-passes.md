# Device passes & held gates

Jon's checklist: real-device passes owed by merged work, plus held ops steps and decision gates. `NEXT_UP.md`'s
**Owed** line points here. The executor never reads this file; it only appends its own gate through `closeout`.

- **Adding:** `closeout` puts a new gate at the end of **Owed now**, so that list runs oldest to newest. Don't add
  at the top. A gate written before its work lands goes in **Held**.
- **Clearing:** when a pass clears, the architect or Jon deletes its line and adds a note to `DONE-LOG.md`. Telling
  the architect what cleared is enough.
- **Held:** waiting on an ops step or on other work. Move a line to **Owed now** when it can be run.
- **Older:** nothing new goes here. These predate 2026-10-30, and some may no longer apply, so each one gets run, or
  retired by Jon.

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
- **Chat also said.** TestFlight, iPad then iPhone. Paste a recommendation reply that wraps its places in `{"summary": …, "places": […]}` → the review shows **Chat also said** with the summary. **Save to Trip Documents** → the document appears on the other device. In **Ruled out**, **Find on Map** on an unresolved row → the place joins the Ideas pool and the row stays ruled out.
- **Visited roll-up.** Open the app with a past trip in the library: its scheduled, not-skipped places
  show Visited in Ideas, and its itinerary still shows every stop. Clear Visited on one of them, relaunch
  on both devices, and it stays cleared.
- **iCloud identity readings (ADR-0051 Slice 0), on Jon's phone and on Wendy's:** TestFlight 0.2.0-486 and later carry the readout. Settings → Planners → iCloud identity → Copy, and send both readings to the architect, who records OQ1–OQ3 in ADR-0051. Plus one reading from Galavant Dev on Jon's phone, for OQ3. Wendy only reads; nothing here changes the share.
- **Planning chrome alignment (PR 189), on the iPad:** open a dated trip with the chat inspector
  open, and check that every trailing toolbar item is there, including the AI menu. AI →
  Paste with an empty clipboard shows a warning, not nothing. Day 1 and day 6 pins and routes are
  clearly different colors on the map in light and dark mode. List sequence badges are neutral and
  readable. This replaces the brief's simulator-screenshot criteria, which were struck in the PR 189
  review. (The hero no longer collapses: see **Itinerary scroll freeze** below.)
- **Stay-grouped day lens (iPad):** on the Eastern France trip, check the one-strip layout and
  stay/day grouping; repeat on a trip with an unstayed arrival day. Confirm stay and day selection
  filter the canvas as expected and VoiceOver announces the full stay and date labels.
- **Stay-tap freeze (`stay-tap-freeze`).** On iPad and iPhone, tap each stay label on the Eastern France trip, then a day, then All: no freeze, no header flicker, and the list lands on the stay's first day. Check the selected stay label too: if its fill still renders dark rather than matching the selected day chip, that's a separate styling bug (brief § 4) to send back.
- **Launch-lock crash (`launch-lock-suspension`).** After the TestFlight build that carries it: no unexplained `0xdead10cc` in `testflight --feedback` over a week of normal use, including background pushes from Wendy's edits. If one appears, read the last expiration log line before it: `busy` is the accepted case, and `suspended` or no line at all is a question to raise. Send the architect a rough count of `busy` against `suspended` too. Leave Galavant in the background for several minutes while Wendy edits a trip, then open it: her edit arrives within a few seconds, and Settings → Sync reads "Up to date". Make an edit and leave at once: it reaches the other device without reopening. Two shares in a row from the share sheet both save. If Galavant ever closes by itself right after you open it, look in Console for "Bootstrap expired and database setup was interrupted". That clean exit won't show up as a crash in `testflight --feedback`. It's only expected on a launch in the background, so seeing it on a launch you started yourself is a question to raise, and so is a close with no such line. Read the bootstrap timings from Console (`migrate` and `makeSyncEngine`) and send them to the architect; if trigger setup is a large share, that's a question to raise.
- **Hand off purposes (`hand-off-purposes`).** On a trip, the toolbar menu reads AI with `sparkles`, and the three items show different icons. The Ideas toolbar has no Discuss, and its other items are all still there on iPad. Hand off → Summarize Conversation opens "Hand off · Summarize Conversation" and its brief copies. Copy a seed reply's JSON object alone (no `GV-SEED` line, no token) and tap the toolbar Paste: seed review opens with a "No GV-SEED line" note. A full reply with its token goes back into the session it came from. Candidate JSON through the same Paste still lands in candidate review. The Ideas list has no Seed from Conversation row.
- **Chat access round trip (`chat-access` S2).** On the iPhone, Hand off → Get Recommendations, and paste the brief into a ChatGPT chat outside any Project. Ask for options and tell it to stage them: ChatGPT asks first, then a From Chat row reaches both devices with the trip name, the count, and a badge on Evaluate. On the iPad, tap it: the workspace opens on the set, and the options are under Consider. Tap back to Evaluate: the From Chat row is gone and the set is in the queue with the right count. Stage a second round from the same chat and tap it: they join the same set with no duplicates. Discard a third staged set: nothing changes on the trip. Right-click or long-press a staged row: Discard is there. Ask the chat to stage malformed JSON: it reports the error and nothing appears. On Wendy's phone, once the options sync, they appear under Consider, and Evaluate shows no From Chat section.
- **Chat access seeds (`chat-access` S3).** Reinstall the helper and refresh the connector. Paste the Hand off → Summarize Conversation brief into a planning chat and have it stage the seed. Tap the row in Evaluate and confirm the trip opens with seed review on iPad and iPhone. On iPhone, try with no trip open and with that trip already open. Dismiss the review and confirm the row stays. Tap again and import, then confirm the row goes. Repeat in a general chat that only mentioned some places and had no stays. Paste the same brief partway through, have it stage, then confirm the row arrives and commits. Tell the architect if ChatGPT had to resend or asked you to confirm twice so we can track when models drop the `GV-SEED` line. Verify a places-only seed without `GV-SEED` still opens through Paste. ([brief](efforts/archive/chat-access.md))
- **chat-access S4:** Reinstall the Galavant MCP helper; restart the tunnel and refresh the connector. Refresh updates export time and size. More backgrounding within 15 minutes writes nothing; background the app after 15 minutes and confirm the export time moves. Create a brand-new trip, then use Hand off and confirm its brief stages immediately. From a chat with a made-up trip UUID and no GV-HANDOFF token, confirm staging is rejected and the model is directed to list_trips. In a new ChatGPT chat with no brief, ask about a trip: it lists trips, reads one, reports the export's age and the right start date, and doesn't suggest places already ruled out. Stage options from that chat, and the row arrives in Evaluate. ([brief](efforts/archive/chat-access.md))
- **Taste notes (`taste-notes`).** TestFlight, iPhone and iPad (`tasteNotes` is on Production). Add a note about a saved restaurant, a note about a hotel you never saved (typed name), and a general note with no place → all three are in Settings → Taste Notes, and the first is also on that idea. Edit one. Delete that idea → the note stays and still names the place. Wendy's phone shows all three once they sync, and she can add her own. Copy a Get Recommendations brief → it carries the notes; Ask now and ChatGPT's `get_trip` see them too. **Import:** Settings → Taste Notes → Import from Conversation → Copy Prompt, run it in a real ChatGPT conversation about a restaurant or hotel, and paste the reply → nothing starts selected, summaries are labeled as ChatGPT's, and a place you've saved links to its idea. Keep some, edit one, and paste again → the kept ones read Already saved. Paste malformed text → a visible error, and nothing changes. **Then judge:** are the proposed notes worth keeping? ([brief](efforts/archive/taste-notes.md))
- **Itinerary scroll freeze (`itinerary-scroll-freeze`).** The hero and Add Ideas layout passed on the iPad's Eastern France trip on 2026-11-07. Still owed on the iPad: Bavaria/Dolemites scrolls too; tap a day chip, then a stay label: no freeze, and the list lands on the stay's first day; the Unsplash credit links still open. On the iPhone: the itinerary and day lens still scroll, with no hero. That pass was on a Dev build before the final cleanup, so run these on the TestFlight build.
- **Plan snapshot (`plan-snapshot`).** On the iPad, TestFlight build, on Eastern France and then Bavaria/Dolemites. Flick the whole-trip itinerary from top to bottom and back: it keeps moving and never locks up. Tap a stay label, a day chip, then All: no freeze, and the list lands where it should. Rows still show what they did: sequence numbers, connectors filling in their times, the "N options" title and controls on an alternatives stop, and the warning triangle on a home base that overlaps another stay. Under a day lens, drag an Anytime stop to a new position and it stays there. From a stop's menu, use Move Earlier and Move Later: they're disabled on the first and last Anytime stop and update after a move, and VoiceOver's actions on the row agree. Rename a stop's idea: the itinerary shows the new name without reopening. Edit a stop on Wendy's phone: it arrives without reopening. Change the trip's length: days appear or go. If either trip still hitches, record a Time Profiler trace on a Dev build and send it to the architect. Don't add scroll tracking to test it.
- **Idea dossier (`idea-dossier`).** On the iPad, then the iPhone, TestFlight build. In Ideas, tap a restaurant with a Michelin rating, photos, and a taste note: the dossier opens, not the editor, with the header photo sharp and the accolade, both of your interests, and the note above the fold. Tap a map pin: same dossier. (Where it opens on the iPad is now **Dossier over the map**'s check.) Tap a hotel: its notes lead. Set your interest from the dossier, and the Ideas row shows it after Back. Add a taste note from the dossier: it appears there and in Settings → Taste Notes. Tap Edit, change the description, and Save: the dossier shows the change. Open a photo from the strip: it shows full screen. In a trip, open a stop's info: the same dossier, with "On the Itinerary" and a sharp header. Ask Wendy to rate something you have open: her level arrives without reopening. ([brief](efforts/archive/idea-dossier.md))
- **Region guide (`region-guide`).** On the iPad, TestFlight build. In Ideas, pick a region you've collected restaurants in and tap Guide: it opens on Dining for that region. Sections follow the accolades as the guides wrote them, and unrated places sit last. Mark one Do Not Do from its dossier: it leaves All, and the Not for Me count goes up. Switch to Hotels: the cards lead with your notes. Try Want to Go and Noted. Tap a pin, then a card: the same dossier, with the map still beside it. Tap a restaurant on the map you haven't saved: the capture form opens. Then on the iPhone, open the guide and flip to the map. **Then judge it, and write the answers in the PR or to the architect:** Did you browse past what you came for? Are the sections the right cut, or would you rather group by area or by interest? Is Noted useful, or do you want a real Favorites? Should the Ideas list hide Do Not Do too? What did you reach for that isn't there? ([brief](efforts/archive/region-guide.md))
- **Dossier over the map (`guide-dossier-panel`).** On the iPad, TestFlight build. Open the Guide for a region with restaurants. Tap a card: the dossier floats over the right side of the map, and the list stays put. Tap three more cards, then a pin: each one swaps in with no back step. Pan the map with the panel open. Tap Edit, save, and close. Do the same in Ideas. On the iPhone, tap a card: a half-height sheet. Tap another card behind it: it swaps. Switch to the map with the sheet at half height, tap an Apple Maps place that isn't saved, then tap Add: its card opens, and then the capture form. Pull it up to full height, then close it. Open a stop from a trip and from Today: they look exactly as before. **Then judge:** Is the panel wide enough to read? Does it cover pins you wanted to see? ([brief](efforts/archive/guide-dossier-panel.md))
- **Trip lens (`guide-trip-lens`).** On the iPad, TestFlight build. Open the Guide on a region your next trip has days in. The strip shows those days' lunches and dinners, and matches the trip's itinerary: booked ones green, a slot with options amber with its count, open ones dashed. Cards on the trip say where. Switch to Hotels: the nights, with a stay spanning its nights and any night with no stay marked. Fold the strip, leave, and come back: still folded. Pick a region with no trip days: no strip. On the iPhone, the strip is a row of day cards. **Then judge:** Does the strip earn its height above the cards? Is anything you'd want to know about a day missing? ([brief](efforts/archive/guide-trip-lens.md))
- **Filling slots from the guide (`guide-slot-filling`).** On the iPad, TestFlight build, on a real upcoming trip. In the Guide's Dining strip, open a restaurant and Add to Trip: an open lunch. The cell fills, and the trip's itinerary shows it on that day. Add a second restaurant to that same slot: it reads "2 options", and the itinerary's route doesn't change. Tap the cell: both options, one Active. Make the other active, then take one out: the slot keeps the rest. Find a place closed one of your days: that row says why. On Hotels, give an open night a hotel with Stay here. Then on the iPhone, add one place from the sheet. Open the trip and check everything you did is there. **Then judge:** Did you plan meals here without going back to the trip? What did you still have to go back for? Do you want candidate hotels (ADR-0053 OQ5)? ([brief](efforts/archive/guide-slot-filling.md))
- **Day design (iPad, TestFlight build).** In Shape Trip, set a day’s region, time zone, and summary. Tap that day’s itinerary header and confirm Shape Trip opens on that day with the summary focused. The header shows the date, region, time zone, and summary without menus, and Add a stop is a small bordered button. In the guide’s meal lens, check that day summaries on iPad and iPhone. **Then judge:** Is each day’s design clear in both places? ([brief](efforts/archive/day-design-sheet.md))
- **On this trip (`trip-rationale-fields`).** Schema done 2026-11-08: the three `tripIdeas` rationale fields were imported to Development with `cktool` and deployed to Production, and the environments match. On the iPhone and iPad, TestFlight build. Open Erst (Manchester), and Visit, Why and Fit show in the guide's dossier, above Taste Notes, after the backfill. Import one new Chat candidate: all three show. Taste Notes sit at the bottom for an unvisited place and at the top for a visited one. Edit a stop on one phone: it reaches the other. **Then judge:** Is "On this trip" what you needed to choose between options? ([brief](efforts/archive/trip-rationale-fields.md))
- **day-reorder:** On device, drag a day in Shape Trip and verify its stops, summary, region, and time zone move while lodging stays with its nights; tap a day header and confirm Shape Trip scrolls to that day; verify booked-day locks and the refusal when dragging across a booked day; export the itinerary and confirm moved stop events update in place. ([brief](efforts/archive/day-reorder.md))
- **ideas-map-and-guide:** Ideas map and Guide (ideas-map-and-guide). On the iPad, TestFlight build. In Ideas, tap a pin: its row scrolls into view and tints, the dossier slides in, and the pin is bigger and accent-colored. Tap a row for an idea that is off the map: its pin pans into view, highlighted. Close the dossier: the pin goes back to normal. Open Guide: the trip pills, filter chips, and Filter / Define Region / Guide / Add buttons are gone. Tap a pin in the Guide and in the trip lens: the same highlight. Tap an open lunch, tap a place, and Put in: the slot fills and shows its option. Swipe another card in an open dinner and Put here. Then on the iPhone: tap a row, switch to the map, and its pin stands out. ([brief](efforts/archive/ideas-map-and-guide.md))
- **Ideas along the way (`route-ideas`).** On the iPad, TestFlight build, on the Eastern France trip. Select Wed 26 (the Beaune to Talloires transfer) and turn on Ideas Along the Way. Saved places near the line show as small pins, and ones already on the trip are green. Nothing far off the route shows. Tap one and Add to Wed 26: it becomes a numbered stop on the day, and the itinerary shows it. Switch to All: the layer and the toggle go away. **Then judge:** Is 15 km the right width? Did straight lines miss places on the actual roads? Do you want new stops slotted into route order? ([brief](efforts/archive/route-ideas.md))
- **Re-evaluate with Chat (`chat-reevaluation`).** First re-paste Galavant's project instructions into ChatGPT. On the iPad, TestFlight build. In one Chat conversation, ask for five ranked places for a trip and import them. Gold, silver and bronze show on the top three in Considering. Then ask Chat to re-rank: drop two, add one, and change the order. Paste it: the summary says "1 new · 3 updated · 2 no longer ranked". The medals follow the new order, the dossier's Why is the new text, and the two dropped places have no medal. Use This Place on a candidate that's already shortlisted: no Merge / Keep Both question, one row, and the notice. On the iPhone, the same medals show in Considering. **Then judge:** Did the re-rank do what you meant? Are the medals on the right rows, and the right size? Do you miss the old text when it's replaced. ([brief](efforts/archive/chat-reevaluation.md))
- **guide-deliberation:** On iPad TestFlight, open Sam Fender UK and tap Guide on a London day: confirm Dining opens with the trip lens, ranked Considering cards show medals, and Trips returns to the open trip. Set Michelin to Bib Gourmand and then Guide; confirm the row and Guide sections update, and that a hand-set star shares its section with a captured star. Repeat the day-header Guide action on iPhone. Judge whether the button crowds the header and whether the medals help or add noise. ([brief](efforts/archive/guide-deliberation.md))
- **rank-list-label:** Before TestFlight, Jon deploys the schema to Production (the architect imported tripIdeas.rationalePriorityList to Development with cktool on 2026-11-10; the Galavant MCP helper was reinstalled and its tunnel restarted the same day). On iPad TestFlight, import five ranked Soho Indian restaurants and Manchester hotels from one Chat conversation; confirm list names follow medals in Considering and the Guide, then judge scanability. Re-paste project instructions in ChatGPT and Claude first. ([brief](efforts/archive/rank-list-label.md))
- **guide-list-filter:** On the Sam Fender UK trip, confirm named lists appear only for places in the selected region and category; selecting Dim Sum shows its places in rank order, medals on open top-three choices and plain numbers after, filters the map, combines with Lunch · Open, and All places restores the guide. Judge whether list comparison is easier and the header placement is findable. ([brief](efforts/archive/guide-list-filter.md))
- **booking-opens S2:** On Jon’s iPhone TestFlight, enable Booking reminders and allow notifications. Set a dinner’s Booking opens to 35 minutes from now on the iPad. Confirm the alert arrives on iPhone with the app closed within about five minutes, and tapping it opens the trip’s To Book sheet. Mark another future reminder booked and confirm its pending request disappears. Judge whether 30 minutes is the right lead. ([brief](efforts/archive/booking-opens.md))
- **booking-opens S3:** Import ideas.bookingWindow with cktool, deploy it to Production before the TestFlight build, then on iPad or iPhone re-evaluate the Vail dinners in Chat and check Sweet Basil, another rule-backed dinner, and one dinner without a rule. ([brief](efforts/archive/booking-opens.md))
- **backup-variant:** Export a backup from Galavant Dev and confirm TestFlight Galavant refuses it; confirm a TestFlight Galavant backup still restores there. ([brief](efforts/archive/backup-variant.md))
- **release-on-request:** On the mini, run testflight-renew install (jon-platform always-on-mac.md Phase 2 step 8), then notify-test; it should alert Jon's phone (allow any prompt at the mini). From the iPad, use a Shortcuts Run Script Over SSH action with the iPad SSH key to run ~/code/jon-platform/scripts/testflight-renew request galavant. The shortcut should show Started galavant and an iMessage should report a released build. ([brief](efforts/archive/release-on-request.md))
- **Trips match on every device (after the 2026-11-07 schema deploy).** `trips.visitedRolledUpAt`, `calendarPlanRepairs.resolvedAt` and `ideaEvaluations.lastVerifiedAt` were missing from both CloudKit environments until 2026-11-07, so TestFlight 0.2.0-486 and later may have blocked some `Trip` saves before then, and those edits sync only when the trip next changes. On the iPad, both iPhones → each trip's title, dates and stays read the same everywhere. Re-save any trip that differs, from the device with the right version → the others match.

## Held

Nothing held.

## Older

- **M7 calendar dogfood** (ADR-0034, still *proposed*; ADR-0041 amendments implemented, pending
  device verification). Run Parts 1–3 of [`M7-DOGFOOD.md`](milestones/archive/M7-DOGFOOD.md) on device;
  when it passes, flip ADR-0034 to accepted. Skip Part 3 E: a day's time zone moved from the day header to
  Shape Trip, and **Day design** checks it.
- **Bounded-intelligence gates.** `docs/milestones/archive/M6-EXECUTION.md`: review chat's direct
  `create_idea` durable-write authority. A decision gate, not an implementation queue. (`TravelProfile`
  was decided 2026-10-08 and is queued as an effort: the ChatGPT briefs and in-app chat read it.)
- Re-copy the recommendation project instructions from Settings, confirm a "book ahead" hint seeds To book, and check the Today card on device.
- On a live trip day, check the Today map card's framing with and without location; confirm a preview day doesn't frame your position and that pin taps open the idea.
- With Today open on a live day across midnight (or a clock change), confirm the map keeps your position in frame on the new day.
- On one device, add a trip document and confirm it appears on the other after sync; delete the trip and confirm the document is removed.
- Rule out a place on one device and confirm it appears under Ruled out on the other.
- On a trip, AI → Hand off → Summarize Conversation → paste the brief into the Denmark conversation → paste the
  reply back → review → Import; check the founding document, stays, rings and Ruled out on iPhone
  and iPad.
- Seed the Denmark conversation into a trip that shares a few places with the pool: saved-idea matches
  badge correctly (including business-listing names), "Confirm Obvious Matches" resolves the expected
  rows, deferred places appear on the Ideas map, research notes show on resolved places, and Evaluate
  opens the leftovers.
- Move a linked trip event to another trip day in Calendar, run Reconcile Calendar, and confirm it
  shows as a linked match (not "No Itinerary Match") with the Plan Repair at the top of the sheet.
- **Settings → Library → Tags:** delete the unused demo tags; tag an idea and confirm the tag shows on
  its row; create the same tag name on iPhone and iPad (one offline) and confirm one tag remains after
  sync and opening Settings → Tags. Rename a tag onto an existing name (different case) and confirm
  the alert says it will merge before you save. SwiftUI may not refresh an alert message while you
  type, so if the note doesn't appear, say so.
- On iPad and iPhone, Ideas → Denmark: tap Food, then Food + Stay, then Other; confirm the list and
  map pins narrow together. Tap Scheduled, then Not scheduled. Switch to All and confirm the stage
  capsules disappear and the kind selection stays.
- **Travel profile on TestFlight:** edit the profile on one device and confirm it reaches the other;
  then run AI → Ask now and a recommendation brief and confirm the taste lines are in the prompt.
- On a device or simulator with no identity, open Settings → Taste Profile: the overlay section
  explains and links to Planners. Mark yourself **This is me**, go back, and the overlay field appears.

## Run sheet

The gates above, **Older** included, as seven sittings, written 2026-12-09 against `main` at 92e5c83. Each step
ends with the gates it serves, and a gate clears once every step that names it passes. Report a sitting as "all
pass", or give the step numbers that didn't, with a screenshot, plus the answers to any **Judge** in it. The architect
then deletes the cleared lines in a plan PR, with a DONE-LOG note. Steps are written as paragraphs, not a list, so
`jon-todo` counts only the gates. Gates are cited by their bold name; *Older ·* marks an **Older** line.

**Already done, so skip it in any gate above:** every "deploy … to Production" and "import with `cktool`" step. On
2026-12-09 the Production schema matched Development record for record, including `tasteNotes`,
`tripIdeas.rationalePriorityList`, `ideas.bookingWindow` and `trips.visitedRolledUpAt`. The build is current too:
TestFlight 0.2.0 (576) is `main` at 92e5c83, so nothing needs building. Chat Access's first-time setup is done on the
mini (the helper, the `galavant` tunnel, and an export from each device).

**Use scratch data where a step changes things.** Steps 2.5, 2.6, 3.4 and sitting 6 move days, add stops, import
seeds and freeze a trip. Put each change back afterwards, or use a scratch trip and delete it at the end.

### 1 · Before you start (the mini, then all three devices, about 15 minutes)

**1.1** On the mini, in `~/code/galavant` on an up-to-date `main`: `install-mcp-helper` → it ends with
`~/.local/bin/galavant-mcp` and the `galavant` tunnel ready. The helper there was built on 2026-11-26, before the
booking work. In ChatGPT, open the Galavant plugin's detail page → **Refresh**. *(every chat step in sitting 3)*

**1.2** Install TestFlight 0.2.0 (576) on the iPad, your iPhone and Wendy's phone. On each, Settings → Sync → "Up to
date" on the real library. Any count is a finding: screenshot it, and don't retry it away. *(Sync failure status and
retry)*

**1.3** On the iPad, Settings → AI → **Copy Project Instructions** → paste them over the ChatGPT project's
instructions, and the Claude project's. *(Re-evaluate with Chat, rank-list-label, booking-opens S3, Older · book
ahead)*

**1.4** On your iPhone, Settings → Booking reminders → turn on **Booking reminders on this device** and allow
notifications. On the iPad, set a to-book dinner's Booking opens to 35 minutes from now. Close Galavant on the
iPhone. The alert comes during sitting 2 (2.20). *(booking-opens S2)*

**1.5** The mini's release log shows the iPad's requests releasing builds, 576 among them, and Mac Health has the
release agent loaded. If an iMessage reported those builds, say so, and that's the pass. If none ever arrived: on
the mini, `testflight-renew notify-test --to <your handle>` → it reaches your phone (allow any prompt at the mini).
*(release-on-request)*

### 2 · The iPad alone (TestFlight, about 2 hours)

*The itinerary*

**2.1** Eastern France → the whole-trip itinerary. Flick from top to bottom and back → it keeps moving and never
locks up. Tap a day chip, a stay label, then All → no freeze, no header flicker, and the list lands on the stay's first
day. The selected stay label's fill matches the selected day chip (if it renders dark, screenshot it: that's a
separate styling bug). Rows show sequence numbers, connectors filling in their times, the "N options" title and
controls on an alternatives stop, and the warning triangle on a home base that overlaps another stay. The Unsplash
credit links open. Do the flick and the taps again on Bavaria/Dolemites. If either trip hitches, record a Time
Profiler trace on a Dev build and send it to the architect. *(Plan snapshot, Itinerary scroll freeze, Stay-tap
freeze)*

**2.2** Still on Eastern France: the day lens is one strip, grouped by stay and day, and choosing a stay or a day
filters the canvas. VoiceOver reads the full stay and date labels. Do the same on a trip with an unstayed arrival day.
Under a day lens, drag an Anytime stop to a new position → it stays there. From a stop's menu, Move Earlier and Move
Later are disabled on the first and last Anytime stop and update after a move, and VoiceOver's row actions agree.
*(Stay-grouped day lens, Plan snapshot)*

**2.3** Open a dated trip with the chat inspector open → every trailing toolbar item is there, including **AI** with
`sparkles`. AI holds Hand off (Get Recommendations, Summarize Conversation), Paste and Ask now, each with its own
icon. Hand off → Summarize Conversation opens "Hand off · Summarize Conversation", and its brief copies. With an
empty clipboard, AI → Paste shows a warning, not nothing. Day 1 and day 6 pins and routes are clearly different
colors in light and dark mode, and the list's sequence badges are neutral and readable. Ideas' toolbar has no
Discuss, its other items are all there, and the Ideas list has no Seed from Conversation row. *(Planning chrome
alignment, Hand off purposes)*

**2.4** Shape Trip → set a day's region, time zone and summary. Tap that day's header in the itinerary → Shape Trip
opens on that day with the summary focused. The header shows the date, region, time zone and summary without menus,
and Add a stop is a small bordered button. **Judge:** is each day's design clear? *(Day design, day-reorder)*

**2.5** In Shape Trip, drag a day → its stops, summary, region and time zone move with it, and lodging stays with
its nights. Drag across a booked day → refused, and a booked day won't move. Export the itinerary → the moved stops'
events update in place. Rename a stop's idea → the itinerary shows the new name without reopening. Lengthen the
trip, then shorten it → days appear and go. Put it all back. *(day-reorder, Plan snapshot)*

**2.6** Eastern France → Wed 26 (Beaune to Talloires) → turn on Ideas Along the Way → saved places near the line show
as small pins, ones already on the trip green, nothing far off. Tap one → Add to Wed 26 → it's a numbered stop on the
day. Switch to All → the layer and the toggle go. Remove the stop if you don't want it. **Judge:** is 15 km the right
width? Did straight lines miss places on the roads? Should new stops slot into route order? *(Ideas along the way)*

*Ideas, the dossier and the Guide*

**2.7** Ideas → tap a restaurant with a Michelin rating, photos and a taste note → its dossier, not the editor,
floats over the map's right side and the list stays put. The header photo is sharp, and the accolade, both your
interests and the note sit above the fold. Its row scrolls into view and tints, and its pin is bigger and
accent-colored. Tap three more rows, then a pin → each swaps in with no back step. Tap a row for an idea off the map
→ its pin pans into view, highlighted. Pan the map with the panel open. Tap a hotel → its notes lead. Set your
interest → the row shows it after you close. Add a taste note from the dossier → it's there and in Settings → Taste
Notes. **Edit** → change the description → Save → the dossier shows it. Open a photo from the strip → full screen.
Close the dossier → the pin goes back to normal. In a trip, open a stop's info → the same dossier, with "On the
Itinerary" and a sharp header. **Judge:** is the panel wide enough to read, and does it cover pins you wanted?
*(Idea dossier, Dossier over the map, ideas-map-and-guide)*

**2.8** Ideas → Denmark → tap Food, then Food + Stay, then Other → the list and map pins narrow together. Tap
Scheduled, then Not scheduled. Switch to All → the stage capsules go, and the kind selection stays. *(Older · Ideas
filters)*

**2.9** Ideas, with a past trip in the library → its scheduled, not-skipped places show Visited, and its itinerary
still shows every stop. Clear Visited on one and relaunch → still cleared (your iPhone checks it in 4.1). *(Visited
roll-up)*

**2.10** Settings → Library → Tags → delete the unused demo tags. Tag an idea → the tag shows on its row. Rename a
tag onto an existing name in a different case → the alert says it will merge before you save (if the note doesn't
appear as you type, say so). *(Older · Tags)*

**2.11** Ideas → a region you've collected restaurants in → **Guide** → it opens on Dining, and Ideas' capsule bar,
filter bar, and Filter, Define Region, Guide and Add buttons are gone. Sections follow the accolades as the guides
wrote them, with unrated places last. Mark one Do Not Do from its dossier → it leaves All, and Not for Me's count
goes up. Hotels → the cards lead with your notes. Try Want to Go and Noted. Tap a pin, then a card → the same dossier
over the map, pin highlighted. Edit, save and close. Tap a restaurant on the map you haven't saved → the capture form
opens. **Judge:** did you browse past what you came for? Are the sections the right cut, or would you group by area or
interest? Is Noted useful, or do you want Favorites? Should Ideas hide Do Not Do too? What did you reach for that
isn't there? *(Region guide, Dossier over the map, ideas-map-and-guide)*

**2.12** The Guide on a region your next trip has days in → the strip shows those days' lunches and dinners, matching
the itinerary: booked green, a slot with options amber with its count, open ones dashed. Cards on the trip say where.
Tap a pin in the trip lens → the same highlight. Hotels → the nights, a stay spanning its nights, and any night with
no stay marked. Fold the strip, leave and come back → still folded. A region with no trip days → no strip. **Judge:**
does the strip earn its height, and what's missing about a day? *(Trip lens, ideas-map-and-guide)*

**2.13** In that Dining strip, open a restaurant → Add to Trip → an open lunch → the cell fills, and the itinerary
shows it that day. Add a second restaurant to that slot → "2 options", and the route doesn't change. Tap the cell →
both, one Active; make the other active, then take one out → the slot keeps the rest. A place closed one of your days
→ its row says why. Tap an open lunch, tap a place → **Put in** that lunch → the slot fills and shows its option.
Swipe another card in an open dinner → **Put here**. Hotels → give an open night a hotel with **Stay here**.
**Judge:** did you plan meals without going back to the trip, and what did you go back for? Do you want candidate
hotels (ADR-0053 OQ5)? *(Filling slots from the guide, ideas-map-and-guide)*

**2.14** Sam Fender UK → a London day's header → **Guide** → Dining opens with the trip lens, Considering cards show
medals, and Trips returns to the open trip. Set a place's Michelin to Bib Gourmand → its row and Guide section
update, and a hand-set star shares its section with a captured one. Named lists show only for places in the selected
region and category. Choose Dim Sum → its places in rank order, medals on the open top three and plain numbers after;
the map filters, it combines with Lunch · Open, and All places restores the guide. **Judge:** does the day's Guide
button crowd the header, do the medals help, and is the list easier to compare and to find? *(guide-deliberation,
guide-list-filter)*

**2.15** Erst (Manchester) in the guide's dossier → Visit, Why and Fit show above Taste Notes. Taste Notes sit at the
bottom for an unvisited place and at the top for a visited one. *(On this trip)*

*Settings and timers*

**2.16** Settings → Taste Notes: add a note about a saved restaurant, one about a hotel you never saved (typed name),
and a general note → all three are listed, and the first is also on that idea. Edit one. Delete that idea → the note
stays and still names the place. *(Taste notes)*

**2.17** Settings → Taste Profile → change a line. A trip → AI → Ask now → the taste lines and taste notes are in
its context. Hand off → Get Recommendations → the copied brief carries both. *(Older · Travel profile, Taste notes)*

**2.18** On a trip, add a trip document, and rule out a place. Your iPhone checks both in 4.1. *(Older · trip
documents, Older · Ruled out)*

**2.19** Share two places in a row into Galavant from Safari or Maps → both save. *(Launch-lock crash)*

**2.20** When 1.4's alert lands on the iPhone (within about five minutes of the time) → tap it → the trip's To Book
sheet opens. Mark another future reminder's stop booked → its pending request goes (TestFlight shows no count, so if
you can't tell, say so). **Judge:** is 30 minutes the right lead? Then put the iPhone in Airplane mode, edit an idea
on it, and leave it there. *(booking-opens S2, Sync failure status and retry)*

**2.21** At least 30 minutes after 2.20 → the iPhone's Settings → Sync reads "1 item hasn't synced", and its detail
names the idea. Turn the network back on → it uploads and returns to "Up to date", with or without Retry. The
not-applied count is zero, or the detail says what's stuck. *(Sync failure status and retry)*

### 3 · The iPad with ChatGPT (about 75 minutes, after 1.1 and 1.3)

**3.1** Settings → Chat Access on → **Refresh** → Last export and Size update. Do the same on your iPhone (one
device's export dates from 2026-11-08). Note the time. *(chat-access S4)*

**3.2** A new ChatGPT chat, no brief → ask about a trip → it calls `list_trips` then `get_trip`, says how old the
export is, gives the right start date, and doesn't suggest places already ruled out. Give it a made-up trip UUID
with no GV-HANDOFF token and ask it to stage → refused, and it's sent to `list_trips`. Create a brand-new trip, Hand
off → Get Recommendations → its brief stages straight away. Stage options from the no-brief chat → the row arrives in
Evaluate. *(chat-access S4)*

**3.3** On your iPhone, a trip → Hand off → Get Recommendations → paste the brief into a ChatGPT chat outside any
Project. Ask for options and tell it to stage them → ChatGPT asks first, then a From Chat row reaches both devices with
the trip name, the count, and a badge on Evaluate. On the iPad, tap it → the workspace opens on the set, options under
Consider. Back to Evaluate → the From Chat row is gone, and the set is in the queue with the right count. Stage a
second round from the same chat and tap it → it joins the same set, no duplicates. Stage a third and discard it from
the row's context menu → nothing changes on the trip. Ask it to stage malformed JSON → it reports the error, and
nothing appears. *(Chat access round trip)*

**3.4** A trip that shares a few places with the pool (a scratch trip is fine) → Hand off → Summarize Conversation →
paste the brief into the Denmark conversation and have it stage the seed → tap the row in Evaluate → the trip opens
with seed review. Saved-idea matches badge correctly, business-listing names included, and **Confirm Obvious
Matches** resolves the expected rows. Dismiss the review → the row stays. Tap it again and import → the row goes; the
founding document, stays, rings and Ruled out are right, deferred places are on the Ideas map, research notes show on
resolved places, and Evaluate opens the leftovers. Do it again from a general chat that mentioned only some places
and no stays, pasting the brief partway through. Tell the architect if ChatGPT resent or asked twice. *(Chat access
seeds, Older · Denmark seed, Older · seed matching)*

**3.5** Copy a seed reply's JSON object alone (no `GV-SEED` line, no token) → toolbar Paste → seed review opens with a
"No GV-SEED line" note. A full reply with its token goes back into the session it came from. Candidate JSON through
the same Paste lands in candidate review. Paste a recommendation reply wrapped as `{"summary": …, "places": […]}` →
the review shows **Chat also said** with the summary; **Save to Trip Documents** (your iPhone checks it in 4.1). In
**Ruled out**, **Find on Map** on an unresolved row → the place joins Ideas, and the row stays ruled out. *(Hand off
purposes, Chat also said, Chat access seeds)*

**3.6** Sam Fender UK, one ChatGPT conversation → ask for five ranked Soho Indian restaurants and import them → gold,
silver and bronze on the top three in Considering, the list's name follows the medals there and in the Guide, and a
new candidate's dossier shows Visit, Why and Fit. Ask Chat to re-rank: drop two, add one, change the order → paste →
"1 new · 3 updated · 2 no longer ranked", the medals follow, the dossier's Why is the new text, and the dropped two
have no medal. **Use This Place** on a candidate that's already shortlisted → no Merge / Keep Both, one row, and the
notice. In the same conversation, rank five Manchester hotels and import → their list name follows too. **Judge:** did
the re-rank do what you meant, are the medals right, do you miss the replaced text, and do list names scan? *(Re-evaluate
with Chat, rank-list-label, On this trip)*

**3.7** Vail's Chat conversation → re-evaluate the dinners → review and apply. Sweet Basil's editor shows "30 days
ahead at 9:00 MT → Opens Jan 10, 9:00 AM MST", and **Use** then Save moves it to Opens later. Another dinner with a
rule shows **Use** in the To Book sheet's Needs an opening date, and one tap moves it. A dinner without a rule shows
its Visit note under Booking opens. A place Chat marked **Book ahead** lands as To book when you commit it.
*(booking-opens S3, Older · book ahead)*

**3.8** Settings → Taste Notes → Import from Conversation → Copy Prompt → run it in a real ChatGPT conversation about
a restaurant or hotel → paste the reply → nothing starts selected, summaries are labeled as ChatGPT's, and a saved
place links to its idea. Keep some, edit one, paste again → the kept ones read Already saved. Paste malformed text →
a visible error, nothing changes. In a chat, `get_trip` returns your notes. **Judge:** are the proposed notes worth
keeping? *(Taste notes)*

**3.9** More than 15 minutes after 3.1, background Galavant → Settings → Chat Access shows a later export time.
Background it again at once → the time doesn't move. *(chat-access S4)*

### 4 · Your iPhone (about 45 minutes, after sittings 2 and 3)

**4.1** What the iPad did is here: the Visited you cleared stays cleared after a relaunch; the trip document and the
document from 3.5; the ruled-out place under Ruled out; the slots you filled; the three taste notes; the seeded
trip's founding document, stays, rings and Ruled out; the medals in Considering; the Taste Profile change; and a
tag made here with the same name as one on the iPad (iPad offline) leaves one tag after sync and opening Settings →
Tags. *(Visited roll-up, Older · trip documents, Older · Ruled out, Taste notes, Re-evaluate with Chat, Older · Denmark
seed, Older · Travel profile, Older · Tags)*

**4.2** Eastern France → tap each stay label, then a day, then All → no freeze, no header flicker, and the list lands
on the stay's first day. The itinerary and day lens scroll, with no hero. *(Stay-tap freeze, Itinerary scroll
freeze)*

**4.3** Ideas → tap a card → its dossier is a half-height sheet. Tap another card behind it → it swaps. Switch to the
map with the sheet at half height → that pin stands out. Tap an Apple Maps place that isn't saved → **Add** → its
card, then the capture form. Pull it to full height, then close. Open a stop from a trip and from Today → as before,
"On the Itinerary" with a sharp header. Open a region's Guide → flip to the map. The trip lens is a row of day cards,
and day summaries show in the meal lens; add one place to a slot from the sheet → the trip shows it. Sam Fender UK →
a day header's Guide action works. *(Idea dossier, Dossier over the map, ideas-map-and-guide, Region guide, Trip lens,
Filling slots from the guide, Day design, guide-deliberation)*

**4.4** In the 3.4 chat, stage the seed again → tap the row with no trip open, then again with that trip already
open → seed review both times. Copy a places-only seed with no `GV-SEED` line → Paste → it opens. *(Chat access
seeds)*

**4.5** Settings → Planners → iCloud identity → **Copy** → send it to the architect. Do the same in Galavant Dev.
*(iCloud identity readings)*

**4.6** Galavant Dev → Settings → Backup → export. TestFlight Galavant → Restore from a Backup → that file → "This
backup came from a development build. Galavant won't restore it." Export a TestFlight backup, then Restore from a
Backup with it → "Restore This Backup?" appears → **Cancel**. That's the pass: the file is checked before the
question, and on a shared library a real restore is a two-person event (ADR-0049 D2). *(backup-variant)*

**4.7** In Galavant Dev, Settings → Planners: if nobody is marked **This is me**, open Settings → Taste Profile → the
overlay section explains and links to Planners; mark yourself, go back → the overlay field appears. If Dev already
has one, say so, and the architect runs it on the simulator. *(Older · Taste Profile identity)*

**4.8** With the iPhone connected to a Mac, Console filtered to Galavant → launch it → send the architect the
bootstrap timings (`migrate` and `makeSyncEngine`). *(Launch-lock crash)*

### 5 · With Wendy (both phones side by side, about 30 minutes)

**5.1** Each trip's title, dates and stays read the same on her phone, yours and the iPad. Re-save any that differ
from the device with the right version → the others match. *(Trips match on every device)*

**5.2** She creates an idea, edits it, and deletes another → each shows on your phone. You do the same → each shows on
hers. She adds a header image to an idea → it shows on your phone, and one you add shows on hers. *(M5 real-device
gate)*

**5.3** On a dated trip, pin a dated reservation, then move the trip's start date → the reservation keeps its
calendar date on both phones. Move the start back. *(M5 real-device gate)*

**5.4** Leave Galavant in the background on your phone for several minutes while she edits a trip, then open it →
her edit arrives within a few seconds, and Settings → Sync reads "Up to date". Make an edit and leave at once → it
reaches her phone without your reopening. *(Launch-lock crash)*

**5.5** With a trip's itinerary open on your phone, she edits a stop → it arrives without reopening. With a dossier
open, she rates that place → her level arrives. *(Plan snapshot, Idea dossier, On this trip)*

**5.6** Her phone shows your three taste notes; she adds her own → it shows on yours. The options staged in 3.3 are
under Consider on her phone, and her Evaluate has no From Chat section. *(Taste notes, Chat access round trip)*

**5.7** On her phone, Settings → Planners → iCloud identity → **Copy** → send it to the architect. She only reads;
nothing changes the share. *(iCloud identity readings)*

### 6 · The calendar (iPhone and iPad, about 75 minutes)

Use a shared iCloud calendar you both see, not On My iPhone, and a dated scratch trip with a region in Central
Europe, say Rome next month. Name the test events so Wendy knows to ignore them, and delete them at the end. On the
iPhone, the trip → **Reconcile Calendar** → allow Full access → choose that calendar under Calendar to Read.
*(every step here: Older · M7 calendar dogfood)*

**6.1** In Calendar, add "Call Tax Advisor", Day 2, 10:00–11:00, no location → Refresh → it's under No Itinerary
Match, and a clock row shows on Day 2 in the itinerary and the day lens, not as an idea or pin. Rename it "Call
Accountant" at 13:00–14:00 → the same row updates. Move it to Day 3 at 09:00 → it moves, still one row. Move it two
weeks past the trip → it leaves the itinerary and stays in Calendar; move it back → it returns on the right day.

**6.2** Add an all-day "Tax filing deadline" on Day 1, and a timed 10:00 event shown as Free → the all-day row is at
the top of Day 1, and the free one reads "Marked free in Calendar". Add a daily all-day "Morning check-in" across the
trip → one row a day; give the series a time → one timed row a day, no all-day leftovers.

**6.3** Add an event named for a restaurant already on Day 2, with its location → it links to that stop and makes
no No Itinerary Match row. Delete "Call Accountant" in Calendar → Refresh → its row goes, with no keep-or-remove
question.

**6.4** On the iPhone add "Dentist 15:00" → Refresh; on the iPad, the same sheet → Refresh → exactly one Dentist row.
Delete it on the iPhone → Refresh both → gone on both. Force-quit and relaunch → the constraints are still there.

**6.5** Set Galavant's calendar access below Full in iOS Settings → the sheet says Full access is unavailable and
nothing was deleted, and the constraints stay; restore it → they're back. Deselect the calendar → the "Select the one
shared calendar" prompt, no deletions. An event on another calendar → it doesn't appear.

**6.6** On the 6.3 linked reservation: change its time the same day → the stop's time updates, with no Plan Repair.
Move it to another trip day → the stop moves on its own, shows as a linked match rather than No Itinerary Match, and
a Plan Repair at the top of the sheet offers **Mark Repair Resolved**. Tap it → a green Resolved that survives Refresh,
a relaunch, and the iPad. Move the event past the trip's end → the stop stays put, a Plan Repair says it moved
outside the trip, and there's no separate "Moved Outside This Trip" section. If it's easy, open the Start Day panel
→ "Calendar anchors suggest …", and a second reservation implying a different Day 1 → "disagree", listing each; the
start never moves by itself. *(also Older · Calendar linked move)*

**6.7** An event titled exactly like one stop, whose Maps lookup finds nothing → High-Confidence. A title matching two
stops → Potential Match until you pick one. **Link** → the stop follows Calendar; **Unlink** → it returns to Anytime
on the same day, and Refresh doesn't relink; link and unlink once more. **Ignore** an unmatched event → it leaves the
proposals and itinerary, its Ignored row stays, and there's no "Reading shared calendars…" flash; **Un-ignore** → it
comes back at once. While one is ignored, revoke access or deselect the calendar → the Ignored row stays; restore,
then delete that event in Calendar and Refresh → only now may it go.

**6.8** A timed Eastern-time event (a flight, say) → its row shows its own clock, like "6:00P EDT–7:00P EDT". Add
the note "Bring the signed forms" to an unmatched event → Refresh → tap its row → a sheet with the title, time,
location and notes. Edit the note, Refresh → updated. A whitespace-only note → no notes control. (Part 3 E is
**Day design**'s now; skip it.)

**6.9** A real trip whose end date has passed → Reconcile Calendar → a last reconcile, then "Calendar Reconciliation
Frozen". Edit one of its Calendar events → Refresh → not applied. Its stops weren't marked visited by the freeze, and
the iPad reads it as frozen too. Then delete the test events and the scratch trip. When 6.1–6.9 pass, ADR-0034 flips
to accepted.

### 7 · Later

**7.1** About 2026-12-16, a week after sitting 1: on the Mac, `testflight --feedback` → no unexplained `0xdead10cc`.
For any, read the last "Background time expired" line before it: `busy` is accepted, `suspended` or no line is a
question. Send a rough count of `busy` against `suspended`. If Galavant ever closed itself just after you opened it,
look in Console for "Bootstrap expired and database setup was interrupted": expected only on a background launch.
*(Launch-lock crash)*

**7.2** On the next trip, on a live day: Today's map card frames the day with and without location, a preview day
doesn't frame your position, and pin taps open the idea. With Today open across midnight (or a clock change), it
keeps your position in frame. Today's card warns about anything still to book today or tomorrow. *(Older · Today map,
Older · Today across midnight, Older · book ahead)*

**7.3** Not a device check: decide whether Chat keeps direct `create_idea` authority (M6-EXECUTION's bounded-intelligence
gate), and tell the architect. *(Older · Bounded-intelligence gates)*
