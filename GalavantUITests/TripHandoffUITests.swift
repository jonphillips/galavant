import XCTest

final class TripHandoffUITests: GalavantUITestCase {
  @MainActor
  func testTripToolbarOffersHandoffPurposes() {
    let app = launchApp(store: store)
    namePlanner(in: app)
    app.terminate()
    let trips = launchApp(store: store, screen: "trips")
    XCTAssertTrue(trips.buttons["Add Trip"].waitForExistence(timeout: 10))
    trips.buttons["Add Trip"].tap()
    let name = trips.textFields["Name"]
    XCTAssertTrue(name.waitForExistence(timeout: 10))
    name.tap()
    name.typeText("Scratch trip")
    trips.buttons["Save"].tap()
    let trip = trips.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Scratch trip")).firstMatch
    XCTAssertTrue(trip.waitForExistence(timeout: 10))
    trip.tap()
    let shapeTrip = trips.buttons["Shape Trip"]
    XCTAssertTrue(shapeTrip.waitForExistence(timeout: 10))
    let ai = trips.buttons["AI"]
    XCTAssertTrue(ai.exists)
    XCTAssertEqual(ai.frame.midY, shapeTrip.frame.midY, accuracy: 8)
    XCTAssertGreaterThan(ai.frame.minX, shapeTrip.frame.maxX)
    ai.tap()
    trips.buttons["Hand off"].tap()
    XCTAssertTrue(trips.buttons["Get Recommendations"].waitForExistence(timeout: 5))
    XCTAssertTrue(trips.buttons["Summarize Conversation"].exists)
  }
}
