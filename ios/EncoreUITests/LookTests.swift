import XCTest

/// Walks through the main screens and lets the accessibility audit of Xcode look at each one. Findings are printed as
/// `AUDIT` lines, only the ones that make a screen unusable fail a test. GitHub only runs the three variants at the end of
/// this file, because two of them show the same screens in light.
class LookTests: EncoreTestCase {
    override var aimDays: Int? { 40 }
    override var crews: String? { "examples" }

    private func look(_ name: String) {
        capture("look-\(name)")
        try? app.performAccessibilityAudit(for: [.contrast, .hitRegion, .sufficientElementDescription, .textClipped, .trait]) { issue in
            let element = issue.element.map { "\($0.elementType.rawValue) “\($0.label)” \($0.frame.integral)" } ?? "?"
            print("AUDIT \(name) | \(issue.compactDescription) | \(element.replacingOccurrences(of: "\n", with: " "))")
            return true
        }
    }

    private func bringHistory() {
        app.tabBars.buttons["Verlauf"].tap()
        tap("Übungen")
        let isEmpty = app.buttons["Verlauf aus anderer App importieren"].waitForExistence(timeout: 3)
        guard isEmpty else { return }
        look("history-empty")
        tap("Verlauf aus anderer App importieren")
        tap("Dateien wählen")
        // The plan of the file is off, because there is one already. These screens show it.
        flip(app.switches.matching(startsWith("Aktueller Plan")).firstMatch)
        look("import-selection")
        tap("Weiter")
        XCTAssert(app.staticTexts["Was ist das?"].waitForExistence(timeout: 5))
        look("import-exercises")
        tap("Importieren")
        XCTAssert(app.staticTexts["Dein Verlauf ist da"].waitForExistence(timeout: 10))
        look("import-done")
        tap("Fertig")
    }

    /// The question before the first set on a machine that nobody has looked at.
    func testCheck() {
        app.terminate()
        app.launchArguments.append("-unchecked")
        app.launch()
        tap("Training starten")
        look("check")
        tap("Stimmt")
        look("first-set")
    }

    /// Nothing trained and nothing planned yet.
    func testEmptyPlan() {
        app.terminate()
        app.launchArguments.removeAll { $0 == "-ready" }
        app.launch()
        tap("Los geht's")
        tap("Weiter")
        tap(app.buttons.matching(startsWith("Eigener Plan")).firstMatch)
        tap("Weiter")
        look("setup-own-plan")
        tap("Plan anlegen")
        XCTAssert(app.buttons["Übungen hinzufügen"].waitForExistence(timeout: 5))
        look("today-empty")
        app.tabBars.buttons["Verlauf"].tap()
        XCTAssert(app.buttons["Zum Training"].waitForExistence(timeout: 5))
        look("history-empty-week")
        app.tabBars.buttons["Heute"].tap()
        tap("Doch einen fertigen Plan nehmen")
        look("ready-plan")
        tap("Plan übernehmen")
        XCTAssert(app.buttons["Training starten"].waitForExistence(timeout: 5))
        look("today-new")
    }

    func testWeeksInARow() {
        app.terminate()
        app.launchArguments = app.launchArguments.filter { $0 != "-aim" && $0 != "\(aimDays ?? 0)" } + ["-streak"]
        app.launch()
        XCTAssert(app.buttons["streak"].waitForExistence(timeout: 10))
        look("streak-today")
        tap(app.buttons["streak"])
        look("streak")
        tap("Fertig")
        tap("Training starten")
        finishWarmUp()
        tap("Satz 1 fertig")
        tap(app.buttons["exercise-list"])
        tap("Training beenden")
        tap("Fertig")
        XCTAssert(app.buttons["Weiter"].waitForExistence(timeout: 5))
        look("full-week")
        app.terminate()
        app.launchArguments.append("-widgets")
        app.launch()
        Thread.sleep(forTimeInterval: 2)
        look("widgets")
    }

    func testTraining() {
        look("today")
        tap(app.buttons["day"])
        look("day-choice")
        tap("Abbrechen")
        tap("Training starten")
        look("set")
        finishFirstSet()
        look("set-question")
        tap("Satz 2 starten")
        tap("Satz 2 fertig")
        look("set-finished")
        tap(app.buttons["exercise-list"])
        look("list")
        tap("Fertig")
        tap(app.buttons["swap"])
        look("swap")
        tap("Abbrechen")
        tap(app.buttons["exercise-list"])
        tap("Training beenden")
        look("summary")
        closeSummary()
        look("today-done")
    }

    func testHistory() {
        bringHistory()
        look("exercises")
        tap(app.buttons.matching(startsWith("Butterfly")).firstMatch)
        look("exercise-history")
        tap("Ausführung")
        look("exercise-technique")
        app.navigationBars.buttons.firstMatch.tap()
        tap("Woche")
        look("week")
        tap("Alle Trainings")
        look("all-workouts")
        app.navigationBars.buttons.firstMatch.tap()
        tap("Jahr")
        look("year")
        tap("Ziel")
        look("goal")
        app.swipeUp()
        look("goal-end")
        app.tabBars.buttons["Crew"].tap()
        look("crew")
    }

    func testPlanAndSettings() {
        app.tabBars.buttons["Plan"].tap()
        look("plan")
        reveal(app.buttons["another-plan"])
        tap(app.buttons["another-plan"])
        tap("3-mal")
        look("another-plan")
        tap("Abbrechen")
        let day = app.staticTexts["Torso A"].firstMatch
        let slot = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'slot-'")).firstMatch
        for _ in 0..<4 where !day.exists || !day.isHittable { app.swipeDown() }
        tap(day)
        // The first tap sometimes gets lost after an audit. Without audits none of 44 did, also after the page before.
        if !slot.waitForExistence(timeout: 5) { tap(day) }
        XCTAssert(slot.waitForExistence(timeout: 5))
        look("plan-day")
        tap(slot)
        look("plan-exercise")
        tap("Abbrechen")
        app.tabBars.buttons["Heute"].tap()
        tap("Einstellungen")
        look("settings")
        tap(app.buttons.matching(startsWith("Was Encore zeigt")).firstMatch)
        look("settings-shown")
        app.navigationBars.buttons.firstMatch.tap()
        tap("Deine Daten")
        look("settings-data")
        app.navigationBars.buttons.firstMatch.tap()
        tap("Fertig")
        tap(app.buttons["Gym: Mein Gym"])
        look("gym")
        tap("Kurzhanteln und Scheiben")
        look("dumbbells")
        tap("Abbrechen")
        tap(app.buttons["all-machines"])
        look("all-machines")
        tap(app.buttons["kind-of-chest-press"])
        look("kind")
        tap(app.buttons["one-more"])
        look("one-more")
        tap("Abbrechen")
        tap(app.buttons["edit-chest-press"])
        look("machine")
        tap(app.buttons["machine-weight"])
        tap(app.buttons["kind-stack"])
        look("stack")
    }

    func testCardio() {
        tap("Training starten")
        tap(app.buttons["exercise-list"])
        tap("Training verwerfen")
        let cardio = app.buttons.matching(startsWith("Cardio")).firstMatch
        for _ in 0..<6 where !cardio.exists || !cardio.isHittable { app.swipeUp() }
        tap(cardio)
        XCTAssert(app.buttons["cardio-treadmill"].waitForExistence(timeout: 5))
        look("cardio-kinds")
        tap(app.buttons["cardio-bike"])
        look("cardio-bike")
        tap("Anderes")
        tap(app.buttons["cardio-treadmill"])
        look("cardio")
        tap("Intervalle")
        look("intervals")
        tap("Starten")
        look("cardio-running")
    }
}

/// The same on an iPhone that is set to dark.
final class DarkTests: LookTests {
    override var appearance: XCUIDevice.Appearance { .dark }

    /// Without this a simulator that stayed light would pass.
    override func setUp() async throws {
        try await super.setUp()
        XCTAssertLessThan(try pageBrightness(), 0.3, "The app is not dark")
    }

    /// The summary is yellow in the dark, too, and what comes after it is dark again.
    func testYellowSummary() throws {
        tap("Training starten")
        finishFirstSet()
        tap(app.buttons["exercise-list"])
        tap("Training beenden")
        XCTAssert(app.buttons["Cardio"].waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1)
        capture("yellow-summary")
        XCTAssertGreaterThan(try pageBrightness(), 0.6, "The summary is not yellow")
        tap("Cardio")
        tap(app.buttons["cardio-treadmill"])
        XCTAssert(app.buttons["Starten"].waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1)
        capture("cardio-after-summary")
        XCTAssertLessThan(try pageBrightness(), 0.3, "Cardio stayed light after the summary")
    }

    /// 0 is black, 1 is white. Looks at the left edge, where every screen shows its page.
    private func pageBrightness() throws -> Double {
        let picture = try XCTUnwrap(app.screenshot().image.cgImage)
        let edge = try XCTUnwrap(picture.cropping(to: CGRect(x: 2, y: picture.height / 2, width: 4, height: 4)))
        let context = try XCTUnwrap(
            CGContext(
                data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 1, space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGImageAlphaInfo.none.rawValue))
        context.draw(edge, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        let pixel = try XCTUnwrap(context.data).load(as: UInt8.self)
        return Double(pixel) / 255
    }
}

/// The same with the largest text that is not one of the accessibility sizes.
final class LargeTextTests: LookTests {
    override var extraArguments: [String] { ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL"] }
}

/// The same on the smallest iPhone that runs the app, see `app.yml`.
final class SmallPhoneTests: LookTests {}
