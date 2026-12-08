# Next Up — Adopt BookingWindowKit

**Slices:** effort `booking-window-kit-adoption`
**Briefs:** [docs/efforts/booking-window-kit-adoption.md](efforts/booking-window-kit-adoption.md)
**Done when:** per the brief
**Owed:** see [device-passes.md](device-passes.md)
**Notes:** A move plus one additive case: jon-platform's `BookingWindowKit` is a lift of Galavant's `LocalDate`,
`LocalTime`, `LocalDateTime`, and `BookingWindowRule`, with `sameDayMonthsAhead` added, which Chat now gets asked for as
`same_day_months_ahead` (ADR-0056 D7). No schema change and no device gate, so the architect merges it.
