# Testing Entrakeria

## What is tested, and how

| Layer | What it covers | Where | Speed |
|---|---|---|---|
| UI tests (focused) | One user-visible behavior each, on a fresh app | `UITests/EntrakeriaUITests.swift` | ~9 s each |
| UI test (walkthrough) | One long pass through every screen, a smoke test | `UITests/WalkthroughUITests.swift` | ~2 min |
| Unit tests | **Not written yet.** The pure logic is ready for them (see Gaps) | | |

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

## Running

```bash
# the fast suite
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

After editing `project.yml`, run `xcodegen generate`.

## Gaps

- **No unit tests.** `TetradGeometry`, `WeekPlan`, `WatchSnapshot` and the pure parts of `SessionManager`
  have no UI or storage dependencies and would be quick to cover.
- **Watch app, widget and HealthKit import have no automated tests.** Each needs a paired simulator,
  an App Intent harness, or a permissions dialog handled by an interruption monitor.
- **Tests use the real clock,** so they assume "today" is in the displayed week. A clock injected through a
  launch argument would make the week strip testable on any date.
