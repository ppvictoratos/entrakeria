import XCTest

/// Fast, focused checks: one behavior each, each on a fresh app.
final class EntrakeriaUITests: UITestCase {

    // MARK: - Lift

    func testLiftOffersUpperLowerHomeAndTetradButNotCore() {
        tap("chip-machines")
        for tile in ["upper", "lower", "home", "tetrad"] {
            XCTAssertTrue(element("pick-\(tile)").waitForExistence(timeout: 5), "Missing \(tile) tile")
        }
        XCTAssertFalse(element("pick-core").exists, "Core was retired from Lift")
    }

    func testTappingABucketPlacesItOnceAndTappingAgainTakesItOff() {
        place("machines", "upper")
        XCTAssertEqual(count("stop-upper"), 1)

        // The picker toggles; it never stacks a second copy of the same bucket.
        place("machines")
        XCTAssertEqual(count("stop-upper"), 1, "Opening the picker must not add another entry")

        tap("chip-machines")
        tap("pick-upper")
        tap("pick-done")
        XCTAssertEqual(count("stop-upper"), 0, "Tapping a placed, unstarted bucket takes it off")
    }

    func testUpperAndHomeShareADayAsSeparateEntries() {
        place("machines", "upper", "home")
        XCTAssertEqual(count("stop-upper"), 1)
        XCTAssertEqual(count("stop-home"), 1)
    }

    func testRemovingAStartedBucketAsksFirst() {
        place("machines", "upper")
        // Warm-up is one set, so one tap starts the session.
        let pill = app.buttons["Hip circles, set 1 of 1"]
        XCTAssertTrue(pill.waitForExistence(timeout: 5))
        pill.tap()

        tap("remove-upper")
        let clear = app.buttons["Clear"]
        XCTAssertTrue(clear.waitForExistence(timeout: 5), "A started session should ask before it goes")
        XCTAssertEqual(count("stop-upper"), 1, "Nothing is removed until it is confirmed")

        clear.tap()
        waitUntilGone("stop-upper")
    }

    func testRemovingAnUntouchedBucketNeedsNoConfirmation() {
        place("machines", "home")
        tap("remove-home")
        XCTAssertFalse(app.buttons["Clear"].exists)
        XCTAssertEqual(count("stop-home"), 0)
    }

    func testTappingTheLastFilledPillStepsBack() {
        place("machines", "upper")
        let pill = app.buttons["Hip circles, set 1 of 1"]
        XCTAssertTrue(pill.waitForExistence(timeout: 5))
        XCTAssertEqual(pill.value as? String, "Not done")
        pill.tap()
        XCTAssertEqual(pill.value as? String, "Done")
        pill.tap()
        XCTAssertEqual(pill.value as? String, "Not done", "A mistap should be one tap to undo")
    }

    func testMachinesSayMaxWeightAndFreeWeightsJustSayWeight() {
        place("machines", "upper")
        scroll(to: app.staticTexts["MAX WEIGHT"].firstMatch)
        XCTAssertTrue(app.staticTexts["MAX WEIGHT"].firstMatch.exists)

        scroll(to: app.staticTexts["FREE WEIGHTS"].firstMatch)
        XCTAssertTrue(app.staticTexts["Barbell curl"].exists)
        XCTAssertTrue(app.staticTexts["WEIGHT"].firstMatch.exists, "The barbell curl is not a machine")
    }

    // MARK: - Two-sided moves

    func testLeftAndRightFillIndependentlyInAnyOrder() {
        tap("chip-morning")
        let left = app.buttons["Pigeon, left set 1 of 1"]
        let right = app.buttons["Pigeon, right set 1 of 1"]
        scroll(to: right)
        XCTAssertTrue(left.exists && right.exists)
        XCTAssertEqual(left.value as? String, "Not done")
        XCTAssertEqual(right.value as? String, "Not done")

        right.tap()
        XCTAssertEqual(right.value as? String, "Done", "Right can go first")
        XCTAssertEqual(left.value as? String, "Not done", "Left is untouched")

        left.tap()
        XCTAssertEqual(left.value as? String, "Done")

        right.tap()
        XCTAssertEqual(right.value as? String, "Not done", "A mistap steps back")
        XCTAssertEqual(left.value as? String, "Done")
    }

    func testTwoSetsASideMakesTwoPillsOnEachSide() {
        tap("chip-morning")
        let lastLeft = app.buttons["Clamshells, left set 2 of 2"]
        scroll(to: lastLeft)
        XCTAssertTrue(lastLeft.exists)
        XCTAssertTrue(app.buttons["Clamshells, right set 2 of 2"].exists)
        XCTAssertFalse(app.buttons["Clamshells, left set 3 of 2"].exists)
    }

    // MARK: - The week

    func testTheWeekIsFourStopsOneOfEach() {
        XCTAssertEqual(element("week-tally").label, "0 / 4 THIS WEEK")

        tap("chip-swim")
        let swimPill = app.buttons["Warm-up, set 1 of 1"]
        scroll(to: swimPill)
        swimPill.tap()
        scrollToTop()
        XCTAssertEqual(element("week-tally").label, "1 / 4 THIS WEEK")

        tap("chip-morning")
        let morningPill = app.buttons["Pelvic tilts, set 1 of 1"]
        scroll(to: morningPill)
        morningPill.tap()
        scrollToTop()
        XCTAssertEqual(element("week-tally").label, "2 / 4 THIS WEEK")
    }

    // MARK: - Form demonstrations

    func testSeeTheFormShowsTheFigureAndItsCues() {
        place("machines", "lower")
        let button = element("demo-Single-leg RDL")
        scroll(to: button, maxSwipes: 14)
        button.tap()

        XCTAssertTrue(element("figure").waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["SINGLE-LEG RDL"].exists)
        XCTAssertTrue(app.staticTexts["Soft bend in the standing knee"].exists)
        XCTAssertTrue(app.staticTexts["Back flat, head in line"].exists)

        // Capture the loop from the side, then each way of looking at it, for a person to review.
        func shot(_ name: String) {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        tap("view-SIDE")
        Thread.sleep(forTimeInterval: 0.6)
        for step in 0..<8 {
            shot("side-\(step)")
            Thread.sleep(forTimeInterval: 0.6)
        }
        for view in ["FRONT", "BACK", "¾"] {
            tap("view-\(view)")
            Thread.sleep(forTimeInterval: 1.2)
            shot("view-\(view)")
        }

        // To watch it: TEST_RUNNER_HOLD=40 keeps the figure playing, turning to each side in turn.
        if let hold = ProcessInfo.processInfo.environment["HOLD"].flatMap(Double.init) {
            let end = Date().addingTimeInterval(hold)
            while Date() < end {
                for view in ["SIDE", "¾", "FRONT", "BACK"] {
                    tap("view-\(view)")
                    Thread.sleep(forTimeInterval: 4)
                }
            }
        }
    }

    /// Opens each move's form screen, checks it shows a figure and cues, and keeps a screenshot to review.
    private func openForms(_ moves: [String], file: StaticString = #filePath, line: UInt = #line) {
        for name in moves {
            let button = element("demo-\(name)")
            scroll(to: button, maxSwipes: 18)
            XCTAssertTrue(button.exists, "\(name) has no form button", file: file, line: line)
            button.tap()
            XCTAssertTrue(element("figure").waitForExistence(timeout: 5), "\(name): no figure", file: file, line: line)
            XCTAssertTrue(app.staticTexts["KEEP IN MIND"].exists, file: file, line: line)
            Thread.sleep(forTimeInterval: 1.0)
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "form-\(name)"
            attachment.lifetime = .keepAlways
            add(attachment)
            dismissSheet()
            waitUntilGone("figure")
        }
    }

    func testFormScreensOpenForLowerBodyMoves() {
        place("machines", "lower")
        openForms(["Hip flexor stretch", "Glute bridge", "Bird-dog", "Squat to depth",
                   "Box squat", "Calf raise", "Wall sit"])
    }

    func testFormScreensOpenForHomeMoves() {
        place("machines", "home")
        openForms(["Chin-ups", "DB curl", "Goblet squat", "Reverse lunges"])
    }

    func testFormScreensOpenForMorningAndUpperMoves() {
        tap("chip-morning")
        openForms(["Glute bridges", "Clamshells"])
        place("machines", "upper")
        openForms(["Barbell curl"])
    }

    // MARK: - Tetrad

    func testTetradTileOpensTheDiamondScreen() {
        tap("chip-machines")
        tap("pick-tetrad")
        XCTAssertTrue(app.staticTexts["DAY 1 OF 30"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["KB THRUSTERS"].exists, "Day 1 starts with the kettlebell thrusters")
    }

    /// The app opens an empty tetrad session on launch. That must not read as "you lifted today".
    func testAnEmptyTetradSessionDoesNotLightTheLiftChip() {
        XCTAssertNotEqual(element("chip-machines").value as? String, "On this day")

        tap("chip-machines")
        tap("pick-tetrad")
        XCTAssertTrue(app.staticTexts["DAY 1 OF 30"].waitForExistence(timeout: 5))
        app.swipeDown(velocity: .fast)

        XCTAssertTrue(element("chip-machines").waitForExistence(timeout: 5))
        XCTAssertNotEqual(element("chip-machines").value as? String, "On this day")
    }

    // MARK: - Outside

    func testOutsideOffersHikeDogWalkGolfAndPaddle() {
        tap("chip-nature")
        for tile in ["hiking", "dogwalk", "golf", "paddling"] {
            XCTAssertTrue(element("pick-\(tile)").waitForExistence(timeout: 5), "Missing \(tile) tile")
        }
    }

    func testPaddleKeepsItsOwnShortNote() {
        place("nature", "paddling")
        XCTAssertEqual(count("stop-paddling"), 1)
        XCTAssertTrue(app.staticTexts["Sit tall, take it easy"].waitForExistence(timeout: 5))
    }

    func testHikeShowsAShortQuote() {
        place("nature", "hiking")
        let quote = app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'Socrates'")).firstMatch
        XCTAssertTrue(quote.waitForExistence(timeout: 5))
        XCTAssertLessThan(quote.label.count, 80, "Quotes should stay short")
    }

    // MARK: - Save My Back

    func testSaveMyBackLivesInAdditionalWorkoutsNotAtTheBottomOfHome() {
        XCTAssertFalse(app.staticTexts["SAVE MY BACK"].exists)
        XCTAssertFalse(app.buttons["SAVE MY BACK"].exists)

        let link = app.buttons["ADDITIONAL WORKOUTS"]
        scroll(to: link)
        link.tap()
        XCTAssertTrue(app.staticTexts["SAVE MY BACK"].waitForExistence(timeout: 5))

        let walk = element("back-walk")
        XCTAssertTrue(walk.waitForExistence(timeout: 5))
        walk.tap()
        XCTAssertEqual(walk.value as? String, "Done today")
    }
}
