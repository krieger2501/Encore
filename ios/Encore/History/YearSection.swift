import SwiftUI
import TrainingCore
import TrainingStore

/// A whole year: how much was moved, one plate per workout, and the plates earned on the way.
struct YearSection: View {
    @Environment(AppModel.self) private var model
    let onImport: () -> Void

    @State private var year = Calendar.current.component(.year, from: .now)
    @State private var years: [Int] = []
    @State private var tonnes = 0.0
    /// Workouts and moved kilograms per month.
    @State private var months: [(workouts: Int, kilograms: Double)] = []
    @State private var earned: [Medal] = []
    @State private var next: [Medals.Next] = []
    @State private var goals: [Goal] = []
    @State private var pickedMonth: PickedMonth?
    @State private var isReady = false

    private struct PickedMonth: Identifiable {
        let id: Date
    }

    var body: some View {
        // Not a `Group`: an empty one would never appear and therefore never load.
        VStack(alignment: .leading, spacing: 0) {
            if isReady, years.isEmpty {
                EmptyHistory(onImport: onImport)
            } else if isReady {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    wall
                    if !goals.isEmpty { goalSection }
                    if !earned.isEmpty || !next.isEmpty { medals }
                    if let best = bestMonth { bestCard(best) }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(Palette.ink)
        .task(id: "\(model.revision) \(year)") { load() }
        .sheet(item: $pickedMonth) { MonthSheet(month: $0.id) }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Moved in \(String(year))").textStyle(.body).foregroundStyle(Palette.quiet)
                Spacer(minLength: 0)
                if years.count > 1 {
                    Menu {
                        Picker("Year", selection: $year) { ForEach(years, id: \.self) { Text(String($0)).tag($0) } }
                    } label: {
                        HStack(spacing: 8) {
                            Text(String(year))
                            Image(systemName: "chevron.down").imageScale(.small)
                        }
                        .chip()
                    }
                }
            }
            Text(tonnesLabel(tonnes * 1000)).textStyle(.numberHero).lineLimit(1).minimumScaleFactor(0.5)
                .accessibilityAddTraits(.isHeader)
            if let comparison { Text(comparison).textStyle(.body).foregroundStyle(Palette.quiet) }
        }
    }

    private var comparison: LocalizedStringKey? {
        guard let (yardstick, count) = Yardstick.fitting(tonnes) else { return nil }
        return switch yardstick {
        case .car: "About as much as \(count) small cars"
        case .elephant: "About as much as \(count) elephants"
        case .bus: "About as much as \(count) buses"
        case .locomotive: "About as much as \(count) locomotives"
        case .whale: "About as much as \(count) blue whales"
        case .jumbo: "About as much as \(count) loaded jumbo jets"
        case .rocket: "About as much as \(count) moon rockets"
        }
    }

    private var wall: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("\(months.reduce(0) { $0 + $1.workouts }) workouts, one plate each").textStyle(.headline)
            PlateColumns(columns: columns, height: 196) { index in
                if let date = Calendar.current.date(from: DateComponents(year: year, month: index + 1)) {
                    pickedMonth = PickedMonth(id: date)
                }
            }
        }
        .padding(16)
        .card()
    }

    private var columns: [PlateColumns.Column] {
        let now = Calendar.current.dateComponents([.year, .month], from: .now)
        return months.indices.map { index in
            let name = monthName(index, .wide)
            return PlateColumns.Column(
                id: index, label: String(name.prefix(1)), plates: months[index].workouts,
                isNow: now.year == year && now.month == index + 1,
                accessibilityText: "\(name), \(localized("\(months[index].workouts) workouts"))")
        }
    }

    // MARK: - Plates to earn

    private var goalSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Your goals").textStyle(.section).accessibilityAddTraits(.isHeader)
            grid {
                ForEach(goals) { goal in
                    NavigationLink(value: ExercisePage(exerciseID: goal.exerciseID)) {
                        plate(goal.load.number, Text("kg \(exerciseName(goal.exerciseID))"), isEarned: goal.reachedAt != nil)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var medals: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Your plates").textStyle(.section).accessibilityAddTraits(.isHeader)
            grid {
                ForEach(earned, id: \.self) { plate(number($0), Text(title($0.kind)), isEarned: true) }
                ForEach(next.prefix(earned.count % 3 == 0 ? 3 : 3 - earned.count % 3), id: \.medal) { item in
                    plate(number(item.medal), Text(left(item)), isEarned: false)
                }
            }
        }
    }

    private func grid(@ViewBuilder _ content: () -> some View) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(spacing: 8, alignment: .top), count: 3), spacing: 16, content: content)
    }

    private func plate(_ value: String, _ title: Text, isEarned: Bool) -> some View {
        VStack(spacing: 8) {
            Disc(value: value, isEarned: isEarned)
            title.textStyle(.caption).multilineTextAlignment(.center).foregroundStyle(isEarned ? Palette.ink : Palette.quiet)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func number(_ medal: Medal) -> String {
        medal.kind == .weightedPullUps ? "+\(medal.value)" : "\(medal.value)"
    }

    private func title(_ kind: Medal.Kind) -> String {
        switch kind {
        case .workouts: localized("workouts")
        case .weeksInARow: localized("weeks in a row")
        case .tonnes: localized("tonnes in total")
        case .benchPress: localized("kg bench press")
        case .squat: localized("kg squat")
        case .deadlift: localized("kg deadlift")
        case .pullUps: localized("pull-ups in one set")
        case .weightedPullUps: localized("kg on pull-ups")
        }
    }

    private func left(_ next: Medals.Next) -> String {
        localized("\(title(next.medal.kind)), \(next.medal.value - next.value) to go")
    }

    // MARK: - Best month

    private var bestMonth: Int? {
        guard months.count(where: { $0.workouts > 0 }) > 1 else { return nil }
        return months.indices.max { months[$0].kilograms < months[$1].kilograms }
    }

    private func bestCard(_ month: Int) -> some View {
        Button {
            if let date = Calendar.current.date(from: DateComponents(year: year, month: month + 1)) {
                pickedMonth = PickedMonth(id: date)
            }
        } label: {
            HStack(spacing: 12) {
                TwoLineLabel(
                    title: Text("Your best month: \(monthName(month, .wide))"),
                    detail: Text("\(months[month].workouts) workouts, \(tonnesLabel(months[month].kilograms))"))
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").textStyle(.caption).foregroundStyle(Palette.darkSteel)
            }
            .padding(16)
            .card()
        }
        .buttonStyle(.plain)
    }

    private func monthName(_ index: Int, _ width: Date.FormatStyle.Symbol.Month) -> String {
        Calendar.current.date(from: DateComponents(year: year, month: index + 1))?
            .formatted(.dateTime.month(width).locale(AppLanguage.current.locale)) ?? ""
    }

    // MARK: - Data

    private func load() {
        defer { isReady = true }
        let calendar = Calendar.current
        let sets = model.read { try $0.loggedSets() } ?? []
        years = Set(sets.map { calendar.component(.year, from: $0.date) }).sorted(by: >)
        if !years.isEmpty, !years.contains(year) { year = years[0] }

        var ids = Array(repeating: Set<UUID>(), count: 12)
        var kilograms = Array(repeating: 0.0, count: 12)
        var total = 0.0
        for set in sets {
            let moved = model.moved(set.exerciseID, set.load, set.reps)
            total += moved
            let date = calendar.dateComponents([.year, .month], from: set.date)
            guard date.year == year, let month = date.month else { continue }
            ids[month - 1].insert(set.workoutID)
            kilograms[month - 1] += moved
        }
        months = zip(ids, kilograms).map { ($0.count, $1) }
        tonnes = kilograms.reduce(0, +) / 1000

        let values = medalValues(sets, total: total)
        earned = Medals.earned(values)
        next = Medals.next(values)
        goals = Array((model.read { try $0.goals() } ?? []).prefix(6))
    }

    private func medalValues(_ sets: [LoggedSet], total: Double) -> [Medal.Kind: Int] {
        let weeks = Set(sets.map { set in
            let start = Calendar.current.dateInterval(of: .weekOfYear, for: set.date)?.start ?? set.date
            return Int((start.timeIntervalSinceReferenceDate / (7 * 86_400)).rounded())
        })
        var values: [Medal.Kind: Int] = [
            .workouts: Set(sets.map(\.workoutID)).count, .weeksInARow: Medals.longestStreak(weeks: weeks),
            .tonnes: Int(total / 1000),
        ]
        for kind in Medal.Kind.allCases where !kind.exerciseIDs.isEmpty {
            let own = sets.filter { kind.exerciseIDs.contains($0.exerciseID) }
            values[kind] = kind == .pullUps
                ? own.filter { $0.load >= .zero }.map(\.reps).max() : own.map { Int($0.load.kilograms) }.max()
        }
        return values
    }
}

/// All workouts of one month.
private struct MonthSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let month: Date
    @State private var logs: [WorkoutLog] = []

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(logs) { log in
                        NavigationLink(value: log) {
                            HStack(spacing: 12) {
                                TwoLineLabel(title: Text(log.workout.name), detail: Text(log.workout.startedAt.shortDay))
                                Spacer(minLength: 0)
                                Text("\(log.setCount) sets").textStyle(.body).foregroundStyle(Palette.quiet)
                                Image(systemName: "chevron.right").textStyle(.caption).foregroundStyle(Palette.darkSteel)
                            }
                            .padding(.horizontal, 16)
                            .frame(minHeight: Metrics.Height.row)
                            .card()
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(Metrics.screenMargin)
            }
            .background(Palette.ground)
            .navigationTitle(month.formatted(.dateTime.month(.wide).year().locale(AppLanguage.current.locale)))
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: WorkoutLog.self) { WorkoutDetail(log: $0) }
            .navigationDestination(for: ExercisePage.self) { ExerciseDetail(exerciseID: $0.exerciseID) }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } } }
        }
        .task(id: model.revision) {
            let end = Calendar.current.date(byAdding: .month, value: 1, to: month) ?? .now
            logs = model.read { try $0.finishedWorkouts(since: month, until: end) } ?? []
        }
    }
}
