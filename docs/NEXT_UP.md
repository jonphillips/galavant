# Next Up — Adopt the shared opening-hours packages

**Slices:** effort `opening-hours-kit-adoption`
**Briefs:** [docs/efforts/opening-hours-kit-adoption.md](efforts/opening-hours-kit-adoption.md)
**Done when:** per the brief
**Owed:** see [device-passes.md](device-passes.md)
**Notes:** A move, not a redesign: jon-platform's `OpeningHoursKit` and `OpeningHoursModel` (#268) are byte-identical
lifts of Galavant's `WeeklyHours`, its parser, and the structured half of `HoursExtractor`. No schema change and no
device gate, so the architect merges it.
