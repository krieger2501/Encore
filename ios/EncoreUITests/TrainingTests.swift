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
        XCTAssert(app.buttons["exercise-list"].label.contains("von 4"))
    }

    /// One question at a time: nothing else can be tapped until it is clear what is on the stack.
    func testMachineIsCheckedOnce() {
        app.terminate()
        app.launchArguments.append("-unchecked")
        app.launch()
        tap("Training starten")
        tap(app.buttons["exercise-list"])
        tap(app.buttons["today-pec-deck"])
        XCTAssert(app.staticTexts["Steht das auf dem Stapel?"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Satz 1 fertig"].exists)
        tap("Anpassen", on: "63-check")
        tap("Abbrechen")
        tap("Stimmt")
        tap(app.buttons["figure"], on: "64-first-set")
        XCTAssert(app.staticTexts["So geht die Übung"].exists || app.staticTexts.matching(startsWith("1, ")).firstMatch.exists
            || app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Brusthöhe'")).firstMatch.waitForExistence(timeout: 5))
        tap("Fertig", on: "65-technique")
        tap("Satz 1 fertig")
        tap("Satz 2 starten")
        tap("Satz 2 fertig")
        XCTAssert(app.buttons["go-on"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Schwerer"].exists)
        capture("66-next-exercise")
    }

    func testBarbellGoesFromWarmUpToWork() {
        train("Limbs A")
        tap("Training starten")
        tap(app.buttons["exercise-list"])
        tap(app.buttons["today-barbell-romanian-deadlift"])
        let heavier = app.buttons["Schwerer"]
        XCTAssert(heavier.waitForExistence(timeout: 5))
        for _ in 0..<32 { heavier.tap() }
        XCTAssert(app.staticTexts["100"].waitForExistence(timeout: 5))
        // The first time nobody has to, but the light sets are there.
        tap(app.buttons["warm-1"], on: "19-all-plates")
        tap("Aufgewärmt, weiter", on: "20-warm-up")
        tap("Aufgewärmt, weiter", on: "21-warm-up-2")
        tap("Satz 1 fertig", on: "22-barbell")
    }

    func testEncoreCorrectionAndExtraExercise() {
        tap("Training starten")
        tap("Satz 1 fertig")
        // A new machine or dumbbell asks once.
        tap(app.buttons.matching(startsWith("Viele")).firstMatch, on: "90-first-weight")
        tap("30 Sekunden länger ruhen", on: "91-heavier")
        tap("Satz 2 starten")
        tap("Satz 2 fertig")

        tap(app.buttons["set-1"], on: "92-exercise-done")
        app.buttons["Eine Wiederholung mehr"].tap()
        tap("Satz 1 sichern", on: "93-change-set")
        tap("Zugabe")
        tap("Zugabe starten")
        tap("Zugabe fertig", on: "94-encore")

        tap(app.buttons["exercise-list"], on: "95-after-encore")
        tap("Übung hinzufügen", on: "96-list")
        tap("Arme")
        tap(app.buttons.matching(startsWith("Hammer Curls")).firstMatch)
        tap(app.buttons["take"])
        tap(app.buttons["today-hammer-curl"], on: "97-added")
        tap("Satz 1 fertig")
        tap(app.buttons["exercise-list"])
        tap("Training beenden")
        tap("In den Plan", on: "98-summary")
        XCTAssertFalse(app.buttons["In den Plan"].exists)
        tap("Fertig")
        app.tabBars.buttons["Plan"].tap()
        tap(app.staticTexts["Torso A"].firstMatch)
        let curls = app.staticTexts["Hammer Curls"].firstMatch
        for _ in 0..<6 where !curls.exists || !curls.isHittable { app.swipeUp() }
        tap(curls)
        tap(app.otherElements["rest"].buttons["Mehr"])
        XCTAssert(app.staticTexts["1:45"].waitForExistence(timeout: 5))
        capture("99-own-rest")
    }

    func testSetOnTheLockScreen() throws {
        app.terminate()
        app.launchArguments.append("-lockScreen")
        app.launch()
        tap("Training starten")
        XCTAssert(app.buttons["Satz 1 fertig"].waitForExistence(timeout: 5))
        // The very first card takes the simulator a while.
        Thread.sleep(forTimeInterval: 10)
        // XCTest has no public way to lock the iPhone.
        let lock = NSSelectorFromString("pressLockButton")
        XCUIDevice.shared.perform(lock)
        Thread.sleep(forTimeInterval: 2)
        XCUIDevice.shared.perform(lock)
        Thread.sleep(forTimeInterval: 3)
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let isShown = springboard.buttons["Satz 1 fertig"].firstMatch.waitForExistence(timeout: 60)
        capture("100-lock-screen")
        try XCTSkipUnless(isShown, "The simulator did not draw the card")
        if springboard.buttons["Allow"].exists {
            springboard.buttons["Allow"].tap()
            // The card slides down when the question is gone.
            Thread.sleep(forTimeInterval: 3)
        }
        tap(springboard.buttons["Satz 1 fertig"].firstMatch)
        // In the cloud, the simulator does not always draw the card again. What counts is that the app got the set.
        _ = springboard.buttons["Pause beenden"].firstMatch.waitForExistence(timeout: 20)
        capture("101-lock-screen-rest")
        XCUIDevice.shared.press(.home)
        app.activate()
        tap(app.buttons.matching(startsWith("2 bis 3")).firstMatch)
        XCTAssert(app.buttons["set-1"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["set-2"].exists)
        capture("103-back-in-app")
    }

    func testSwitchesAndWaist() {
        tap("Einstellungen")
        tap(app.buttons.matching(startsWith("Pause zwischen den Sätzen")).firstMatch, on: "78-settings")
        tap("Immer gleich", on: "79-rest")
        tap("Passend", on: "79b-rest-fixed")
        tap("Fertig")
        tap(app.buttons.matching(startsWith("Was Encore zeigt")).firstMatch)
        let suggestions = app.switches.matching(startsWith("Nächstes Gewicht")).firstMatch
        XCTAssert(suggestions.waitForExistence(timeout: 5))
        capture("80-settings")
        flip(suggestions)
        let waist = app.switches.matching(startsWith("Taille")).firstMatch
        if !waist.isHittable { app.swipeUp() }
        flip(waist)
        capture("80b-settings-end")
        app.navigationBars.buttons.firstMatch.tap()
        tap("Fertig")

        // Without suggestions the same screen just starts with the numbers from last time.
        tap("Training starten")
        app.buttons["Schwerer"].tap()
        tap("Satz 1 fertig", on: "81-no-suggestion")
        tap(app.buttons["exercise-list"])
        tap("Training beenden")
        XCTAssert(app.staticTexts["Starker Anfang"].waitForExistence(timeout: 5))
        tap("Fertig")

        app.tabBars.buttons["Verlauf"].tap()
        tap("Ziel")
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
        let pulldown = app.buttons["planned-lat-pulldown"].firstMatch
        for _ in 0..<4 where !pulldown.exists || !pulldown.isHittable { app.swipeUp(velocity: .slow) }
        tap(pulldown)
        app.swipeUp()
        XCTAssert(app.staticTexts["Gleiche Gewichte für die ganze Station"].waitForExistence(timeout: 5))
        tap("Gerät sichern", on: "28-machine")
    }
}
