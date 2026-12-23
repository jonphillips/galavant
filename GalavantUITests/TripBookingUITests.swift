import XCTest

final class TripBookingUITests: GalavantUITestCase {
  @MainActor
  func testBookingDateCanBeSetFromStopCard() {
    XCUIDevice.shared.orientation = .portrait
    defer { XCUIDevice.shared.orientation = .portrait }
    let app = launchApp(store: store, screen: "trips", arguments: ["--seed-booking-test"])
    let trip = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Booking Test Trip")).firstMatch
    XCTAssertTrue(trip.waitForExistence(timeout: 10))
    trip.tap()
    let dinner = app.staticTexts["Booking Test Dinner"].firstMatch
    if !dinner.waitForExistence(timeout: 5) {
      app.swipeUp()
    }
    XCTAssertTrue(dinner.waitForExistence(timeout: 10), app.debugDescription)
    dinner.tap()
    XCTAssertTrue(app.staticTexts["Booking"].waitForExistence(timeout: 5))
    let addDate = app.buttons["Add date"]
    XCTAssertTrue(addDate.waitForExistence(timeout: 5))
    addDate.tap()
    let toggle = app.switches["Booking opens"]
    XCTAssertTrue(toggle.waitForExistence(timeout: 5))
    toggle.switches.firstMatch.tap()
    XCTAssertEqual(toggle.value as? String, "1", app.debugDescription)
    XCTAssertTrue(app.buttons["Already open"].waitForExistence(timeout: 5), app.debugDescription)
    // The card's host can't present the alternatives sheets, so this editor doesn't offer them.
    let sharedIdea = app.staticTexts["Edit Shared Idea"].firstMatch
    for _ in 0..<4 where !sharedIdea.isHittable { app.swipeUp() }
    XCTAssertTrue(sharedIdea.isHittable, app.debugDescription)
    XCTAssertFalse(app.staticTexts["Add Alternative"].exists)
    app.buttons["Save"].tap()
    XCTAssertTrue(app.buttons["Add to Calendar"].waitForExistence(timeout: 10), app.debugDescription)
  }
}
