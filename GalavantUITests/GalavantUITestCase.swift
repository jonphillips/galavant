import XCTest

class GalavantUITestCase: XCTestCase {
  private(set) var store = ""

  override func setUpWithError() throws {
    continueAfterFailure = false
    store = UUID().uuidString
  }

  @MainActor
  func launchApp(store: String, screen: String = "ideas", arguments: [String] = []) -> XCUIApplication {
    let app = XCUIApplication()
    app.launchEnvironment["GALAVANT_UITEST_STORE"] = store
    app.launchArguments = ["-GalavantUITest", "-GalavantUITestScreen", screen] + arguments
    app.launch()
    return app
  }

  @MainActor
  func namePlanner(in app: XCUIApplication) {
    let field = app.textFields["Your name"]
    XCTAssertTrue(field.waitForExistence(timeout: 10), "name capture sheet should appear")
    field.tap()
    let focus = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hasKeyboardFocus == true"), object: field)
    if XCTWaiter.wait(for: [focus], timeout: 2) != .completed {
      field.tap()
    }
    field.typeText("Jon")
    app.buttons["Continue"].tap()
    XCTAssertTrue(app.buttons["Add Idea"].waitForExistence(timeout: 10))
  }
}
