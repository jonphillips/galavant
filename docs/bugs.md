# Bugs

Open bugs, one line each, until a fix or a brief takes them (jon-platform `docs/agent-collaboration.md` § Conventions, "A found bug has one home").

## Open

- **party-merge-loses-stops:** When one device merges two travel parties, the other loses the stops, tags and photos under the merged one. Rare. Taken by jon-platform `docs/efforts/sync-updates-first.md`, whose Galavant companion PR removes this line. Test `convergingTwoPartiesKeepsStopsOnTheOtherDevice` · [2026-12-24 bug hunt](reviews/2026-12-24-bug-hunt.md) (found in the 2026-12-24 hunt)
- **trip-header-credit-merge:** Two offline picks of a trip header photo can show one photo with the credit from the other, because Trip.setHeaderImage edits four columns in place. Start with a header by X, pick one by Y on the iPad and a different one by X on the iPhone, then sync: the iPhone photo shows credited to Y. (found in #306, 2026-12-26)
