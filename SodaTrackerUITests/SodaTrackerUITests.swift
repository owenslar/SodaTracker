import XCTest

class SodaUITestCase: XCTestCase {
    func launch(_ argument: String) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = [argument, "YES"]
        app.launch()
        return app
    }

    func screenshot(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}

final class LogFlowUITests: SodaUITestCase {
    @MainActor func testLogEditAndDelete() {
        let app = launch("-inMemoryStore")
        let today = app.staticTexts["todayOunces"]
        XCTAssertTrue(today.waitForExistence(timeout: 10))
        XCTAssertEqual(today.label, "0 oz")

        app.buttons["log-can"].tap()
        let save = app.buttons["saveDrink"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        screenshot("confirm-can")
        save.tap()
        XCTAssertTrue(app.staticTexts["12 oz"].waitForExistence(timeout: 5))
        XCTAssertTrue(save.waitForNonExistence(timeout: 5))
        XCTAssertEqual(today.label, "12 oz")

        app.buttons["log-fountain"].tap()
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        XCTAssertFalse(save.isEnabled, "Fountain needs ounces first")
        app.textFields["ouncesField"].tap()
        app.textFields["ouncesField"].typeText("30.5")
        app.textFields["placeField"].tap()
        app.textFields["placeField"].typeText("Swig")
        screenshot("confirm-fountain")
        save.tap()
        XCTAssertTrue(save.waitForNonExistence(timeout: 5))
        XCTAssertEqual(today.label, "42.5 oz")

        app.tabBars.buttons["History"].tap()
        let rows = app.buttons.matching(identifier: "historyRow")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(rows.count, 2)

        // The fountain drink is newest, so it's first. Make it two.
        rows.element(boundBy: 0).tap()
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        app.steppers.buttons.element(boundBy: 1).tap()
        XCTAssertEqual(save.label, "Save 61 oz")
        save.tap()
        XCTAssertTrue(save.waitForNonExistence(timeout: 5))

        rows.element(boundBy: 0).swipeLeft()
        app.buttons["Delete"].tap()
        app.tabBars.buttons["Log"].tap()
        XCTAssertTrue(today.waitForExistence(timeout: 5))
        XCTAssertEqual(today.label, "12 oz")
    }
}

final class ScreensUITests: SodaUITestCase {
    @MainActor func testSampleDataScreens() {
        let app = launch("-sampleData")
        XCTAssertTrue(app.staticTexts["todayOunces"].waitForExistence(timeout: 10))
        screenshot("log")
        app.tabBars.buttons["History"].tap()
        XCTAssertTrue(app.buttons["historyRow"].firstMatch.waitForExistence(timeout: 5))
        screenshot("history")
        app.tabBars.buttons["Stats"].tap()
        XCTAssertTrue(app.staticTexts["totalOunces"].waitForExistence(timeout: 5))
        screenshot("stats-1")
        for page in 2...4 {
            app.swipeUp()
            screenshot("stats-\(page)")
        }
        app.swipeDown(velocity: .fast)
        app.swipeDown(velocity: .fast)
        app.buttons["All"].tap()
        screenshot("stats-all")
    }
}

/// Adds the widget to the Home Screen, logs from it, and checks that the app sees the drink.
/// Uses the simulator's real database.
final class WidgetUITests: SodaUITestCase {
    @MainActor func testLogFromWidget() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        let today = app.staticTexts["todayOunces"]
        XCTAssertTrue(today.waitForExistence(timeout: 10))
        let before = Double(today.label.replacingOccurrences(of: " oz", with: "").replacingOccurrences(of: ",", with: ""))!

        let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        XCUIDevice.shared.press(.home)
        let logCan = home.buttons["Log a can"].firstMatch
        if !logCan.waitForExistence(timeout: 3) {
            home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)).press(forDuration: 2)
            screenshot("w1")
            home.buttons["Edit"].firstMatch.tap()
            home.buttons["Add Widget"].firstMatch.tap()
            let search = home.searchFields.firstMatch
            XCTAssertTrue(search.waitForExistence(timeout: 8))
            search.tap()
            search.typeText("SodaTracker")
            screenshot("w2")
            home.collectionViews.cells.matching(NSPredicate(format: "label CONTAINS 'SodaTracker'")).firstMatch.tap()
            screenshot("w3")
            home.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget'")).firstMatch.tap()
            home.buttons["Done"].firstMatch.tap()
        }
        XCTAssertTrue(logCan.waitForExistence(timeout: 8))
        logCan.tap()
        sleep(3)
        screenshot("widget")

        app.activate()
        let expected = (before + 12).formatted(.number.precision(.fractionLength(0...1))) + " oz"
        let updated = expectation(for: NSPredicate(format: "label == %@", expected), evaluatedWith: today)
        wait(for: [updated], timeout: 8)
    }
}
