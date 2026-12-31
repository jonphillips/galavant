# Bugs

Open bugs, one line each, until a fix or a brief takes them (jon-platform `docs/agent-collaboration.md` § Conventions, "A found bug has one home").

## Open

- **ideas-rows-rebuild-lookups:** Rating an idea takes 0.6 s with 400 ideas and 6.8 s with 1,500, and opening Ideas takes 3.1 s and 33 s. Each `IdeaRow` in `IdeasScreen.ideaRows` rebuilds up to five whole-library lookups from `IdeasListModel` (`IdeasScreen.swift:386`–`392`). Build them once above the `List`: at 1,500, rating fell to 1.0 s and opening to 2.9 s when tried. ([live-query audit](https://github.com/jonphillips/jon-platform/blob/main/docs/reviews/2026-12-30-live-query-cost.md) finding 7, 2026-12-30)
