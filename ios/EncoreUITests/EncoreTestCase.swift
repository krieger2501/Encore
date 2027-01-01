import XCTest

/// Uses the app like a real user, in German. Every class runs on its own machine in the cloud, see `app.yml`.
@MainActor
class EncoreTestCase: XCTestCase {
    let app = XCUIApplication()

    /// Starts with a large gym and the first plan. Only a test of the setup guide itself needs an empty app.
    var startsReady: Bool { true }
    /// "examples" starts with two made-up crews, "empty" without any. `nil` is an app without a crew server.
    var crews: String? { nil }

    /// Days since a made-up person started to get leaner. `nil` is a new user.
    var aimDays: Int? { nil }

    var extraArguments: [String] { [] }
    /// The app follows the iPhone.
    var appearance: XCUIDevice.Appearance { .light }

    override func setUp() async throws {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = appearance
        app.launchArguments = ["-inMemory", "-AppleLanguages", "(de)", "-AppleLocale", "de_DE", "-appLanguage", "de"]
        // Every test starts like a new iPhone, also the second time on the same simulator.
        app.launchArguments += ["-wasOfferedDetection", "NO"]
        if startsReady { app.launchArguments.append("-ready") }
        if let aimDays { app.launchArguments += ["-aim", "\(aimDays)"] }
        if let crews { app.launchArguments += ["-crew", crews] }
        let samples = ["SampleImport", "SamplePlans", "SampleMeasurements"].compactMap {
            Bundle(for: EncoreTestCase.self).path(forResource: $0, ofType: "csv")
        }
        app.launchArguments += ["-importFile", samples.joined(separator: ",")]
        app.launchArguments += extraArguments
        app.launch()
    }

    /// The label of a switch does not react, only the knob at its right end.
    func flip(_ element: XCUIElement) {
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
    }

    func startsWith(_ text: String) -> NSPredicate {
        NSPredicate(format: "label BEGINSWITH %@", text)
    }

    @nonobjc func tap(_ button: String, on screen: String? = nil) {
        tap(app.buttons[button].firstMatch, on: screen)
    }

    @nonobjc func tap(_ element: XCUIElement, on screen: String? = nil) {
        if !element.waitForExistence(timeout: 10) {
            let labels = app.buttons.allElementsBoundByIndex.map(\.label).joined(separator: " | ")
            XCTFail("\(element) is missing. Buttons on screen: \(labels)")
        }
        if let screen { capture(screen) }
        element.tap()
    }

    /// The first set ever with an exercise is a test, so its repetitions have to be entered before it can be saved.
    func finishFirstSet(on screen: String? = nil) {
        if app.staticTexts["?"].waitForExistence(timeout: 2) { tap("Eine Wiederholung mehr") }
        tap("Satz 1 fertig", on: screen)
    }

    /// The light sets in front of an exercise with a history.
    func finishWarmUp() {
        guard app.buttons["Warm 1 fertig"].waitForExistence(timeout: 2) else { return }
        tap("Warm 1 fertig")
        if app.buttons["Warm 2 fertig"].waitForExistence(timeout: 2) { tap("Warm 2 fertig") }
        // After a minute of rest the set comes by itself, and a slow machine can take that long.
        let start = app.buttons["Satz 1 starten"]
        if start.waitForExistence(timeout: 2) { start.tap() }
    }

    /// Late in the week the first plan asks for a single workout, so a full week can follow the summary.
    func closeSummary(on screen: String? = nil) {
        tap("Fertig", on: screen)
        if app.buttons["Weiter"].waitForExistence(timeout: 2) { tap("Weiter") }
    }

    func waited(_ element: XCUIElement) -> XCUIElement {
        XCTAssert(element.waitForExistence(timeout: 10), "\(element) is missing")
        return element
    }

    /// Lists only know the rows that are on the screen.
    func reveal(_ element: XCUIElement) {
        for _ in 0..<8 where !element.exists || !element.isHittable { app.swipeUp(velocity: .slow) }
    }

    /// Picks another training day for today.
    func train(_ day: String, on screen: String? = nil) {
        tap(app.buttons["day"])
        tap(app.buttons["choose-\(day)"])
        tap("Heute \(day)", on: screen)
    }

    func capture(_ name: String) {
        // Sheets need a moment to settle.
        Thread.sleep(forTimeInterval: 0.4)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
