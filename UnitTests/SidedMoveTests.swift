import Testing
@testable import Entrakeria

/// Moves done once on each side keep a separate count per side, so either side can go first.
@Suite("Two-sided moves")
struct SidedMoveTests {
    private static let everyStop = WeekStop.all + WeekStop.buckets + [WeekStop.core]

    private func move(_ name: String, in stop: WeekStop) throws -> Move {
        try #require(stop.moves.first { $0.name == name })
    }

    @Test("A note that says each side, per side or per leg means the move is two-sided", arguments: everyStop)
    func notesMatchTheFlag(stop: WeekStop) {
        let phrases = ["each side", "per side", "per leg", "each leg"]
        for move in stop.moves {
            let says = phrases.contains { move.detail.contains($0) }
            #expect(move.sided == says, "\(stop.name) · \(move.name)")
        }
    }

    @Test("Pigeon is two pills: one set on each side")
    func pigeon() throws {
        let pigeon = try move("Pigeon", in: .morningStretch)
        #expect(pigeon.sided)
        #expect(pigeon.sets == 1)
        #expect(pigeon.totalSets(pigeon.sets) == 2)
        #expect(pigeon.sides == [Side.left, Side.right])
    }

    @Test("Two sets a side is four pills")
    func clamshells() throws {
        let clamshells = try move("Clamshells", in: .morningStretch)
        #expect(clamshells.sets == 2)
        #expect(clamshells.totalSets(clamshells.sets) == 4)
    }

    @Test("Each side is counted under its own key; a plain move under its name")
    func keys() throws {
        let pigeon = try move("Pigeon", in: .morningStretch)
        #expect(pigeon.key(.left) == "Pigeon|L")
        #expect(pigeon.key(.right) == "Pigeon|R")

        let bridges = try move("Glute bridges", in: .morningStretch)
        #expect(!bridges.sided)
        #expect(bridges.sides == [nil])
        #expect(bridges.key(nil) == "Glute bridges")
        #expect(bridges.totalSets(bridges.sets) == 2)
    }

    @Test("Left and right fill in any order, and the move is done only when both are")
    func anyOrder() throws {
        let pigeon = try move("Pigeon", in: .morningStretch)
        #expect(!pigeon.isFinished([:], sets: 1))
        #expect(!pigeon.isFinished(["Pigeon|R": 1], sets: 1), "Right alone is half")
        #expect(!pigeon.isFinished(["Pigeon|L": 1], sets: 1), "Left alone is half")
        #expect(pigeon.isFinished(["Pigeon|R": 1, "Pigeon|L": 1], sets: 1))
        #expect(pigeon.doneCount(["Pigeon|R": 1], sets: 1) == 1)
    }

    @Test("A side never counts past its own sets, so one side can't finish for the other")
    func sidesAreCapped() throws {
        let clamshells = try move("Clamshells", in: .morningStretch)
        let counts = ["Clamshells|L": 9]
        #expect(clamshells.doneCount(counts, sets: 2) == 2)
        #expect(!clamshells.isFinished(counts, sets: 2))
    }

    @Test("A plain move counts under its own name")
    func plainMoves() throws {
        let bridges = try move("Glute bridges", in: .morningStretch)
        #expect(bridges.doneCount(["Glute bridges": 1], sets: 2) == 1)
        #expect(bridges.isFinished(["Glute bridges": 2], sets: 2))
    }

    @Test("A started two-sided move still counts the stop as started")
    func stopStarts() {
        let snapshot = WatchSnapshot.Stop(stopID: "morning", setCounts: ["Pigeon|L": 1], weights: [:], notes: "")
        #expect(snapshot.isStarted)
    }
}
