import XCTest

final class IdeaPersistenceTests: GalavantUITestCase {
  @MainActor
  func testAddIdeaPersistsAcrossRelaunch() {
    let app = launchApp(store: store)

    namePlanner(in: app)
    let name = "Idea \(Int.random(in: 1000...9999))"
    app.buttons["Add Idea"].tap()
    let nameField = app.textFields["Name"]
    XCTAssert(nameField.waitForExistence(timeout: 5))
    nameField.tap()
    nameField.typeText(name)
    app.buttons["Save"].tap()
    XCTAssert(element(labeled: name, in: app).waitForExistence(timeout: 5))

    app.terminate()
    app.launch()
    XCTAssert(element(labeled: name, in: app).waitForExistence(timeout: 5))
  }

  @MainActor
  private func element(labeled label: String, in app: XCUIApplication) -> XCUIElement {
    app.descendants(matching: .any)
      .matching(NSPredicate(format: "label CONTAINS %@", label))
      .firstMatch
  }
}
