# Bugs

Open bugs, one line each, until a fix or a brief takes them (jon-platform `docs/agent-collaboration.md` § Conventions, "A found bug has one home").

## Open

- **party-merge-loses-stops:** When one device merges two travel parties, the other loses the stops, tags and photos under the merged one. Rare. Taken by jon-platform `docs/efforts/sync-updates-first.md`, whose Galavant companion PR removes this line. Test `convergingTwoPartiesKeepsStopsOnTheOtherDevice` · [2026-12-24 bug hunt](reviews/2026-12-24-bug-hunt.md) (found in the 2026-12-24 hunt)
- **photo-credit-merge:** Concurrent offline edits to an existing region photo can pair Photos bytes with Unsplash attribution after sync. Reproduce by starting with a Photos image, then picking Unsplash on one device and a different Photos image on the other before syncing. (found in #306, 2026-12-25)
- **manual-michelin-merge:** Concurrent offline changes from one star to Bib Gourmand and two stars can merge into an invalid manual rating. Reproduce by editing the same idea on two devices before syncing. (found in #306, 2026-12-25)
