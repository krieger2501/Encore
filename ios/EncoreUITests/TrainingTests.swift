import XCTest

/// Everything around a workout and the gym.
final class TrainingTests: EncoreTestCase {
    func testShortWorkoutAndExerciseInfo() {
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

    func testBarbellGoesFromWarmUpToWork() {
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

    func testLogbookAndWaist() {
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

    func testGymCanBeAdjusted() {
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
}
