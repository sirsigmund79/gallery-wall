import XCTest

/// Walks the main screens and attaches screenshots (exported as CI artifacts for design review).
final class TourUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest", "-AppleLocale", "en_US", "-AppleLanguages", "(en)"]
        app.launch()
        return app
    }

    @MainActor
    func testTabsAndScreenshots() {
        let app = launch()
        XCTAssertTrue(app.navigationBars["Home"].waitForExistence(timeout: 10))
        snap(app, "1-home")

        app.tabBars.buttons["Art"].tap()
        XCTAssertTrue(app.navigationBars["Art"].waitForExistence(timeout: 5))
        snap(app, "2-art-empty")

        app.tabBars.buttons["Settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        snap(app, "3-settings")
    }

    @MainActor
    func testAddArtByHand() {
        let app = launch()
        app.tabBars.buttons["Art"].tap()
        app.buttons["Add by Hand"].firstMatch.tap()

        let name = app.textFields["piece.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        XCTAssertEqual(name.value as? String, "Piece 1") // continuous naming

        let width = app.textFields["Width"]
        width.tap()
        width.typeText("16")
        let height = app.textFields["Height"]
        height.tap()
        height.typeText("20")
        snap(app, "4-add-art")
        app.buttons["piece.save"].tap()

        let tile = app.descendants(matching: .any)["piece.Piece 1"]
        XCTAssertTrue(tile.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["16 in × 20 in"].exists)
        snap(app, "5-art-library")

        // A second piece continues the numbering.
        app.buttons["art.add"].tap()
        app.buttons["Add by Hand"].firstMatch.tap()
        XCTAssertEqual(app.textFields["piece.name"].value as? String, "Piece 2")
    }

    @MainActor
    private func snap(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
