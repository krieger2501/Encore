import XCTest

/// Import, history and body data.
final class HistoryTests: EncoreTestCase {
    func testImportFeedsHistoryAndSuggestions() {
        app.tabBars.buttons["Verlauf"].tap()
        tap("Verlauf aus anderer App importieren", on: "30-empty-history")
        // The card only shows the way. The files say themselves where they come from.
        tap(app.buttons.matching(startsWith("Hevy")).firstMatch, on: "31-import-source")
        tap("Datei wählen", on: "31a-import-hevy")
        tap("Weiter", on: "31b-import-selection")
        tap("Weiter", on: "32-import-gyms")
        tap("Weiter", on: "33-import-exercises")
        tap("Importieren", on: "34-import-check")
        XCTAssert(app.staticTexts["Dein Verlauf ist da"].waitForExistence(timeout: 10))
        tap("Fertig", on: "35-import-done")
        XCTAssert(app.staticTexts["Weiter: Torso"].waitForExistence(timeout: 5) || app.buttons["Woche davor"].exists)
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
        // The last workout of the file is long ago.
        tap("Wie vorher", on: "39b-break")
        tap("Warm 1 fertig", on: "40-machine-after-import")
        tap("Bin schon warm", on: "40b-warm-up-2")
        let goal = app.descendants(matching: .any)["goal"].firstMatch
        XCTAssert(goal.waitForExistence(timeout: 5))
        XCTAssert(goal.label.contains("Letztes Mal"))

        // In turns: straight on to the partner, the rest comes after both.
        tap("Satz 1 fertig")
        XCTAssert(app.staticTexts["Seitheben am Kabelzug"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Satz 2 starten"].exists)
        tap("Satz 1 fertig", on: "41-partner")
        XCTAssert(app.buttons["Satz 2 starten"].waitForExistence(timeout: 5))
        XCTAssert(app.staticTexts["Butterfly"].exists)
        capture("42-back-after-round")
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
        for _ in 0..<12 { app.buttons["Mehr"].element(boundBy: 2).tap() }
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
        tap("Sichern", on: "52d-finished")
        app.tabBars.buttons["Verlauf"].tap()
        app.swipeUp()
        capture("53-cardio-week")
        XCTAssertFalse(app.buttons["Für morgen vormerken"].exists)

        tap("Ziel")
        tap("Gewicht eintragen", on: "54-body-empty")
        XCTAssert(app.keyboards.firstMatch.waitForExistence(timeout: 10))
        tap(app.textFields.firstMatch)
        app.textFields.firstMatch.typeText("81,4")
        tap("Sichern", on: "55-weight")
        XCTAssert(app.staticTexts["81,4"].waitForExistence(timeout: 5))
        capture("56-body")

        app.tabBars.buttons["Heute"].tap()
        tap("Einstellungen")
        tap("Deine Daten", on: "57-settings")
        tap(app.buttons.matching(startsWith("Backup sichern")).firstMatch, on: "57b-data")
        Thread.sleep(forTimeInterval: 2)
        capture("58-backup")
    }
}
