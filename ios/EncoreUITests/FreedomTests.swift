import XCTest

/// Everything that is different elsewhere: uneven stacks, plates, own exercises, notes, and training without a plan.
final class FreedomTests: EncoreTestCase {
    private func type(_ text: String, on plate: Int) {
        tap(app.buttons["plate-\(plate)"])
        for key in text { tap(app.buttons["key-\(key)"]) }
    }

    private func openMachine(_ name: String) {
        tap(app.buttons["Gym: Mein Gym"])
        // Behind the sheet, Today may show the same name.
        let machine = app.cells.staticTexts[name].firstMatch
        for _ in 0..<8 where !machine.exists || !machine.isHittable { app.swipeUp(velocity: .slow) }
        Thread.sleep(forTimeInterval: 1)
        tap(machine)
    }

    func testUnevenStackAndPlates() {
        openMachine("Butterfly")
        tap(app.buttons["machine-weight"], on: "150-machine")
        tap(app.buttons["kind-stack"], on: "151-kind")
        capture("152-plates")
        type("23", on: 1)
        type("27", on: 2)
        type("32", on: 3)
        // Rounded pounds: 23, 27, 32, 36, 41, 45.
        XCTAssertEqual(app.buttons["plate-5"].label, "Platte 5: 41 kg")
        capture("153-first-three")
        type("47", on: 6)
        tap("Nur diese", on: "154-from-here")
        capture("155-only-this")
        tap("Passt so")
        XCTAssert(app.buttons["machine-weight"].label.contains("Steckgewicht, 23 bis"))
        capture("156-machine-done")
        tap("Gerät sichern")

        let press = app.cells.staticTexts["Hackenschmidt"].firstMatch
        for _ in 0..<12 where !press.exists || !press.isHittable { app.swipeUp(velocity: .slow) }
        Thread.sleep(forTimeInterval: 1)
        tap(press)
        tap(app.buttons["machine-weight"])
        tap(app.buttons["kind-plates"])
        tap("Schwerer", on: "157-plate-loaded")
        tap(app.buttons.matching(startsWith("Scheiben in")).firstMatch, on: "158-machine-counts")
        capture("159-bars")
        tap("Abbrechen")
        tap("Passt so")
        tap("Gerät sichern", on: "160-with-plates")
        tap("Fertig")

        // The set screen shows what to put on.
        train("Limbs A")
        tap("Training starten")
        tap(app.buttons["exercise-list"])
        tap(app.buttons["today-hack-squat"])
        tap("Schwerer", on: "161-set-plates")
        capture("162-set-plates-heavier")

        // Six plates on each side still fit on the screen. The machine weighs 2.5 kg.
        let heavier = app.buttons["Schwerer"]
        for _ in 0..<66 { heavier.tap() }
        XCTAssert(app.staticTexts["190"].waitForExistence(timeout: 5))
        capture("163-many-plates")
        XCTAssert(app.staticTexts["Drauf: 3 × 25 + 15 + 2,5 + 1,25 kg"].exists)
        XCTAssertLessThanOrEqual(heavier.frame.maxX, app.windows.firstMatch.frame.maxX)
        tap(app.buttons["warm"])
        tap("Warm 1 fertig")
        tap("Warm 2 fertig", on: "163b-many-plates-warm-up")
        capture("163c-many-plates-to-add")
    }

    func testANewGymOnlyAsksForThePlan() {
        // With one gym its name opens the page of the gym, without a list in between.
        tap(app.buttons["Gym: Mein Gym"])
        XCTAssert(app.buttons["all-machines"].waitForExistence(timeout: 5))
        reveal(app.buttons["Neues Gym"])
        tap("Neues Gym", on: "184-only-gym-end")
        tap(app.textFields["Name des Gyms"].firstMatch)
        app.typeText("Gym Nord\n")
        tap("Weiter", on: "185-new-gym")
        tap(app.buttons["planned-pec-deck"], on: "186-what-is-missing")
        XCTAssert(app.buttons["planned-pec-deck"].label.contains("Stattdessen"))
        tap("So trainieren", on: "187-instead")
        XCTAssert(app.staticTexts["Soll Encore dein Gym erkennen?"].waitForExistence(timeout: 5))
        tap("Ich wähle selbst", on: "187b-recognise")
        XCTAssert(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Statt Butterfly'")).firstMatch.waitForExistence(timeout: 5))
        capture("188-today-instead")

        tap(app.buttons["Gym: Gym Nord"])
        XCTAssertFalse(app.buttons["Hier trainieren"].exists)
        tap("Gym Nord bearbeiten", on: "188b-two-gyms")
        tap(app.buttons["all-machines"], on: "189-gym")
        tap(app.buttons["kind-of-chest-press"], on: "190-all-machines")
        tap(app.buttons["one-more"], on: "191-kind")
        tap(app.buttons["variant-plates"])
        tap("Gerät hinzufügen", on: "192-one-more")
        XCTAssert(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Brustpresse mit Scheiben'")).firstMatch.waitForExistence(timeout: 5))
        capture("193-two-of-a-kind")
        // Off and on again is no loss.
        let incline = app.switches["has-incline-chest-press"].firstMatch
        incline.tap()
        XCTAssertEqual(incline.value as? String, "0")
        incline.tap()
        XCTAssertEqual(incline.value as? String, "1")
        tap("Fertig")
        XCTAssertEqual(app.buttons["kind-of-chest-press"].value as? String, "3 hier")

        // Back in the list, a tap takes the other gym and closes it.
        app.navigationBars.buttons.firstMatch.tap()
        app.navigationBars.buttons.firstMatch.tap()
        tap(app.buttons.matching(startsWith("Mein Gym, ")).firstMatch, on: "194-choose-other")
        XCTAssert(app.buttons["Gym: Mein Gym"].waitForExistence(timeout: 5))
        XCTAssert(app.buttons["Training starten"].isHittable)

        // Only with two gyms an import asks which one it was. What it brought can go again, and that is said.
        tap("Einstellungen")
        tap("Deine Daten")
        tap(app.buttons.matching(startsWith("Verlauf importieren")).firstMatch)
        tap("Dateien wählen")
        tap("Weiter")
        XCTAssert(app.staticTexts["Welches Gym war das?"].waitForExistence(timeout: 5))
        tap("Weiter", on: "195-which-gym")
        tap("Importieren")
        tap("Fertig", on: "196-imported")
        let remove = app.buttons.matching(startsWith("Letzten Import entfernen")).firstMatch
        XCTAssert(remove.waitForExistence(timeout: 5))
        XCTAssert(remove.label.contains("Körpergewicht"))
        tap(remove, on: "197-data")
        tap("Import entfernen", on: "198-remove")
        XCTAssert(remove.waitForNonExistence(timeout: 5))
    }

    func testTwoCableTowersHaveTheirOwnWeights() {
        func tower(_ name: String) -> XCUIElement { app.buttons.matching(startsWith("\(name), ")).firstMatch }

        tap(app.buttons["Gym: Mein Gym"])
        tap(app.buttons["all-machines"])
        let kind = app.buttons["kind-of-cable-tower"]
        reveal(kind)
        tap(kind)
        XCTAssert(tower("Kabelzug").waitForExistence(timeout: 5))
        let first = tower("Kabelzug").label
        tap(app.buttons["one-more"])
        tap("Gerät hinzufügen", on: "195-one-more-tower")
        tap(tower("Kabelzug 2"), on: "196-two-towers")
        XCTAssertFalse(app.switches.matching(startsWith("Gleiche Gewichte")).firstMatch.exists)
        tap(app.buttons["machine-weight"], on: "197-second-tower")
        tap(app.buttons["kind-stack"])
        type("4", on: 1)
        type("9", on: 2)
        type("14", on: 3)
        tap("Passt so")
        tap("Gerät sichern")
        XCTAssert(tower("Kabelzug 2").waitForExistence(timeout: 5))
        XCTAssert(tower("Kabelzug 2").label.contains("4 bis"), tower("Kabelzug 2").label)
        XCTAssertEqual(tower("Kabelzug").label, first)
        capture("198-own-weights")

        // The same name would make one machine of the two.
        tap(tower("Kabelzug 2"))
        let name = app.textFields["Name"].firstMatch
        XCTAssert(name.waitForExistence(timeout: 5))
        // Three taps select everything. Where one tap puts the cursor is up to iOS.
        name.tap()
        name.tap(withNumberOfTaps: 3, numberOfTouches: 1)
        name.typeText("Kabelzug\n")
        XCTAssertEqual(name.value as? String, "Kabelzug")
        tap("Gerät sichern")
        XCTAssert(tower("Kabelzug 2").waitForExistence(timeout: 5))
        XCTAssertEqual(tower("Kabelzug").label, first)
    }

    func testASecondMachineDuringTheWorkout() {
        train("Limbs A")
        tap("Training starten")
        tap(app.buttons["exercise-list"])
        tap(app.buttons["today-hack-squat"])
        if app.buttons["Stimmt"].waitForExistence(timeout: 3) { app.buttons["Stimmt"].tap() }
        tap(app.buttons["swap"])
        reveal(app.buttons["one-more"])
        tap(app.buttons["one-more"], on: "199-swap-one-more")
        tap("Gerät nehmen", on: "199b-second-machine")
        // Nobody has looked at it yet. Its name says which one it is.
        tap("Stimmt", on: "199c-check-second")
        let name = app.staticTexts.matching(startsWith("Hackenschmidt-Kniebeugen 2")).firstMatch
        let button = app.buttons.matching(startsWith("Hackenschmidt-Kniebeugen 2")).firstMatch
        XCTAssert(name.waitForExistence(timeout: 5) || button.exists)
        capture("199d-set-on-second")
    }

    func testASecondMachineFromTheGym() {
        tap(app.buttons["Gym: Mein Gym"])
        let planned = app.buttons["planned-pec-deck"]
        reveal(planned)
        tap(planned)
        // It counts as visible behind the button at the bottom, too.
        let (oneMore, bottom) = (app.buttons["one-more"], app.buttons["Gerät sichern"])
        XCTAssert(bottom.waitForExistence(timeout: 5))
        for _ in 0..<5 where !oneMore.exists || oneMore.frame.maxY > bottom.frame.minY { app.swipeUp(velocity: .slow) }
        tap(oneMore, on: "199e-machine-one-more")
        tap("Gerät hinzufügen")
        tap("Abbrechen")
        XCTAssert(planned.waitForExistence(timeout: 5))
        XCTAssert(planned.label.contains("2 hier"), planned.label)
        capture("199f-two-in-the-gym")

        // The Smith machine stands between the others and can be switched off like them.
        for _ in 0..<8 where !app.buttons["all-machines"].isHittable { app.swipeDown() }
        tap(app.buttons["all-machines"])
        tap(app.buttons["kind-of-smith"], on: "199g-all-machines")
        tap(app.buttons["edit-smith"], on: "199h-smith")
        tap("Abbrechen", on: "199i-bars")
        let smith = app.switches["has-smith"].firstMatch
        XCTAssert(smith.waitForExistence(timeout: 5))
        smith.tap()
        tap("Fertig")
        let tile = app.buttons["kind-of-smith"]
        XCTAssert(tile.waitForExistence(timeout: 5))
        XCTAssertEqual(tile.value as? String, "Gibt es hier nicht")
        capture("199j-no-smith")
    }

    func testMixedRackAndPounds() {
        tap(app.buttons["Gym: Mein Gym"])
        tap("Kurzhanteln und Scheiben")
        tap("Gemischt", on: "165-rack")
        capture("166-mixed")
        tap(app.buttons.matching(startsWith("Stangen und Scheiben")).firstMatch)
        // The plan has the EZ bar, so it says what comes instead.
        let bar = app.switches["has-ezBar"].firstMatch
        XCTAssert(bar.waitForExistence(timeout: 5))
        flip(bar)
        XCTAssert(app.staticTexts.matching(startsWith("Stattdessen: ")).firstMatch.waitForExistence(timeout: 5))
        tap("Fertig", on: "167-bars-sheet")
        tap("Einzeln")
        XCTAssert(app.buttons["dumbbell-1000"].waitForExistence(timeout: 5))
        capture("167b-single")
        tap("Gemischt")
        tap("lb")
        tap("Sichern", on: "168-pounds")
        tap("Fertig")
        tap("Training starten")
        tap("Schwerer", on: "169-check-pounds")
        capture("170-set-pounds")
    }

    func testOwnExerciseJoinsThePlan() {
        app.tabBars.buttons["Plan"].tap()
        tap(app.staticTexts["Limbs A"].firstMatch)
        XCTAssert(app.buttons["slot-barbell-romanian-deadlift"].waitForExistence(timeout: 5))
        capture("175-plan-day")
        for _ in 0..<6 where !app.buttons["add-exercise"].exists || !app.buttons["add-exercise"].isHittable { app.swipeUp() }
        tap(app.buttons["add-exercise"], on: "176-plan-day-end")
        tap(app.textFields["search"], on: "177-find")
        app.typeText("curls")
        capture("178-found")
        tap("Leeren")
        app.typeText("zercher squat\n")
        tap(app.buttons["own-exercise"], on: "179-unknown")
        tap(app.buttons["muscle-quads"].firstMatch)
        tap(app.buttons["muscle-glutes"].firstMatch)
        tap(app.buttons["muscle-abs"].firstMatch)
        tap(app.buttons["muscle-abs"].firstMatch)
        tap(app.buttons["continue"], on: "180-muscles")
        tap("Bild ändern", on: "181-equipment")
        tap("Dieses Bild nehmen", on: "182-picture")
        tap(app.buttons["continue"])
        let own = app.staticTexts["Zercher squat"].firstMatch
        XCTAssert(own.waitForExistence(timeout: 10))
        for _ in 0..<4 where !own.isHittable { app.swipeUp() }
        tap(own, on: "183-in-plan")
        tap(app.otherElements["sets"].buttons["Mehr"])
        capture("184-slot")
        tap("Sichern")
    }

    func testPairsHangTogether() {
        app.tabBars.buttons["Plan"].tap()
        tap(app.staticTexts["Torso A"].firstMatch)
        tap(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'slot-'")).firstMatch)
        let inTurns = app.switches.matching(startsWith("Im Wechsel mit")).firstMatch
        reveal(inTurns)
        flip(waited(inTurns))
        tap("Sichern", on: "185-in-turns")
        XCTAssert(app.staticTexts["Im Wechsel"].waitForExistence(timeout: 5))
        capture("186-pair-in-plan")
        app.tabBars.buttons["Heute"].tap()
        tap("Training starten")
        finishFirstSet(on: "187-pair")
        capture("188-pair-second")
    }

    func testFreeWorkoutWithNoteAndPlank() {
        tap(app.buttons["day"])
        let free = app.buttons["free-workout"]
        XCTAssert(free.waitForExistence(timeout: 5))
        if !free.isHittable { app.swipeUp() }
        tap(free, on: "190-choice")
        tap(app.buttons["all-exercises"], on: "191-start")
        tap(app.textFields["search"])
        app.typeText("plank\n")
        tap(app.buttons["exercise-plank"], on: "192-search")
        tap(app.buttons["take"])
        // A note for next time, and the clock.
        tap(app.buttons["place"], on: "193-hold")
        tap(app.textFields["note"])
        app.typeText("Po anspannen")
        tap("Immer")
        tap("Sichern", on: "194-note")
        XCTAssert(app.buttons["note-bar"].waitForExistence(timeout: 5))
        tap("Los", on: "195-with-note")
        capture("196-get-ready")
        Thread.sleep(forTimeInterval: 9)
        tap("Fertig", on: "197-running")
        XCTAssert(app.buttons["set-1"].waitForExistence(timeout: 5))
        XCTAssert(app.buttons["set-1"].label.hasSuffix("s"))
        tap("Satz 2 starten", on: "198-held")
        tap("Los")
        Thread.sleep(forTimeInterval: 8)
        tap("Fertig")
        tap("Nächste Übung", on: "199-done")
        XCTAssert(app.staticTexts["Was kommt als Nächstes?"].waitForExistence(timeout: 5))
        tap(app.buttons["next-exercise"], on: "200-next")
        XCTAssert(app.buttons["exercise-list"].waitForExistence(timeout: 5))
        capture("201-second")
        tap(app.buttons["exercise-list"])
        tap("Training beenden")
        XCTAssert(app.staticTexts["Starker Anfang"].waitForExistence(timeout: 5))
        tap("In den Plan", on: "202-summary")
        XCTAssertFalse(app.buttons["In den Plan"].exists)
        closeSummary()
        app.tabBars.buttons["Plan"].tap()
        XCTAssert(app.staticTexts["Tag 5"].waitForExistence(timeout: 5))
        capture("203-day-in-plan")
    }
}
