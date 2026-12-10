import XCTest

/// Shared setup and helpers. The app starts with an in-memory store when it sees `-uitesting`,
/// so nothing a test does touches real data and every test begins on a blank week.
class UITestCase: XCTestCase {
    var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uitesting"]
        app.launch()
    }

    /// Anything with this accessibility identifier, whatever kind of element it is.
    func element(_ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    func count(_ id: String) -> Int {
        app.descendants(matching: .any).matching(identifier: id).count
    }

    func tap(_ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let target = element(id)
        XCTAssertTrue(target.waitForExistence(timeout: 5), "No element with id \(id)", file: file, line: line)
        target.tap()
    }

    /// Opens a chip's picker, taps the tiles, and closes it again.
    func place(_ chip: String, _ tiles: String...) {
        tap("chip-\(chip)")
        for tile in tiles { tap("pick-\(tile)") }
        tap("pick-done")
    }

    func scroll(to target: XCUIElement, maxSwipes: Int = 8) {
        var swipes = 0
        while !target.isHittable && swipes < maxSwipes {
            app.swipeUp()
            swipes += 1
        }
    }

    /// Waits for removal instead of counting right away; the entry leaves the screen a beat after the tap.
    func waitUntilGone(_ id: String, timeout: TimeInterval = 5, file: StaticString = #filePath, line: UInt = #line) {
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: element(id))
        XCTAssertEqual(XCTWaiter.wait(for: [gone], timeout: timeout), .completed,
                       "\(id) is still on screen", file: file, line: line)
    }

    /// Drags a sheet down from its title, the way a person closes it.
    func dismissSheet() {
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12))
        let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98))
        from.press(forDuration: 0.05, thenDragTo: to)
    }

    func scrollToTop() {
        for _ in 0..<6 { app.swipeDown() }
    }
}

