import XCTest

/// One long pass through the whole app, as a person would use it. A smoke test: if this
/// passes, every screen opens and the main actions work. Runs on the in-memory store, so it
/// is safe to point at any build.
///
/// Watching the vapor dissipate: run it slowly with the Simulator panel open and see the app used from a
/// blank week back to a blank week.
///
/// To watch it, run slowly on a visible simulator:
///   TEST_RUNNER_SLOW=1 xcodebuild test ... -only-testing:EntrakeriaUITests/WalkthroughUITests
final class WalkthroughUITests: UITestCase {
    private let slow = ProcessInfo.processInfo.environment["SLOW"] == "1"

    /// A pause so a human can follow along. Zero when not watching.
    private func beat(_ seconds: Double = 1.2) {
        if slow { Thread.sleep(forTimeInterval: seconds) }
    }

    /// A named step shows up as its own line in the test report, with its screenshot.
    private func step(_ name: String, _ body: () -> Void) {
        XCTContext.runActivity(named: name) { activity in
            body()
            beat()
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = name
            shot.lifetime = .keepAlways
            activity.add(shot)
        }
    }

    private func pill(_ move: String, _ set: Int, of sets: Int) -> XCUIElement {
        app.buttons["\(move), set \(set) of \(sets)"]
    }

    func testWholeApp() {
        step("1. A blank week") {
            XCTAssertTrue(app.staticTexts["ΕΝΤΡΑΚΕΡΙΑ"].waitForExistence(timeout: 10))
            XCTAssertTrue(app.staticTexts["Blank day. Pick a stop, or don't."].exists)
        }

        step("2. Morning: place it and check two sets") {
            tap("chip-morning")
            XCTAssertEqual(count("stop-morning"), 1)
            pill("Pelvic tilts", 1, of: 1).tap()
            pill("Glute bridges", 1, of: 2).tap()
            XCTAssertEqual(pill("Glute bridges", 1, of: 2).value as? String, "Done")
        }

        step("3. Swim") {
            tap("chip-swim")
            XCTAssertEqual(count("stop-swim"), 1)
        }

        step("4. Lift opens its four tiles") {
            tap("chip-machines")
            for tile in ["upper", "lower", "home", "tetrad"] {
                XCTAssertTrue(element("pick-\(tile)").exists, "Missing \(tile)")
            }
        }

        step("5. Place Upper and Home") {
            tap("pick-upper")
            tap("pick-home")
            tap("pick-done")
            XCTAssertEqual(count("stop-upper"), 1)
            XCTAssertEqual(count("stop-home"), 1)
        }

        step("6. Set a machine's MAX WEIGHT") {
            let more = app.buttons["More weight"].firstMatch
            scroll(to: more)
            XCTAssertTrue(app.staticTexts["MAX WEIGHT"].firstMatch.exists)
            more.tap()
            more.tap()
            XCTAssertTrue(app.textFields.matching(NSPredicate(format: "value == '10'")).firstMatch.exists,
                          "Two taps of +5 should read 10")
        }

        step("7. Save the session to lock it, then unlock") {
            let save = app.buttons.matching(NSPredicate(format: "label CONTAINS 'SAVE SESSION'")).firstMatch
            scroll(to: save)
            save.tap()
            let unlock = app.buttons.matching(NSPredicate(format: "label CONTAINS 'UNLOCK TO EDIT'")).firstMatch
            XCTAssertTrue(unlock.waitForExistence(timeout: 5))
            unlock.tap()
        }

        step("8. Tetrad: the diamond opens on day 1") {
            scrollToTop()
            tap("chip-machines")
            tap("pick-tetrad")
            XCTAssertTrue(app.staticTexts["DAY 1 OF 30"].waitForExistence(timeout: 5))
            XCTAssertTrue(app.staticTexts["KB THRUSTERS"].exists)
            beat()
            app.swipeDown(velocity: .fast)
        }

        step("9. Outside: Hike and Paddle") {
            tap("chip-nature")
            tap("pick-hiking")
            tap("pick-paddling")
            tap("pick-done")
            XCTAssertEqual(count("stop-hiking"), 1)
            XCTAssertEqual(count("stop-paddling"), 1)
            XCTAssertTrue(app.staticTexts["Sit tall, take it easy"].exists)
        }

        // The place search and the terrain tile both call out to the network.
        step("10. Where did you go? Search a place and get a map") {
            let field = app.textFields["Where did you go?"].firstMatch
            scroll(to: field)
            field.tap()
            field.typeText("Blue Hills Reservation, Milton MA\n")
            XCTAssertTrue(app.staticTexts["MILTON, MA"].waitForExistence(timeout: 20),
                          "The matched town should appear on the map")
            XCTAssertTrue(app.staticTexts["BLUE HILLS RESERVATION"].exists)
        }

        step("11. Additional Workouts holds Save My Back") {
            let link = app.buttons["ADDITIONAL WORKOUTS"]
            scroll(to: link)
            link.tap()
            XCTAssertTrue(app.staticTexts["SAVE MY BACK"].waitForExistence(timeout: 5))
            tap("back-walk")
            XCTAssertEqual(element("back-walk").value as? String, "Done today")
            beat()
            app.swipeDown(velocity: .fast)
        }

        step("12. Clear the day: started entries ask first") {
            scrollToTop()
            for id in ["morning", "swim", "upper", "home", "hiking", "paddling"] {
                let remove = element("remove-\(id)")
                scroll(to: remove, maxSwipes: 12)
                remove.tap()
                let clear = app.buttons["Clear"]
                if clear.waitForExistence(timeout: 1) { clear.tap() }
                scrollToTop()
            }
            XCTAssertTrue(app.staticTexts["Blank day. Pick a stop, or don't."].waitForExistence(timeout: 5))
        }
    }
}
