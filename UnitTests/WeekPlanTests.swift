import Foundation
import Testing
@testable import Entrakeria

/// The plan is data, and the app keys saved sets by stop id and move name, so the data has to be consistent.
@Suite("Week plan")
struct WeekPlanTests {
    private static let everyStop = WeekStop.all + WeekStop.buckets + [WeekStop.core]

    // MARK: Integrity

    @Test("Stop ids are unique", .tags(.dataIntegrity))
    func stopIDsAreUnique() {
        let ids = Self.everyStop.map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    @Test("Move names are unique inside a stop, because saved sets are keyed by name",
          .tags(.dataIntegrity), arguments: everyStop)
    func moveNamesAreUnique(stop: WeekStop) {
        let names = stop.moves.map(\.name)
        #expect(Set(names).count == names.count, "Duplicate move in \(stop.name)")
    }

    @Test("Every stop can be found by its id", arguments: everyStop)
    func namedFindsEveryStop(stop: WeekStop) {
        #expect(WeekStop.named(stop.id)?.id == stop.id)
    }

    @Test("Ids from older layouts still land somewhere")
    func legacyIDsResolve() {
        #expect(WeekStop.named("homelift")?.id == "machines")
        #expect(WeekStop.named("hike")?.id == "nature")
        #expect(WeekStop.named("kayak")?.id == "nature")
        #expect(WeekStop.named("nonsense") == nil)
    }

    // MARK: Lift and Outside

    @Test("Lift offers Upper, Lower, Home and Tetrad, in that order")
    func liftTiles() {
        #expect(WeekStop.liftBuckets.map(\.id) == ["upper", "lower", "home", "tetrad"])
        #expect(WeekStop.machines.children.map(\.id) == ["upper", "lower", "home", "tetrad"])
    }

    @Test("Outside offers Hike, Dog walk, Golf and Paddle")
    func outsideTiles() {
        #expect(WeekStop.outsideBuckets.map(\.id) == ["hiking", "dogwalk", "golf", "paddling"])
        #expect(WeekStop.outsideBuckets.allSatisfy { $0.isOutdoors })
    }

    @Test("Core is retired from the picker but still counts as lifting, so old logs still show")
    func coreIsRetiredNotLost() {
        #expect(!WeekStop.liftBuckets.contains { $0.id == "core" })
        #expect(WeekStop.named("core") != nil)
        #expect(WeekStop.liftIDs.contains("core"))
        #expect(WeekStop.machines.placementIDs.contains("core"))
    }

    @Test("The Lift chip counts all of its stops; a plain chip counts only itself")
    func placementIDs() {
        #expect(Set(WeekStop.machines.placementIDs) == Set(["machines", "upper", "lower", "home", "tetrad", "core"]))
        #expect(Set(WeekStop.nature.placementIDs) == Set(["nature", "hiking", "dogwalk", "golf", "paddling"]))
        #expect(WeekStop.morningStretch.placementIDs == ["morning"])
        #expect(WeekStop.swim.placementIDs == ["swim"])
    }

    @Test("Only chips with buckets have children")
    func children() {
        #expect(WeekStop.morningStretch.children.isEmpty)
        #expect(WeekStop.swim.children.isEmpty)
        #expect(!WeekStop.machines.children.isEmpty)
        #expect(!WeekStop.nature.children.isEmpty)
    }

    @Test("The tetrad opens its own screen and carries no moves")
    func tetradIsAProgram() {
        #expect(WeekStop.tetrad.isProgram)
        #expect(WeekStop.tetrad.moves.isEmpty)
        #expect(WeekStop.buckets.filter(\.isProgram).map(\.id) == ["tetrad"])
    }

    @Test("Home moves live under Upper and Lower headers; machines keep the old Home lift header")
    func homeSections() {
        let homeSections = Set(WeekStop.home.moves.map(\.section))
        #expect(homeSections == ["Warm-up", "Upper", "Lower"])
        #expect(WeekStop.machines.moves.contains { $0.section == "Home lift" })
        #expect(!WeekStop.upper.moves.contains { $0.section == "Home lift" })
        #expect(!WeekStop.lower.moves.contains { $0.section == "Home lift" })
    }

    // MARK: Weight labels

    @Test("Machines say MAX WEIGHT; free weights and home moves just say WEIGHT")
    func weightLabels() throws {
        let lat = try #require(WeekStop.upper.moves.first { $0.name == "Lat pulldown" })
        let barbell = try #require(WeekStop.upper.moves.first { $0.name == "Barbell curl" })
        let goblet = try #require(WeekStop.home.moves.first { $0.name == "Goblet squat" })
        #expect(lat.weightLabel == "MAX WEIGHT")
        #expect(barbell.weightLabel == "WEIGHT")
        #expect(goblet.weightLabel == "WEIGHT")
    }

    @Test("Everything under Machines takes a weight, so the label always has a field")
    func machinesAreWeighted() {
        let machines = (WeekStop.upper.moves + WeekStop.lower.moves).filter { $0.section == "Machines" }
        #expect(!machines.isEmpty)
        #expect(machines.allSatisfy { $0.weighted })
    }

    @Test("Lower has the PT's single-leg RDL: weighted with a dumbbell, once per side, no machine")
    func singleLegRDL() throws {
        let rdl = try #require(WeekStop.lower.moves.first { $0.name == "Single-leg RDL" })
        #expect(rdl.sided && rdl.weighted)
        #expect(rdl.sets == 3)
        #expect(rdl.section == "Free weights")
        #expect(rdl.weightLabel == "WEIGHT", "A dumbbell is not a machine")
    }

    @Test("Lower rounds out with bodyweight moves that need no equipment")
    func bodyweightLower() {
        let names = WeekStop.lower.moves.filter { $0.section == "Bodyweight" }.map(\.name)
        #expect(names == ["Box squat", "Step-up", "Calf raise", "Wall sit"])
        #expect(WeekStop.lower.moves.filter { $0.section == "Bodyweight" }.allSatisfy { !$0.weighted })
    }

    @Test("under(_:) changes the section and nothing else")
    func underKeepsTheRest() {
        let move = Move(name: "X", detail: "d", symbol: "s", sets: 3, weighted: true, section: "A")
        let moved = move.under("B")
        #expect(moved.section == "B")
        #expect(moved.name == "X" && moved.detail == "d" && moved.symbol == "s")
        #expect(moved.sets == 3 && moved.weighted)
    }

    // MARK: Copy

    @Test("Outside notes stay short", arguments: WeekStop.outsideBuckets)
    func outsideNotesAreShort(stop: WeekStop) {
        for move in stop.moves {
            #expect(move.detail.count <= 80, "\(stop.name): \(move.detail.count) characters")
        }
    }

    @Test("Paddle keeps the note it was given")
    func paddleNote() {
        #expect(WeekStop.paddle.moves.first?.detail == "Sit tall, take it easy")
    }

    // MARK: Save My Back

    @Test("Save My Back item ids are unique")
    func backIDsAreUnique() {
        let ids = (SaveMyBack.move + SaveMyBack.rest).map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    // MARK: The week

    @Test("A week runs Monday to Sunday and contains the date asked about")
    func weekShape() throws {
        let wednesday = try #require(Week.calendar.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 12)))
        let days = Week.days(containing: wednesday)

        #expect(days.count == 7)
        #expect(Week.calendar.component(.weekday, from: days[0]) == 2, "Monday first")
        #expect(days.contains { Week.calendar.isDate($0, inSameDayAs: wednesday) })
        for (a, b) in zip(days, days.dropFirst()) {
            #expect(Week.calendar.dateComponents([.day], from: a, to: b).day == 1)
        }
    }

    @Test("A week can cross a year boundary")
    func weekAcrossNewYear() throws {
        let thursday = try #require(Week.calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 12)))
        let days = Week.days(containing: thursday)
        #expect(Week.calendar.component(.month, from: days[0]) == 12)
        #expect(Week.calendar.component(.month, from: days[6]) == 1)
        #expect(Week.calendar.component(.year, from: days[6]) == 2027)
    }
}

extension Tag {
    @Tag static var dataIntegrity: Self
}
