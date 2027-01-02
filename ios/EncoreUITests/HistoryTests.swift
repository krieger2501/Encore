import XCTest

/// Import, history and body data.
final class HistoryTests: EncoreTestCase {
    func testImportFeedsHistoryAndSuggestions() {
        app.tabBars.buttons["Verlauf"].tap()
        tap("Verlauf aus anderer App importieren", on: "30-empty-history")
        // The card only shows the way. The files say themselves where they come from.
        tap(app.buttons.matching(startsWith("Hevy")).firstMatch, on: "31-import-source")
        tap("Datei wählen", on: "31a-import-hevy")
        // There is a plan already, so the one from the files only comes along on demand.
        let plan = app.switches.matching(startsWith("Aktueller Plan")).firstMatch
        XCTAssert(plan.waitForExistence(timeout: 5))
        XCTAssertEqual(plan.value as? String, "0")
        flip(plan)
        tap("Weiter", on: "31b-import-selection")
        // With a single gym nobody is asked which one it was.
        XCTAssert(app.staticTexts["Was ist das?"].waitForExistence(timeout: 5))
        tap("Importieren", on: "33-import-exercises")
        XCTAssert(app.staticTexts["Dein Verlauf ist da"].waitForExistence(timeout: 10))
        tap("Fertig", on: "35-import-done")
        XCTAssert(app.buttons["Woche davor"].waitForExistence(timeout: 5))
        capture("36-week")
        tap("Woche davor")
        capture("36b-week-before")
        tap("Übungen")
        tap(app.buttons.matching(startsWith("Dein größter Sprung")).firstMatch, on: "37-exercises")
        tap(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Ziel setzen'")).firstMatch, on: "37b-exercise")
        app.buttons["Schwerer"].firstMatch.tap()
        tap("Ziel setzen", on: "37c-goal")
        XCTAssert(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Dein Ziel'")).firstMatch.waitForExistence(timeout: 5))
        capture("37d-exercise-with-goal")
        app.swipeUp()
        capture("37e-exercise-end")
        tap("Ausführung")
        capture("37e2-technique")
        app.navigationBars.buttons.firstMatch.tap()

        // Everything ever done, and one name out of many.
        app.swipeDown()
        let search = app.textFields["search"]
        if search.waitForExistence(timeout: 3) {
            tap(search)
            app.typeText("butter\n")
            XCTAssert(app.buttons.matching(startsWith("Butterfly")).firstMatch.waitForExistence(timeout: 5))
            capture("37e3-search")
            tap("Leeren")
        }
        tap("Woche")
        tap("Alle Trainings")
        tap(app.buttons["workout"].firstMatch, on: "37e4-all-workouts")
        XCTAssert(app.buttons["Training löschen"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        app.navigationBars.buttons.firstMatch.tap()
        tap("Jahr")
        Thread.sleep(forTimeInterval: 0.5)
        capture("37f-year")
        app.swipeUp()
        capture("37g-year-end")

        app.tabBars.buttons["Heute"].tap()
        // Pull-ups have not moved for weeks.
        tap(app.buttons.matching(startsWith("Klimmzüge weit")).firstMatch, on: "38-today-after-import")
        tap("Abbrechen", on: "38b-plateau")
        tap("Training starten")
        tap(app.buttons["exercise-list"], on: "39-set-after-import")
        tap(app.buttons["today-pec-deck"])
        // The gym was left open, so the machine asks once.
        tap("Ja", on: "39a-same-machine")
        // The last workout of the file is long ago.
        tap("Wie vorher", on: "39b-break")
        tap("Warm 1 fertig", on: "40-machine-after-import")
        tap("Bin schon warm", on: "40b-warm-up-2")
        let goal = app.descendants(matching: .any)["goal"].firstMatch
        XCTAssert(goal.waitForExistence(timeout: 5))
        XCTAssert(goal.label.contains("Letztes Mal"))

        // In turns: straight on to the partner, the rest comes after both.
        finishFirstSet()
        XCTAssert(app.staticTexts["Seitheben am Kabelzug"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Satz 2 starten"].exists)
        finishFirstSet(on: "41-partner")
        XCTAssert(app.buttons["Satz 2 starten"].waitForExistence(timeout: 5))
        XCTAssert(app.staticTexts["Butterfly"].exists)
        capture("42-back-after-round")
    }

    /// Seven full weeks, one of them saved by a joker. The workout of today makes the eighth.
    func testWeeksInARow() {
        app.terminate()
        app.launchArguments.append("-streak")
        app.launch()
        let streak = app.buttons["streak"]
        XCTAssert(streak.waitForExistence(timeout: 10))
        XCTAssertEqual(streak.label, "7 Wochen in Folge")
        tap(streak, on: "43-today-streak")
        XCTAssert(app.staticTexts["7 Wochen in Folge"].waitForExistence(timeout: 5))
        capture("44-streak")
        tap("Fertig")

        tap("Training starten")
        finishWarmUp()
        tap("Satz 1 fertig")
        tap(app.buttons["exercise-list"])
        tap("Training beenden")
        // The summary comes first, the full week has a page of its own.
        tap("Fertig", on: "45-summary")
        XCTAssert(app.staticTexts["Woche voll"].waitForExistence(timeout: 5))
        XCTAssert(app.staticTexts["Joker verdient"].exists)
        tap("Weiter", on: "46-full-week")
        XCTAssert(streak.waitForExistence(timeout: 5))
        XCTAssertEqual(streak.label, "8 Wochen in Folge")
        capture("47-today-done")
    }

    func testWidget() {
        app.terminate()
        app.launchArguments += ["-streak", "-widgets"]
        app.launch()
        XCTAssert(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS '7 Wochen in Folge'")).firstMatch.waitForExistence(timeout: 10))
        capture("48-widgets")
    }

    func testOpenSetsAreAskedAtTheMachine() {
        app.tabBars.buttons["Verlauf"].tap()
        tap("Verlauf aus anderer App importieren")
        tap("Dateien wählen")
        // Only the old workouts, the plan of today stays.
        flip(app.switches.matching(startsWith("Aktueller Plan")).firstMatch)
        tap("Weiter")
        // Nobody knows the gym, so every machine has to ask.
        tap(app.buttons["Mehrere oder unklar"].firstMatch)
        for _ in 0..<2 { tap("Weiter") }
        tap("Importieren")
        tap("Fertig")
        app.tabBars.buttons["Heute"].tap()
        tap("Training starten")
        tap(app.buttons["exercise-list"])
        tap(app.buttons["today-pec-deck"])
        tap("Ja", on: "41-was-it-this-machine")
        tap("Etwas leichter", on: "41b-break")
        tap("Bin schon warm")
        XCTAssert(app.descendants(matching: .any)["goal"].firstMatch.waitForExistence(timeout: 5))
        capture("42-machine-took-over")
    }

    func testCardioAndBodyWeight() {
        tap(app.buttons.matching(startsWith("Cardio")).firstMatch, on: "50-today-cardio")
        // The first time Encore asks what it is, afterwards it remembers.
        tap(app.buttons["cardio-bike"], on: "50b-cardio-kinds")
        XCTAssert(app.staticTexts["Fahrrad"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Später machen"].exists)
        app.buttons["Mehr"].firstMatch.tap()
        tap("Schon gemacht? Nur eintragen", on: "51-cardio")
        tap("Leicht")
        tap("Sichern", on: "52-cardio-done")

        // Intervals with the clock.
        tap(app.buttons.matching(startsWith("Cardio")).firstMatch)
        tap("Noch einmal Cardio", on: "52-again")
        XCTAssert(app.staticTexts["Fahrrad"].waitForExistence(timeout: 5))
        tap("Anderes")
        tap(app.buttons["cardio-treadmill"], on: "52-other-kind")
        XCTAssert(app.staticTexts["Laufband"].waitForExistence(timeout: 5))
        for _ in 0..<12 { app.buttons.matching(identifier: "Mehr").element(boundBy: 2).tap() }
        capture("52-incline")
        tap("Intervalle")
        tap("Starten", on: "52a-intervals")
        XCTAssert(app.staticTexts["Aufwärmen"].waitForExistence(timeout: 5))
        tap("Überspringen")
        XCTAssert(app.staticTexts.matching(startsWith("Schnell, Runde 1")).firstMatch.waitForExistence(timeout: 5))
        tap("Pause", on: "52b-running")
        tap("Weiter")
        // The clock goes on while the user looks at something else.
        tap("Zurück zu Heute")
        tap(app.buttons.matching(startsWith("Cardio")).firstMatch, on: "52c-today-running")
        tap("Beenden")
        XCTAssert(app.buttons["Sichern"].waitForExistence(timeout: 5))
        // It is a session of its own, not a change of the first one.
        XCTAssertFalse(app.buttons["Noch einmal Cardio"].exists)
        tap("Sichern", on: "52d-finished")
        app.tabBars.buttons["Verlauf"].tap()
        app.swipeUp()
        // 25 on the bike and the five of the warm-up.
        XCTAssert(app.staticTexts.matching(NSPredicate(format: "label MATCHES '3[0-9] Minuten Cardio'")).firstMatch.waitForExistence(timeout: 5))
        capture("53-cardio-week")
        XCTAssertFalse(app.buttons["Für morgen vormerken"].exists)

        tap("Ziel")
        tap("Gewicht eintragen", on: "54-body-empty")
        XCTAssert(app.keyboards.firstMatch.waitForExistence(timeout: 10))
        tap(app.textFields.firstMatch)
        app.textFields.firstMatch.typeText("81,4")
        tap("Sichern", on: "55-weight")
        let weight = app.buttons["weight"]
        XCTAssert(weight.waitForExistence(timeout: 5))
        XCTAssert(weight.label.contains("81,4"))
        // The values are behind the card. Without any, there is nothing left to show.
        tap(weight, on: "56-body")
        XCTAssert(app.staticTexts["81,4 kg"].waitForExistence(timeout: 5))
        tap("Mehr", on: "56b-values")
        tap("Löschen")
        XCTAssert(weight.waitForNonExistence(timeout: 5))
        XCTAssert(app.buttons["Gewicht eintragen"].isHittable)

        app.tabBars.buttons["Heute"].tap()
        tap("Einstellungen")
        tap("Deine Daten", on: "57-settings")
        tap(app.buttons.matching(startsWith("Backup sichern")).firstMatch, on: "57b-data")
        Thread.sleep(forTimeInterval: 2)
        capture("58-backup")
    }
}
