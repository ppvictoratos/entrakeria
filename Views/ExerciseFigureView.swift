import SwiftUI

/// The figure for an exercise, drawn live and looping. Drag to turn it.
struct ExerciseFigureView: View {
    let animation: ExerciseAnimation
    @Binding var yaw: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragStart: Double?

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            // With Reduce Motion on, hold the bottom of the movement still instead of looping.
            let progress = reduceMotion ? 1 : animation.progress(at: timeline.date.timeIntervalSinceReferenceDate)
            Canvas { context, size in
                draw(in: &context, size: size, progress: progress)
            }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 2)
                .onChanged { drag in
                    let start = dragStart ?? yaw
                    dragStart = start
                    yaw = start + drag.translation.width * 0.012
                }
                .onEnded { _ in dragStart = nil }
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(animation.name) demonstration")
        .accessibilityHint("Drag sideways to turn the figure")
        .accessibilityIdentifier("figure")
    }

    // MARK: Drawing

    private func draw(in context: inout GraphicsContext, size: CGSize, progress: Double) {
        let joints = animation.pose(progress: progress)
        let index = animation.jointIndex
        guard joints.count == animation.joints.count else { return }

        // World center of the picture and meters-to-points scale, so the whole movement stays in frame.
        // Framed for the full standing height, so the head is never cut off at the top of the movement.
        let center = FigureCamera.project(SIMD3(0, 0.86, -0.15), yaw: yaw)
        let scale = min(size.width / 2.0, size.height / 2.0)
        func screen(_ p: SIMD3<Double>) -> (point: CGPoint, depth: Double) {
            let v = FigureCamera.project(p, yaw: yaw)
            return (CGPoint(x: size.width / 2 + (v.x - center.x) * scale,
                            y: size.height / 2 - (v.y - center.y) * scale), v.depth)
        }

        // Floor ring and a forward arrow, so you can always tell which way the figure faces.
        var ring = Path()
        for step in 0...48 {
            let angle = Double(step) / 48 * 2 * .pi
            let p = screen(SIMD3(0.6 * cos(angle), 0, -0.15 + 0.6 * sin(angle))).point
            step == 0 ? ring.move(to: p) : ring.addLine(to: p)
        }
        context.stroke(ring, with: .color(EnkrateiaPalette.line), lineWidth: 1)
        var arrow = Path()
        let tail = screen(SIMD3(0, 0, 0.45)).point, tip = screen(SIMD3(0, 0, 0.7)).point
        arrow.move(to: tail); arrow.addLine(to: tip)
        for side in [-0.06, 0.06] {
            arrow.move(to: tip); arrow.addLine(to: screen(SIMD3(side, 0, 0.62)).point)
        }
        context.stroke(arrow, with: .color(EnkrateiaPalette.bronze), lineWidth: 1.5)

        // Everything with depth, drawn far to near, with the near parts brighter.
        var items: [(depth: Double, draw: (inout GraphicsContext) -> Void)] = []

        for bone in animation.bones where bone.count == 2 {
            guard let a = index[bone[0]], let b = index[bone[1]] else { continue }
            let from = screen(joints[a]), to = screen(joints[b])
            let color = Self.color(for: bone)
            let near = nearness(from.depth + to.depth)
            items.append(((from.depth + to.depth) / 2, { ctx in
                var line = Path()
                line.move(to: from.point); line.addLine(to: to.point)
                ctx.stroke(line, with: .color(color.opacity(0.45 + 0.55 * near)),
                           style: StrokeStyle(lineWidth: 5 + 2 * near, lineCap: .round))
            }))
        }

        if let h = index[animation.head] {
            let head = screen(joints[h])
            let radius = Double(animation.headRadius) / 1000 * scale
            items.append((head.depth, { ctx in
                let circle = Path(ellipseIn: CGRect(x: head.point.x - radius, y: head.point.y - radius,
                                                    width: radius * 2, height: radius * 2))
                ctx.fill(circle, with: .color(EnkrateiaPalette.bg))
                ctx.stroke(circle, with: .color(EnkrateiaPalette.parchment), lineWidth: 3)
            }))
        }

        for prop in animation.props where prop.kind == "dumbbell" {
            guard let j = index[prop.joint] else { continue }
            let half = Double(prop.length) / 2000
            let a = screen(joints[j] + SIMD3(0, 0, -half)), b = screen(joints[j] + SIMD3(0, 0, half))
            let plate = Double(prop.plate) / 1000 * scale
            items.append(((a.depth + b.depth) / 2, { ctx in
                var bar = Path()
                bar.move(to: a.point); bar.addLine(to: b.point)
                ctx.stroke(bar, with: .color(EnkrateiaPalette.parchment), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                for end in [a.point, b.point] {
                    ctx.fill(Path(ellipseIn: CGRect(x: end.x - plate / 2, y: end.y - plate / 2, width: plate, height: plate)),
                             with: .color(EnkrateiaPalette.parchment))
                }
            }))
        }

        for item in items.sorted(by: { $0.depth < $1.depth }) { item.draw(&context) }
    }

    /// 0 for the far side of the figure up to 1 for the near side.
    private func nearness(_ summedDepth: Double) -> Double {
        min(max((summedDepth / 2 + 0.6) / 1.2, 0), 1)
    }

    /// Left side gold, right side clay, the middle parchment.
    private static func color(for bone: [String]) -> Color {
        let sides = Set(bone.compactMap { $0.last }.filter { $0 == "L" || $0 == "R" })
        if sides == ["L"] { return EnkrateiaPalette.gold }
        if sides == ["R"] { return EnkrateiaPalette.clay }
        return EnkrateiaPalette.parchment
    }
}

/// The "see the form" screen for a move: the figure, ways to look at it, and what to keep in mind.
struct ExerciseDemoView: View {
    let name: String
    let animationID: String

    @State private var yaw = 0.6
    private let animation: ExerciseAnimation?

    init(name: String, animationID: String) {
        self.name = name
        self.animationID = animationID
        animation = ExerciseAnimation.load(animationID)
    }

    private static let views: [(label: String, yaw: Double)] = [
        ("SIDE", .pi / 2), ("¾", 0.6), ("FRONT", 0), ("BACK", .pi)
    ]

    var body: some View {
        ZStack {
            EnkrateiaPalette.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text(name.uppercased())
                        .font(.system(size: 15, weight: .semibold, design: .serif))
                        .kerning(4)
                        .foregroundStyle(EnkrateiaPalette.gold)

                    if let animation {
                        ExerciseFigureView(animation: animation, yaw: $yaw)
                            .frame(height: 320)
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(EnkrateiaPalette.line, lineWidth: 1))

                        HStack(spacing: 8) {
                            ForEach(Self.views, id: \.label) { option in
                                Button { withAnimation(.easeInOut(duration: 0.35)) { yaw = option.yaw } } label: {
                                    Text(option.label)
                                        .font(.system(size: 10, weight: .semibold))
                                        .kerning(1.5)
                                        .foregroundStyle(EnkrateiaPalette.bronze)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(EnkrateiaPalette.line, lineWidth: 1))
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("view-\(option.label)")
                            }
                        }
                        Text("Drag the figure to turn it. Gold is the left side, clay the right.")
                            .font(.system(size: 11).italic())
                            .foregroundStyle(EnkrateiaPalette.bronze)

                        VStack(alignment: .leading, spacing: 8) {
                            Text("KEEP IN MIND")
                                .font(.system(size: 11, weight: .semibold))
                                .kerning(2)
                                .foregroundStyle(EnkrateiaPalette.gold)
                            ForEach(animation.cues, id: \.self) { cue in
                                HStack(alignment: .firstTextBaseline, spacing: 10) {
                                    Rectangle()
                                        .fill(EnkrateiaPalette.line)
                                        .frame(width: 5, height: 5)
                                        .rotationEffect(.degrees(45))
                                    Text(cue)
                                        .font(.system(size: 14))
                                        .foregroundStyle(EnkrateiaPalette.parchment)
                                }
                            }
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(EnkrateiaPalette.line, lineWidth: 1))

                        Text("An illustration to help you picture the move. Follow your PT's cues.")
                            .font(.system(size: 11).italic())
                            .foregroundStyle(EnkrateiaPalette.bronze)
                    } else {
                        Text("No demonstration for this move yet.")
                            .font(.system(size: 13).italic())
                            .foregroundStyle(EnkrateiaPalette.bronze)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 32)
            }
        }
    }
}
