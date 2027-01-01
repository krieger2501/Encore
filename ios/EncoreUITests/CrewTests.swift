import XCTest

/// Everything about crews, with a server that only exists in memory.
final class CrewTests: EncoreTestCase {
    override var crews: String? { name.contains("Joined") ? "examples" : "empty" }
    override var extraArguments: [String] { name.contains("Notices") ? ["-notices"] : [] }

    func testFirstCrew() {
        app.tabBars.buttons["Crew"].tap()
        tap("Crew gründen", on: "80-crew-welcome")
        fill("Name der Crew", "Kellerkinder")
        fill("So heißt du hier", "Alex")
        tap("Crew gründen", on: "81-new-crew")
        XCTAssert(app.staticTexts["HANTEL 482719"].waitForExistence(timeout: 10))
        XCTAssert(app.buttons["Einladung schicken"].exists)
        tap("Code austauschen", on: "82-invite")
        XCTAssert(app.staticTexts["SCHEIBE 730164"].waitForExistence(timeout: 5))
        tap("Fertig")
        XCTAssert(app.staticTexts["Noch bist du allein hier"].waitForExistence(timeout: 5))
        capture("83-crew-alone")

        // Without duel and goal, the days are what is left.
        tap("Crew einstellen")
        let days = app.switches.matching(startsWith("Trainingstage")).firstMatch
        XCTAssert(app.switches["Wochenduell"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(days.exists)
        flip(app.switches["Gemeinsames Ziel"].firstMatch)
        XCTAssert(app.switches.matching(startsWith("Bewegte Tonnen")).firstMatch.waitForNonExistence(timeout: 5))
        flip(app.switches["Wochenduell"].firstMatch)
        XCTAssert(days.waitForExistence(timeout: 5))
        capture("83-only-days")
        XCTAssertEqual(days.value as? String, "1")
        app.navigationBars.buttons.firstMatch.tap()

        // A second one, by code. The name is known by now.
        tap("Neue Crew")
        tap("Ich habe einen Code")
        app.textFields["Code"].firstMatch.typeText("nix-111111")
        tap("Weiter")
        XCTAssert(app.staticTexts["Diesen Code gibt es nicht, oder er ist zu alt."].waitForExistence(timeout: 5))
        capture("84-wrong-code")
        app.textFields["Code"].firstMatch.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 10) + "hantel-482719")
        tap("Weiter")
        XCTAssert(app.staticTexts["Das sieht nie jemand"].waitForExistence(timeout: 5))
        tap("Beitreten", on: "85-join")
        XCTAssert(app.staticTexts["Neuigkeiten"].waitForExistence(timeout: 10))
        capture("86-joined")
    }

    func testInvitationLink() throws {
        app.open(try XCTUnwrap(URL(string: "encore://join/HANTEL-482719")))
        XCTAssert(app.staticTexts["Schon da: Jonas, Lea und Max"].waitForExistence(timeout: 10))
        capture("86-from-link")
        fill("So heißt du hier", "Alex")
        tap("Beitreten")
        XCTAssert(app.staticTexts["Neuigkeiten"].waitForExistence(timeout: 10))

        // An old one says so, with the code still there to correct.
        app.open(try XCTUnwrap(URL(string: "encore://join/SATZ-111111")))
        XCTAssert(app.staticTexts["Diesen Code gibt es nicht, oder er ist zu alt."].waitForExistence(timeout: 10))
        XCTAssertEqual(app.textFields["Code"].firstMatch.value as? String, "SATZ-111111")
        capture("86-old-link")
    }

    func testJoinedCrews() {
        app.tabBars.buttons["Crew"].tap()
        XCTAssert(app.staticTexts["Lea holt die Woche"].waitForExistence(timeout: 10))
        tap("Neue Woche", on: "87-week-result")
        XCTAssert(app.staticTexts["Jonas liegt eine Scheibe vorn"].waitForExistence(timeout: 5))
        tap(app.buttons.matching(startsWith("Jedes geplante Training bringt Scheiben")).firstMatch, on: "88-duel-first-time")
        XCTAssert(app.staticTexts["So gibt es Scheiben"].waitForExistence(timeout: 5))
        tap("Fertig", on: "88-duel-rules")
        XCTAssertFalse(app.buttons.matching(startsWith("Jedes geplante Training")).firstMatch.exists)
        tap("Anfeuern", on: "88-crew")
        tap("Ansehen")
        tap("Gym übernehmen", on: "89-shared-gym")
        tap("Crew einstellen")
        XCTAssert(app.staticTexts["Das sehen die anderen von dir"].waitForExistence(timeout: 5))
        capture("90-crew-settings")
        XCTAssertFalse(app.switches.matching(startsWith("Trainingstage")).firstMatch.exists)
        flip(app.switches.matching(startsWith("Deine Scheiben")).firstMatch)
        app.swipeUp()
        capture("91-crew-settings-end")
        app.navigationBars.buttons.firstMatch.tap()

        tap("Familie")
        XCTAssert(app.staticTexts["2 von 3 waren diese Woche aktiv"].waitForExistence(timeout: 5))
        tap("Crew einstellen", on: "92-family")
        XCTAssert(app.staticTexts["Gilt für alle in der Crew"].waitForExistence(timeout: 5))
        XCTAssert(app.switches.matching(startsWith("Trainingstage")).firstMatch.exists)
        XCTAssertFalse(app.switches.matching(startsWith("Deine Scheiben")).firstMatch.exists)
        app.swipeUp()
        tap("Crew verlassen", on: "93-family-settings")
        tap(app.buttons.matching(identifier: "Crew verlassen").allElementsBoundByIndex.last ?? app.buttons["Crew verlassen"])
        XCTAssert(app.buttons["Familie"].waitForNonExistence(timeout: 5))

        // The new gym is there, and one's own can be shared.
        app.tabBars.buttons["Heute"].tap()
        tap("Einstellungen")
        tap(app.buttons.matching(startsWith("Gyms und Geräte")).firstMatch)
        XCTAssert(app.buttons.matching(startsWith("Uni-Gym")).firstMatch.waitForExistence(timeout: 5))
        tap(app.buttons.matching(startsWith("Mein Gym")).firstMatch, on: "94-gyms")
        let sharing = app.switches["Kellerkinder"].firstMatch
        // The machines of the plan come first.
        for _ in 0..<4 where !sharing.exists || !sharing.isHittable { app.swipeUp(velocity: .slow) }
        XCTAssert(sharing.waitForExistence(timeout: 5))
        flip(sharing)
        capture("95-share-gym")
        XCTAssertEqual(sharing.value as? String, "1")
    }

    /// One new exercise is done: two plates, and Max has four.
    func testJoinedDuelAfterWorkout() {
        tap("Training starten")
        tap("Satz 1 fertig")
        tap(app.buttons["exercise-list"])
        tap("Training beenden")
        XCTAssert(app.staticTexts["Starker Anfang"].waitForExistence(timeout: 5))
        let gain = app.descendants(matching: .any)["duel-gain"].firstMatch
        XCTAssert(gain.waitForExistence(timeout: 5))
        capture("96-duel-gain")
        XCTAssertEqual(gain.label, "2 Scheiben geholt, Noch 2 Scheiben bis Max.")
    }

    func testJoinedCrewSharesPlans() {
        app.tabBars.buttons["Plan"].tap()
        tap(app.buttons["share-plan"])
        tap("Mit Kellerkinder teilen", on: "97-share-plan")
        XCTAssert(app.staticTexts["Plan teilen?"].waitForExistence(timeout: 5))
        capture("97-share-plan-question")
        tap(app.buttons.matching(identifier: "Mit Kellerkinder teilen").allElementsBoundByIndex.last ?? app.buttons["Mit Kellerkinder teilen"])

        // The crew opens with it on top, after the result of last week.
        tap("Neue Woche")
        XCTAssert(app.staticTexts["Du teilst deinen Plan"].waitForExistence(timeout: 10))
        reveal(app.buttons["crew-plan"].firstMatch)
        tap(app.buttons["crew-plan"].firstMatch, on: "98-crew-with-plans")
        XCTAssert(app.staticTexts["Dein geteilter Plan"].waitForExistence(timeout: 5))
        tap("Nicht mehr teilen", on: "98-own-plan")
        XCTAssert(app.staticTexts["Du teilst deinen Plan"].waitForNonExistence(timeout: 5))

        // The one from Max is the only one left.
        reveal(app.buttons["crew-plan"].firstMatch)
        tap(app.buttons["crew-plan"].firstMatch)
        XCTAssert(app.staticTexts["Der Plan von Max"].waitForExistence(timeout: 5))
        // The plan page opens with it. The own plan stays the active one.
        tap("Plan dazunehmen", on: "99-plan-of-max")
        XCTAssert(app.buttons["Zu diesem Plan wechseln"].waitForExistence(timeout: 5))
        XCTAssert(app.staticTexts["Pull"].firstMatch.waitForExistence(timeout: 5))
    }

    func testJoinedCrewNotices() {
        app.tabBars.buttons["Crew"].tap()
        tap("Neue Woche")
        reveal(app.buttons["Ja, gern"].firstMatch)
        tap("Ja, gern", on: "100-notice-question")
        XCTAssert(app.buttons["Ja, gern"].waitForNonExistence(timeout: 5))
        app.swipeDown(velocity: .fast)
        tap("Crew einstellen")
        let notices = app.switches.matching(startsWith("Mitteilungen")).firstMatch
        reveal(notices)
        capture("101-notice-switch")
        XCTAssertEqual(notices.value as? String, "1")
        flip(notices)
        expectation(for: NSPredicate(format: "value == '0'"), evaluatedWith: notices)
        waitForExpectations(timeout: 5)
        app.navigationBars.buttons.firstMatch.tap()

        // Every crew asks for itself, and a no stays a no.
        tap("Familie")
        reveal(app.buttons["Nein, danke"].firstMatch)
        tap("Nein, danke", on: "102-notice-question-family")
        XCTAssert(app.buttons["Nein, danke"].waitForNonExistence(timeout: 5))
    }

    private func fill(_ field: String, _ text: String) {
        let element = app.textFields[field].firstMatch
        XCTAssert(element.waitForExistence(timeout: 5))
        element.tap()
        element.typeText(text)
    }
}
