import SwiftData
import SwiftUI
import UIKit
import WidgetKit

/// Home: a blank week. Place stops on whatever day life allows, then check off sets.
struct ContentView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \StopLog.day) private var logs: [StopLog]
    @Query private var tetradSessions: [WorkoutSession]
    @State private var selectedDay = Week.calendar.startOfDay(for: .now)
    @State private var removing: StopLog?
    @State private var pickerChip: WeekStop?
    @State private var showingExtras = false
    @State private var showingTetrad = false

    private var week: [Date] { Week.days(containing: .now) }
    private var isToday: Bool { Week.calendar.isDateInToday(selectedDay) }

    private func logs(on day: Date) -> [StopLog] {
        logs.filter { Week.calendar.isDate($0.day, inSameDayAs: day) }
    }

    private var weekLogs: [StopLog] { logs.filter { log in week.contains { Week.calendar.isDate($0, inSameDayAs: log.day) } } }

    private func isDoneThisWeek(_ stop: WeekStop) -> Bool {
        weekLogs.contains { stop.placementIDs.contains($0.stopID) && $0.isStarted }
            || (stop.id == "machines" && week.contains { tetradStarted(on: $0) })
    }

    /// A tetrad workout that logged all four of its exercises lights its day in gold.
    private func tetradDone(on day: Date) -> Bool {
        tetradSessions.contains { session in
            guard Week.calendar.isDate(session.date, inSameDayAs: day),
                  defaultTetrad.indices.contains(session.dayIndex) else { return false }
            let needed = Set(defaultTetrad[session.dayIndex].map(\.name))
            return needed.isSubset(of: Set(session.logs.map(\.exerciseName)))
        }
    }

    /// At least one tetrad exercise was logged that day. Empty sessions don't count: the app opens one on launch.
    private func tetradStarted(on day: Date) -> Bool {
        tetradSessions.contains { Week.calendar.isDate($0.date, inSameDayAs: day) && !$0.logs.isEmpty }
    }

    /// The week is four stops, one of each: Morning, Swim, Lift and Outside. A tetrad day counts as Lift.
    private var weekProgress: (done: Int, goal: Int) {
        (WeekStop.all.filter(isDoneThisWeek).count, WeekStop.goal)
    }

    var body: some View {
        ZStack {
            EnkrateiaPalette.bg.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 18) {
                    MeanderBand().frame(height: 18).padding(.top, 8)

                    Text("ΕΝΤΡΑΚΕΡΙΑ")
                        .font(.system(size: 15, weight: .semibold, design: .serif))
                        .kerning(6)
                        .foregroundStyle(EnkrateiaPalette.bronze)

                    WeekStrip(days: week, selectedDay: $selectedDay, logs: logs(on:), tetradDone: tetradDone(on:))

                    tally

                    HStack(spacing: 6) {
                        ForEach(WeekStop.all) { stop in
                            StopChip(stop: stop,
                                     isPlaced: logs(on: selectedDay).contains { stop.placementIDs.contains($0.stopID) }
                                         || (stop.id == "machines" && tetradStarted(on: selectedDay)),
                                     isDone: isDoneThisWeek(stop),
                                     action: { toggle(stop) })
                        }
                    }

                    dayContent

                    smallLink("ADDITIONAL WORKOUTS") { showingExtras = true }

                    MeanderBand().frame(height: 18).padding(.bottom, 8)
                }
                .padding(.horizontal, 16)
            }
            .scrollDismissesKeyboard(.interactively)
            // Solid strip so cards don't scroll under the clock.
            .safeAreaInset(edge: .top, spacing: 0) {
                Color.clear.frame(height: 0).background(EnkrateiaPalette.bg)
            }
        }
        .overlay {
            if let chip = pickerChip {
                StopPicker(chip: chip, day: selectedDay,
                           isPlaced: { bucket in
                               bucket.isProgram ? tetradStarted(on: selectedDay)
                                                : logs(on: selectedDay).contains { $0.stopID == bucket.id }
                           },
                           tap: toggleBucket,
                           close: { withAnimation(.easeOut(duration: 0.15)) { pickerChip = nil } })
                    .transition(.opacity)
            }
        }
        .onAppear {
            migrateLegacyStops()
            updateScreenAwake()
        }
        .onChange(of: selectedDay) { updateScreenAwake() }
        .onChange(of: logs.count) { updateScreenAwake() }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            if !week.contains(where: { Week.calendar.isDate($0, inSameDayAs: selectedDay) }) {
                selectedDay = Week.calendar.startOfDay(for: .now)
            }
            updateScreenAwake()
        }
        .confirmationDialog("Clear this stop and its checked sets?",
                            isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
                            titleVisibility: .visible) {
            Button("Clear", role: .destructive) {
                if let removing { remove(removing) }
            }
        }
        .sheet(isPresented: $showingExtras) {
            AdditionalWorkoutsView().presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showingTetrad) {
            TetradView().presentationDragIndicator(.visible)
        }
    }

    /// One entry per stop per day, unless the stop allows repeats (two hikes, say).
    private func add(_ stop: WeekStop) {
        guard stop.allowsRepeats || !logs(on: selectedDay).contains(where: { $0.stopID == stop.id }) else { return }
        context.insert(StopLog(day: selectedDay, stopID: stop.id))
        save()
    }

    /// Tapping a bucket places it; tapping a placed one takes it off, asking first if sets are checked.
    private func toggleBucket(_ bucket: WeekStop) {
        if bucket.isProgram {
            withAnimation(.easeOut(duration: 0.15)) { pickerChip = nil }
            showingTetrad = true
        } else if let placed = logs(on: selectedDay).first(where: { $0.stopID == bucket.id }) {
            delete(placed)
        } else {
            add(bucket)
        }
    }

    /// Takes an entry off the day. Anything with checked sets asks first.
    private func delete(_ log: StopLog) {
        if log.isStarted { removing = log } else { remove(log) }
    }

    private var tally: some View {
        Text("\(weekProgress.done) / \(weekProgress.goal) THIS WEEK")
            .foregroundStyle(weekProgress.done >= weekProgress.goal ? EnkrateiaPalette.gold : EnkrateiaPalette.bronze)
            .font(.system(size: 11, weight: .medium))
            .kerning(2)
            .accessibilityIdentifier("week-tally")
    }

    @ViewBuilder private var dayContent: some View {
        let today = logs(on: selectedDay)
        if today.isEmpty {
            Text(isToday ? "Blank day. Pick a stop, or don't." : "Blank day.")
                .font(.system(size: 14).italic())
                .foregroundStyle(EnkrateiaPalette.bronze)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
        } else {
            ForEach(today) { log in
                if let stop = WeekStop.named(log.stopID) {
                    StopSection(
                        stop: stop,
                        log: log,
                        onDelete: { delete(log) }
                    ) { save() }
                }
            }
        }
    }

    private func smallLink(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .kerning(2)
                .foregroundStyle(EnkrateiaPalette.bronze)
                .padding(.vertical, 10)
        }
        .buttonStyle(.plain)
    }

    private func toggle(_ stop: WeekStop) {
        if !stop.children.isEmpty {
            withAnimation(.easeOut(duration: 0.15)) { pickerChip = stop }
        } else if let placed = logs(on: selectedDay).first(where: { $0.stopID == stop.id }) {
            delete(placed)
        } else {
            add(stop)
        }
    }

    private func remove(_ log: StopLog) {
        context.delete(log)
        save()
    }

    /// Every change flushes to disk and tells the widget, which reads the same store.
    private func save() {
        try? context.save()
        WidgetCenter.shared.reloadTimelines(ofKind: SharedStore.widgetKind)
        WatchSync.shared.push()
    }

    /// Logs placed under a stop that no longer exists move to the stop that absorbed it.
    private func migrateLegacyStops() {
        var changed = false
        for log in logs {
            guard let target = WeekStop.legacyIDs[log.stopID] else { continue }
            // Two old stops on the same day (Hike + Kayak) stay as two entries; Gym merges.
            if let existing = logs.first(where: { $0.stopID == target && Week.calendar.isDate($0.day, inSameDayAs: log.day) }),
               !(WeekStop.named(target)?.allowsRepeats ?? false) {
                existing.setCounts.merge(log.setCounts) { max($0, $1) }
                existing.weights.merge(log.weights) { _, new in new }
                if !log.notes.isEmpty { existing.notes += (existing.notes.isEmpty ? "" : "\n") + log.notes }
                context.delete(log)
            } else {
                log.stopID = target
            }
            changed = true
        }
        if changed { try? context.save() }
    }

    /// The phone stays awake while today has a workout on screen.
    private func updateScreenAwake() {
        UIApplication.shared.isIdleTimerDisabled = isToday && !logs(on: selectedDay).isEmpty
    }
}

private struct WeekStrip: View {
    let days: [Date]
    @Binding var selectedDay: Date
    let logs: (Date) -> [StopLog]
    let tetradDone: (Date) -> Bool

    var body: some View {
        HStack(spacing: 4) {
            ForEach(days, id: \.self) { day in
                let isSelected = Week.calendar.isDate(day, inSameDayAs: selectedDay)
                let isToday = Week.calendar.isDateInToday(day)
                let placed = logs(day)
                let shimmer = tetradDone(day)
                Button { selectedDay = Week.calendar.startOfDay(for: day) } label: {
                    VStack(spacing: 6) {
                        Text(day.formatted(.dateTime.weekday(.narrow)))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(isToday ? EnkrateiaPalette.gold : EnkrateiaPalette.bronze)
                        ZStack {
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(isSelected ? EnkrateiaPalette.gold : EnkrateiaPalette.line,
                                        lineWidth: isSelected ? 1.5 : 1)
                            if shimmer {
                                // A slow gold breathe around the day's stroke: the tetrad is done.
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(EnkrateiaPalette.gold, lineWidth: 1.5)
                                    .shadow(color: EnkrateiaPalette.gold.opacity(0.8), radius: 4)
                                    .phaseAnimator([0.35, 1.0]) { content, phase in
                                        content.opacity(phase)
                                    } animation: { _ in .easeInOut(duration: 1.6) }
                                    .accessibilityHidden(true)
                            }
                            if let first = placed.first, let stop = WeekStop.named(first.stopID) {
                                StopIcon(symbol: stop.symbol, size: 16)
                                    .foregroundStyle(first.isStarted ? EnkrateiaPalette.gold : EnkrateiaPalette.bronze)
                            }
                            if placed.count > 1 {
                                Text("+\(placed.count - 1)")
                                    .font(.system(size: 8, weight: .bold))
                                    .foregroundStyle(EnkrateiaPalette.bronze)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                                    .padding(3)
                            }
                        }
                        .frame(height: 44)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct StopChip: View {
    let stop: WeekStop
    let isPlaced: Bool
    let isDone: Bool
    let action: () -> Void

    private var tint: Color { isPlaced || isDone ? EnkrateiaPalette.gold : EnkrateiaPalette.bronze }

    var body: some View {
        chip
        .contentShape(Rectangle())
        .onTapGesture(perform: action)
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("chip-\(stop.id)")
        .accessibilityLabel(stop.name)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(isDone ? "Done this week" : isPlaced ? "On this day" : "")
    }

    private var chip: some View {
            VStack(spacing: 4) {
                StopIcon(symbol: isDone ? "checkmark" : stop.symbol, size: 18)
                    .frame(height: 22)
                Text(stop.name.uppercased())
                    .font(.system(size: 8, weight: .semibold))
                    .kerning(0.4)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity, minHeight: 58)
            .background(RoundedRectangle(cornerRadius: 6)
                .fill(isPlaced ? EnkrateiaPalette.clay.opacity(0.18) : .clear))
            .overlay(RoundedRectangle(cornerRadius: 6)
                .stroke(isPlaced ? EnkrateiaPalette.gold : EnkrateiaPalette.line, lineWidth: isPlaced ? 1.5 : 1))
    }
}

private struct StopSection: View {
    let stop: WeekStop
    @Bindable var log: StopLog
    var onDelete: (() -> Void)? = nil
    let onChange: () -> Void

    @Environment(\.modelContext) private var context
    @Query private var configs: [MoveConfig]
    @State private var placeDraft = ""
    @State private var placeMatches: [TopoMap.PlaceMatch] = []
    @State private var importMessage: String?
    @State private var isImporting = false
    @State private var configuring = false

    private func config(for move: Move) -> MoveConfig? { MoveConfig.find(stop.id, move.name, in: configs) }

    /// Makes the override row on first touch, so untouched moves stay on their defaults.
    private func editableConfig(for move: Move) -> MoveConfig {
        if let existing = config(for: move) { return existing }
        let fresh = MoveConfig(stopID: stop.id, moveName: move.name)
        context.insert(fresh)
        return fresh
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(stop.name.uppercased())
                    .font(.system(size: 12, weight: .semibold))
                    .kerning(2)
                    .foregroundStyle(EnkrateiaPalette.gold)
                    .accessibilityIdentifier("stop-\(stop.id)")
                Spacer()
                Text(stop.tagline)
                    .font(.system(size: 11).italic())
                    .foregroundStyle(EnkrateiaPalette.bronze)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Button { withAnimation(.easeInOut(duration: 0.15)) { configuring.toggle() } } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(configuring ? EnkrateiaPalette.gold : EnkrateiaPalette.bronze)
                        .frame(width: 36, height: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.trailing, -8)
                .accessibilityLabel(configuring ? "Done editing sets" : "Edit sets")
                if let onDelete {
                    Button(action: onDelete) {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(EnkrateiaPalette.bronze)
                    }
                    .buttonStyle(.plain)
                    .padding(.leading, 8)
                    .accessibilityIdentifier("remove-\(stop.id)")
                    .accessibilityLabel("Remove \(stop.name)")
                }
            }
            ForEach(stop.sections, id: \.title) { section in
                if !section.title.isEmpty {
                    Text(section.title.uppercased())
                        .font(.system(size: 10, weight: .semibold))
                        .kerning(2)
                        .foregroundStyle(EnkrateiaPalette.bronze)
                        .padding(.top, 8)
                }
                ForEach(section.moves) { move in
                let cfg = config(for: move)
                MoveCard(move: move,
                         sets: cfg?.sets ?? move.sets,
                         counts: log.setCounts,
                         weight: log.weights[move.name] ?? cfg?.weight,
                         configuring: configuring,
                         locked: locked,
                         setDone: { side, count in
                             log.setCounts[move.key(side)] = count
                             onChange()
                         },
                         setWeight: { weight in
                             // Today's number, and the default for next time.
                             log.weights[move.name] = weight
                             editableConfig(for: move).weight = weight
                             onChange()
                         },
                         setSets: { sets in
                             editableConfig(for: move).sets = sets
                             for side in move.sides where (log.setCounts[move.key(side)] ?? 0) > sets {
                                 log.setCounts[move.key(side)] = sets
                             }
                             onChange()
                         })
                }
            }
            if stop.isOutdoors { hikePlace }
            saveSessionButton
            statsLog
        }
        .onAppear { placeDraft = log.placeName ?? "" }
        .onChange(of: log.notes) { onChange() }
    }

    private var locked: Bool { log.savedAt != nil }

    /// Locks the sets once the session is done, so stray taps can't change it. Unlock to edit again.
    private var saveSessionButton: some View {
        Button {
            log.savedAt = locked ? nil : .now
            onChange()
        } label: {
            Label(locked ? "UNLOCK TO EDIT" : "SAVE SESSION", systemImage: locked ? "lock.open" : "lock.fill")
                .font(.system(size: 12, weight: .bold))
                .kerning(2)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .foregroundStyle(locked ? EnkrateiaPalette.bronze : EnkrateiaPalette.gold)
                .overlay(RoundedRectangle(cornerRadius: 8)
                    .stroke(locked ? EnkrateiaPalette.line : EnkrateiaPalette.gold, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .padding(.top, 8)
    }

    private var hikePlace: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Where did you go?", text: $placeDraft)
                .font(.system(size: 15))
                .foregroundStyle(EnkrateiaPalette.parchment)
                .submitLabel(.search)
                .padding(12)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(EnkrateiaPalette.line, lineWidth: 1))
                .onSubmit(findPlace)

            // Rating
            HStack {
                Text("RATING")
                    .font(.system(size: 10, weight: .medium))
                    .kerning(2)
                    .foregroundStyle(EnkrateiaPalette.bronze)
                Spacer()
                Text(log.rating == 0 ? "—" : "\(log.rating) / 10")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(log.rating > 0 ? EnkrateiaPalette.gold : EnkrateiaPalette.bronze)
                Stepper("", value: $log.rating, in: 0...10)
                    .labelsHidden()
                    .onChange(of: log.rating) { onChange() }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(EnkrateiaPalette.line, lineWidth: 1))

            if placeMatches.count > 1 {
                placeChooser
            } else if placeMatches.count == 1 {
                Text("Only one match. Add the town, like “Blue Hills, Milton MA”, if this isn't the place.")
                    .font(.system(size: 11).italic())
                    .foregroundStyle(EnkrateiaPalette.bronze)
            }

            if let name = log.placeName, let lat = log.latitude, let lon = log.longitude {
                TopoMapView(place: name, detail: log.placeDetail, latitude: lat, longitude: lon)
            }
        }
    }

    private var statsLog: some View {
        VStack(alignment: .leading, spacing: 6) {
            TextField("Log your stats", text: $log.notes, axis: .vertical)
                .font(.system(size: 14))
                .foregroundStyle(EnkrateiaPalette.parchment)
                .lineLimit(2...8)
                .padding(12)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(EnkrateiaPalette.line, lineWidth: 1))

            Button(action: importFromHealth) {
                Label(isImporting ? "CHECKING HEALTH…" : "IMPORT FROM APPLE HEALTH", systemImage: "heart")
                    .font(.system(size: 10, weight: .medium))
                    .kerning(1.5)
                    .foregroundStyle(EnkrateiaPalette.bronze)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.plain)
            .disabled(isImporting)

            if let importMessage {
                Text(importMessage)
                    .font(.system(size: 12).italic())
                    .foregroundStyle(EnkrateiaPalette.bronze)
            }
        }
    }

    /// Other places the search offered, so a wrong first guess is one tap to fix.
    private var placeChooser: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("NOT THE RIGHT ONE?")
                .font(.system(size: 9, weight: .medium))
                .kerning(2)
                .foregroundStyle(EnkrateiaPalette.bronze)
                .padding(.bottom, 6)
            Text("Still wrong? Add the town and search again, like “Blue Hills Reservation, Milton MA”.")
                .font(.system(size: 11).italic())
                .foregroundStyle(EnkrateiaPalette.bronze)
                .padding(.bottom, 4)
            ForEach(placeMatches) { match in
                let chosen = match.latitude == log.latitude && match.longitude == log.longitude
                Button { apply(match) } label: {
                    HStack(spacing: 8) {
                        Image(systemName: chosen ? "diamond.fill" : "diamond")
                            .font(.system(size: 7))
                            .foregroundStyle(chosen ? EnkrateiaPalette.gold : EnkrateiaPalette.bronze)
                        Text(match.name)
                            .font(.system(size: 13, weight: chosen ? .semibold : .regular))
                            .foregroundStyle(chosen ? EnkrateiaPalette.gold : EnkrateiaPalette.parchment)
                        Spacer(minLength: 4)
                        Text(match.detail)
                            .font(.system(size: 11))
                            .foregroundStyle(EnkrateiaPalette.bronze)
                    }
                    .padding(.vertical, 9)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(EnkrateiaPalette.line, lineWidth: 1))
    }

    private func apply(_ match: TopoMap.PlaceMatch) {
        log.placeName = match.name
        log.placeDetail = match.detail
        log.latitude = match.latitude
        log.longitude = match.longitude
        placeDraft = match.name
        onChange()
    }

    /// Searches the name, shows the best match on the map at once, and keeps the others to pick from.
    private func findPlace() {
        let place = placeDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !place.isEmpty else { return }
        Task {
            let found = await TopoMap.matches(for: place)
            placeMatches = found
            if let best = found.first {
                apply(best)
            } else {
                log.placeName = place
                log.placeDetail = nil
                log.latitude = nil
                log.longitude = nil
                onChange()
            }
        }
    }

    private func importFromHealth() {
        isImporting = true
        importMessage = nil
        Task {
            defer { isImporting = false }
            do {
                guard let summary = try await HealthImporter.summary(for: stop, on: log.day) else {
                    importMessage = "No \(stop.name.lowercased()) workout in Health for this day."
                    return
                }
                if !log.notes.contains(summary) {
                    log.notes = log.notes.isEmpty ? summary : log.notes + "\n" + summary
                }
            } catch {
                importMessage = "Couldn't read from Apple Health."
            }
        }
    }
}

/// A chip's buckets (Lift, Outside), on a layer over the home screen in the app's own look.
private struct StopPicker: View {
    let chip: WeekStop
    let day: Date
    let isPlaced: (WeekStop) -> Bool
    let tap: (WeekStop) -> Void
    let close: () -> Void

    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    var body: some View {
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
                .onTapGesture(perform: close)
                .accessibilityHidden(true)

            VStack(spacing: 16) {
                Text("\(chip.name.uppercased()) · \(day.formatted(.dateTime.weekday(.wide)).uppercased())")
                    .font(.system(size: 12, weight: .semibold))
                    .kerning(2)
                    .foregroundStyle(EnkrateiaPalette.gold)

                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(chip.children) { bucket in
                        let placed = isPlaced(bucket)
                        Button { tap(bucket) } label: {
                            VStack(spacing: 8) {
                                StopIcon(symbol: placed ? "checkmark" : bucket.symbol, size: 24)
                                    .frame(height: 28)
                                Text(bucket.name.uppercased())
                                    .font(.system(size: 11, weight: .semibold))
                                    .kerning(1.5)
                            }
                            .foregroundStyle(placed ? EnkrateiaPalette.gold : EnkrateiaPalette.bronze)
                            .frame(maxWidth: .infinity, minHeight: 84)
                            .background(RoundedRectangle(cornerRadius: 8)
                                .fill(placed ? EnkrateiaPalette.clay.opacity(0.18) : .clear))
                            .overlay(RoundedRectangle(cornerRadius: 8)
                                .stroke(placed ? EnkrateiaPalette.gold : EnkrateiaPalette.line,
                                        lineWidth: placed ? 1.5 : 1))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("pick-\(bucket.id)")
                        .accessibilityLabel(bucket.name)
                        .accessibilityValue(placed ? "On this day" : "")
                    }
                }

                Button(action: close) {
                    Text("DONE")
                        .font(.system(size: 12, weight: .bold))
                        .kerning(2)
                        .foregroundStyle(EnkrateiaPalette.bronze)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("pick-done")
            }
            .padding(18)
            .background(RoundedRectangle(cornerRadius: 12).fill(EnkrateiaPalette.bg))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(EnkrateiaPalette.line, lineWidth: 1))
            .padding(.horizontal, 32)
        }
    }
}

private struct MoveCard: View {
    let move: Move
    let sets: Int
    let counts: [String: Int]
    let weight: Double?
    let configuring: Bool
    let locked: Bool
    let setDone: (Side?, Int) -> Void
    let setWeight: (Double?) -> Void
    let setSets: (Int) -> Void

    @State private var showingDemo = false

    private var finished: Bool { move.isFinished(counts, sets: sets) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                StopIcon(symbol: move.symbol, size: 26, weight: .ultraLight)
                    .foregroundStyle(finished ? EnkrateiaPalette.gold : EnkrateiaPalette.clay)
                    .frame(width: 40)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(move.name)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(EnkrateiaPalette.parchment)
                        if move.demo != nil {
                            Button { showingDemo = true } label: {
                                Image(systemName: "play.circle")
                                    .font(.system(size: 16, weight: .light))
                                    .foregroundStyle(EnkrateiaPalette.gold)
                                    .frame(width: 32, height: 32)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("See the form for \(move.name)")
                            .accessibilityIdentifier("demo-\(move.name)")
                        }
                    }
                    Text(move.detail)
                        .font(.system(size: 12))
                        .foregroundStyle(EnkrateiaPalette.bronze)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if configuring {
                    Stepper("\(sets)", value: Binding(get: { sets }, set: setSets), in: 1...12)
                        .font(.system(size: 14, weight: .medium).monospacedDigit())
                        .foregroundStyle(EnkrateiaPalette.gold)
                        .fixedSize()
                        .accessibilityLabel("\(move.name) sets")
                }
            }

            SetPills(move: move, sets: sets, counts: counts, setDone: setDone)
                .disabled(locked)

            if move.weighted {
                WeightField(label: move.weightLabel, weight: weight, setWeight: setWeight)
                    .disabled(locked)
            }
        }
        .padding(12)
        .overlay(RoundedRectangle(cornerRadius: 8)
            .stroke(finished ? EnkrateiaPalette.bronze : EnkrateiaPalette.line, lineWidth: 1))
        .sheet(isPresented: $showingDemo) {
            if let demo = move.demo {
                ExerciseDemoView(name: move.name, animationID: demo).presentationDragIndicator(.visible)
            }
        }
    }
}

/// One pill per set, sharing the card's width equally. A move done on both sides gets two groups, left
/// and right, that fill on their own, so either side can go first.
private struct SetPills: View {
    let move: Move
    let sets: Int
    let counts: [String: Int]
    let setDone: (Side?, Int) -> Void

    var body: some View {
        HStack(spacing: 14) {
            ForEach(move.sides, id: \.self) { side in group(side) }
        }
        .padding(.vertical, -11)
    }

    private func group(_ side: Side?) -> some View {
        let done = min(counts[move.key(side)] ?? 0, sets)
        return HStack(spacing: 6) {
            if let side {
                Text(side.rawValue)
                    .font(.system(size: 10, weight: .semibold))
                    .kerning(1)
                    .foregroundStyle(EnkrateiaPalette.bronze)
                    .frame(width: 12)
                    .accessibilityHidden(true)
            }
            ForEach(0..<sets, id: \.self) { i in
                Button {
                    // Tapping the last filled pill steps back, so a mistap is one tap to undo.
                    setDone(side, done == i + 1 ? i : i + 1)
                } label: {
                    Capsule()
                        .fill(i < done ? EnkrateiaPalette.gold : .clear)
                        .overlay(Capsule().stroke(i < done ? EnkrateiaPalette.gold : EnkrateiaPalette.bronze, lineWidth: 1))
                        .frame(height: 22)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(side.map { "\(move.name), \($0.name) set \(i + 1) of \(sets)" }
                                    ?? "\(move.name), set \(i + 1) of \(sets)")
                .accessibilityValue(i < done ? "Done" : "Not done")
            }
        }
    }
}

/// The load you're on, in pounds. Blank means you haven't picked one yet.
private struct WeightField: View {
    let label: String
    let weight: Double?
    let setWeight: (Double?) -> Void

    @State private var text = ""
    @FocusState private var focused: Bool

    private static func format(_ w: Double?) -> String {
        guard let w else { return "" }
        return w == w.rounded() ? String(Int(w)) : String(w)
    }

    var body: some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .kerning(2)
                .foregroundStyle(EnkrateiaPalette.bronze)
            Spacer()
            Button { bump(-5) } label: { adjuster("minus") }
                .accessibilityLabel("Less weight")
            TextField("—", text: $text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.center)
                .font(.system(size: 15, weight: .medium).monospacedDigit())
                .foregroundStyle(weight == nil ? EnkrateiaPalette.bronze : EnkrateiaPalette.gold)
                .frame(width: 56)
                .focused($focused)
                .onChange(of: focused) { _, isFocused in if !isFocused { commit() } }
                .onSubmit(commit)
            Text("lb")
                .font(.system(size: 11))
                .foregroundStyle(EnkrateiaPalette.bronze)
            Button { bump(5) } label: { adjuster("plus") }
                .accessibilityLabel("More weight")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(EnkrateiaPalette.line, lineWidth: 1))
        .onAppear { text = Self.format(weight) }
        .onChange(of: weight) { _, w in if !focused { text = Self.format(w) } }
    }

    private func adjuster(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(EnkrateiaPalette.gold)
            .frame(width: 32, height: 32)
            .contentShape(Rectangle())
    }

    private func bump(_ delta: Double) {
        let next = max(0, (weight ?? 0) + delta)
        text = Self.format(next)
        setWeight(next)
    }

    private func commit() {
        let trimmed = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        let parsed = Double(trimmed)
        if trimmed.isEmpty { setWeight(nil) }
        else if let parsed { setWeight(parsed) }
        else { text = Self.format(weight) }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [StopLog.self, BackCheck.self, MoveConfig.self], inMemory: true)
}
