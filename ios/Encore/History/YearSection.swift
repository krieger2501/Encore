import SwiftUI
import TrainingCore
import TrainingStore

/// A whole year: how much was moved, one plate per workout, and the plates earned on the way.
struct YearSection: View {
    @Environment(AppModel.self) private var model

    @State private var year = Calendar.current.component(.year, from: .now)
    @State private var years: [Int] = []
    @State private var tonnes = 0.0
    /// Workouts per month.
    @State private var months: [Int] = []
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
                EmptyHistory()
            } else if isReady {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    wall
                    if !goals.isEmpty { goalSection }
                    if !earned.isEmpty || !next.isEmpty { medals }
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
            Text("\(months.reduce(0, +)) workouts, one plate each").textStyle(.headline)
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
                id: index, label: String(name.prefix(1)), plates: months[index],
                isNow: now.year == year && now.month == index + 1,
                accessibilityText: "\(name), \(localized("\(months[index]) workouts"))")
        }
    }

    // MARK: - Plates to earn

    private var goalSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Your goals").textStyle(.section).accessibilityAddTraits(.isHeader)
            grid {
                ForEach(goals) { goal in
                    NavigationLink(value: ExerciseLink(exerciseID: goal.exerciseID)) {
                        plate(goal.load.number, Text("\(WeightUnit.current.label) \(exerciseName(goal.exerciseID))"), isEarned: goal.reachedAt != nil)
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
        var kilograms = 0.0
        for set in sets {
            let moved = model.moved(set.exerciseID, set.load, set.reps)
            let date = calendar.dateComponents([.year, .month], from: set.date)
            guard date.year == year, let month = date.month else { continue }
            ids[month - 1].insert(set.workoutID)
            kilograms += moved
        }
        months = ids.map(\.count)
        tonnes = kilograms / 1000

        let values = model.medalValues()
        earned = Medals.earned(values)
        next = Medals.next(values)
        goals = Array((model.read { try $0.goals() } ?? []).prefix(6))
    }
}

/// All workouts of one month.
private struct MonthSheet: View {
    @Environment(\.dismiss) private var dismiss
    let month: Date

    var body: some View {
        NavigationStack {
            AllWorkouts(month: month)
                .navigationDestination(for: ExerciseLink.self) { ExercisePage(exerciseID: $0.exerciseID, start: .progress) }
                .toolbar { CloseItem { dismiss() } }
        }
    }
}
