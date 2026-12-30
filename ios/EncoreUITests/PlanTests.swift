import XCTest

/// Which training is up today, fixed weekdays, gaps in the plan and time off.
final class PlanTests: EncoreTestCase {
    func testAnotherDayToday() {
        XCTAssert(app.staticTexts.matching(NSPredicate(format: "label ENDSWITH 'heute dran'")).firstMatch.waitForExistence(timeout: 10))
        tap(app.buttons["day"], on: "130-today")
        tap(app.buttons["choose-Limbs A"], on: "131-choice")
        XCTAssert(app.staticTexts["Und Torso A?"].waitForExistence(timeout: 5))
        capture("132-comes-afterwards")
        tap("Fällt aus")
        capture("133-left-out")
        tap("Kommt danach")
        tap("Heute Limbs A")
        XCTAssert(app.staticTexts["Statt Torso A"].waitForExistence(timeout: 5))
        capture("134-instead")
        // The choice can be taken back.
        train("Torso A")
        XCTAssert(app.staticTexts["Statt Torso A"].waitForNonExistence(timeout: 5))
    }

    /// Opens the file that somebody else sent.
    func testPlanFromAFriend() throws {
        let file = try XCTUnwrap(Bundle(for: PlanTests.self).path(forResource: "SamplePlan", ofType: "encoreplan"))
        app.terminate()
        app.launchArguments += ["-openPlan", file]
        app.launch()
        XCTAssert(app.staticTexts["Ein Plan für dich"].waitForExistence(timeout: 10))
        tap("Plan übernehmen", on: "146-plan-from-a-friend")
        XCTAssert(app.buttons["day"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Plan"].tap()
        XCTAssert(app.staticTexts["Ein Tag an, einer aus"].waitForExistence(timeout: 5))
        tap(app.staticTexts["Oben"].firstMatch, on: "147-new-plan")
        XCTAssert(app.staticTexts["Schlitten schieben"].waitForExistence(timeout: 5))
        tap(app.buttons["day-name"], on: "148-plan-day")
        app.typeText(" A")
        tap("Sichern")
        XCTAssert(app.staticTexts.matching(startsWith("Oben A")).firstMatch.waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssert(app.buttons["share-plan"].waitForExistence(timeout: 5))
        tap(app.buttons["share-plan"])
        // The sheet belongs to iOS and takes the simulator a while.
        let sheet = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier == 'ActivityListView' OR identifier == 'UIActivityContentView' OR identifier == 'ShareSheet.RemoteContainerView'")).firstMatch
        let isShared = sheet.waitForExistence(timeout: 40)
        capture("149-share")
        XCTAssert(isShared, "The share sheet did not open")
    }

    func testFixedWeekdays() {
        app.tabBars.buttons["Plan"].tap()
        tap("Feste Tage", on: "135-plan-in-order")
        XCTAssert(app.staticTexts["4 Tage in der Woche"].waitForExistence(timeout: 5))
        tap(app.buttons["weekday-2"], on: "136-fixed-days")
        tap("Torso A", on: "137-menu")
        XCTAssert(app.staticTexts["5 Tage in der Woche"].waitForExistence(timeout: 5))
        app.swipeUp()
        capture("138-balance")
        app.tabBars.buttons["Heute"].tap()
        XCTAssert(app.buttons["day"].waitForExistence(timeout: 5))
        capture("139-today-fixed")
    }

    func testClosingAGap() {
        app.tabBars.buttons["Plan"].tap()
        tap(app.staticTexts["Limbs A"].firstMatch)
        app.swipeUp()
        app.swipeUp()
        capture("140-day-balance")
        app.navigationBars.buttons.firstMatch.tap()
        // The first plan has no gaps. Without the second leg day it does.
        app.swipeDown()
        tap("Feste Tage")
        tap(app.buttons["weekday-4"])
        tap("Frei")
        app.swipeUp()
        let gap = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Übung für'")).firstMatch
        tap(gap, on: "141-gap")
        tap(app.buttons.matching(startsWith("Glute Kickbacks")).firstMatch, on: "142-exercises")
        tap(app.buttons["take"])
        tap(app.sheets.buttons["Limbs B"].exists ? app.sheets.buttons["Limbs B"] : app.buttons["Limbs B"].firstMatch, on: "143-which-training")
        XCTAssert(app.staticTexts["9 Übungen"].waitForExistence(timeout: 5) || app.buttons["Limbs B, 9 Übungen"].exists)
    }

    func testTimeOff() {
        app.tabBars.buttons["Plan"].tap()
        app.swipeUp()
        app.swipeUp()
        tap(app.buttons.matching(startsWith("Auszeit nehmen")).firstMatch)
        XCTAssert(app.staticTexts["Wie lange bist du weg?"].waitForExistence(timeout: 5))
        tap("Auszeit starten", on: "144-time-off")
        XCTAssert(app.staticTexts["Auszeit"].waitForExistence(timeout: 5))
        tap("Ich bin wieder da", on: "145-today-time-off")
        XCTAssert(app.buttons["Training starten"].waitForExistence(timeout: 5))
    }
}
