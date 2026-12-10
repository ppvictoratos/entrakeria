import Foundation

/// Which side of the body a set was done on.
enum Side: String, CaseIterable {
    case left = "L", right = "R"

    var name: String { self == .left ? "left" : "right" }
}

/// No UI or storage in here, so the watch app can share it.
struct Move: Identifiable {
    let name: String
    let detail: String
    let symbol: String
    var sets = 1
    /// True for moves where the load matters, so the card shows a weight field.
    var weighted = false
    /// Header the move sits under on a long stop; empty for short ones.
    var section = ""

    /// Done once on each side (left and right). `sets` then counts the sets for each side, so Pigeon with one
    /// set is two pills, and Clamshells with two sets is four.
    var sided = false

    /// The id of a figure animation for this move, if there is one (see `ExerciseAnimation`).
    var demo: String? = nil

    /// Where a side's checked sets are kept in a log: "Pigeon|L" and "Pigeon|R". A move with no sides keeps
    /// its count under its plain name.
    func key(_ side: Side? = nil) -> String { side.map { "\(name)|\($0.rawValue)" } ?? name }

    /// The sides to show, in order; a move with no sides has just the one count.
    var sides: [Side?] { sided ? [.left, .right] : [nil] }

    /// How many sets make the move finished, given the sets per side (or in all).
    func totalSets(_ sets: Int) -> Int { sided ? sets * 2 : sets }

    /// Sets checked so far across both sides, each side capped at its own sets.
    func doneCount(_ counts: [String: Int], sets: Int) -> Int {
        sides.reduce(0) { $0 + min(counts[key($1)] ?? 0, sets) }
    }

    func isFinished(_ counts: [String: Int], sets: Int) -> Bool {
        doneCount(counts, sets: sets) >= totalSets(sets)
    }

    /// A machine's field holds the heaviest stack you'll use; everything else is just the load.
    var weightLabel: String { section == "Machines" ? "MAX WEIGHT" : "WEIGHT" }

    var id: String { name }

    /// The same move under a different section header.
    func under(_ section: String) -> Move {
        var copy = self
        copy.section = section
        return copy
    }

    /// The five-minute pre-workout warm-up, shared by the lifting buckets.
    static let warmUp: [Move] = [
        .init(name: "Hip circles", detail: "10 each way · Standing, no bending", symbol: "figure.flexibility", section: "Warm-up"),
        .init(name: "Hip flexor stretch", detail: "30 sec per side", symbol: "figure.flexibility", section: "Warm-up", sided: true, demo: "hip-flexor-stretch"),
        .init(name: "Glute bridge", detail: "15 reps", symbol: "figure.core.training", section: "Warm-up", demo: "glute-bridge"),
        .init(name: "Bird-dog", detail: "5 per side", symbol: "figure.core.training", section: "Warm-up", sided: true, demo: "bird-dog"),
        .init(name: "Squat to depth", detail: "10 reps · Bodyweight", symbol: "figure.strengthtraining.functional", section: "Warm-up", demo: "squat")
    ]
}

struct WeekStop: Identifiable {
    let id: String
    let name: String
    let symbol: String
    let tagline: String
    var isBonus = false
    /// True when the same stop can be placed on a day more than once (two hikes, say).
    var allowsRepeats = false
    /// True for stops that take a place name, a rating and the dog.
    var isOutdoors = false
    /// True for a tile that opens its own screen (the tetrad) instead of placing a list of moves on the day.
    var isProgram = false
    let moves: [Move]

    /// Stop ids from earlier layouts, so old logs still land somewhere.
    static let legacyIDs: [String: String] = [
        "homelift": "machines", "hike": "nature", "kayak": "nature"
    ]

    /// The chips across the top of the home screen.
    static let all: [WeekStop] = [morningStretch, swim, machines, nature]

    /// The buckets under the Lift and Outside chips. Each is its own stop on a day, once.
    static let liftBuckets: [WeekStop] = [upper, lower, home, tetrad]
    static let outsideBuckets: [WeekStop] = [hike, dogWalk, golf, paddle]
    static let buckets: [WeekStop] = liftBuckets + outsideBuckets

    /// The stops a chip opens into; empty for a chip that is itself the stop.
    var children: [WeekStop] {
        switch id {
        case "machines": return WeekStop.liftBuckets
        case "nature": return WeekStop.outsideBuckets
        default: return []
        }
    }

    /// Every stop id that counts as lifting. "machines" is the old all-in-one Gym and "core" is a retired bucket;
    /// both are kept so earlier logs still show.
    static var liftIDs: [String] { ["machines"] + liftBuckets.map(\.id) + ["core"] }

    /// Every stop id that counts as outside. "nature" is the old all-in-one Outside, kept so earlier logs still show.
    static var outsideIDs: [String] { ["nature"] + outsideBuckets.map(\.id) }

    static let goal = all.filter { !$0.isBonus }.count

    static func named(_ id: String) -> WeekStop? {
        let canonical = legacyIDs[id] ?? id
        return (all + buckets + [core]).first { $0.id == canonical }
    }

    /// Stop ids whose logs count toward this chip. Lift and Outside also count their buckets.
    var placementIDs: [String] {
        children.isEmpty ? [id] : [id] + children.map(\.id) + (id == "machines" ? ["core"] : [])
    }

    /// Move names in this stop, grouped under section headers in order.
    var sections: [(title: String, moves: [Move])] {
        var out: [(String, [Move])] = []
        for move in moves {
            if let last = out.indices.last, out[last].0 == move.section {
                out[last].1.append(move)
            } else {
                out.append((move.section, [move]))
            }
        }
        return out.map { (title: $0.0, moves: $0.1) }
    }

    static let morningStretch = WeekStop(
        id: "morning", name: "Morning", symbol: "sunrise.fill", tagline: "Floor reset · Every day",
        moves: [
            .init(name: "Pelvic tilts",   detail: "29 slow reps · Flat back",         symbol: "figure.flexibility"),
            .init(name: "Glute bridges",  detail: "2 × 12 · 2 sec squeeze",           symbol: "figure.core.training", sets: 2, demo: "glute-bridge"),
            .init(name: "Ham bridges",    detail: "2 × 12 · 2 sec squeeze",           symbol: "figure.core.training", sets: 2),
            .init(name: "Clamshells",     detail: "2 × 20 each side",                 symbol: "figure.strengthtraining.functional", sets: 2, sided: true, demo: "clamshell"),
            .init(name: "Leg lifts",      detail: "2 × 10 each side · Lateral",       symbol: "figure.strengthtraining.functional", sets: 2, sided: true),
            .init(name: "Figure-4 stretch", detail: "60 sec each side · On your back",  symbol: "figure.flexibility", sided: true),
            .init(name: "Child's pose",   detail: "60 sec · Knees wide, breathe low", symbol: "figure.flexibility"),
            .init(name: "Pigeon",         detail: "60 sec each side",                 symbol: "figure.flexibility", sided: true),
        ])

    static let swim = WeekStop(
        id: "swim", name: "Swim", symbol: "figure.pool.swim", tagline: "50–60 min · Breaks are fine",
        moves: [
            .init(name: "Warm-up", detail: "10 min · Easy mix of strokes and drills", symbol: "figure.pool.swim"),
            .init(name: "Longer sets", detail: "3 × 10 min · Steady pace, rest 1–2 min between",
                  symbol: "figure.pool.swim", sets: 3),
            .init(name: "Sprints", detail: "6 × 25 yd · Fast, full rest between",
                  symbol: "bolt.fill", sets: 6),
            .init(name: "Water weights", detail: "3 × 12 · Chest deep, slow and controlled",
                  symbol: "dumbbell.fill", sets: 3, weighted: true),
            .init(name: "Water lunges", detail: "3 × 10 per leg · Tall posture",
                  symbol: "figure.water.fitness", sets: 3, sided: true),
            .init(name: "Cool-down", detail: "5 min · Easy laps", symbol: "figure.pool.swim")
        ])

    /// The Lift chip. Placing it opens the buckets; this full list only backs logs placed before they existed.
    static let machines = WeekStop(
        id: "machines", name: "Lift", symbol: "dumbbell.fill", tagline: "Upper · Lower · Core · Home",
        moves: Move.warmUp + upperMachines + homeUpper + lowerMachines + homeLower)

    static let upper = WeekStop(
        id: "upper", name: "Upper", symbol: "figure.strengthtraining.traditional",
        tagline: "Pull · Press · Arms",
        moves: Move.warmUp + upperMachines)

    static let lower = WeekStop(
        id: "lower", name: "Lower", symbol: "figure.strengthtraining.functional",
        tagline: "Glutes · Hinge · Legs",
        moves: Move.warmUp + lowerMachines + lowerFree)

    /// What you do at home with the pull-up bar, bands, blocks and dumbbells.
    static let home = WeekStop(
        id: "home", name: "Home", symbol: "house.fill",
        tagline: "Bar · Bands · Blocks · Bells",
        moves: Move.warmUp + homeUpper.map { $0.under("Upper") } + homeLower.map { $0.under("Lower") })

    /// The four-day tetrad, with its own diamond screen. It places nothing on the day, so it has no moves here.
    static let tetrad = WeekStop(
        id: "tetrad", name: "Tetrad", symbol: "diamond", tagline: "Four days · Kettlebell first",
        isProgram: true, moves: [])

    /// No longer offered in Lift; kept so logs placed before it was retired still show.
    /// Bands, the 12 and 25 lb kettlebells, two 15 lb dumbbells, two yoga blocks and the pull-up bar.
    static let core = WeekStop(
        id: "core", name: "Core", symbol: "figure.core.training",
        tagline: "Bands · Bar · Ends with the bag",
        moves: [
            .init(name: "Front plank",    detail: "3 × 30 sec · Long line, no sag",         symbol: "figure.core.training", sets: 3, section: "Core"),
            .init(name: "Side plank",     detail: "3 × 30 sec per side · McGill",           symbol: "figure.core.training", sets: 3, section: "Core", sided: true),
            .init(name: "Bird-dog holds", detail: "3 × 5 per side · McGill, slow",          symbol: "figure.core.training", sets: 3, section: "Core", sided: true, demo: "bird-dog"),
            .init(name: "Dead bug",       detail: "3 × 8 each side · Opposite arm and leg", symbol: "figure.core.training", sets: 3, section: "Core", sided: true, demo: "dead-bug"),
            .init(name: "Band Pallof press", detail: "3 × 10 per side · Band at chest, resist the pull",
                  symbol: "figure.core.training", sets: 3, section: "Core", sided: true),
            .init(name: "Suitcase carry", detail: "4 rounds · 12 or 25 lb kettlebell · Switch hands",
                  symbol: "figure.walk", sets: 4, weighted: true, section: "Core"),
            .init(name: "Dead hang",      detail: "30–60 sec · Pull-up bar, decompression", symbol: "figure.climbing", section: "Core"),
            .init(name: "Pigeon",         detail: "60 sec each side",                       symbol: "figure.flexibility", section: "Core", sided: true),
            .init(name: "90/90 hip",      detail: "60 sec each side",                       symbol: "figure.flexibility", section: "Core", sided: true),
            .init(name: "Speed bag",      detail: "30 sec · Boxing ritual, end of session", symbol: "figure.boxing", section: "Finisher")
        ])

    /// The Outside chip. Placing it opens the four below; this list only backs logs placed before they existed.
    static let nature = WeekStop(
        id: "nature", name: "Outside", symbol: "figure.hiking", tagline: "Hike · Dog walk · Golf · Paddle",
        allowsRepeats: true, isOutdoors: true,
        moves: hike.moves + dogWalk.moves + golf.moves + paddle.moves)

    static let hike = WeekStop(
        id: "hiking", name: "Hike", symbol: "figure.hiking", tagline: "Good for the mind", isOutdoors: true,
        moves: [
            .init(name: "Hike",
                  detail: "“Never grow old without seeing what your body can do.” — Socrates",
                  symbol: "figure.hiking")
        ])

    static let dogWalk = WeekStop(
        id: "dogwalk", name: "Dog walk", symbol: "dog.fill", tagline: "Around the block or a trail", isOutdoors: true,
        moves: [
            .init(name: "Dog walk",
                  detail: "“We love wisdom without growing soft.” — Pericles",
                  symbol: "dog.fill")
        ])

    static let golf = WeekStop(
        id: "golf", name: "Golf", symbol: "figure.golf", tagline: "Walk it if you can · Easy swings", isOutdoors: true,
        moves: [
            .init(name: "Golf",
                  detail: "“Life must be lived as play.” — Plato",
                  symbol: "figure.golf")
        ])

    static let paddle = WeekStop(
        id: "paddling", name: "Paddle", symbol: "entrakeria.kayak", tagline: "As long as your back says yes", isOutdoors: true,
        moves: [
            .init(name: "Paddle", detail: "Sit tall, take it easy", symbol: "entrakeria.kayak")
        ])

    // MARK: - Gym buckets

    private static let upperMachines: [Move] = [
        .init(name: "Lat pulldown", detail: "4 × 10", symbol: "figure.strengthtraining.traditional", sets: 4, weighted: true, section: "Machines"),
        .init(name: "Chest press", detail: "4 × 10", symbol: "figure.strengthtraining.traditional", sets: 4, weighted: true, section: "Machines"),
        .init(name: "Pec fly", detail: "3 × 12", symbol: "figure.strengthtraining.traditional", sets: 3, weighted: true, section: "Machines"),
        .init(name: "Rear delt fly", detail: "3 × 12 · Same machine as pec fly, facing in",
              symbol: "figure.strengthtraining.traditional", sets: 3, weighted: true, section: "Machines"),
        .init(name: "Incline overhead press", detail: "3 × 10 · Back on the pad, ribs down",
              symbol: "figure.strengthtraining.traditional", sets: 3, weighted: true, section: "Machines"),
        .init(name: "Barbell curl", detail: "3 × 10 · Slow on the way down",
              symbol: "figure.strengthtraining.traditional", sets: 3, weighted: true, section: "Free weights", demo: "barbell-curl")
    ]

    private static let homeUpper: [Move] = [
        .init(name: "Chin-ups", detail: "4 × AMRAP · Stop 1–2 short of failure",
              symbol: "figure.climbing", sets: 4, section: "Home lift", demo: "chin-up"),
        .init(name: "DB curl", detail: "3 × 10 · 15 lb DBs · Slow on the way down",
              symbol: "figure.strengthtraining.traditional", sets: 3, weighted: true, section: "Home lift", demo: "db-curl")
    ]

    private static let lowerMachines: [Move] = [
        .init(name: "Hip abduction", detail: "3 × 12 · Push out from the glutes",
              symbol: "figure.strengthtraining.functional", sets: 3, weighted: true, section: "Machines"),
        .init(name: "Leg squat machine", detail: "3 × 10 · Hips and back stay on the pad",
              symbol: "figure.strengthtraining.functional", sets: 3, weighted: true, section: "Machines"),
        .init(name: "Hip adduction", detail: "3 × 12 · Slow and controlled",
              symbol: "figure.strengthtraining.functional", sets: 3, weighted: true, section: "Machines"),
        .init(name: "Leg press", detail: "3 × 10 · Hips stay down on the pad",
              symbol: "figure.strengthtraining.functional", sets: 3, weighted: true, section: "Machines"),
        .init(name: "Leg extension", detail: "3 × 12 · Pause at the top",
              symbol: "figure.strengthtraining.functional", sets: 3, weighted: true, section: "Machines"),
        .init(name: "Leg curl", detail: "3 × 12 · Hips still, slow back",
              symbol: "figure.strengthtraining.functional", sets: 3, weighted: true, section: "Machines"),
        .init(name: "Smith machine squat", detail: "3 × 8 · Start light · Neutral spine",
              symbol: "figure.strengthtraining.functional", sets: 3, weighted: true, section: "Machines")
    ]

    /// No machine needed: the PT's single-leg RDL, then simple bodyweight work.
    private static let lowerFree: [Move] = [
        .init(name: "Single-leg RDL", detail: "3 × 8 per leg · One dumbbell · Hips back, flat back",
              symbol: "figure.strengthtraining.functional", sets: 3, weighted: true, section: "Free weights", sided: true,
              demo: "single-leg-rdl"),
        .init(name: "Box squat", detail: "3 × 10 · Sit back to a bench, tap, stand",
              symbol: "figure.strengthtraining.functional", sets: 3, section: "Bodyweight", demo: "box-squat"),
        .init(name: "Step-up", detail: "3 × 10 per leg · Low step, press through the heel",
              symbol: "figure.strengthtraining.functional", sets: 3, section: "Bodyweight", sided: true),
        .init(name: "Calf raise", detail: "3 × 15 · Pause at the top",
              symbol: "figure.strengthtraining.functional", sets: 3, section: "Bodyweight", demo: "calf-raise"),
        .init(name: "Wall sit", detail: "3 × 30 sec · Back flat on the wall",
              symbol: "figure.strengthtraining.functional", sets: 3, section: "Bodyweight", demo: "wall-sit")
    ]

    private static let homeLower: [Move] = [
        .init(name: "Banded side walk", detail: "3 × 10 per side · Band above the knees",
              symbol: "figure.walk", sets: 3, section: "Home lift", sided: true),
        .init(name: "Block squeeze bridge", detail: "3 × 12 · Yoga block between knees, 2 sec squeeze",
              symbol: "figure.core.training", sets: 3, section: "Home lift"),
        .init(name: "Single-leg glute bridge", detail: "3 × 10 each leg · 2 sec squeeze · No bending",
              symbol: "figure.core.training", sets: 3, section: "Home lift", sided: true),
        .init(name: "Goblet squat", detail: "4 × 8 · 12 lb · Slow tempo",
              symbol: "figure.strengthtraining.functional", sets: 4, weighted: true, section: "Home lift", demo: "goblet-squat"),
        .init(name: "Reverse lunges", detail: "3 × 10 per leg · 15 lb DBs",
              symbol: "figure.strengthtraining.functional", sets: 3, weighted: true, section: "Home lift", sided: true, demo: "reverse-lunge")
    ]
}

/// Weeks run Monday to Sunday and start out blank.
enum Week {
    static let calendar: Calendar = {
        var c = Calendar.current
        c.firstWeekday = 2
        return c
    }()

    static func days(containing date: Date) -> [Date] {
        guard let start = calendar.dateInterval(of: .weekOfYear, for: date)?.start else { return [] }
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }
}

// MARK: - Save My Back

struct BackItem: Identifiable {
    let id: String
    let name: String
    let detail: String
    let symbol: String
}

enum SaveMyBack {
    static let move: [BackItem] = [
        .init(id: "walk", name: "Get up and walk", detail: "5 min", symbol: "figure.walk"),
        .init(id: "big3", name: "Core reset", detail: "1 set each · Side plank, bird-dog, dead bug", symbol: "figure.core.training"),
        .init(id: "bridge", name: "Glute bridges", detail: "15 reps · 2 sec squeeze", symbol: "figure.cooldown")
    ]
    static let rest: [BackItem] = [
        .init(id: "legs", name: "Legs up", detail: "10 min", symbol: "bed.double.fill"),
        .init(id: "ice", name: "Ice", detail: "15 min · Towel between ice and skin", symbol: "snowflake"),
        .init(id: "heat", name: "Heat", detail: "15 min", symbol: "flame"),
        .init(id: "stand", name: "Standing desk", detail: "Next time you've been sitting a while", symbol: "figure.stand")
    ]
}
