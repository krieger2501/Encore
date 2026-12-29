import Charts
import SwiftUI
import TrainingCore
import TrainingStore

/// One exercise: the staircase on a machine, the next step, a goal, and the trend over all machines.
struct ExerciseDetail: View {
    private struct Point: Identifiable {
        let id: Int
        let date: Date
        /// Percent compared with the first session shown.
        let change: Double
        let machineID: UUID?
    }

    private struct MachineRow: Identifiable {
        let id: UUID?
        let name: String
        let gym: String
        let best: String
    }

    private enum Period: Int, CaseIterable {
        case quarter = 3, year = 12, all = 0

        var name: String {
            switch self {
            case .quarter: localized("3 months")
            case .year: localized("1 year")
            case .all: localized("All")
            }
        }
    }

    @Environment(AppModel.self) private var model
    let exerciseID: String

    @State private var sessions: [ExerciseSession] = []
    /// All machines that were ever used, the last one first.
    @State private var machineRows: [MachineRow] = []
    @State private var machineID: UUID?
    @State private var goal: Goal?
    @State private var period = Period.quarter
    @State private var points: [Point] = []
    @State private var machines: [MachineRow] = []
    @State private var isSettingGoal = false
    @State private var isReady = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                if isReady {
                    // Holding longer has no steps, the trend below shows it.
                    if definition?.isTimed != true {
                        if here.count > 1 { StairsChart(steps: stairs, next: nextStep?.load, goal: goal?.load, plate: step) }
                        if let nextStep { nextCard(nextStep) }
                    }
                    goalCard
                    stats
                    latest
                    if points.count > 2 { trend }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Metrics.screenMargin)
        }
        .foregroundStyle(Palette.ink)
        .background(Palette.ground)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if machineRows.count > 1 {
                ToolbarItem(placement: .primaryAction) { machineMenu }
            }
        }
        .task(id: "\(model.revision) \(period.rawValue)") { load() }
        .sheet(isPresented: $isSettingGoal) {
            GoalEditor(exerciseID: exerciseID, machineID: machineID, last: here.last, goal: goal, forecast: forecast)
        }
    }

    // MARK: - Parts

    private var header: some View {
        HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(exerciseName(exerciseID)).textStyle(.title).accessibilityAddTraits(.isHeader)
                if let row = machineRows.first(where: { $0.id == machineID }) {
                    Text(row.name == exerciseName(exerciseID) ? row.gym : "\(row.name), \(row.gym)")
                        .textStyle(.body)
                        .foregroundStyle(Palette.quiet)
                }
            }
            Spacer(minLength: 0)
            ExerciseFigure(exerciseID: exerciseID, isMoving: true).frame(width: 104, height: 90)
        }
    }

    private var machineMenu: some View {
        Menu {
            Picker("Machine", selection: $machineID) {
                ForEach(machineRows) { Text("\($0.name), \($0.gym)").tag($0.id) }
            }
        } label: {
            Text("Machine")
        }
        .onChange(of: machineID) { load() }
    }

    private func nextCard(_ next: SessionPlanner.Session) -> some View {
        let isHeavier = next.reason == .heavier
        let done = min(target, repsNow)
        return HStack(spacing: 12) {
            TwoLineLabel(
                title: Text(isHeavier ? "Next time: \(label(next.load))" : "Next step: \(label(stepAfter ?? next.load))"),
                detail: Text(isHeavier ? "You have earned it." : "\(max(1, target - done)) more reps in total until then"))
            Spacer(minLength: 0)
            PlateProgress(
                filled: isHeavier ? 8 : max(0, min(7, 8 - Int((Double(target - done) / Double(max(1, target)) * 24).rounded(.up)))),
                total: 8, height: 32
            )
            .frame(width: 116)
        }
        .padding(16)
        .card()
        .accessibilityElement(children: .combine)
    }

    private var goalCard: some View {
        Button { isSettingGoal = true } label: {
            HStack(spacing: 16) {
                if let goal {
                    Disc(value: goal.load.number, unit: WeightUnit.current.label, isEarned: goal.reachedAt != nil, size: 72)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(goal.reachedAt != nil ? "Goal reached" : "Your goal: \(setLabel(SetRecord(load: goal.load, reps: goal.reps), of: definition))").textStyle(.headline)
                        Text(goalDetail(goal)).textStyle(.caption).foregroundStyle(Palette.quiet)
                        if goal.reachedAt == nil {
                            PlateProgress(filled: Int((progress(of: goal) * 10).rounded(.down)), total: 10)
                        }
                    }
                    .multilineTextAlignment(.leading)
                } else {
                    Disc(value: "+", unit: nil, isEarned: false, size: 56)
                    TwoLineLabel(title: Text("Set a goal"), detail: Text("A weight you want to lift here one day"))
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    private var stats: some View {
        HStack(alignment: .top, spacing: 8) {
            if let best = here.flatMap(\.sets).max(by: { ($0.load, $0.reps) < ($1.load, $1.reps) }) {
                tile(setLabel(best, of: definition), "Best set")
            }
            if let change = changeSinceStart { tile(change.value, change.title) }
            tile(tonnesLabel(here.flatMap(\.sets).reduce(0) { $0 + model.moved(exerciseID, $1.load, $1.reps) }), "moved here")
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func tile(_ value: String, _ title: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).textStyle(.number).lineLimit(1).minimumScaleFactor(0.6)
            Text(title).textStyle(.caption).foregroundStyle(Palette.quiet)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .card()
        .accessibilityElement(children: .combine)
    }

    private var latest: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Latest workouts").textStyle(.section).accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                let shown = Array(here.suffix(5).reversed())
                ForEach(shown.indices, id: \.self) { index in
                    if index > 0 { Divider() }
                    HStack(spacing: 12) {
                        Text(shown[index].date.shortDay).textStyle(.body).foregroundStyle(Palette.quiet)
                        Spacer(minLength: 0)
                        Text(summary(shown[index].sets)).textStyle(.number).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(minHeight: Metrics.Height.touch)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .card()
        }
    }

    private var trend: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(headline).textStyle(.section).accessibilityAddTraits(.isHeader)
                Text(machines.count > 1 ? "All \(machines.count) machines together" : "Estimated from your best set")
                    .textStyle(.body)
                    .foregroundStyle(Palette.quiet)
            }
            .padding(.top, 8)
            chart
            SegmentBar(options: Period.allCases.map { ($0, $0.name) }, selection: $period)
            if machines.count > 1 { machineCard }
        }
    }

    private var headline: LocalizedStringKey {
        guard points.count > 2, let first = points.first, let last = points.last else { return "Too early for a trend" }
        let format = Date.FormatStyle.dateTime.locale(AppLanguage.current.locale)
        let isThisYear = Calendar.current.isDate(first.date, equalTo: .now, toGranularity: .year)
        let since = first.date.formatted(isThisYear ? format.month(.wide) : format.month(.wide).year())
        let change = Int(last.change.rounded())
        if change >= 1 { return "\(change) % stronger since \(since)" }
        if change <= -1 { return "\(-change) % below \(since)" }
        return "As strong as in \(since)"
    }

    private var chart: some View {
        Chart {
            ForEach(points) { point in
                LineMark(x: .value("Date", point.date), y: .value("Change", point.change))
                    .foregroundStyle(Palette.ink)
                    .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            }
            // More marks than this only hide the line.
            if points.count <= 24 {
                ForEach(points.dropLast()) { point in
                    PointMark(x: .value("Date", point.date), y: .value("Change", point.change))
                        .symbol { MachineMark(index: index(of: point.machineID)).background(Palette.ground) }
                }
            }
            if let last = points.last {
                PointMark(x: .value("Date", last.date), y: .value("Change", last.change))
                    .symbol {
                        Circle().fill(Palette.pin).stroke(Palette.ink, lineWidth: 3).frame(width: 16, height: 16)
                    }
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { value in
                AxisGridLine().foregroundStyle(Palette.steel)
                AxisValueLabel {
                    if let change = value.as(Double.self) {
                        Text("\(Int(change)) %").textStyle(.caption).foregroundStyle(Palette.quiet)
                    }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: axisDates) { value in
                AxisValueLabel(anchor: .top) {
                    if let date = value.as(Date.self) {
                        Text(date.formatted(axisFormat.locale(AppLanguage.current.locale)))
                            .textStyle(.caption)
                            .foregroundStyle(Palette.quiet)
                    }
                }
            }
        }
        .chartXScale(range: .plotDimension(padding: 10))
        .frame(height: Metrics.chartHeight)
        .accessibilityLabel(Text(headline))
    }

    private var months: Int {
        guard let first = points.first?.date, let last = points.last?.date else { return 0 }
        return Calendar.current.dateComponents([.month], from: first, to: last).month ?? 0
    }

    /// Starts of months or years, about four of them, so no label shows up twice.
    private var axisDates: AxisMarkValues {
        switch months {
        case 0: .automatic(desiredCount: 3)
        case 1..<5: .stride(by: .month)
        case 5..<18: .stride(by: .month, count: 3)
        default: .stride(by: .year)
        }
    }

    private var axisFormat: Date.FormatStyle {
        switch months {
        case 0: .dateTime.day().month(.abbreviated)
        case 1..<18: .dateTime.month(.abbreviated)
        default: .dateTime.year()
        }
    }

    private var machineCard: some View {
        VStack(spacing: 0) {
            ForEach(Array(machines.enumerated()), id: \.offset) { index, machine in
                if index > 0 { Divider() }
                HStack(spacing: 12) {
                    MachineMark(index: index)
                    TwoLineLabel(title: Text(machine.name), detail: Text(machine.gym))
                    Spacer(minLength: 0)
                    Text(machine.best).textStyle(.number).fixedSize()
                }
                .frame(minHeight: Metrics.Height.row)
            }
        }
        .padding(.horizontal, 16)
        .card()
    }

    private func index(of machineID: UUID?) -> Int {
        machines.firstIndex { $0.id == machineID } ?? 0
    }

    // MARK: - Data

    private var definition: ExerciseDefinition? { ExerciseCatalog.definition(id: exerciseID) }
    private var machine: Machine? { model.setup.machines.first { $0.id == machineID } }
    private var here: [ExerciseSession] { sessions.filter { $0.machineID == machineID } }

    private var stairs: [StairsChart.Step] {
        here.suffix(9).compactMap { session in
            session.sets.map(\.load).max().map { StairsChart.Step(date: session.date, load: $0) }
        }
    }

    /// The plan knows the repetitions. Without a plan, common ones do.
    private var range: (sets: Int, reps: ClosedRange<Int>) {
        let slot = model.setup.days.flatMap(\.slots).first { $0.exerciseID == exerciseID }
        return slot.map { ($0.sets, $0.minReps...$0.maxReps) } ?? (2, 8...12)
    }

    private var ladder: LoadLadder? {
        guard let definition, let equipment = gym?.equipment, !definition.needsMachine || machine != nil else { return nil }
        return Loading(exercise: definition, machine: machine, equipment: equipment).ladder
    }

    private var gym: Gym? {
        model.setup.gyms.first { $0.id == machine?.gymID } ?? model.currentGym
    }

    private var step: Weight {
        guard let last = stairs.last?.load, let next = ladder?.next(after: last) else { return .kilograms(2.5) }
        return next - last
    }

    private var nextStep: SessionPlanner.Session? {
        guard model.showsSuggestions, let definition, let gym, !here.isEmpty, !definition.needsMachine || machine != nil else { return nil }
        return model.nextSession(of: definition, on: machine, in: gym, sets: range.sets, reps: range.reps)
    }

    private var stepAfter: Weight? { stairs.last.flatMap { ladder?.next(after: $0.load) } }
    private var target: Int { range.sets * range.reps.upperBound }

    private var repsNow: Int {
        guard let sets = here.last?.sets, let load = sets.map(\.load).max() else { return 0 }
        return sets.filter { $0.load == load }.reduce(0) { $0 + $1.reps }
    }

    private func label(_ load: Weight) -> String { definition?.label(for: load) ?? load.formatted }

    private func summary(_ sets: [SetRecord]) -> String {
        guard let load = sets.map(\.load).max() else { return "" }
        return setLabel(load, counts: sets.filter { $0.load == load }.map(\.reps), of: definition)
    }

    private var changeSinceStart: (value: String, title: LocalizedStringKey)? {
        guard here.count > 2, let first = here.first else { return nil }
        let index = model.strengthIndex(of: exerciseID, in: here)
        guard let last = index.last else { return nil }
        let change = Int(((last - 1) * 100).rounded())
        let format = Date.FormatStyle.dateTime.locale(AppLanguage.current.locale)
        let isThisYear = Calendar.current.isDate(first.date, equalTo: .now, toGranularity: .year)
        let since = first.date.formatted(isThisYear ? format.month(.wide) : format.month(.abbreviated).year())
        return ("\(change < 0 ? "−" : "+")\(abs(change)) %", "since \(since)")
    }

    private func strength(_ sets: [SetRecord]) -> Double {
        sets.map { model.strength(of: exerciseID, $0) }.max() ?? 0
    }

    private func progress(of goal: Goal) -> Double {
        let best = here.map { strength($0.sets) }.max() ?? goal.startStrength
        return GoalForecast.progress(
            start: goal.startStrength * 0.8, now: best,
            goal: model.strength(of: exerciseID, SetRecord(load: goal.load, reps: goal.reps)))
    }

    private func forecast(_ load: Weight, _ reps: Int) -> Int? {
        GoalForecast.weeks(
            points: here.map { .init(daysAgo: AppModel.days(since: $0.date), strength: strength($0.sets)) },
            goal: model.strength(of: exerciseID, SetRecord(load: load, reps: reps)))
    }

    private func goalDetail(_ goal: Goal) -> String {
        if let reached = goal.reachedAt { return localized("On \(reached.shortDay). Tap for the next one.") }
        return goalForecastLabel(forecast(goal.load, goal.reps))
    }

    private func load() {
        sessions = model.read { try $0.sessions(of: exerciseID) } ?? []
        machineRows = rows(for: sessions)
        if !isReady || !machineRows.contains(where: { $0.id == machineID }) {
            machineID = machineRows.first { row in model.setup.machines.contains { $0.id == row.id } }?.id ?? machineRows.first?.id
        }
        let goals = (model.read { try $0.goals() } ?? []).filter { $0.exerciseID == exerciseID && $0.machineID == machineID }
        goal = goals.first
        var shown = sessions
        if period != .all, let start = Calendar.current.date(byAdding: .month, value: -period.rawValue, to: .now) {
            let recent = sessions.filter { $0.date >= start }
            // A long pause should not end in an empty chart.
            if recent.count > 1 { shown = recent }
        }
        points = zip(shown, model.strengthIndex(of: exerciseID, in: shown)).enumerated().map { index, pair in
            Point(id: index, date: pair.0.date, change: (pair.1 - 1) * 100, machineID: pair.0.machineID)
        }
        machines = rows(for: shown)
        isReady = true
    }

    /// Machines of the shown sessions, last used first, each with its best set.
    private func rows(for sessions: [ExerciseSession]) -> [MachineRow] {
        let known = model.read { try $0.everyMachine() } ?? []
        let gyms = model.read { try $0.everyGym() } ?? []
        let exercise = ExerciseCatalog.definition(id: exerciseID)
        var seen: [UUID?] = []
        for session in sessions.reversed() where !seen.contains(session.machineID) { seen.append(session.machineID) }
        return seen.map { machineID in
            let sets = sessions.filter { $0.machineID == machineID }.flatMap(\.sets)
            let best = sets.max { ($0.load, $0.reps) < ($1.load, $1.reps) }
            let machine = known.first { $0.id == machineID }
            let isOpen = machine == nil && exercise?.needsMachine != false
            return MachineRow(
                id: machineID,
                name: machine?.name ?? (isOpen ? localized("Machine not assigned") : exercise?.equipment.name ?? ""),
                gym: gyms.first { $0.id == machine?.gymID }?.name ?? (isOpen ? localized("From the import") : localized("In every gym")),
                best: best.map { setLabel($0, of: exercise) } ?? "")
        }
    }
}
