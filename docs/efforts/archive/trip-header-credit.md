# Effort — A trip's header photo keeps its own credit

Status: Retired 2026-12-27, not built. Jon: "I don't care about this bug."
Summary: Dropped, not built. It would have kept the right photographer on a header photo when two people pick one at the same time while offline.

Takes `docs/bugs.md` **trip-header-credit-merge**. Retired by the accepted limitation in
[ADR-0032](../../decisions/0032-trip-header-image.md).

## Why

`Trip.setHeaderImage` writes four columns, and SQLiteData merges each column by its own timestamp. A column written with
the value it already had keeps its old timestamp. Start with a photo by X. The iPad picks one by Y, then the iPhone picks
another by X. The iPhone's photo wins, but its name didn't change there, so the iPad's Y wins the name.

## Decisions

1. **The URL column carries the whole reference.** `headerImageURL` stores the photo's URL plus a fragment holding the
   color, name and username: `https://images.unsplash.com/…?…#credit=1&color=…&name=…&username=…`. One column merges as
   one value. A new column would work too, but costs a schema deploy.
2. **`TripHeaderImage` owns the format**, next to its definition in `Trip.swift`: a `reference` string to store, and a
   failable `init(reference:)`. Build and read the fragment with `URLComponents` query items, so `&`, `#`, `%` and accents
   in a name survive. Append to the URL string as it is; don't re-encode Unsplash's own query. If the URL already has a
   fragment, drop it.
3. **`credit=1` is always written, even with no color, name or username.** With the marker, the fragment is the whole
   answer, and a missing name means no credit. Without it (a header saved before this, or by an older build),
   `Trip.headerImage` reads the four columns as today.
4. **`TripHeaderImage.url` is always the clean URL**, so no view changes. Nothing outside `Trip.swift` and
   `TripOperations.swift` reads `headerImageURL` except `TripFormModel`'s nil check, which stays.
5. **Keep writing the other three columns**, for a phone still on an older build. That build loads the photo from the
   longer URL, because a fragment is never sent to the server.
6. No migration, and no rewrite of stored headers. Update the comments on the four columns and on `setHeaderImage`.

## What the architect already checked (2026-12-27)

On a throwaway prototype of D1–D5, with a two-device test of the bug's steps: the test fails on `main` and passes with the
change. The form-merge and header-picker suites still pass. Two existing assertions fail because they compare the raw
column to a clean URL: `TripHeaderImageTests` "setHeaderImage writes all four columns…" and `TwoDeviceSyncTests`
`staleTripFormPreservesOtherDevicesChanges`. Change both to read `headerImage?.url`. Not run: the app target.

## Tests

- `TwoDeviceSyncTests`: a header by X syncs; the iPad picks one by Y, then the iPhone a different one by X; sync → both
  devices read the iPhone's whole `TripHeaderImage`. Then the same with an uncredited photo: start uncredited, the iPad
  picks one by Y, the iPhone an uncredited one → no credit on either.
- `TwoDeviceSyncTests`: the iPad picks a photo, then the iPhone removes the header → no header on either.
- `TripHeaderImageTests`: a round trip with a name such as `Zoë & Co #1 50%` and a URL with its own escaped query → the
  same value back, and the URL unchanged. A row with the four plain columns and no fragment reads as it does today.

**Verification:** `scripts/verify`, per `docs/verification.md`.

**Done when:** the tests above pass and closeout (ADR-0005 D16) has run.

## Out of scope

- Headers already showing the wrong credit. Nothing stored says which are wrong; picking the photo again fixes one.
- Other values split across columns.

## Device gate (Jon)

None. The two-device test covers the merge, and the view gets the same clean URL as before.
