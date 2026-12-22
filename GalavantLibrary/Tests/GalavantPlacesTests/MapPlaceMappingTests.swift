import Foundation
import GalavantPlaces
import GalavantSchema
import MapPlacesKit
import Testing

@Suite struct MapPlaceMappingTests {
  @Test func preservesPlaceFactsAndMapsKnownAndUnknownCategories() {
    let id = UUID()
    var source = MapPlace(
      id: id, name: "Noma", latitude: 55.683, longitude: 12.610,
      regionName: "Copenhagen", pointOfInterestCategory: "MKPOICategoryRestaurant",
      url: "https://example.com", phone: "123", address: "Refshalevej 96",
      mapItemIdentifier: "maps-id", timeZoneIdentifier: "Europe/Copenhagen"
    )
    #expect(Place(source) == Place(
      id: id, name: "Noma", latitude: 55.683, longitude: 12.610,
      regionName: "Copenhagen", kind: .food, url: "https://example.com",
      phone: "123", address: "Refshalevej 96", mapItemIdentifier: "maps-id",
      timeZoneIdentifier: "Europe/Copenhagen"
    ))
    source.pointOfInterestCategory = "unknown"
    #expect(Place(source).kind == nil)
  }

  @Test func regionMappingPreservesBounds() {
    let region = MapRegion(
      id: UUID(), name: "Dolomites", centerLatitude: 46.5, centerLongitude: 11.8,
      latitudeDelta: 1, longitudeDelta: 2
    )
    #expect(MapPlaceRegion(region) == MapPlaceRegion(
      centerLatitude: 46.5, centerLongitude: 11.8, latitudeDelta: 1, longitudeDelta: 2
    ))
  }
}
