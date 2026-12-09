import SwiftUI
import WatchKit

struct WatchHomeView: View {
    @Environment(WorkoutManager.self) private var workout
    @Environment(PhoneMirror.self) private var phone

    /// A chip with buckets counts as done when any of its buckets was started.
    private func isDoneToday(_ stop: WeekStop) -> Bool {
        stop.placementIDs.contains { phone.stop($0)?.isStarted ?? false }
    }

    var body: some View {
        List(WeekStop.all) { stop in
            NavigationLink(value: stop.id) {
                HStack(spacing: 10) {
                    StopIcon(symbol: isDoneToday(stop) ? "checkmark" : stop.symbol, size: 16, weight: .regular)
                        .foregroundStyle(isDoneToday(stop) ? EnkrateiaPalette.gold : EnkrateiaPalette.clay)
                        .frame(width: 26)
                    Text(stop.name)
                        .foregroundStyle(EnkrateiaPalette.parchment)
                    Spacer(minLength: 0)
                    if let active = workout.activeStopID, stop.placementIDs.contains(active) {
                        Image(systemName: "record.circle")
                            .foregroundStyle(EnkrateiaPalette.gold)
                            .accessibilityLabel("Workout running")
                    }
                }
            }
        }
        .navigationTitle("Today")
        .navigationDestination(for: String.self) { id in
            if let stop = WeekStop.named(id) {
                if stop.children.isEmpty { WatchStopView(stop: stop) } else { WatchBucketsView(chip: stop) }
            }
        }
        .navigationDestination(for: MoveRoute.self) { route in
            if let stop = WeekStop.named(route.stopID) { WatchMoveView(stop: stop, start: route.index) }
        }
    }
}

/// Where a tap on a move row goes: that stop's move screen, starting at that move.
struct MoveRoute: Hashable {
    let stopID: String
    let index: Int
}

/// Lift and Outside open into their buckets, all four always, so a tick places it on today.
struct WatchBucketsView: View {
    let chip: WeekStop

    @Environment(WorkoutManager.self) private var workout
    @Environment(PhoneMirror.self) private var phone

    var body: some View {
        List(chip.children.filter { !$0.isProgram }) { bucket in
            let started = phone.stop(bucket.id)?.isStarted ?? false
            NavigationLink(value: bucket.id) {
                HStack(spacing: 10) {
                    StopIcon(symbol: started ? "checkmark" : bucket.symbol, size: 16, weight: .regular)
                        .foregroundStyle(started ? EnkrateiaPalette.gold : EnkrateiaPalette.clay)
                        .frame(width: 26)
                    Text(bucket.name)
                        .foregroundStyle(EnkrateiaPalette.parchment)
                    Spacer(minLength: 0)
                    if workout.activeStopID == bucket.id {
                        Image(systemName: "record.circle")
                            .foregroundStyle(EnkrateiaPalette.gold)
                            .accessibilityLabel("Workout running")
                    }
                }
            }
        }
        .navigationTitle(chip.name)
    }
}

struct WatchStopView: View {
    let stop: WeekStop

    @Environment(WorkoutManager.self) private var workout
    @Environment(PhoneMirror.self) private var phone

    private var log: WatchSnapshot.Stop? { phone.stop(stop.id) }
    private func sets(for move: Move) -> Int { phone.today?.sets(for: move, in: stop.id) ?? move.sets }

    var body: some View {
        List {
            Section { workoutRow }
            ForEach(stop.sections, id: \.title) { section in
                Section {
                    ForEach(section.moves) { move in
                        NavigationLink(value: MoveRoute(stopID: stop.id,
                                                        index: stop.moves.firstIndex { $0.name == move.name } ?? 0)) {
                            WatchMoveRow(move: move,
                                         sets: move.totalSets(sets(for: move)),
                                         done: move.doneCount(log?.setCounts ?? [:], sets: sets(for: move)),
                                         weight: phone.today?.weight(for: move, in: stop.id))
                        }
                    }
                } header: {
                    if !section.title.isEmpty {
                        Text(section.title.uppercased()).foregroundStyle(EnkrateiaPalette.bronze)
                    }
                }
            }
        }
        .navigationTitle(stop.name)
    }

    @ViewBuilder private var workoutRow: some View {
        if workout.activeStopID == stop.id, let start = workout.startDate {
            Button {
                Task { await workout.end() }
            } label: {
                HStack {
                    Text(timerInterval: start...Date.distantFuture, countsDown: false)
                        .monospacedDigit()
                        .foregroundStyle(EnkrateiaPalette.gold)
                    Spacer()
                    Text("END").font(.footnote.bold()).foregroundStyle(EnkrateiaPalette.clay)
                }
            }
            .disabled(workout.isBusy)
        } else {
            Button {
                Task { await workout.start(stop) }
            } label: {
                Label(workout.activeStopID == nil ? "Start workout" : "Another stop is running",
                      systemImage: "play.fill")
                    .foregroundStyle(EnkrateiaPalette.gold)
            }
            .disabled(workout.activeStopID != nil || workout.isBusy)
        }
        if let error = workout.errorMessage {
            Text(error).font(.footnote).foregroundStyle(EnkrateiaPalette.clay)
        }
    }
}

/// One move at a time: tap the pills, turn the crown for the weight, tap NEXT.
struct WatchMoveView: View {
    let stop: WeekStop
    @State private var index: Int
    @State private var crown = 0.0

    @Environment(PhoneMirror.self) private var phone
    @Environment(\.dismiss) private var dismiss

    init(stop: WeekStop, start: Int) {
        self.stop = stop
        _index = State(initialValue: min(max(start, 0), max(stop.moves.count - 1, 0)))
    }

    private var move: Move { stop.moves[index] }
    private var sets: Int { phone.today?.sets(for: move, in: stop.id) ?? move.sets }
    private var counts: [String: Int] { phone.stop(stop.id)?.setCounts ?? [:] }
    private func done(_ side: Side?) -> Int { min(counts[move.key(side)] ?? 0, sets) }
    private var allDone: Bool { move.isFinished(counts, sets: sets) }
    private var weight: Double? { phone.today?.weight(for: move, in: stop.id) }
    private var isLast: Bool { index >= stop.moves.count - 1 }

    var body: some View {
        Group {
            if move.weighted {
                content
                    .focusable()
                    .digitalCrownRotation($crown, from: 0, through: 500, by: 5, sensitivity: .medium,
                                          isContinuous: false, isHapticFeedbackEnabled: true)
            } else {
                ScrollView { content }
            }
        }
        .onAppear { crown = weight ?? 0 }
        .onChange(of: index) { crown = weight ?? 0 }
        .onChange(of: crown) { _, new in commitWeight(new) }
        .navigationTitle(stop.name)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(move.name)
                .font(.headline)
                .foregroundStyle(EnkrateiaPalette.parchment)
            Text(move.detail)
                .font(.caption2)
                .foregroundStyle(EnkrateiaPalette.bronze)
                .lineLimit(4)

            // Left and right fill on their own for a move done on both sides, so either can go first.
            ForEach(move.sides, id: \.self) { side in
                HStack(spacing: 4) {
                    if let side {
                        Text(side.rawValue)
                            .font(.caption2.bold())
                            .foregroundStyle(EnkrateiaPalette.bronze)
                            .frame(width: 14)
                            .accessibilityHidden(true)
                    }
                    ForEach(0..<sets, id: \.self) { i in
                        Button { setDone(side, i) } label: {
                            Capsule()
                                .fill(i < done(side) ? EnkrateiaPalette.gold : .clear)
                                .overlay(Capsule().stroke(i < done(side) ? EnkrateiaPalette.gold : EnkrateiaPalette.bronze, lineWidth: 1))
                                .frame(maxWidth: .infinity)
                                .frame(height: move.sided ? 34 : 28)
                                // An empty pill is filled with clear, which takes no taps without a shape of its own.
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(side.map { "\(move.name), \($0.name) set \(i + 1) of \(sets)" }
                                            ?? "\(move.name), set \(i + 1) of \(sets)")
                        .accessibilityValue(i < done(side) ? "Done" : "Not done")
                    }
                }
            }

            // One big target for wet or sweaty fingers; the pills are for corrections. A two-sided move
            // already has big rows, one per side, so it skips this.
            if !move.sided {
                Button { setDone(nil, done(nil)) } label: {
                    Text(allDone ? "ALL \(sets) DONE" : "LOG SET \(done(nil) + 1) OF \(sets)")
                        .font(.headline)
                        .foregroundStyle(allDone ? EnkrateiaPalette.bronze : EnkrateiaPalette.gold)
                        .frame(maxWidth: .infinity)
                }
                .disabled(allDone)
            }

            if move.weighted { weightRow }

            Button(action: next) {
                Text(isLast ? "DONE" : "NEXT · \(stop.moves[index + 1].name)")
                    .font(.footnote.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(EnkrateiaPalette.gold)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var weightRow: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(move.weightLabel)
                .font(.system(size: 10, weight: .medium))
                .kerning(1.5)
                .foregroundStyle(EnkrateiaPalette.bronze)
            Spacer(minLength: 4)
            Text(weight.map { $0 == $0.rounded() ? "\(Int($0)) lb" : "\($0) lb" } ?? "— lb")
                .font(.title3.monospacedDigit())
                .foregroundStyle(weight == nil ? EnkrateiaPalette.bronze : EnkrateiaPalette.gold)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(EnkrateiaPalette.line, lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityHint("Turn the Digital Crown to change it")
    }

    /// Tapping the last filled pill steps back, so a mistap is one tap to undo.
    private func setDone(_ side: Side?, _ i: Int) {
        phone.tick(stopID: stop.id, move: move.key(side), count: done(side) == i + 1 ? i : i + 1)
        WKInterfaceDevice.current().play(.click)
    }

    private func commitWeight(_ value: Double) {
        guard move.weighted, abs(value - (weight ?? 0)) >= 0.5 else { return }
        phone.setWeight(stopID: stop.id, move: move.name, weight: value)
    }

    private func next() {
        if isLast { dismiss() } else { index += 1 }
        WKInterfaceDevice.current().play(.click)
    }
}

private struct WatchMoveRow: View {
    let move: Move
    let sets: Int
    let done: Int
    let weight: Double?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(move.name)
                    .font(.headline)
                    .foregroundStyle(EnkrateiaPalette.parchment)
                Spacer(minLength: 4)
                if let weight {
                    Text(weight == weight.rounded() ? "\(Int(weight)) lb" : "\(weight) lb")
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(EnkrateiaPalette.gold)
                }
            }
            Text(move.detail)
                .font(.footnote)
                .foregroundStyle(EnkrateiaPalette.bronze)
            HStack(spacing: 4) {
                ForEach(0..<sets, id: \.self) { i in
                    Capsule()
                        .fill(i < done ? EnkrateiaPalette.gold : .clear)
                        .overlay(Capsule().stroke(i < done ? EnkrateiaPalette.gold : EnkrateiaPalette.bronze, lineWidth: 1))
                        .frame(maxWidth: .infinity)
                        .frame(height: 10)
                }
            }
            .padding(.top, 2)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
        .accessibilityValue("\(done) of \(sets) sets done")
    }
}
