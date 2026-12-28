import XCTest

/// The first launch, and the first two workouts right after it.
final class SetupTests: EncoreTestCase {
    override var startsReady: Bool { false }

    func goThroughSetup() {
        tap("Los geht's", on: "01-welcome")
        tap("Weiter", on: "02-plan")
        tap("Weiter", on: "03-gym")
        tap("Weiter", on: "04-weights")
        tap("Weiter", on: "05-machines")
        tap("Zum ersten Training", on: "06-ready")
    }

    func testSetupWorkoutAndSummary() {
        goThroughSetup()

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
        tap(app.buttons["today-pec-deck"], on: "11-list")
        app.steppers["stack"].coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.8)).tap()
        tap("Satz 1 fertig", on: "12-stack")
        tap(app.buttons["set-1"], on: "12b-first-weight")
        tap("Satz löschen", on: "12c-change-set")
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
        XCTAssert(app.staticTexts["Für heute geschafft"].waitForExistence(timeout: 5))
        tap(app.buttons["Torso A"], on: "16-next-day")
        tap("Training starten", on: "17-suggestions")
        tap("Bin schon warm", on: "17b-warm-up")
        app.buttons["Eine Wiederholung mehr"].tap()
        app.buttons["Eine Wiederholung mehr"].tap()
        tap("Satz 1 fertig", on: "18-second-time")
        tap("Satz 2 starten")
        tap("Satz 2 fertig")
        tap(app.buttons["exercise-list"])
        tap("Training beenden")
        XCTAssert(app.staticTexts["1 Sieg heute"].waitForExistence(timeout: 5))
        capture("19-win")
        tap("Fertig")
        app.tabBars.buttons["Verlauf"].tap()
        // Today's column in the week opens both workouts.
        tap(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Übungen' AND label CONTAINS ','")).firstMatch, on: "19b-week")
        tap(app.buttons.matching(startsWith("Torso A")).firstMatch, on: "19c-day")
        XCTAssert(app.staticTexts["besser als davor"].waitForExistence(timeout: 5))
        tap(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'sets-'")).firstMatch, on: "19d-workout")
        tap("Eine Wiederholung mehr", on: "19e-correct")
        tap("Satz hinzufügen")
        tap("Sichern", on: "19f-added")
        capture("19g-corrected")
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
}
