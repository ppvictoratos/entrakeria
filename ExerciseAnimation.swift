import Foundation
import simd

/// An exercise stored as a tiny description of the motion: a short list of poses, each the position of every
/// joint in millimeters. No video and no 3D model; the app draws the figure itself, so it stays sharp at any
/// size and can be turned to any side. Made by the scripts in `tools/animations`.
struct ExerciseAnimation: Decodable, Equatable {
    /// Seconds for each part of one repetition.
    struct Timing: Decodable, Equatable {
        let down: Double
        let holdBottom: Double
        let up: Double
        let holdTop: Double

        var total: Double { down + holdBottom + up + holdTop }
    }

    /// Something the figure holds or stands near. Sizes are millimeters.
    /// - dumbbell: at a joint (or halfway between two), along an axis of x, y or z.
    /// - bar: between two joints, reaching `length` past each end; or fixed at `at`, `length` long, along x.
    /// - box: scenery, a wireframe block centered at `at`: a bench, a step, a wall.
    struct Prop: Decodable, Equatable {
        let kind: String
        var joint: String? = nil
        var joint2: String? = nil
        var axis: String? = nil
        var length: Int? = nil
        var plate: Int? = nil
        var at: [Int]? = nil
        var size: [Int]? = nil
    }

    let id: String
    let name: String
    let joints: [String]
    let bones: [[String]]
    let head: String
    let headRadius: Int
    /// One flat list of x, y, z millimeters per joint, in `joints` order.
    let samples: [[Int]]
    let timing: Timing
    let props: [Prop]
    let cues: [String]
    /// Degrees to first show the figure from: 0 is the front, 90 the side.
    var view: Double? = nil
    /// The height in meters the picture centers on, and how many meters tall it shows. The default frames
    /// a standing figure; a move on the floor zooms in.
    var focusY: Double? = nil
    var extent: Double? = nil

    var jointIndex: [String: Int] {
        Dictionary(uniqueKeysWithValues: joints.enumerated().map { ($1, $0) })
    }

    /// Loads an animation by id from the app's resources, or nil if there isn't one.
    static func load(_ id: String, bundle: Bundle = .main) -> ExerciseAnimation? {
        guard let url = bundle.url(forResource: id, withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(ExerciseAnimation.self, from: data)
    }

    // MARK: Playback

    private static func ease(_ t: Double) -> Double { t * t * (3 - 2 * t) }

    /// How far through the movement it is, 0 at the top and 1 at the bottom, `time` seconds into the loop.
    /// Down, a pause at the bottom, up, a pause at the top, then around again.
    func progress(at time: TimeInterval) -> Double {
        let total = timing.total
        guard total > 0 else { return 0 }
        var t = time.truncatingRemainder(dividingBy: total)
        if t < 0 { t += total }

        if t < timing.down { return Self.ease(t / timing.down) }
        t -= timing.down
        if t < timing.holdBottom { return 1 }
        t -= timing.holdBottom
        if t < timing.up { return 1 - Self.ease(t / timing.up) }
        return 0
    }

    /// Every joint's position in meters at this point through the movement, between the two nearest poses.
    func pose(progress: Double) -> [SIMD3<Double>] {
        guard samples.count > 1 else { return samples.first.map(Self.points) ?? [] }
        let position = min(max(progress, 0), 1) * Double(samples.count - 1)
        let lower = min(Int(position), samples.count - 2)
        let blend = position - Double(lower)
        let a = Self.points(samples[lower]), b = Self.points(samples[lower + 1])
        return zip(a, b).map { $0 + ($1 - $0) * blend }
    }

    private static func points(_ flat: [Int]) -> [SIMD3<Double>] {
        stride(from: 0, to: flat.count - 2, by: 3).map {
            SIMD3(Double(flat[$0]), Double(flat[$0 + 1]), Double(flat[$0 + 2])) / 1000
        }
    }
}

/// A plain camera: turn the figure about its vertical axis, tip it forward a little, and look straight at it.
enum FigureCamera {
    /// Screen position (x right, y up) and depth (bigger is nearer the viewer) for a point in meters.
    /// At yaw 0 you see the figure from the front; at a quarter turn, from its right side.
    static func project(_ p: SIMD3<Double>, yaw: Double, pitch: Double = 0.17) -> (x: Double, y: Double, depth: Double) {
        let x = p.x * cos(yaw) + p.z * sin(yaw)
        let z = -p.x * sin(yaw) + p.z * cos(yaw)
        return (x, p.y * cos(pitch) - z * sin(pitch), p.y * sin(pitch) + z * cos(pitch))
    }
}
