import XCTest

/// Walks the main screens and attaches screenshots (exported as CI artifacts for design review).
final class TourUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testTabsAndScreenshots() {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.navigationBars["Home"].waitForExistence(timeout: 10))
        snap(app, "1-home")

        app.tabBars.buttons["Art"].tap()
        XCTAssertTrue(app.navigationBars["Art"].waitForExistence(timeout: 5))
        snap(app, "2-art")

        app.tabBars.buttons["Settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        snap(app, "3-settings")
    }

    @MainActor
    private func snap(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
