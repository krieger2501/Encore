import CoreLocation
import XCTest

/// Permissions of iOS: the location. Apple Health is checked on an iPhone before a version, see CONTRIBUTING.md, because in the
/// simulators of GitHub it hardly ever answered.
final class SystemTests: EncoreTestCase {
    func testFailsOnlyTheFirstTime() {
        let wasHere = UserDefaults.standard.bool(forKey: "wasHere") || UIPasteboard.general.hasStrings
        UserDefaults.standard.set(true, forKey: "wasHere")
        UserDefaults.standard.synchronize()
        UIPasteboard.general.string = "here"
        capture("99-try")
        XCTAssert(wasHere, "The first time")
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
        finishFirstSet()
        Thread.sleep(forTimeInterval: 5)
        tap(app.buttons["exercise-list"])
        tap("Training beenden")
        closeSummary()
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 2)
        app.activate()
        Thread.sleep(forTimeInterval: 6)
        tap(app.buttons["Gym: Mein Gym"], on: "76-detected")
        XCTAssert(app.buttons.matching(NSPredicate(format: "label CONTAINS 'gerade hier'")).firstMatch.waitForExistence(timeout: 5))
        capture("77-you-are-here")
    }
}
