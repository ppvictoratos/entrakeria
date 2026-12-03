import Foundation
import Testing
@testable import Entrakeria

/// The format the phone and Watch trade. If it changes shape, one side stops understanding the other.
@Suite("Watch snapshot")
struct WatchSnapshotTests {
    private let day = Date(timeIntervalSince1970: 1_800_000_000)

    private func sample() -> WatchSnapshot {
        WatchSnapshot(
            day: day,
            stops: [.init(stopID: "upper", setCounts: ["Lat pulldown": 2], weights: ["Lat pulldown": 110], notes: "felt strong"),
                    .init(stopID: "morning", setCounts: [:], weights: [:], notes: "")],
            sets: ["upper/Lat pulldown": 5],
            weights: ["upper/Lat pulldown": 100, "upper/Chest press": 90])
    }

    @Test("A snapshot survives the trip through a property list")
    func roundTrip() throws {
        let copy = try #require(WatchSnapshot(plist: sample().plist))
        #expect(copy.day == day)
        #expect(copy.stops.map(\.stopID) == ["upper", "morning"])
        #expect(copy.stops[0].setCounts == ["Lat pulldown": 2])
        #expect(copy.stops[0].weights == ["Lat pulldown": 110])
        #expect(copy.stops[0].notes == "felt strong")
        #expect(copy.sets == ["upper/Lat pulldown": 5])
        #expect(copy.weights["upper/Chest press"] == 90)
    }

    @Test("Without a day or stops it is not a snapshot")
    func rejectsIncompletePlists() {
        #expect(WatchSnapshot(plist: [:]) == nil)
        #expect(WatchSnapshot(plist: ["day": day]) == nil)
        #expect(WatchSnapshot(plist: ["stops": []]) == nil)
    }

    @Test("A stop with no id is dropped, and one with bad fields falls back to empty")
    func toleratesMessyStops() throws {
        let plist: [String: Any] = [
            "day": day,
            "stops": [["setCounts": ["a": 1]],
                      ["stopID": "swim", "setCounts": "not a dictionary"]]
        ]
        let snap = try #require(WatchSnapshot(plist: plist))
        #expect(snap.stops.map(\.stopID) == ["swim"])
        #expect(snap.stops[0].setCounts.isEmpty)
        #expect(snap.sets.isEmpty && snap.weights.isEmpty)
    }

    @Test("Set overrides are keyed stopID/move, and the move's own count is the fallback")
    func setOverrides() {
        let snap = sample()
        let lat = Move(name: "Lat pulldown", detail: "", symbol: "", sets: 4)
        let fly = Move(name: "Pec fly", detail: "", symbol: "", sets: 3)
        #expect(WatchSnapshot.key("upper", "Lat pulldown") == "upper/Lat pulldown")
        #expect(snap.sets(for: lat, in: "upper") == 5)
        #expect(snap.sets(for: fly, in: "upper") == 3)
        #expect(snap.sets(for: lat, in: "lower") == 4, "Another stop's override must not leak")
    }

    @Test("Today's weight wins over the remembered default, which wins over nothing")
    func weightPrecedence() {
        let snap = sample()
        let lat = Move(name: "Lat pulldown", detail: "", symbol: "")
        let chest = Move(name: "Chest press", detail: "", symbol: "")
        let fly = Move(name: "Pec fly", detail: "", symbol: "")
        #expect(snap.weight(for: lat, in: "upper") == 110)
        #expect(snap.weight(for: chest, in: "upper") == 90)
        #expect(snap.weight(for: fly, in: "upper") == nil)
    }

    @Test("A stop counts as started once a set is checked or a note is written",
          arguments: [
            ([String: Int](), "", false),
            (["a": 0], "", false),
            (["a": 1], "", true),
            ([String: Int](), "note", true)
          ])
    func isStarted(counts: [String: Int], notes: String, expected: Bool) {
        let stop = WatchSnapshot.Stop(stopID: "x", setCounts: counts, weights: [:], notes: notes)
        #expect(stop.isStarted == expected)
    }
}
