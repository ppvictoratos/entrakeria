import HealthKit
import Testing
@testable import Entrakeria

/// How each stop is recorded in Apple Health, and found again.
@Suite("Health mapping")
struct StopHealthTests {
    @Test("Each stop is recorded as the activity it is",
          arguments: [
            ("swim", HKWorkoutActivityType.swimming),
            ("nature", .hiking),
            ("hiking", .hiking),
            ("dogwalk", .walking),
            ("golf", .golf),
            ("paddling", .paddleSports),
            ("morning", .coreTraining),
            ("core", .coreTraining),
            ("upper", .traditionalStrengthTraining),
            ("lower", .traditionalStrengthTraining),
            ("home", .traditionalStrengthTraining),
            ("machines", .traditionalStrengthTraining)
          ])
    func activity(id: String, expected: HKWorkoutActivityType) throws {
        let stop = try #require(WeekStop.named(id))
        #expect(stop.healthActivity == expected)
    }

    @Test("Importing for Outside also looks for paddling and walking")
    func outsideImportsWidely() {
        let found = WeekStop.nature.healthActivities
        #expect(found.contains(.hiking) && found.contains(.paddleSports) && found.contains(.walking))
    }

    @Test("Lifting stops import both strength types", arguments: ["machines", "upper", "lower", "home"])
    func liftImports(id: String) throws {
        let stop = try #require(WeekStop.named(id))
        #expect(stop.healthActivities.contains(.traditionalStrengthTraining))
        #expect(stop.healthActivities.contains(.functionalStrengthTraining))
    }

    @Test("Swim starts as a 25-yard pool workout")
    func swimConfiguration() {
        let config = WeekStop.swim.workoutConfiguration
        #expect(config.activityType == .swimming)
        #expect(config.swimmingLocationType == .pool)
        #expect(config.lapLength?.doubleValue(for: .yard()) == 25)
    }

    @Test("Outdoor stops record outdoors; the rest record indoors",
          arguments: [("hiking", HKWorkoutSessionLocationType.outdoor), ("golf", .outdoor),
                      ("paddling", .outdoor), ("morning", .indoor), ("upper", .indoor)])
    func location(id: String, expected: HKWorkoutSessionLocationType) throws {
        let stop = try #require(WeekStop.named(id))
        #expect(stop.workoutConfiguration.locationType == expected)
    }
}
