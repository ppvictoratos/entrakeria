import Foundation
import simd
import Testing
@testable import Entrakeria

/// The figure is data, so its tests are about the data being a believable body and the playback being exact.
@Suite("Exercise animation")
struct ExerciseAnimationTests {
    private func rdl() throws -> ExerciseAnimation {
        try #require(ExerciseAnimation.load("single-leg-rdl"))
    }

    private func joint(_ name: String, in sample: [Int], of animation: ExerciseAnimation) throws -> SIMD3<Double> {
        let i = try #require(animation.jointIndex[name])
        return SIMD3(Double(sample[i * 3]), Double(sample[i * 3 + 1]), Double(sample[i * 3 + 2])) / 1000
    }

    // MARK: The data

    @Test("The animation loads from the app's resources")
    func loads() throws {
        let animation = try rdl()
        #expect(animation.id == "single-leg-rdl")
        #expect(animation.samples.count > 10)
        #expect(!animation.cues.isEmpty)
    }

    @Test("Every pose has an x, y and z for every joint", .tags(.dataIntegrity))
    func shape() throws {
        let animation = try rdl()
        for sample in animation.samples {
            #expect(sample.count == animation.joints.count * 3)
        }
    }

    @Test("Bones, the head and held props only name joints that exist", .tags(.dataIntegrity))
    func namesResolve() throws {
        let animation = try rdl()
        let known = Set(animation.joints)
        #expect(animation.bones.allSatisfy { $0.count == 2 && known.contains($0[0]) && known.contains($0[1]) })
        #expect(known.contains(animation.head))
        #expect(animation.props.allSatisfy { known.contains($0.joint) })
    }

    @Test("Bones keep their length through the whole movement, so the body never stretches")
    func rigidBones() throws {
        let animation = try rdl()
        for bone in animation.bones {
            let lengths = try animation.samples.map { simd_length(try joint(bone[0], in: $0, of: animation)
                                                                 - (try joint(bone[1], in: $0, of: animation))) }
            let shortest = try #require(lengths.min()), longest = try #require(lengths.max())
            #expect((longest - shortest) / longest < 0.015, "\(bone[0])-\(bone[1]) changes length")
        }
    }

    @Test("The standing foot stays planted")
    func plantedFoot() throws {
        let animation = try rdl()
        let first = try joint("ankleR", in: animation.samples[0], of: animation)
        for sample in animation.samples {
            #expect(simd_length(try joint("ankleR", in: sample, of: animation) - first) < 0.005)
        }
    }

    @Test("Nothing goes through the floor")
    func aboveTheFloor() throws {
        let animation = try rdl()
        for sample in animation.samples {
            #expect(stride(from: 1, to: sample.count, by: 3).allSatisfy { sample[$0] >= 0 })
        }
    }

    @Test("At the bottom the torso and the lifted leg are nearly level and in line")
    func theBottomOfTheHinge() throws {
        let animation = try rdl()
        let bottom = try #require(animation.samples.last)
        let pelvis = try joint("pelvis", in: bottom, of: animation)
        let neck = try joint("neck", in: bottom, of: animation)
        let hip = try joint("hipL", in: bottom, of: animation)
        let ankle = try joint("ankleL", in: bottom, of: animation)

        #expect(abs(neck.y - pelvis.y) < 0.12, "Torso is close to level")
        #expect(abs(ankle.y - hip.y) < 0.12, "Lifted leg is close to level")
        #expect(ankle.z < -0.8, "The leg reaches well behind")
        #expect(neck.z > 0.3, "The torso reaches forward")
    }

    @Test("Standing, the figure is upright and the lifted foot is on the floor")
    func standing() throws {
        let animation = try rdl()
        let top = animation.samples[0]
        let pelvis = try joint("pelvis", in: top, of: animation)
        let neck = try joint("neck", in: top, of: animation)
        #expect(abs(neck.z - pelvis.z) < 0.05)
        #expect(try joint("ankleL", in: top, of: animation).y < 0.1)
    }

    @Test("The whole motion fits in a few kilobytes, with no video or model files")
    func isTiny() throws {
        let url = try #require(Bundle.main.url(forResource: "single-leg-rdl", withExtension: "json"))
        let size = try #require(try FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int)
        #expect(size < 16_000, "\(size) bytes")
    }

    // MARK: Playback

    @Test("A loop goes down, holds, comes up, holds, and starts again")
    func loopShape() throws {
        let animation = try rdl()
        let t = animation.timing
        #expect(animation.progress(at: 0) == 0)
        #expect(abs(animation.progress(at: t.down) - 1) < 1e-9)
        #expect(animation.progress(at: t.down + t.holdBottom / 2) == 1)
        #expect(abs(animation.progress(at: t.down + t.holdBottom + t.up)) < 1e-9)
        #expect(animation.progress(at: t.total - t.holdTop / 2) == 0)
    }

    @Test("Going down only increases and coming up only decreases")
    func monotonic() throws {
        let animation = try rdl()
        let t = animation.timing
        let down = stride(from: 0.0, through: t.down, by: t.down / 20).map(animation.progress)
        let up = stride(from: 0.0, through: t.up, by: t.up / 20).map { animation.progress(at: t.down + t.holdBottom + $0) }
        #expect(zip(down, down.dropFirst()).allSatisfy { $0 <= $1 })
        #expect(zip(up, up.dropFirst()).allSatisfy { $0 >= $1 })
    }

    @Test("The loop repeats exactly, and time before zero wraps around")
    func periodic() throws {
        let animation = try rdl()
        let total = animation.timing.total
        for time in [0.3, 1.1, 2.6, 3.9] {
            #expect(abs(animation.progress(at: time) - animation.progress(at: time + total)) < 1e-9)
            #expect(abs(animation.progress(at: time) - animation.progress(at: time - total)) < 1e-9)
        }
    }

    @Test("Progress 0 and 1 are the first and last poses, and outside that is clamped")
    func poseEnds() throws {
        let animation = try rdl()
        let first = animation.pose(progress: 0), last = animation.pose(progress: 1)
        #expect(first == animation.pose(progress: -3))
        #expect(last == animation.pose(progress: 7))
        #expect(first.count == animation.joints.count)
        let head = try #require(animation.jointIndex["head"])
        #expect(abs(first[head].y - Double(animation.samples[0][head * 3 + 1]) / 1000) < 1e-9)
    }

    @Test("Halfway between two poses is their average")
    func blendsLinearly() throws {
        let animation = try rdl()
        let n = Double(animation.samples.count - 1)
        let mid = animation.pose(progress: 0.5 / n)
        let a = animation.pose(progress: 0), b = animation.pose(progress: 1 / n)
        for i in mid.indices {
            #expect(simd_length(mid[i] - (a[i] + b[i]) / 2) < 1e-9)
        }
    }

    // MARK: Camera

    @Test("Facing the front, screen x is the body's x; from the side, it is the forward direction")
    func cameraAngles() {
        let p = SIMD3(0.2, 1.0, 0.5)
        let front = FigureCamera.project(p, yaw: 0, pitch: 0)
        #expect(abs(front.x - 0.2) < 1e-9 && abs(front.y - 1.0) < 1e-9)
        let side = FigureCamera.project(p, yaw: .pi / 2, pitch: 0)
        #expect(abs(side.x - 0.5) < 1e-9, "Forward points to the right from the side")
    }

    @Test("A point nearer the viewer has more depth")
    func cameraDepth() {
        let near = FigureCamera.project(SIMD3(0, 1, 0.5), yaw: 0)
        let far = FigureCamera.project(SIMD3(0, 1, -0.5), yaw: 0)
        #expect(near.depth > far.depth)
    }

    // MARK: Wiring

    @Test("Every demonstration the plan names has an animation to play", arguments: WeekStop.all + WeekStop.buckets + [WeekStop.core])
    func demosResolve(stop: WeekStop) {
        for move in stop.moves {
            guard let id = move.demo else { continue }
            #expect(ExerciseAnimation.load(id) != nil, "\(stop.name) · \(move.name) names \(id)")
        }
    }

    @Test("Lower's single-leg RDL is wired to its animation")
    func rdlIsWired() throws {
        let move = try #require(WeekStop.lower.moves.first { $0.name == "Single-leg RDL" })
        #expect(move.demo == "single-leg-rdl")
    }
}
