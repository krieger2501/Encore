import XCTest

/// The first launch, and the first two workouts right after it.
final class SetupTests: EncoreTestCase {
    override var startsReady: Bool { false }

    func goThroughSetup() {
        tap("Los geht's", on: "01-welcome")
        tap("Weiter", on: "01b-goal")
        // These tests know the days of Torso/Limbs.
        tap("4-mal")
        tap("Weiter", on: "02-plan")
        // Weights and machines can wait, but a look is possible.
        tap(app.buttons.matching(startsWith("Geräte und Gewichte ansehen")).firstMatch, on: "03-gym")
        tap("Weiter", on: "04-weights")
        tap("Alles da", on: "05-machines")
        tap("Zum ersten Training")
    }

    func testSetupWorkoutAndSummary() {
        goThroughSetup()

        tap("Training starten", on: "07-today")
        // Dumbbells: two sets, with the rest skipped in between. Their weights were looked at in the guide.
        tap("Satz 1 fertig", on: "07b-dumbbell-set")
        tap("Satz 2 starten", on: "08-rest")
        tap("Satz 2 fertig")
        XCTAssert(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Dips'")).firstMatch.exists)
        tap(app.buttons["go-on"], on: "09-exercise-done")
        tap("Satz 1 starten")
        app.buttons["Schwerer"].tap()
        tap("Satz 1 fertig", on: "10-body-weight")

        // A machine with a stack.
        tap(app.buttons["exercise-list"])
        tap(app.buttons["today-pec-deck"], on: "11-list")
        // Nobody has looked at this machine yet.
        tap("Stimmt", on: "11b-check")
        app.steppers["stack"].coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.8)).tap()
        tap("Satz 1 fertig", on: "12-stack")
        tap(app.buttons.matching(startsWith("2 bis 3")).firstMatch, on: "12b-first-weight")
        tap(app.buttons["set-1"])
        tap("Löschen", on: "12c-change-set")
        XCTAssert(app.buttons["Satz 1 fertig"].waitForExistence(timeout: 5))

        // The machine is taken.
        tap(app.buttons["Besetzt?"])
        tap(app.buttons.matching(startsWith("Fliegende am Kabelzug von unten")).firstMatch, on: "13-swap")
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
        tap("Trotzdem heute trainieren", on: "16-done-today")
        tap(app.buttons["choose-Torso A"])
        tap("Heute Torso A", on: "16b-choice")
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
        tap("Fertig")
        app.tabBars.buttons["Verlauf"].tap()
        // Today's column in the week opens both workouts.
        tap(app.buttons.matching(NSPredicate(format: "label MATCHES '.*, [1-9][0-9]* Übungen.*'")).firstMatch, on: "19b-week")
        tap(app.buttons.matching(startsWith("Torso A")).firstMatch, on: "19c-day")
        XCTAssert(app.staticTexts["besser als beim Mal davor"].waitForExistence(timeout: 5))
        tap(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'sets-'")).firstMatch, on: "19d-workout")
        tap("Eine Wiederholung mehr", on: "19e-correct")
        tap("Satz hinzufügen")
        tap("Sichern", on: "19f-added")
        capture("19g-corrected")
    }

    /// Three times full body is chosen at first. Twice a week in a small gym gets by without the machine that is not there.
    func testBeginnerInASmallGym() {
        tap("Los geht's")
        tap("Weiter")
        XCTAssert(app.buttons["3-mal"].waitForExistence(timeout: 5))
        XCTAssert(app.buttons["3-mal"].isSelected)
        XCTAssert(app.buttons.matching(startsWith("Ganzkörper")).firstMatch.isSelected)
        tap("2-mal", on: "26-plan-usual")
        XCTAssert(app.buttons.matching(startsWith("Ganzkörper")).firstMatch.isSelected)
        tap("Weiter", on: "26b-plan-twice")
        tap(app.buttons.matching(startsWith("Kleines Gym")).firstMatch)
        tap("Zum ersten Training", on: "26c-small-gym")
        XCTAssert(app.buttons["Training starten"].waitForExistence(timeout: 5))
        capture("26d-today")
        train("Ganzkörper B")
        let instead = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'das fehlt hier'")).firstMatch
        XCTAssert(instead.waitForExistence(timeout: 5))
        capture("26e-replaced")
    }

    func testLanguageChangesWithoutRestart() {
        tap(app.buttons["English"])
        tap("Let's go", on: "23-welcome-english")
        tap("Continue")
        tap("4 times")
        tap("Continue")
        tap("To the first workout")
        tap("Settings")
        tap(app.buttons["language"], on: "24-settings")
        tap("Deutsch", on: "24b-language")
        XCTAssert(app.buttons["Training starten"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Plan"].tap()
        tap("Bearbeiten", on: "25-plan")
        tap("Fertig")
        tap(app.staticTexts["Torso A"].firstMatch)
        for _ in 0..<6 where !app.buttons["add-exercise"].exists || !app.buttons["add-exercise"].isHittable { app.swipeUp() }
        tap(app.buttons["add-exercise"], on: "25b-plan-day")
        XCTAssert(app.buttons["Brust"].waitForExistence(timeout: 5))
        capture("25c-picker")
    }
}
