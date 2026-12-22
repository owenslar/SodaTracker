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
    @MainActor func testKeyboardDismissal() {
        let app = launch("-inMemoryStore")
        app.buttons["log-fountain"].tap()
        let ounces = app.textFields["ouncesField"], place = app.textFields["placeField"]
        let keyboard = app.keyboards.firstMatch
        func open(_ field: XCUIElement) {
            field.tap()
            XCTAssertTrue(keyboard.waitForExistence(timeout: 5))
        }
        func expectClosed(_ how: String) {
            XCTAssertTrue(keyboard.waitForNonExistence(timeout: 5), "\(how) should close the keyboard")
        }
        XCTAssertTrue(ounces.waitForExistence(timeout: 5))

        open(ounces)
        ounces.typeText("30.5")
        screenshot("keyboard-open")
        app.buttons["dismissKeyboard"].tap()
        expectClosed("The hide button")
        XCTAssertFalse(app.buttons["dismissKeyboard"].exists)
        XCTAssertEqual(ounces.value as? String, "30.5")

        open(ounces)
        app.staticTexts["Quantity: 1"].tap()
        expectClosed("Tapping outside")

        open(ounces)
        app.staticTexts["Quantity: 1"].swipeUp()
        expectClosed("Scrolling")

        // A button must work on the first tap while the keyboard is open.
        open(ounces)
        app.buttons["44"].tap()
        expectClosed("Choosing a size")
        XCTAssertEqual(ounces.value as? String, "44")

        // Moving between fields keeps it open, and the Done key closes it.
        open(ounces)
        place.tap()
        place.typeText("Swig")
        XCTAssertTrue(keyboard.exists)
        place.typeText("\n")
        expectClosed("The Done key")

        // Saving straight from the number pad still takes one tap.
        open(ounces)
        app.buttons["saveDrink"].tap()
        XCTAssertTrue(app.buttons["saveDrink"].waitForNonExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["todayOunces"].label, "44 oz")
    }

    @MainActor func testAddPastDays() {
        let app = launch("-inMemoryStore")
        app.buttons["Add Past Days"].tap()
        let save = app.buttons["savePastDay"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        XCTAssertEqual(save.label, "Skip to Next Day")
        let addCan = app.steppers.element(boundBy: 0).buttons.element(boundBy: 1)
        addCan.tap()
        addCan.tap()
        app.buttons["Add Fountain Drink"].tap()
        XCTAssertEqual(save.label, "Enter ounces")
        XCTAssertFalse(save.isEnabled)
        app.buttons["32"].tap()
        XCTAssertEqual(save.label, "Save & Next Day")
        screenshot("past-1")
        save.tap()
        // Starts on yesterday, so the next day is today.
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Saved 3 drinks for'")).firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(save.label, "No drinks added")
        screenshot("past-2")
        app.buttons["Done"].tap()
        XCTAssertTrue(save.waitForNonExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["todayOunces"].label, "0 oz")

        app.tabBars.buttons["Stats"].tap()
        XCTAssertTrue(app.staticTexts["56 oz"].waitForExistence(timeout: 5))
        app.swipeUp()
        XCTAssertTrue(app.staticTexts["None of these drinks have a time."].waitForExistence(timeout: 5))

        // Editing keeps the time unknown until the user turns the switch off.
        app.tabBars.buttons["History"].tap()
        let rows = app.buttons.matching(identifier: "historyRow")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(rows.matching(NSPredicate(format: "label CONTAINS 'No time'")).count, 2)
        rows.firstMatch.tap()
        let unknown = app.switches["I don't know the time"].firstMatch
        XCTAssertTrue(unknown.waitForExistence(timeout: 5))
        XCTAssertEqual(unknown.value as? String, "1")
        screenshot("edit-untimed")
        app.buttons["saveDrink"].tap()
        XCTAssertTrue(unknown.waitForNonExistence(timeout: 5))
        XCTAssertEqual(rows.matching(NSPredicate(format: "label CONTAINS 'No time'")).count, 2)
    }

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
            home.buttons["Edit"].firstMatch.tap()
            home.buttons["Add Widget"].firstMatch.tap()
            let search = home.searchFields.firstMatch
            XCTAssertTrue(search.waitForExistence(timeout: 8))
            search.tap()
            search.typeText("SodaTracker")
            home.collectionViews.cells.matching(NSPredicate(format: "label CONTAINS 'SodaTracker'")).firstMatch.tap()
            home.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget'")).firstMatch.tap()
            home.buttons["Done"].firstMatch.tap()
        }
        XCTAssertTrue(logCan.waitForExistence(timeout: 8))
        logCan.tap()
        let expected = (before + 12).formatted(.number.precision(.fractionLength(0...1))) + " oz"
        var widgetUpdated = home.staticTexts[expected].waitForExistence(timeout: 10)
        if !widgetUpdated {
            // iOS rejects widget buttons for a few seconds after an install, while it registers their
            // actions, and each test run reinstalls the app. The button has been seen to stay
            // stuck after that, so go through the app before retrying. The second tap below gets no retry.
            print("RETRIED first tap")
            app.activate()
            XCTAssertTrue(today.waitForExistence(timeout: 5))
            XCUIDevice.shared.press(.home)
            XCTAssertTrue(logCan.waitForExistence(timeout: 8))
            logCan.tap()
            widgetUpdated = home.staticTexts[expected].waitForExistence(timeout: 10)
        }
        screenshot("widget")
        XCTAssertTrue(widgetUpdated, "The widget should show the new total")

        app.activate()
        let updated = expectation(for: NSPredicate(format: "label == %@", expected), evaluatedWith: today)
        wait(for: [updated], timeout: 8)

        // A widget tap must not throw away a half-finished entry.
        app.buttons["log-fountain"].tap()
        let ounces = app.textFields["ouncesField"]
        XCTAssertTrue(ounces.waitForExistence(timeout: 5))
        ounces.tap()
        ounces.typeText("31")
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(logCan.waitForExistence(timeout: 8))
        logCan.tap()
        let next = (before + 24).formatted(.number.precision(.fractionLength(0...1))) + " oz"
        XCTAssertTrue(home.staticTexts[next].waitForExistence(timeout: 15))
        app.activate()
        XCTAssertTrue(ounces.waitForExistence(timeout: 5))
        XCTAssertEqual(ounces.value as? String, "31")
        app.buttons["Cancel"].tap()
        let caughtUp = expectation(for: NSPredicate(format: "label == %@", next), evaluatedWith: today)
        wait(for: [caughtUp], timeout: 8)
    }
}
