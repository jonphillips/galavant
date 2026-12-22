import Foundation
import GalavantSchema
import MapKit
import MapPlacesKit
import SQLiteData

/// A place we found by searching — the search hit *and* everything MapKit knows
/// about it (kind, link, address, phone), so picking one fully populates an idea.
/// Search-first capture: MapKit is itself a rich enrichment source, so the form
/// becomes confirm-and-tweak rather than blank-fill. (docs/BACKLOG.md)
public struct Place: Identifiable, Equatable, Sendable {
  public let id: UUID
  public var name: String
  public var latitude: Double
  public var longitude: Double
  public var regionName: String?
  public var kind: IdeaKind?
  public var url: String?
  public var phone: String?
  public var address: String?
  /// Apple Maps' persistent place identity (`MKMapItem.identifier.rawValue`), carried
  /// so a captured idea can store it as the ADR-0019 dedup key. `nil` for a
  /// geocoded-address or scraped-coordinate result MapKit gave no POI identity to.
  public var mapItemIdentifier: String?
  /// The place's civil-time zone from MapKit. Calendar reconciliation uses this
  /// as an explicit itinerary projection, never as the event's display zone.
  public var timeZoneIdentifier: String?

  public init(
    id: UUID,
    name: String,
    latitude: Double,
    longitude: Double,
    regionName: String? = nil,
    kind: IdeaKind? = nil,
    url: String? = nil,
    phone: String? = nil,
    address: String? = nil,
    mapItemIdentifier: String? = nil,
    timeZoneIdentifier: String? = nil
  ) {
    self.id = id
    self.name = name
    self.latitude = latitude
    self.longitude = longitude
    self.regionName = regionName
    self.kind = kind
    self.url = url
    self.phone = phone
    self.address = address
    self.mapItemIdentifier = mapItemIdentifier
    self.timeZoneIdentifier = timeZoneIdentifier
  }

  /// One-line secondary text for a result row: the street address, else the city.
  public var subtitle: String { address ?? regionName ?? "" }
}

extension Place {
  /// Convert a human-confirmed Maps result into the capture merge's value boundary.
  /// Keeping this adapter beside `Place(mapItem:)` ensures the same provider facts
  /// reach web capture, map capture, and recommendation resolution.
  public func ideaCapture(id: Idea.ID? = nil) -> IdeaCapture {
    IdeaCapture(
      id: id,
      name: name,
      kind: kind,
      regionName: regionName,
      address: address,
      phone: phone,
      latitude: latitude,
      longitude: longitude,
      url: url ?? "",
      mapItemIdentifier: mapItemIdentifier
    )
  }

  public init(_ place: MapPlace) {
    self.init(
      id: place.id, name: place.name, latitude: place.latitude, longitude: place.longitude,
      regionName: place.regionName,
      kind: place.pointOfInterestCategory.flatMap { IdeaKind(pointOfInterestCategoryRawValue: $0) },
      url: place.url, phone: place.phone, address: place.address,
      mapItemIdentifier: place.mapItemIdentifier, timeZoneIdentifier: place.timeZoneIdentifier
    )
  }

  public init(mapItem: MKMapItem) {
    self.init(MapPlace(mapItem: mapItem))
  }
}

extension MapPlaceSearchResult {
  /// Galavant's kind for a result row, from the raw MapKit category the package carries.
  public var kind: IdeaKind? {
    pointOfInterestCategory.flatMap { IdeaKind(pointOfInterestCategoryRawValue: $0) }
  }
}

extension MapPlaceRegion {
  public init(_ region: MapRegion) {
    self.init(
      centerLatitude: region.centerLatitude, centerLongitude: region.centerLongitude,
      latitudeDelta: region.latitudeDelta, longitudeDelta: region.longitudeDelta
    )
  }
}
