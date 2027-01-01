import XCTest

/// Goals for the body, with a made-up person in the sixth week of getting leaner.
final class GoalTests: EncoreTestCase {
    override var aimDays: Int? { name.contains("Review") ? 86 : 37 }

    func testSixthWeekOfGettingLeaner() {
        XCTAssert(app.buttons["day"].waitForExistence(timeout: 10))
        capture("110-today")
        app.swipeUp()
        tap("Portion 2")
        XCTAssert(app.staticTexts["2 von 4"].waitForExistence(timeout: 5))
        capture("111-protein")

        openGoal()
        XCTAssert(app.staticTexts["Leichter, und die Kraft bleibt"].waitForExistence(timeout: 5))
        tap(app.buttons.matching(startsWith("Energie")).firstMatch, on: "112-goal")
        XCTAssert(app.staticTexts.matching(startsWith("Du isst etwa")).firstMatch.waitForExistence(timeout: 5))
        capture("113-energy")
        app.navigationBars.buttons.firstMatch.tap()
        app.swipeUp()
        tap(app.buttons["weight"], on: "114-goal-weight")
        XCTAssert(app.navigationBars["Letzte Werte"].waitForExistence(timeout: 5))
        tap("Fertig", on: "114b-weight-values")
        app.swipeUp()
        capture("115-goal-end")
        app.swipeDown()
        app.swipeDown()
        tap("Ändern")
        tap("Abbrechen", on: "116-choose-goal")

        app.tabBars.buttons["Heute"].tap()
        train("Torso A")
        tap("Training starten")
        tap("Bin schon warm")
        // The same as last time.
        app.buttons["Leichter"].tap()
        for _ in 0..<8 where !app.staticTexts["10"].exists { app.buttons["Eine Wiederholung mehr"].tap() }
        tap("Satz 1 fertig")
        tap("Satz 2 starten")
        for _ in 0..<8 where !app.staticTexts["9"].exists { app.buttons["Eine Wiederholung mehr"].tap() }
        tap("Satz 2 fertig")
        tap(app.buttons["exercise-list"])
        tap("Training beenden")
        XCTAssert(app.staticTexts["Leichter bei gleicher Kraft"].waitForExistence(timeout: 5))
        tap("Fertig", on: "117-summary")
    }

    private func openGoal() {
        tap(app.tabBars.buttons["Verlauf"])
        tap("Ziel")
    }

    /// The history of this person has more exercises than fit on a screen.
    func testFindingAnExerciseInTheHistory() {
        app.terminate()
        app.launchArguments.append("-manyExercises")
        app.launch()
        app.tabBars.buttons["Verlauf"].tap()
        tap("Übungen")
        tap(app.textFields["search"], on: "128-many-exercises")
        app.typeText("dips\n")
        XCTAssert(app.buttons.matching(startsWith("Dips")).firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons.matching(startsWith("Butterfly")).firstMatch.exists)
        capture("129-found")
        tap("Leeren")
        XCTAssert(app.buttons["Brust"].waitForExistence(timeout: 5))
    }

    func testSuggestionNeedsAYes() {
        app.terminate()
        app.launchArguments.append("-aimStill")
        app.launch()
        XCTAssert(app.buttons["day"].waitForExistence(timeout: 10))
        let history = app.tabBars.buttons["Verlauf"]
        let hasHint = expectation(for: NSPredicate(format: "value CONTAINS 'Idee'"), evaluatedWith: history)
        wait(for: [hasHint], timeout: 5)
        capture("118-idea-on-today")
        history.tap()
        tap("Ziel", on: "118b-idea-in-the-history")
        XCTAssert(app.staticTexts["Cardio 3 Mal pro Woche"].waitForExistence(timeout: 5))
        tap("So machen", on: "119-suggestion")
        XCTAssert(app.staticTexts["Cardio 3 Mal pro Woche"].waitForNonExistence(timeout: 5))
        capture("119b-accepted")
    }

    func testReviewAfterTwelveWeeks() {
        openGoal()
        tap("Rückblick ansehen", on: "121-weeks-are-over")
        XCTAssert(app.staticTexts["12 Wochen Leaner"].waitForExistence(timeout: 5))
        tap("So machen wir es", on: "122-review")
        XCTAssert(app.staticTexts["Halten, Woche 1 von 4"].waitForExistence(timeout: 5))
        capture("123-hold")
    }

    func testChoosingWithoutAnything() {
        app.terminate()
        app.launchArguments = app.launchArguments.filter { $0 != "-aim" && $0 != "37" }
        app.launch()
        app.tabBars.buttons["Verlauf"].tap()
        tap("Ziel")
        tap("Ziel wählen", on: "125-no-goal")
        tap(app.buttons.matching(startsWith("Aufbauen")).firstMatch)
        tap("So machen wir es", on: "126-build")
        XCTAssert(app.staticTexts["Aufbauen, Woche 1 von 12"].waitForExistence(timeout: 5))
        capture("127-build-start")
    }
}
