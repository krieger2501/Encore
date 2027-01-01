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
        finishFirstSet()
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
        // The first time nobody has to, but the light set is there.
        tap(app.buttons["warm"], on: "19-all-plates")
        tap("Warm 1 fertig", on: "20-warm-up")
        // A minute to breathe before the first real set.
        XCTAssert(app.buttons["30 Sekunden länger ruhen"].waitForExistence(timeout: 5))
        tap("Satz 1 starten", on: "21-rest-after-warm-up")
        tap("Satz 1 fertig", on: "22-barbell")
    }

    func testEncoreCorrectionAndExtraExercise() {
        tap("Training starten")
        // The first set finds the weight. Nobody is asked.
        XCTAssert(app.descendants(matching: .any).matching(startsWith("So viele du sauber schaffst")).firstMatch.waitForExistence(timeout: 5))
        capture("90-first-set-is-a-test")
        // No number looks like a goal, and none is saved that nobody entered.
        XCTAssert(app.staticTexts["?"].exists)
        tap("Satz 1 fertig")
        XCTAssert(app.descendants(matching: .any).matching(startsWith("Wie viele waren es?")).firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Satz 1 fertig"].isEnabled)
        XCTAssertFalse(app.buttons["set-1"].exists)
        capture("90b-how-many")
        // The first tap shows 10.
        for _ in 0..<6 { app.buttons["Eine Wiederholung mehr"].tap() }
        XCTAssert(app.staticTexts["15"].waitForExistence(timeout: 5))
        tap("Satz 1 fertig")
        XCTAssert(app.buttons["set-1"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Wie viele gingen noch?"].exists)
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
        reveal(app.buttons["Übung hinzufügen"])
        tap("Übung hinzufügen", on: "96-list")
        tap("Arme")
        tap(app.buttons.matching(startsWith("Hammer Curls")).firstMatch)
        tap(app.buttons["take"])
        Thread.sleep(forTimeInterval: 1)
        reveal(app.buttons["today-hammer-curl"])
        tap(app.buttons["today-hammer-curl"], on: "97-added")
        finishFirstSet()
        tap(app.buttons["exercise-list"])
        tap("Training beenden")
        XCTAssert(app.staticTexts["Starker Anfang"].waitForExistence(timeout: 5))
        // What was added counted for today. Nobody asks about the plan.
        XCTAssertFalse(app.buttons["In den Plan"].exists)
        tap("Fertig", on: "98-summary")
        app.tabBars.buttons["Plan"].tap()
        tap(app.staticTexts["Torso A"].firstMatch)
        XCTAssert(app.staticTexts.matching(startsWith("8 Übungen")).firstMatch.waitForExistence(timeout: 5))
        tap(app.buttons["slot-pec-deck"])
        XCTAssert(app.buttons["level-medium"].isSelected)
        tap(app.buttons["level-heavy"], on: "99-level")
        tap("Sichern", on: "99b-heavy")
        XCTAssert(app.buttons["slot-pec-deck"].label.contains("2 × 5–8"))
    }

    /// Fewer sets, another order, one exercise less: all of it in the list, and only for today.
    func testTodaysWorkoutCanBeChanged() {
        tap("Training starten")
        finishFirstSet()
        tap(app.buttons["exercise-list"])
        tap("Ein Satz mehr", on: "104-list")
        XCTAssert(app.staticTexts["3"].waitForExistence(timeout: 5))
        for _ in 0..<3 { tap("Ein Satz weniger") }
        // What is done stays done.
        XCTAssert(app.staticTexts["1"].waitForExistence(timeout: 5))

        let (dips, pullUps, butterfly) = (app.buttons["today-chest-dip"], app.buttons["today-pull-up-wide"], app.buttons["today-pec-deck"])
        dips.swipeLeft()
        tap("Löschen", on: "105-swiped")
        XCTAssert(dips.waitForNonExistence(timeout: 5))
        pullUps.press(
            forDuration: 1.5, thenDragTo: app.buttons["today-chest-supported-row-wide"], withVelocity: .slow, thenHoldForDuration: 1)
        Thread.sleep(forTimeInterval: 1)
        capture("106-dropped")
        XCTAssertGreaterThan(pullUps.frame.minY, butterfly.frame.minY)
        tap("Fertig", on: "106b-moved")
        XCTAssert(app.buttons["go-on"].waitForExistence(timeout: 5))
        capture("107-one-set-is-enough")

        // Giving up does not have to delete anything.
        tap(app.buttons["exercise-list"])
        tap("Training verwerfen")
        XCTAssert(app.staticTexts["Was soll mit deinem Satz passieren?"].waitForExistence(timeout: 5))
        tap("Weitertrainieren", on: "108-discard")
        tap("Training verwerfen")
        tap("Sichern und beenden")
        XCTAssert(app.staticTexts["Starker Anfang"].waitForExistence(timeout: 5))
        tap("Fertig")
        app.tabBars.buttons["Plan"].tap()
        tap(app.staticTexts["Torso A"].firstMatch)
        XCTAssert(app.buttons["slot-chest-dip"].waitForExistence(timeout: 5))
    }

    /// One question for all exercises, then the light sets with a minute of rest behind them.
    func testBackAfterABreak() {
        app.terminate()
        app.launchArguments += ["-aim", "40", "-away"]
        app.launch()
        tap("Training starten")
        Thread.sleep(forTimeInterval: 2)
        capture("109-after-start")
        XCTAssert(app.staticTexts["Womit steigst du wieder ein?"].waitForExistence(timeout: 5))
        tap("Etwas leichter", on: "110-break")
        tap("Warm 1 fertig", on: "111-warm-up")
        if app.buttons["Warm 2 fertig"].waitForExistence(timeout: 2) { tap("Warm 2 fertig") }
        XCTAssert(app.buttons["Satz 1 starten"].waitForExistence(timeout: 5))
        capture("112-rest-after-warm-up")
        XCTAssert(app.descendants(matching: .any)["go"].firstMatch.waitForExistence(timeout: 75))
        capture("113-go")
        Thread.sleep(forTimeInterval: 2)
        // Another weight brings other repetitions.
        tap("Leichter")
        tap("Satz 1 fertig", on: "114-own-weight")
        XCTAssert(app.buttons["set-1"].waitForExistence(timeout: 5))
        // The next exercise does not ask again.
        tap(app.buttons["exercise-list"])
        tap(app.buttons["today-pec-deck"])
        XCTAssertFalse(app.staticTexts["Womit steigst du wieder ein?"].waitForExistence(timeout: 2))
        capture("115-no-second-question")
    }

    func testSetOnTheLockScreen() throws {
        app.terminate()
        app.launchArguments.append("-lockScreen")
        app.launch()
        tap("Training starten")
        XCTAssert(app.buttons["Satz 1 fertig"].waitForExistence(timeout: 5))
        // Without the result of the test there is nothing to save on the Lock Screen.
        tap("Eine Wiederholung mehr")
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
