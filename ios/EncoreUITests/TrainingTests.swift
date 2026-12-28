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

    func testBarbellGoesFromWarmUpToWork() {
        tap(app.buttons["Limbs A"])
        tap("Training starten")
        tap(app.buttons["exercise-list"])
        tap(app.buttons["today-barbell-romanian-deadlift"])
        let heavier = app.buttons["Schwerer"]
        XCTAssert(heavier.waitForExistence(timeout: 5))
        for _ in 0..<32 { heavier.tap() }
        XCTAssert(app.staticTexts["100"].waitForExistence(timeout: 5))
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
        tap("Arme und Kabelzug")
        tap(app.buttons.matching(startsWith("Hammer Curls")).firstMatch)
        tap(app.buttons["today-hammer-curl"], on: "97-added")
        tap("Satz 1 fertig")
        tap(app.buttons["exercise-list"])
        tap("Training beenden")
        tap("In den Plan", on: "98-summary")
        XCTAssertFalse(app.buttons["In den Plan"].exists)
        tap("Fertig")
        app.tabBars.buttons["Plan"].tap()
        tap(app.staticTexts["Torso A"].firstMatch)
        app.swipeUp()
        tap(app.staticTexts["Hammer Curls"].firstMatch)
        flip(app.switches.matching(startsWith("Eigene Pause")).firstMatch)
        XCTAssert(app.staticTexts["1:30"].waitForExistence(timeout: 5))
        capture("99-own-rest")
    }

    func testSetOnTheLockScreen() {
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
        _ = springboard.buttons["Satz 1 fertig"].firstMatch.waitForExistence(timeout: 60)
        capture("100-lock-screen")
        press("Satz 1 fertig", until: "Pause beenden", in: springboard, "101-lock-screen-rest")
        springboard.buttons["+30 s"].firstMatch.tap()
        Thread.sleep(forTimeInterval: 3)
        capture("101b-lock-screen-longer")
        press("Pause beenden", until: "Satz 2 fertig", in: springboard, "102-lock-screen-second")
        press("Satz 2 fertig", until: "Pause beenden", in: springboard, "102b-lock-screen-next-exercise")
        press("Pause beenden", until: "Satz 1 fertig", in: springboard, "102c-lock-screen-next-set")
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssert(app.buttons["set-1"].waitForExistence(timeout: 10))
        capture("103-back-in-app")
        // The rest was ended out there, so nothing but the next exercise is left to choose.
        XCTAssert(app.buttons["set-2"].exists)
        XCTAssert(app.buttons.matching(startsWith("Weiter: Dips")).firstMatch.exists)
        XCTAssertFalse(app.buttons["30 Sekunden länger ruhen"].exists)
    }

    /// The first tap may only wake the screen. A second one on the same button never counts twice.
    private func press(_ button: String, until next: String, in springboard: XCUIApplication, _ screen: String) {
        for attempt in 1...3 {
            if springboard.buttons["Allow"].exists { springboard.buttons["Allow"].tap() }
            if springboard.buttons[button].firstMatch.exists { springboard.buttons[button].firstMatch.tap() }
            NSLog("Tapped \(button), attempt \(attempt)")
            let isThere = springboard.buttons[next].firstMatch.waitForExistence(timeout: 20)
            capture(isThere ? screen : "\(screen)-attempt-\(attempt)")
            if isThere { return }
        }
        XCTFail("\(button) does nothing")
    }

    func testLogbookAndWaist() {
        tap("Einstellungen")
        tap("Pause zwischen den Sätzen")
        tap("Immer gleich", on: "79-rest")
        tap("Passend", on: "79b-rest-fixed")
        tap("Fertig")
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
