import CoreLocation
import XCTest

/// Uses the app like a new user, in German and with an empty database.
@MainActor
final class EncoreUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
        app.launchArguments = ["-inMemory", "-AppleLanguages", "(de)", "-AppleLocale", "de_DE", "-appLanguage", "de"]
        let samples = ["SampleImport", "SamplePlans", "SampleMeasurements"].compactMap {
            Bundle(for: Self.self).path(forResource: $0, ofType: "csv")
        }
        app.launchArguments += ["-importFile", samples.joined(separator: ",")]
        app.launch()
    }

    func testImportFeedsHistoryAndSuggestions() {
        setUpLargeGym(capturing: false)
        app.tabBars.buttons["Verlauf"].tap()
        tap("Verlauf importieren", on: "30-empty-history")
        tap("Dateien wählen", on: "31-import-source")
        tap("Weiter", on: "31b-import-selection")
        tap("Weiter", on: "32-import-gyms")
        tap("Weiter", on: "33-import-exercises")
        tap("Importieren", on: "34-import-check")
        XCTAssert(app.staticTexts["Dein Verlauf ist da"].waitForExistence(timeout: 10))
        tap("Fertig", on: "35-import-done")
        XCTAssert(app.staticTexts["Letzte Einheiten"].waitForExistence(timeout: 5))
        capture("36-week")
        tap("Übungen")
        Thread.sleep(forTimeInterval: 1)
        capture("37-trend")

        app.tabBars.buttons["Heute"].tap()
        // Pull-ups have not moved for weeks.
        tap(app.buttons.matching(startsWith("Klimmzüge weit")).firstMatch, on: "38-today-after-import")
        tap("Abbrechen", on: "38b-plateau")
        tap("Training starten")
        tap(app.buttons["exercise-list"], on: "39-set-after-import")
        tap(app.cells.buttons.matching(startsWith("Butterfly,")).firstMatch)
        XCTAssert(app.staticTexts["Letztes Mal"].waitForExistence(timeout: 5))
        capture("40-machine-after-import")

        // In turns: straight on to the partner, the rest comes after both.
        tap("Satz 1 fertig")
        XCTAssert(app.staticTexts["Seitheben am Kabelzug"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Satz 2 starten"].exists)
        tap("Satz 1 fertig", on: "41-partner")
        XCTAssert(app.buttons["Satz 2 starten"].waitForExistence(timeout: 5))
        XCTAssert(app.staticTexts["Butterfly"].exists)
        capture("42-back-after-round")
    }

    func testCardioAndBodyWeight() {
        setUpLargeGym(capturing: false)
        tap(app.buttons.matching(startsWith("Cardio")).firstMatch, on: "50-today-cardio")
        app.buttons["Mehr"].firstMatch.tap()
        tap("Leicht", on: "51-cardio")
        tap("Cardio fertig", on: "52-cardio-easy")
        app.tabBars.buttons["Verlauf"].tap()
        XCTAssert(app.staticTexts["Laufband"].waitForExistence(timeout: 5))
        tap("Für morgen vormerken", on: "53-cardio-week")
        XCTAssert(app.staticTexts.matching(startsWith("Vorgemerkt")).firstMatch.waitForExistence(timeout: 5))

        tap("Körper")
        tap("Gewicht eintragen", on: "54-body-empty")
        app.textFields.firstMatch.typeText("81,4")
        tap("Sichern", on: "55-weight")
        XCTAssert(app.staticTexts["81,4"].waitForExistence(timeout: 5))
        capture("56-body")

        app.tabBars.buttons["Heute"].tap()
        tap("Einstellungen")
        app.swipeUp()
        tap("Backup sichern", on: "57-settings-end")
        Thread.sleep(forTimeInterval: 2)
        capture("58-backup")
    }

    func testOpenSetsAreAskedAtTheMachine() {
        setUpLargeGym(capturing: false)
        app.tabBars.buttons["Verlauf"].tap()
        tap("Verlauf importieren")
        tap("Datei wählen")
        // Nobody knows the gym, so every machine has to ask.
        tap(app.buttons["Mehrere oder unklar"].firstMatch)
        for _ in 0..<2 { tap("Weiter") }
        tap("Importieren")
        tap("Fertig")
        app.tabBars.buttons["Heute"].tap()
        tap("Training starten")
        tap(app.buttons["exercise-list"])
        tap(app.cells.buttons.matching(startsWith("Butterfly,")).firstMatch)
        tap("Ja", on: "41-was-it-this-machine")
        XCTAssert(app.staticTexts["Letztes Mal"].waitForExistence(timeout: 5))
        capture("42-machine-took-over")
    }

    func testSetupWorkoutAndSummary() {
        setUpLargeGym(capturing: true)

        tap("Training starten", on: "07-today")
        // Dumbbells: two sets, with the rest skipped in between.
        tap("Satz 1 fertig", on: "07b-dumbbell-set")
        tap("Satz 2 starten", on: "08-rest")
        tap("Satz 2 fertig")
        tap(app.buttons.matching(startsWith("Weiter: Dips")).firstMatch, on: "09-exercise-done")
        tap("Satz 1 starten")
        app.buttons["Mehr Zusatzgewicht"].tap()
        tap("Satz 1 fertig", on: "10-body-weight")

        // A machine with a stack.
        tap(app.buttons["exercise-list"])
        tap(app.cells.buttons.matching(startsWith("Butterfly,")).firstMatch, on: "11-list")
        app.steppers["stack"].coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.8)).tap()
        tap("Satz 1 fertig", on: "12-stack")
        tap("Satz zurücknehmen")
        XCTAssert(app.buttons["Satz 1 fertig"].waitForExistence(timeout: 5))

        // The machine is taken.
        tap(app.buttons["Besetzt?"])
        tap(app.buttons.matching(startsWith("Fliegende nach oben")).firstMatch, on: "13-swap")
        tap("Tauschen")
        XCTAssert(app.staticTexts["Kabelzug"].waitForExistence(timeout: 5))
        capture("14-cable-after-swap")

        tap(app.buttons["exercise-list"])
        tap("Training beenden")
        XCTAssert(app.staticTexts["Starker Anfang"].waitForExistence(timeout: 5))
        capture("15-summary")
        tap("Fertig")

        // The rhythm moves on. The second workout compares itself with the first.
        XCTAssert(app.staticTexts["Limbs A"].waitForExistence(timeout: 5))
        tap(app.buttons["Torso A"], on: "16-next-day")
        tap("Training starten", on: "17-suggestions")
        app.buttons["Eine Wiederholung mehr"].tap()
        app.buttons["Eine Wiederholung mehr"].tap()
        tap("Satz 1 fertig", on: "18-second-time")
        tap("Satz 2 starten")
        tap("Satz 2 fertig")
        tap(app.buttons["exercise-list"])
        tap("Training beenden")
        XCTAssert(app.staticTexts["1 Sieg heute"].waitForExistence(timeout: 5))
        capture("19-win")
    }

    func testShortWorkoutAndExerciseInfo() {
        setUpLargeGym(capturing: false)
        tap(app.buttons.matching(startsWith("Dips")).firstMatch)
        XCTAssert(app.staticTexts.matching(startsWith("Trainiert")).firstMatch.waitForExistence(timeout: 5))
        capture("60-info")
        tap("Fertig")
        tap("Weniger Zeit?")
        tap("30", on: "61-short-45")
        tap("So trainieren", on: "62-short-30")
        XCTAssert(app.buttons["Satz 1 fertig"].waitForExistence(timeout: 5))
        XCTAssert(app.buttons["exercise-list"].label.contains("von 3"))
    }

    func testGymIsRecognisedByLocation() {
        XCUIDevice.shared.location = XCUILocation(location: CLLocation(latitude: 48.0, longitude: 9.0))
        setUpLargeGym(capturing: false)
        tap(app.buttons["Gym: Mein Gym"])
        flip(app.switches.matching(startsWith("Gym automatisch")).firstMatch)
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = springboard.buttons.matching(NSPredicate(format: "label CONTAINS 'While Using'")).firstMatch
        if allow.waitForExistence(timeout: 15) { allow.tap() }
        Thread.sleep(forTimeInterval: 3)
        tap("Hier trainieren", on: "75-detection-on")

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

    func testLogbookAndWaist() {
        setUpLargeGym(capturing: false)
        tap("Einstellungen")
        app.swipeUp()
        tap("Logbuch", on: "80-modules")
        let waist = app.switches.matching(startsWith("Taille")).firstMatch
        XCTAssert(waist.waitForExistence(timeout: 5))
        flip(waist)
        tap("Fertig")

        tap("Training starten")
        app.buttons["Schwerer"].tap()
        tap("Satz 1 fertig", on: "81-logbook")
        tap(app.buttons.matching(startsWith("Pause")).firstMatch, on: "82-logbook-rest")
        tap("Satz 2 fertig")
        XCTAssert(app.buttons.matching(startsWith("Schrägbankdrücken")).firstMatch.waitForExistence(timeout: 5))
        capture("83-logbook-next")
        tap(app.buttons.matching(startsWith("Pause")).firstMatch)
        tap("Training beenden")
        XCTAssert(app.staticTexts["Starker Anfang"].waitForExistence(timeout: 5))
        tap("Fertig")

        app.tabBars.buttons["Verlauf"].tap()
        tap("Körper")
        tap(app.buttons.matching(startsWith("Taille")).firstMatch)
        tap("Weiter", on: "84-waist-ribs")
        tap("Weiter")
        tap("Weiter", on: "85-waist-tape")
        tap("Weiter")
        tap("Sichern", on: "86-waist-values")
        XCTAssert(app.buttons.matching(startsWith("Taille")).firstMatch.waitForExistence(timeout: 5))
        capture("87-waist-done")
    }

    /// Taps through the sheet of iOS, so this also notices if the app may not use Apple Health at all.
    func testAppleHealthConnects() {
        setUpLargeGym(capturing: false)
        tap("Einstellungen")
        app.swipeUp()
        let connect = app.switches.matching(startsWith("Verbinden")).firstMatch
        XCTAssert(connect.waitForExistence(timeout: 5))
        capture("70-health-off")
        flip(connect)
        // On a fresh simulator Apple Health needs a while. The sheet runs in a process that tests cannot look into:
        // wait until it covers the switch, then tap where the buttons are.
        let isCovered = expectation(for: NSPredicate(format: "isHittable == false"), evaluatedWith: connect)
        wait(for: [isCovered], timeout: 150)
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
        tap("Körper")
        tap("Gewicht eintragen")
        app.textFields.firstMatch.typeText("81,4")
        tap("Sichern")
        Thread.sleep(forTimeInterval: 4)
        XCTAssertEqual(app.state, .runningForeground)
        capture("74-weight-in-health")
    }

    func testBarbellGoesFromWarmUpToWork() {
        setUpLargeGym(capturing: false)
        tap(app.buttons["Limbs A"])
        tap("Training starten")
        tap(app.buttons["exercise-list"])
        tap(app.cells.buttons.matching(startsWith("Rumänisches")).firstMatch)
        let heavier = app.buttons["Schwerer"]
        XCTAssert(heavier.waitForExistence(timeout: 5))
        for _ in 0..<32 { heavier.tap() }
        XCTAssert(app.staticTexts["100"].waitForExistence(timeout: 5))
        tap("Aufgewärmt, weiter", on: "20-warm-up")
        tap("Aufgewärmt, weiter", on: "21-warm-up-2")
        tap("Satz 1 fertig", on: "22-barbell")
    }

    func testLanguageChangesWithoutRestart() {
        tap(app.buttons["English"])
        tap("Let's go", on: "23-welcome-english")
        for _ in 0..<4 { tap("Continue") }
        tap("To the first workout")
        tap("Settings")
        tap(app.buttons["Deutsch"], on: "24-settings")
        XCTAssert(app.buttons["Training starten"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Plan"].tap()
        tap("Bearbeiten", on: "25-plan")
        tap("Fertig")
        tap(app.staticTexts["Torso A"].firstMatch)
        app.swipeUp()
        tap("Übung hinzufügen", on: "25b-plan-day")
        XCTAssert(app.buttons["Brust"].waitForExistence(timeout: 5))
        capture("25c-picker")
    }

    func testGymCanBeAdjusted() {
        setUpLargeGym(capturing: false)
        tap(app.buttons["Gym: Mein Gym"])
        tap("Gyms und Geräte", on: "29-gym-choice")
        tap(app.cells.staticTexts["Mein Gym"].firstMatch)
        tap("Kurzhanteln und Scheiben", on: "26-gym")
        tap("Sichern", on: "27-free-weights")
        app.swipeUp()
        tap(app.staticTexts["Latzug weit"].firstMatch)
        app.swipeUp()
        XCTAssert(app.staticTexts["Gleiche Gewichte für die ganze Station"].waitForExistence(timeout: 5))
        tap("Gerät sichern", on: "28-machine")
    }

    // MARK: - Helpers

    private func setUpLargeGym(capturing isCapturing: Bool) {
        tap("Los geht's", on: isCapturing ? "01-welcome" : nil)
        tap("Weiter", on: isCapturing ? "02-plan" : nil)
        tap("Weiter", on: isCapturing ? "03-gym" : nil)
        tap("Weiter", on: isCapturing ? "04-weights" : nil)
        tap("Weiter", on: isCapturing ? "05-machines" : nil)
        tap("Zum ersten Training", on: isCapturing ? "06-ready" : nil)
    }

    /// The label of a switch does not react, only the knob at its right end.
    private func flip(_ element: XCUIElement) {
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
    }

    private func startsWith(_ text: String) -> NSPredicate {
        NSPredicate(format: "label BEGINSWITH %@", text)
    }

    private func tap(_ button: String, on screen: String? = nil) {
        tap(app.buttons[button].firstMatch, on: screen)
    }

    private func tap(_ element: XCUIElement, on screen: String? = nil) {
        if !element.waitForExistence(timeout: 10) {
            let labels = app.buttons.allElementsBoundByIndex.map(\.label).joined(separator: " | ")
            XCTFail("\(element) is missing. Buttons on screen: \(labels)")
        }
        if let screen { capture(screen) }
        element.tap()
    }

    private func capture(_ name: String) {
        // Sheets need a moment to settle.
        Thread.sleep(forTimeInterval: 0.6)
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
