import CoreLocation
import XCTest

/// Permissions of iOS: Apple Health and the location.
final class SystemTests: EncoreTestCase {
    /// Taps through the sheet of iOS, so this also notices if the app may not use Apple Health at all.
    /// Tests run by name, and this one works better when the simulator had time to start.
    func testSheetOfAppleHealth() {
        let connect = app.switches.matching(startsWith("Apple Health")).firstMatch
        // The sheet runs in a process that tests cannot look into: wait until it covers the switch, then tap where the
        // buttons are. Right after the simulator started, Apple Health sometimes never answers, so try again.
        for attempt in 1...3 {
            tap("Einstellungen")
            XCTAssert(connect.waitForExistence(timeout: 5))
            if attempt == 1 { capture("70-health-off") }
            flip(connect)
            let isCovered = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isHittable == false"), object: connect)
            if XCTWaiter().wait(for: [isCovered], timeout: 45) == .completed { break }
            capture("71-no-sheet-\(attempt)")
            XCTAssert(attempt < 3, "Apple Health does not answer")
            app.terminate()
            app.launch()
        }
        Thread.sleep(forTimeInterval: 2)
        capture("71-health-sheet")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5)).tap()
        for _ in 0..<3 { app.swipeUp() }
        capture("72-health-allowed")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.777)).tap()
        Thread.sleep(forTimeInterval: 3)
        // Everything recorded so far, then allow.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.71)).tap()
        capture("72a-health-range")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.856)).tap()
        let isBack = expectation(for: NSPredicate(format: "isHittable == true"), evaluatedWith: connect)
        wait(for: [isBack], timeout: 20)
        XCTAssertFalse(app.alerts.firstMatch.exists)
        capture("72b-health-on")
        tap("Fertig")

        // Writing fails loudly in tests, see `Health.reportInTests`.
        tap("Training starten")
        tap("Satz 1 fertig")
        tap(app.buttons["exercise-list"])
        tap("Training beenden")
        tap("Fertig", on: "73-after-health-workout")
        app.tabBars.buttons["Verlauf"].tap()
        tap("Ziel")
        tap("Gewicht eintragen")
        app.textFields.firstMatch.typeText("81,4")
        tap("Sichern")
        Thread.sleep(forTimeInterval: 4)
        XCTAssertEqual(app.state, .runningForeground)
        capture("74-weight-in-health")
    }

    func testGymIsRecognisedByLocation() {
        XCUIDevice.shared.location = XCUILocation(location: CLLocation(latitude: 48.0, longitude: 9.0))
        // With one gym there is nothing to recognise, so the switch comes with the second.
        tap(app.buttons["Gym: Mein Gym"])
        reveal(app.buttons["Neues Gym"])
        tap("Neues Gym")
        tap(app.textFields["Name des Gyms"].firstMatch)
        app.typeText("Gym Nord\n")
        tap("Weiter")
        tap(app.buttons.matching(NSPredicate(format: "label IN {'Alles da', 'So trainieren'}")).firstMatch)
        tap("Ich wähle selbst")
        tap(app.buttons["Gym: Gym Nord"])
        flip(app.switches.matching(startsWith("Gym automatisch")).firstMatch)
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = springboard.buttons.matching(NSPredicate(format: "label CONTAINS 'While Using'")).firstMatch
        if allow.waitForExistence(timeout: 15) { allow.tap() }
        Thread.sleep(forTimeInterval: 3)
        tap(app.buttons.matching(startsWith("Mein Gym, ")).firstMatch, on: "75-detection-on")

        // The first workout teaches the place.
        tap("Training starten")
        tap("Satz 1 fertig")
        Thread.sleep(forTimeInterval: 5)
        tap(app.buttons["exercise-list"])
        tap("Training beenden")
        tap("Fertig")
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 2)
        app.activate()
        Thread.sleep(forTimeInterval: 6)
        tap(app.buttons["Gym: Mein Gym"], on: "76-detected")
        XCTAssert(app.buttons.matching(NSPredicate(format: "label CONTAINS 'gerade hier'")).firstMatch.waitForExistence(timeout: 5))
        capture("77-you-are-here")
    }
}
