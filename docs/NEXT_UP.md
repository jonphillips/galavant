# Next Up — A day's summary and time zone are written in place

**Slices:** effort `day-design-writes-in-place`
**Briefs:** [docs/efforts/day-design-writes-in-place.md](efforts/day-design-writes-in-place.md)
**Done when:** per the brief
**Owed:** see [device-passes.md](device-passes.md)
**Notes:** A sync-safety fix, ahead of the two Ready adoptions (`handoff-menu-adoption`,
`chat-access-export-refresh-adoption`). Editing a day's summary or time zone, and dragging days in Shape Trip, delete
and re-insert the same primary key in one write, which jon-platform's persistence rule forbids since Yes Chef lost 58
rows that way. Galavant builds with SQLiteData 1.9.0, before upstream's fix. No schema change. It owes a device gate,
so Jon runs it after the TestFlight build; the architect merges after review.
