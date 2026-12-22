import XCTest

final class SettingsUITests: GalavantUITestCase {
  @MainActor
  func testSettingsHasNoBookingRemindersSection() {
    let app = launchApp(store: store)
    namePlanner(in: app)
    app.terminate()

    let settings = launchApp(store: store, screen: "settings")
    XCTAssertTrue(settings.navigationBars["Settings"].waitForExistence(timeout: 10))
    for _ in 0..<6 {
      XCTAssertFalse(settings.staticTexts["Booking reminders"].exists)
      settings.swipeUp()
    }
  }
}
