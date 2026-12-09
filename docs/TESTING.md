# Testing Entrakeria

## What is tested, and how

| Layer | What it covers | Where | Speed |
|---|---|---|---|
| UI tests (focused) | One user-visible behavior each, on a fresh app | `UITests/EntrakeriaUITests.swift` | ~9 s each |
| UI test (walkthrough) | One long pass through every screen, a smoke test | `UITests/WalkthroughUITests.swift` | ~2 min |
| Unit tests | Pure logic and data: geometry, plan integrity, Watch snapshot format, tetrad cycle, Health mapping | `UnitTests/` | ~0.1 s total |

## Principles

1. **Hermetic.** The app launches with `-uitesting` and opens an *in-memory* SwiftData store
   (`SharedStore.isUITesting`). Every test starts on a blank week and never touches real logs, so the suite
   is safe to run against any build.
2. **Find things the way the app exposes them.** Structural elements get stable accessibility identifiers:
   `chip-<stopID>`, `pick-<tile>`, `pick-done`, `stop-<stopID>`, `remove-<stopID>`, `back-<itemID>`.
   User-facing controls are found by their accessibility label and value instead, for example the set pills
   (`"Hip circles, set 1 of 1"`, value `Done` / `Not done`). The tests double as a light accessibility check.
3. **Wait for state, never sleep.** `waitForExistence`, `waitUntilGone`. The only sleeps live in the
   walkthrough's slow-motion mode, which exists so a person can watch.
4. **Every real bug gets a regression test.** Two came from this project:
   - *Duplicate Gym entry:* `testTappingABucketPlacesItOnceAndTappingAgainTakesItOff`
   - *Empty tetrad session lit the Lift chip every day:* `testAnEmptyTetradSessionDoesNotLightTheLiftChip`
5. **Keep the network out of the fast suite.** Place search and terrain tiles call the network, so only the
   walkthrough exercises them.

5. **Unit tests pin data and logic that the UI cannot see.** The plan is data and the app keys saved sets by
   stop id and move name, so tests assert that ids and names are unique, that every legacy id still resolves,
   and that the Watch snapshot survives its round trip. Parameterized tests run one rule over every stop.
6. **Check that a test can fail.** After writing a layer, break one thing on purpose and confirm a test
   catches it, then revert.

## Running

```bash
# unit tests (about a tenth of a second of test time)
xcodebuild test -project Entrakeria.xcodeproj -scheme Entrakeria \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -only-testing:EntrakeriaTests CODE_SIGNING_ALLOWED=NO

# the fast UI suite
xcodebuild test -project Entrakeria.xcodeproj -scheme Entrakeria \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -only-testing:EntrakeriaUITests/EntrakeriaUITests CODE_SIGNING_ALLOWED=NO

# the walkthrough, slowly, so you can watch it in the Simulator
TEST_RUNNER_SLOW=1 xcodebuild test -project Entrakeria.xcodeproj -scheme Entrakeria \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -only-testing:EntrakeriaUITests/WalkthroughUITests CODE_SIGNING_ALLOWED=NO
```

Each step of the walkthrough is a named activity with a screenshot attached; open the `.xcresult`
in Xcode (Report navigator) to see them.

Unit tests are hosted in the app and use Swift Testing (`import Testing`, `@Test`, `#expect`). The UI tests
use XCTest. After editing `project.yml`, run `xcodegen generate`.

## Watching the vapor dissipate

The walkthrough is a smoke test, and the best way to run it is slowly, with the Simulator panel open.
You watch the app get used from a blank week to a blank week: smoke goes in, the vapor clears, and
when it passes nothing is left on screen but "Blank day."

Why it is worth doing as a ritual:
- **It catches what assertions can't see:** a truncated label, a cramped layout, a transition that feels
  wrong. A human watching for three minutes spots things no `XCTAssert` was written for.
- **It is a release rehearsal.** Run it after a batch of UI changes and before cutting a TestFlight build
  (the one live-network step also confirms the place search still works).
- **It is safe.** The in-memory launch mode means a passing run leaves no trace, on the simulator or in
  your real data.

Make it a habit: change the UI, run the fast suite, then watch the vapor dissipate before building for
a device.

## Gaps

- **Exercise animations are checked as data and playback, not pixel by pixel;** the screenshot test is for a person to review.
- **No tests for the terrain contours.** `TopoMap`'s marching-squares code is private; making the grid
  step testable on a hand-built elevation grid would be the way in.
- **Watch app, widget and HealthKit import have no automated tests.** Each needs a paired simulator,
  an App Intent harness, or a permissions dialog handled by an interruption monitor.
- **Tests use the real clock,** so they assume "today" is in the displayed week. A clock injected through a
  launch argument would make the week strip testable on any date.
