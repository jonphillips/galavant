# Effort — A wider dossier panel over the map

**Status:** Dispatched · **Summary:** The dossier panel that floats over the map in Ideas and the Region guide grows from
360 to 410 points, so a place's dossier reads with fewer wrapped lines. The map's reserved trailing space follows from the
width, as it does now. Bright Lights adopts the same panel at the same width. No schema change, so no CloudKit deploy.

**Read first:** the archived [`guide-dossier-panel`](archive/guide-dossier-panel.md) brief (Part 2 set 360 points).

## Why

Jon, 2026-12-14: the Region guide "finally nailed the interaction between a list of places, the map, and the dossier on
the right," and the dossier "could even be 10–20% wider." 410 points is about 14% wider. Bright Lights'
`places-dossier` effort builds the same panel at 410, so the two apps match. jon-platform's `SEAM-LEDGER.md` records
the shared shape.

## The work

- In `Galavant/Ideas/IdeaMapSplitView.swift`, `IdeaMapPanelMetrics.width` becomes 410. Its comment cites this brief
  instead of `guide-dossier-panel`. `mapTrailingReserve` already derives from the width, so the map's safe-area padding
  becomes 422 with no other change.
- Check that the dossier's bottom accessory (Put in / Add to Trip) still lays out at the new width, and that nothing
  else hard-codes 360 or 372 for this panel. Today nothing does.

## Tests

None new: a constant, and the existing app-target tests pass unchanged.

## Done when

`scripts/check-drift.sh` passes, and the app-target tests ran headless and passed (`verification.md`). Compile only.
The closeout carries this gate, word for word, with `--gate`:

> **A wider dossier panel (`dossier-panel-width`).** On the iPad, TestFlight build. Open the Region guide and tap a card:
> the panel is visibly wider, and its name and Edit fit on one line. Tap a pin at the right of the map: it sits clear of the
> panel. Do the same in Ideas. **Then judge:** is it the right width, or should it go to 430?
