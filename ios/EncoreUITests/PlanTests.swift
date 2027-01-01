import XCTest

/// Which training is up today, fixed weekdays, gaps in the plan and time off.
final class PlanTests: EncoreTestCase {
    func testAnotherDayToday() {
        tap(app.buttons["day"], on: "130-today")
        XCTAssertFalse(app.staticTexts.matching(startsWith("Statt")).firstMatch.exists)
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
        tap("Plan dazunehmen", on: "146-plan-from-a-friend")
        // It opens and waits, the own plan stays the active one.
        XCTAssert(app.buttons["Zu diesem Plan wechseln"].waitForExistence(timeout: 5))
        XCTAssert(waited(app.buttons["plan-name"]).label.contains("Ein Tag an, einer aus"))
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
        // A tap on a day opens its training, the arrows change it.
        tap(app.buttons["weekday-0"])
        XCTAssert(app.buttons["day-name"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        app.swipeUp()
        capture("138-balance")
        app.tabBars.buttons["Heute"].tap()
        XCTAssert(app.buttons["day"].waitForExistence(timeout: 5))
        capture("139-today-fixed")
    }

    func testClosingAGap() {
        app.tabBars.buttons["Plan"].tap()
        // The first plan has no gaps. Without the second leg day it does.
        tap("Feste Tage")
        tap(app.buttons["change-weekday-4"])
        tap("Frei", on: "140-change-day")
        reveal(app.staticTexts["Noch ohne Tag"])
        capture("141-no-day-yet")
        // The exercise and the training are suggested.
        let gap = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Übung für'")).firstMatch
        reveal(gap)
        tap(gap)
        XCTAssertEqual(waited(app.buttons["take"]).label, "Zu Limbs A hinzufügen")
        tap(app.buttons["take"], on: "142-suggested")
        reveal(gap)
        tap(gap)
        tap(app.buttons["other-day"])
        tap(app.sheets.buttons["Torso A"].exists ? app.sheets.buttons["Torso A"] : app.buttons["Torso A"].firstMatch, on: "143-which-training")
        XCTAssert(app.buttons["another-plan"].waitForExistence(timeout: 5))
        for _ in 0..<4 where !app.buttons["weekday-0"].exists || !app.buttons["weekday-0"].isHittable { app.swipeDown() }
        XCTAssertEqual(app.buttons["weekday-0"].value as? String, "9 Übungen")
        XCTAssertEqual(app.buttons["weekday-1"].value as? String, "9 Übungen")
    }

    /// One more plan, a change after the round that is taken back, and a change right away.
    func testSeveralPlans() {
        app.tabBars.buttons["Plan"].tap()
        XCTAssertFalse(app.buttons["plan-name"].exists)
        reveal(app.buttons["another-plan"])
        tap(app.buttons["another-plan"], on: "150-plan-end")
        // It starts with the plan that is there.
        XCTAssert(app.buttons["Mein Plan bleibt"].waitForExistence(timeout: 5))
        tap("3-mal", on: "151-same-plan")
        XCTAssert(app.staticTexts["Dein Plan bleibt gespeichert"].waitForExistence(timeout: 5))
        tap("Plan dazunehmen", on: "152-another-plan")
        XCTAssert(waited(app.buttons["plan-name"]).label.contains("Ganzkörper"))

        // Nothing of the round is trained, so the change is for now unless somebody wants it later.
        tap("Zu diesem Plan wechseln", on: "153-plan-that-waits")
        XCTAssert(waited(app.buttons["switch-now"]).isSelected)
        tap(app.buttons["switch-later"], on: "154-when")
        tap("Wechseln", on: "155-after-this-round")
        XCTAssert(app.staticTexts["Danach Ganzkörper"].waitForExistence(timeout: 5))
        capture("156-change-is-planned")
        app.tabBars.buttons["Heute"].tap()
        XCTAssert(app.buttons["Nach dieser Runde kommt Ganzkörper"].waitForExistence(timeout: 5))
        XCTAssert(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Heute: Torso A'")).firstMatch.exists)
        tap(app.buttons["next-plan"], on: "157-today-with-a-change")
        tap(app.buttons["cancel-switch"])
        XCTAssert(app.staticTexts["Danach Ganzkörper"].waitForNonExistence(timeout: 5))

        reveal(app.buttons["plan-Ganzkörper"])
        tap(app.buttons["plan-Ganzkörper"], on: "158-more-plans")
        tap("Zu diesem Plan wechseln")
        tap(app.buttons["switch-now"])
        tap("Wechseln")
        XCTAssert(waited(app.buttons["plan-name"]).label.contains("Ganzkörper"))
        app.tabBars.buttons["Heute"].tap()
        XCTAssert(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Heute: Ganzkörper A'")).firstMatch.waitForExistence(timeout: 5))

        // The old plan waits with everything in it. An own one can start as a copy.
        app.tabBars.buttons["Plan"].tap()
        reveal(app.buttons["plan-Torso/Limbs"])
        reveal(app.buttons["another-plan"])
        tap(app.buttons["another-plan"])
        tap(app.buttons["own-plan"], on: "159-own-plan")
        tap("Kopie von Ganzkörper", on: "160-empty-or-copy")
        XCTAssert(waited(app.buttons["plan-name"]).label.contains("Ganzkörper 2"))
        reveal(app.buttons["Plan löschen"])
        tap("Plan löschen", on: "161-delete")
        tap(app.buttons.matching(identifier: "Plan löschen").allElementsBoundByIndex.last ?? app.buttons["Plan löschen"])
        reveal(app.buttons["plan-Torso/Limbs"])
        XCTAssert(app.buttons["plan-Torso/Limbs"].exists)
        XCTAssertFalse(app.buttons["plan-Ganzkörper 2"].exists)
    }

    func testAnotherPlanWithFixedDays() {
        app.tabBars.buttons["Plan"].tap()
        // Whoever trains on fixed days still does.
        tap("Feste Tage")
        reveal(app.buttons["another-plan"])
        tap(app.buttons["another-plan"])
        tap("5-mal")
        tap("Plan dazunehmen")
        XCTAssert(waited(app.buttons["plan-name"]).label.contains("5 Tage in der Woche"))
        tap("Zu diesem Plan wechseln", on: "162-still-fixed")
        XCTAssert(app.buttons.matching(startsWith("Ab Montag")).firstMatch.waitForExistence(timeout: 5))
        capture("163-from-monday")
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
