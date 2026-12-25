import Foundation
import GalavantSchema
import SQLiteData

extension Place {
  public func idea(id: Idea.ID) -> Idea {
    Idea(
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
}

extension TripIdea {
  /// Put a Maps place on a day of a trip. A saved idea with the same Maps identity is
  /// reused through the capture merge, which fills blanks only, so its tags, booking
  /// window and hand-written facts stand; otherwise the place becomes a new idea.
  @discardableResult
  public static func add(
    _ place: Place, newIdeaID: Idea.ID, toDay day: Int, of tripID: Trip.ID, in db: Database
  ) throws -> TripIdea.ID {
    let travelPartyID = try TravelParty.ensureDefault(in: db).id
    let capture = IdeaCapture(
      id: newIdeaID, name: place.name, kind: place.kind, regionName: place.regionName,
      address: place.address, phone: place.phone, latitude: place.latitude,
      longitude: place.longitude, url: place.url ?? "",
      mapItemIdentifier: place.mapItemIdentifier)
    let ideaID = try Idea.resolveCapture(capture, travelPartyID: travelPartyID, in: db).ideaID
    let stop = try pull(ideaID: ideaID, into: tripID, in: db)
    try schedule(.day(day), stopID: stop.id, in: db)
    return stop.id
  }
}
