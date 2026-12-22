import XCTest

final class PoolIdentityUITests: GalavantUITestCase {
  /// ADR-0008: a device that has synced planners but no local identity should
  /// offer to *pick* an existing planner, not silently create a duplicate.
  @MainActor
  func testSecondDeviceBindsToExistingPlanner() {
    let app = launchApp(store: store)

    // First run on this install: no planners yet, so we capture a name.
    let nameField = app.textFields["Your name"]
    XCTAssert(nameField.waitForExistence(timeout: 5))
    nameField.tap()
    nameField.typeText("Jon")
    app.buttons["Continue"].tap()
    XCTAssert(app.buttons["Add Idea"].waitForExistence(timeout: 5))

    // Simulate a freshly synced second device: the planner row still exists in
    // the (shared) database, but this "device" no longer knows who it is.
    app.terminate()
    let relaunchedApp = launchApp(store: store, arguments: ["--reset-identity"])

    // The identity sheet must now offer the existing "Jon" to pick…
    let pickJon = relaunchedApp.descendants(matching: .button)
      .matching(NSPredicate(format: "label CONTAINS %@", "Jon"))
      .firstMatch
    XCTAssert(pickJon.waitForExistence(timeout: 5), "should offer the existing planner to pick")

    // …and there should be no name field demanding a new planner.
    XCTAssertFalse(
      relaunchedApp.textFields["Your name"].exists,
      "a synced device should bind, not re-create"
    )

    pickJon.tap()
    XCTAssert(
      relaunchedApp.buttons["Add Idea"].waitForExistence(timeout: 5),
      "picking an existing planner should bind and dismiss to the list"
    )
  }
}
