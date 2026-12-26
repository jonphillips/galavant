import Foundation
import SQLiteData

/// One stored "romance" photo for a `MapRegion` — the ambient header the iPad
/// Journey panel shows when a stay in that region is selected (M10). Region-scoped:
/// the single real foreign key is to `MapRegion` (ON DELETE CASCADE — the photo
/// dies with its region), honoring the single-FK sharing rule (ADR-0007); it rides
/// the region's travel-party CloudKit share through that edge. At most one row per
/// region — `set(...)` replaces rather than accumulates.
///
/// **Bytes for both sources** (M10 decision): a chosen Unsplash photo is downloaded
/// and processed exactly like a Photos-library pick, so one storage + render path
/// serves both. `display`/`thumbnail` hold the compressed tiers produced by
/// `ImagingKit.ImageProcessing`; the decoded bitmap is a device-local cache the
/// UI re-derives. `sourceURL` is provenance; the photographer fields carry the
/// Unsplash attribution the ToS requires the UI to display (nil for a Photos pick).
///
/// This is the Idea-scoped `ImageAsset`'s region-scoped sibling — kept a separate
/// table (not columns on `MapRegion`) so region list/map queries stay light and
/// never drag BLOBs, the same reason `ImageAsset` is split from `Idea`.
@Table
public struct RegionImage: Identifiable, Equatable, Sendable {
  public let id: UUID
  public var regionID: MapRegion.ID
  /// Display-tier compressed bytes (~1600 px) — what the panel renders.
  public var display: Data
  /// Thumbnail compressed bytes — for the compact panel state.
  public var thumbnail: Data
  /// Where the image came from (the Unsplash CDN URL), for provenance. Nil for a
  /// Photos-library pick.
  public var sourceURL: String?
  /// Unsplash attribution (ToS): the photographer's display name. Nil for a Photos
  /// pick.
  public var photographerName: String?
  /// Unsplash attribution (ToS): the photographer's username, for the profile link.
  public var photographerUsername: String?

  public init(
    id: UUID,
    regionID: MapRegion.ID,
    display: Data,
    thumbnail: Data,
    sourceURL: String? = nil,
    photographerName: String? = nil,
    photographerUsername: String? = nil
  ) {
    self.id = id
    self.regionID = regionID
    self.display = display
    self.thumbnail = thumbnail
    self.sourceURL = sourceURL
    self.photographerName = photographerName
    self.photographerUsername = photographerUsername
  }
}

extension RegionImage {
  /// Set the winning photo in place and remove any duplicate rows.
  @discardableResult
  public static func set(
    regionID: MapRegion.ID, display: Data, thumbnail: Data,
    sourceURL: String? = nil, photographerName: String? = nil,
    photographerUsername: String? = nil, in db: Database
  ) throws -> RegionImage {
    let rows = try Self.where { $0.regionID.eq(regionID) }.fetchAll(db)
      .convergingByKey { _ in true }
    for loser in rows.losers {
      try Self.find(loser.id).delete().execute(db)
    }
    if let existing = rows.survivors.first {
      let updated = Self(
        id: existing.id, regionID: regionID, display: display, thumbnail: thumbnail,
        sourceURL: sourceURL, photographerName: photographerName,
        photographerUsername: photographerUsername)
      if updated != existing {
        try Self.find(existing.id).update {
          $0.display = #bind(display)
          $0.thumbnail = #bind(thumbnail)
          $0.sourceURL = #bind(sourceURL)
          $0.photographerName = #bind(photographerName)
          $0.photographerUsername = #bind(photographerUsername)
        }.execute(db)
      }
      return updated
    }
    let derived = CalendarReconciliationFingerprint.regionImageID(regionID: regionID)
    let id = try Self.find(derived).fetchOne(db) == nil ? derived : UUID()
    let image = Self(id: id, regionID: regionID, display: display, thumbnail: thumbnail,
      sourceURL: sourceURL, photographerName: photographerName,
      photographerUsername: photographerUsername)
    try Self.insert { Self.Draft(image) }.execute(db)
    return image
  }

  public static func image(forRegion regionID: MapRegion.ID, in db: Database) throws -> RegionImage? {
    try Self.where { $0.regionID.eq(regionID) }.fetchAll(db)
      .convergingByKey { _ in true }.survivors.first
  }

  /// Remove a region's romance photo (back to no image).
  public static func clear(forRegion regionID: MapRegion.ID, in db: Database) throws {
    try RegionImage.where { $0.regionID.eq(regionID) }.delete().execute(db)
  }
}

public enum RegionImageError: Error {
  case creationFailed
}
