import Foundation
import SwiftData
import Testing
@testable import Entrakeria

/// The tetrad is a four-day cycle that advances when a day's exercises are all logged.
/// These run against a throwaway in-memory store.
@MainActor
@Suite("Tetrad cycle")
struct SessionManagerTests {
    /// The container has to stay alive as long as its context is used, so both come back together.
    private func makeStore() throws -> (container: ModelContainer, context: ModelContext) {
        let container = try ModelContainer(for: Schema(SharedStore.models),
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        return (container, container.mainContext)
    }

    private func cycles(in context: ModelContext) throws -> [TetradCycle] {
        try context.fetch(FetchDescriptor<TetradCycle>(sortBy: [SortDescriptor(\.startDate)]))
    }

    private func finish(_ exercises: [Exercise], with manager: SessionManager, in context: ModelContext) {
        for exercise in exercises {
            manager.select(exercise)
            manager.completeExercise(exercise, in: context)
        }
    }

    // MARK: The program itself

    @Test("The program has four days of 4, 4, 2 and 4 exercises")
    func programShape() {
        #expect(defaultTetrad.map(\.count) == [4, 4, 2, 4])
    }

    @Test("Exercise names are unique across the whole program, because logs are matched by name",
          .tags(.dataIntegrity))
    func namesAreUnique() {
        let names = defaultTetrad.flatMap { $0.map(\.name) }
        #expect(Set(names).count == names.count)
    }

    @Test("Session-style exercises are one block, not counted sets")
    func sessionExercises() {
        let swim = defaultTetrad[2].first
        #expect(swim?.countUnit == "SESSION")
        #expect(swim?.target == 1)
        #expect(defaultTetrad[0].first?.countUnit == "SET")
    }

    // MARK: Pure functions

    @Test("The ribbon repeats the four days, so day 5 is day 1 again")
    func ribbonRepeats() {
        let manager = SessionManager()
        #expect(SessionManager.ribbonDays == 30)
        #expect(manager.exercises(forDay: 1).map(\.name) == manager.exercises(forDay: 5).map(\.name))
        #expect(manager.exercises(forDay: 2).map(\.name) == manager.exercises(forDay: 30).map(\.name))
        #expect(manager.exercises(forDay: 1).map(\.name) != manager.exercises(forDay: 2).map(\.name))
    }

    @Test("A stopwatch tick just adds")
    func stopwatchTick() {
        #expect(SessionManager.tick(10, by: 0.5) == 10.5)
    }

    @Test("The clock only runs while running")
    func clockOnlyRuns() throws {
        let manager = SessionManager()
        manager.tick(by: 1)
        #expect(manager.elapsed == 0)
        manager.start()
        manager.tick(by: 1)
        manager.tick(by: 2)
        #expect(manager.elapsed == 3)
    }

    @Test("Laps need a running clock, and the clock stops at the target count")
    func lapsStopAtTarget() throws {
        let manager = SessionManager()
        let thrusters = try #require(defaultTetrad[0].first)
        #expect(thrusters.target == 3)

        manager.select(thrusters)
        manager.lap()
        #expect(manager.laps.isEmpty, "Not started yet")

        manager.start()
        for second in 1...5 {
            manager.elapsed = Double(second)
            manager.lap()
        }
        #expect(manager.laps == [1, 2, 3], "Stops recording at the target")
        #expect(!manager.isRunning)
    }

    @Test("Selecting an exercise resets the stopwatch")
    func selectResets() throws {
        let manager = SessionManager()
        manager.elapsed = 42
        manager.laps = [1, 2]
        manager.isRunning = true
        manager.select(try #require(defaultTetrad[0].first))
        #expect(manager.elapsed == 0 && manager.laps.isEmpty && !manager.isRunning)
    }

    // MARK: Storage

    @Test("A fresh store starts on day 1 with an empty session, which is the launch behavior")
    func freshStart() throws {
        let (container, context) = try makeStore()
        _ = container
        let manager = SessionManager()
        manager.bootstrap(in: context)
        #expect(manager.activeDayIndex == 0)
        #expect(manager.activeSession?.logs.isEmpty == true)
        #expect(try cycles(in: context).count == 1)
    }

    @Test("Finishing a day's exercises moves on to the next day")
    func dayAdvances() throws {
        let (container, context) = try makeStore()
        _ = container
        let manager = SessionManager()
        manager.bootstrap(in: context)

        finish(Array(defaultTetrad[0].dropLast()), with: manager, in: context)
        #expect(manager.activeDayIndex == 0, "One exercise still open")

        finish([defaultTetrad[0].last!], with: manager, in: context)
        #expect(manager.activeDayIndex == 1)
    }

    @Test("After day 4 the next cycle opens on day 1 of day 5")
    func cycleRollsOver() throws {
        let (container, context) = try makeStore()
        _ = container
        let manager = SessionManager()
        manager.bootstrap(in: context)

        for day in defaultTetrad { finish(day, with: manager, in: context) }

        let all = try cycles(in: context)
        #expect(all.count == 2)
        #expect(manager.activeDayIndex == 0)
        #expect(manager.activeCycle === all.last)
        #expect(manager.dayNumber(in: all) == 5)
    }

    @Test("Day number counts through the cycles, four days at a time")
    func dayNumbers() throws {
        let (container, context) = try makeStore()
        _ = container
        let manager = SessionManager()
        manager.bootstrap(in: context)
        let all = try cycles(in: context)
        #expect(manager.dayNumber(in: all) == 1)

        finish(defaultTetrad[0], with: manager, in: context)
        #expect(manager.dayNumber(in: all) == 2)
    }

    @Test("Logs from an exercise that is no longer in the program never count")
    func retiredLogsDontCount() throws {
        let (container, context) = try makeStore()
        _ = container
        let manager = SessionManager()
        manager.bootstrap(in: context)

        let stray = ExerciseLog(exerciseName: "Retired Exercise", reps: 3, duration: 10)
        context.insert(stray)
        manager.activeSession?.logs.append(stray)
        manager.bootstrap(in: context)
        #expect(manager.activeDayIndex == 0)
    }

    @Test("The diamond fills a quarter per exercise, and two per exercise on a two-exercise day")
    func corners() throws {
        let (container, context) = try makeStore()
        _ = container
        let manager = SessionManager()
        manager.bootstrap(in: context)
        #expect(manager.activeCorner == 0)

        finish(Array(defaultTetrad[0].prefix(2)), with: manager, in: context)
        #expect(manager.activeCorner == 2, "Two of four exercises is half the diamond")

        finish(Array(defaultTetrad[0].suffix(2)), with: manager, in: context)
        finish([defaultTetrad[1][0], defaultTetrad[1][1], defaultTetrad[1][2], defaultTetrad[1][3]],
               with: manager, in: context)
        #expect(manager.activeDayIndex == 2)
        finish([defaultTetrad[2][0]], with: manager, in: context)
        #expect(manager.activeCorner == 2, "One of two exercises is also half the diamond")
    }

    @Test("Only today's first open exercise is active; the rest are locked and finished ones are done")
    func vertexStates() throws {
        let (container, context) = try makeStore()
        _ = container
        let manager = SessionManager()
        manager.bootstrap(in: context)
        finish([defaultTetrad[0][0]], with: manager, in: context)

        let all = try cycles(in: context)
        let today = manager.dayNumber(in: all)
        #expect(today == 1)
        #expect(manager.state(at: 0, day: 1, cycles: all, today: today) == .done)
        #expect(manager.state(at: 1, day: 1, cycles: all, today: today) == .active)
        #expect(manager.state(at: 2, day: 1, cycles: all, today: today) == .locked)
        #expect(manager.state(at: 3, day: 1, cycles: all, today: today) == .locked)
        #expect(manager.state(at: 0, day: 2, cycles: all, today: today) == .locked, "Not today")
    }

    @Test("A ribbon day maps onto the stored session for that day of its cycle")
    func ribbonLookup() throws {
        let (container, context) = try makeStore()
        _ = container
        let manager = SessionManager()
        manager.bootstrap(in: context)
        finish(defaultTetrad[0], with: manager, in: context)

        let all = try cycles(in: context)
        #expect(SessionManager.session(forDay: 1, in: all)?.dayIndex == 0)
        #expect(SessionManager.session(forDay: 2, in: all)?.dayIndex == 1)
        #expect(SessionManager.session(forDay: 5, in: all) == nil, "No second cycle yet")
        #expect(SessionManager.session(forDay: 3, in: all) == nil, "Day 3 hasn't started")
    }
}
