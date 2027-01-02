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
        tap(app.buttons["kind-of-chest-press"], on: "04-machines")
        tap("Fertig", on: "04b-kind")
        tap("Weiter")
        tap("Weiter", on: "05-weights")
        tap("Zum ersten Training")
    }

    func testSetupWorkoutAndSummary() {
        goThroughSetup()

        tap("Training starten", on: "07-today")
        // Dumbbells: two sets, with the rest skipped in between. Their weights were looked at in the guide.
        // How to do it is one tap away until the first set is done.
        tap("So geht's", on: "07b-dumbbell-set")
        // Without a history there is no choice between two halves, only the sentences.
        XCTAssert(app.descendants(matching: .any).matching(identifier: "technique").firstMatch.waitForExistence(timeout: 5))
        tap("Fertig", on: "07c-how-to")
        finishFirstSet()
        XCTAssert(app.buttons["Satz 2 starten"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["So geht's"].exists)
        tap("Satz 2 starten", on: "08-rest")
        tap("Satz 2 fertig")
        XCTAssert(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Dips'")).firstMatch.exists)
        tap(app.buttons["go-on"], on: "09-exercise-done")
        tap("Satz 1 starten")
        XCTAssert(app.descendants(matching: .any).matching(startsWith("Schaffst du keine")).firstMatch.waitForExistence(timeout: 5))
        XCTAssert(app.buttons["So geht's"].exists)
        capture("09b-body-weight-first-time")
        app.buttons["Schwerer"].tap()
        tap("Satz 1 fertig", on: "10-body-weight")
        // The button is gone, the figure still leads there.
        tap(app.buttons["figure"])
        tap("Fertig", on: "10b-how-to")

        // A machine with a stack.
        tap(app.buttons["exercise-list"])
        tap(app.buttons["today-pec-deck"], on: "11-list")
        // Nobody has looked at this machine yet.
        tap("Stimmt", on: "11b-check")
        app.steppers["stack"].coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.8)).tap()
        finishFirstSet(on: "12-stack")
        XCTAssertFalse(app.staticTexts["Wie viele gingen noch?"].exists)
        tap(app.buttons["set-1"])
        tap("Löschen", on: "12c-change-set")
        XCTAssert(app.buttons["Satz 1 fertig"].waitForExistence(timeout: 5))

        // The machine is taken.
        tap(app.buttons["swap"])
        tap(app.buttons.matching(startsWith("Fliegende am Kabelzug von unten")).firstMatch, on: "13-swap")
        tap(app.buttons["swap-now"])
        // Its question about the weights is new.
        XCTAssert(app.buttons["Stimmt"].waitForExistence(timeout: 5))
        XCTAssert(app.staticTexts["Fliegende am Kabelzug von unten"].exists)
        capture("14-cable-after-swap")

        tap(app.buttons["exercise-list"])
        tap("Training beenden")
        XCTAssert(app.staticTexts["Starker Anfang"].waitForExistence(timeout: 5))
        capture("15-summary")
        closeSummary()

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
        closeSummary()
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
        // One suggestion for each answer.
        tap("5-mal", on: "28-plan-usual")
        XCTAssert(app.buttons.matching(startsWith("5er-Split")).firstMatch.isSelected)
        tap("6-mal", on: "28-plan-five")
        XCTAssert(app.buttons.matching(startsWith("Push/Pull/Legs")).firstMatch.isSelected)
        XCTAssertFalse(app.buttons.matching(startsWith("5er-Split")).firstMatch.exists)
        tap("2-mal", on: "28-plan-six")
        XCTAssert(app.buttons.matching(startsWith("Ganzkörper")).firstMatch.isSelected)
        tap("Weiter", on: "28b-plan-twice")
        tap(app.buttons.matching(startsWith("Kleines Gym")).firstMatch)
        tap("Zum ersten Training", on: "28c-small-gym")
        XCTAssert(app.buttons["Training starten"].waitForExistence(timeout: 5))
        capture("28d-today")
        train("Ganzkörper B")
        let instead = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'das fehlt hier'")).firstMatch
        XCTAssert(instead.waitForExistence(timeout: 5))
        capture("28e-replaced")
    }

    /// At home nothing is there until somebody says so: dumbbells one by one, and bars with a switch.
    func testAtHome() {
        tap("Los geht's")
        tap("Weiter")
        tap("Weiter")
        tap(app.buttons.matching(startsWith("Zuhause")).firstMatch)
        XCTAssertEqual(app.textFields.firstMatch.value as? String, "Zuhause")
        XCTAssertFalse(app.buttons.matching(startsWith("Geräte und Gewichte ansehen")).firstMatch.exists)
        tap("Weiter", on: "28f-home")
        tap(app.buttons["one-more"], on: "28g-no-dumbbells")
        for keys in [["4"], ["7", ",", "5"], ["1", "2"], ["2", "0"]] {
            for key in keys { tap(app.buttons["key-\(key)"]) }
            tap("Hinzufügen")
        }
        tap("Fertig", on: "28h-keypad")
        XCTAssert(app.buttons["dumbbell-7500"].waitForExistence(timeout: 5))
        tap(app.buttons["dumbbell-20000"], on: "28i-dumbbells")
        XCTAssert(app.buttons["dumbbell-20000"].waitForNonExistence(timeout: 5))
        tap("Weiter")
        XCTAssert(app.staticTexts["Hast du eine Stange?"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Scheiben"].exists)
        flip(app.switches["has-barbell"].firstMatch)
        XCTAssert(app.staticTexts["Scheiben"].waitForExistence(timeout: 5))
        tap("Zum ersten Training", on: "28j-bars")
        XCTAssert(app.buttons["Training starten"].waitForExistence(timeout: 5))
        XCTAssert(app.buttons["Gym: Zuhause"].exists)
        let instead = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'das fehlt hier'")).firstMatch
        XCTAssert(instead.waitForExistence(timeout: 5))
        capture("28k-home-today")
    }

    /// Who comes from another app brings the plan along. Only the gym is asked then, and its name can stay as it is.
    func testImportBeforeAnythingElse() {
        tap(app.buttons["bring-history"], on: "29-welcome")
        tap("Abbrechen")
        tap(app.buttons["bring-history"])
        // Who only has a new iPhone brings a backup.
        tap(app.buttons.matching(startsWith("Encore")).firstMatch)
        XCTAssert(app.buttons["Datei wählen"].waitForExistence(timeout: 5))
        capture("29a-backup")
        tap(app.buttons.matching(startsWith("Alpha Progression")).firstMatch)
        tap("Dateien wählen", on: "29b-source")
        tap("Weiter", on: "29c-selection")
        // No gym exists yet, so the question which one it was is left out.
        XCTAssert(app.staticTexts["Was ist das?"].waitForExistence(timeout: 5))
        tap("Importieren", on: "29d-exercises")
        XCTAssert(app.staticTexts["Dein Verlauf ist da"].waitForExistence(timeout: 10))
        XCTAssert(app.descendants(matching: .any).matching(startsWith("Fehlt im Plan")).firstMatch.exists)
        tap("Weiter", on: "29f-imported")
        XCTAssert(app.staticTexts["Wo trainierst du?"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["3-mal"].exists)
        let name = app.textFields.firstMatch
        XCTAssertEqual(name.value as? String, "Mein Gym")
        tap(name)
        app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 12) + "\n")
        tap("Zum Training", on: "29g-gym")
        XCTAssert(app.buttons["Training starten"].waitForExistence(timeout: 5))
        XCTAssert(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Mein Gym'")).firstMatch.exists)
        capture("29h-today")
    }

    /// An own plan starts empty, and every screen shows the way to the first exercise.
    func testOwnPlan() {
        tap("Los geht's")
        tap("Weiter")
        tap(app.buttons.matching(startsWith("Eigener Plan")).firstMatch)
        tap("Weiter")
        XCTAssertFalse(app.buttons["Zum ersten Training"].exists)
        tap("Plan anlegen", on: "26-own-plan-gym")
        XCTAssert(app.staticTexts["Noch keine Übung"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Training starten"].exists)
        app.tabBars.buttons["Verlauf"].tap()
        tap("Zum Training", on: "26b-history-empty")
        tap("Übungen hinzufügen", on: "26c-today-empty")

        // The day is open in the plan. With its first exercise the workout can start.
        tap(app.buttons["add-exercise"], on: "26d-day")
        tap("Brust")
        tap(app.buttons.matching(startsWith("Brustpresse")).firstMatch, on: "26e-picker")
        tap("Zu Tag 1 hinzufügen")
        app.tabBars.buttons["Heute"].tap()
        XCTAssert(app.buttons["Training starten"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Doch einen fertigen Plan nehmen"].exists)
        XCTAssert(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Sätze, ' AND label CONTAINS 'Neu'")).firstMatch.exists)
        XCTAssert(app.staticTexts.matching(startsWith("1 Übung, ")).firstMatch.exists)
        capture("26f-today-new")
    }

    func testReadyPlanInsteadOfOwn() {
        tap("Los geht's")
        tap("Weiter")
        tap(app.buttons.matching(startsWith("Eigener Plan")).firstMatch)
        tap("Weiter")
        tap(app.buttons.matching(startsWith("Kleines Gym")).firstMatch)
        tap("Plan anlegen")
        tap("Doch einen fertigen Plan nehmen")
        tap(app.buttons.matching(startsWith("Ganzkörper")).firstMatch, on: "27-ready-plan")
        tap("Plan übernehmen")
        XCTAssert(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Heute: Ganzkörper A'")).firstMatch.waitForExistence(timeout: 5))
        // The small gym does not have everything for the second day.
        train("Ganzkörper B")
        let instead = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'das fehlt hier'")).firstMatch
        XCTAssert(instead.waitForExistence(timeout: 5))
        tap("Training starten", on: "27b-today")
        XCTAssert(app.buttons["exercise-list"].waitForExistence(timeout: 10))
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
