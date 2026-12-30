import SwiftUI
import TrainingCore
import TrainingStore

/// Opens the list of all workouts.
struct AllWorkoutsLink: Hashable {}

/// Every workout and cardio session by month, the newest on top.
struct AllWorkouts: View {
    private enum Entry: Identifiable {
        case workout(ListedWorkout)
        case cardio(CardioEntry)

        var id: UUID {
            switch self {
            case .workout(let listed): listed.id
            case .cardio(let entry): entry.id
            }
        }

        var date: Date {
            switch self {
            case .workout(let listed): listed.workout.startedAt
            case .cardio(let entry): entry.endedAt
            }
        }
    }

    private struct Month: Identifiable {
        let id: Date
        let entries: [Entry]
    }

    private enum Filter: Hashable {
        case all, cardio
        case name(String)
    }

    @Environment(AppModel.self) private var model
    /// Only this month, for example from the year.
    var month: Date?

    @State private var entries: [Entry] = []
    @State private var names: [String] = []
    @State private var months: [Month] = []
    @State private var filter = Filter.all
    @State private var editedCardio: CardioEntry?
    @State private var isReady = false

    /// More chips than this are no help.
    private static let mostNames = 8

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                PageTitle(title: Text(title), detail: detail.map { Text($0) })
                if names.count > 1 { filters }
                ForEach(months) { section($0) }
            }
            .padding(Metrics.screenMargin)
        }
        .foregroundStyle(Palette.ink)
        .background(Palette.ground)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: Workout.self) { WorkoutPage(workout: $0) }
        .fullScreenCover(item: $editedCardio) { entry in CardioView(entry: entry) { editedCardio = nil } }
        .task(id: model.revision) { load() }
        .onChange(of: filter) { group() }
    }

    private var title: String {
        if let month { return month.formatted(.dateTime.month(.wide).year().locale(AppLanguage.current.locale)) }
        return isReady && entries.isEmpty ? localized("No workout yet") : localized("\(count) workouts")
    }

    private var count: Int { entries.count { if case .workout = $0 { true } else { false } } }

    private var detail: String? {
        if month != nil { return localized("\(count) workouts") }
        guard let first = entries.last?.date else { return nil }
        return localized("since \(first.formatted(.dateTime.month(.wide).year().locale(AppLanguage.current.locale)))")
    }

    private var filters: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ChipButton(title: Text("All"), isOn: filter == .all) { filter = .all }
                ForEach(names, id: \.self) { name in ChipButton(title: Text(name), isOn: filter == .name(name)) { filter = .name(name) } }
                if entries.contains(where: { if case .cardio = $0 { true } else { false } }) {
                    ChipButton(title: Text("Cardio"), isOn: filter == .cardio) { filter = .cardio }
                }
            }
            .padding(.horizontal, Metrics.screenMargin)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -Metrics.screenMargin)
    }

    private func section(_ month: Month) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            // The page of a month says it in its title.
            if self.month == nil {
                HStack(alignment: .firstTextBaseline) {
                    SectionTitle(Text(month.id.formatted(.dateTime.month(.wide).year().locale(AppLanguage.current.locale))))
                    Spacer(minLength: 0)
                    Text("\(month.entries.count)").textStyle(.caption).foregroundStyle(Palette.quiet).accessibilityHidden(true)
                }
            }
            LazyVStack(spacing: 0) {
                ForEach(month.entries) { entry in
                    if entry.id != month.entries.first?.id { Divider() }
                    row(entry)
                }
            }
            .padding(.horizontal, 16)
            .card()
        }
    }

    @ViewBuilder
    private func row(_ entry: Entry) -> some View {
        switch entry {
        case .workout(let listed):
            NavigationLink(value: listed.workout) {
                line(entry.date, Text(listed.workout.name), detail(of: listed), Palette.ink)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("workout")
        case .cardio(let cardio):
            Button { editedCardio = cardio } label: {
                line(entry.date, Text(cardio.kind.name), "\(cardio.minutes) min, \(cardio.load.summary)", Palette.workText)
            }
            .buttonStyle(.plain)
        }
    }

    private func line(_ date: Date, _ title: Text, _ detail: String, _ color: Color) -> some View {
        HStack(spacing: 16) {
            VStack(spacing: 0) {
                Text(date.formatted(.dateTime.day().locale(AppLanguage.current.locale)).replacing(".", with: "")).textStyle(.number)
                Text(date.formatted(.dateTime.weekday(.abbreviated).locale(AppLanguage.current.locale)).replacing(".", with: ""))
                    .textStyle(.caption)
                    .foregroundStyle(Palette.quiet)
            }
            .frame(width: Metrics.iconWidth + 8)
            VStack(alignment: .leading, spacing: 2) {
                title.textStyle(.headline).foregroundStyle(color)
                Text(detail).textStyle(.caption).foregroundStyle(Palette.quiet)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Chevron()
        }
        .padding(.vertical, 8)
        .frame(minHeight: Metrics.Height.row)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    /// "10 sets, 46 min"
    private func detail(of listed: ListedWorkout) -> String {
        let sets = localized("\(listed.setCount) sets")
        guard let end = listed.workout.finishedAt else { return sets }
        return "\(sets), \(max(1, Int(end.timeIntervalSince(listed.workout.startedAt) / 60))) min"
    }

    // MARK: - Data

    private func load() {
        defer { isReady = true }
        let workouts = (model.read { try $0.workoutList() } ?? []).map(Entry.workout)
        let cardio = (model.read { try $0.cardio(limit: 10_000) } ?? []).map(Entry.cardio)
        entries = (workouts + cardio).sorted { $0.date > $1.date }
        if let month {
            entries = entries.filter { Calendar.current.isDate($0.date, equalTo: month, toGranularity: .month) }
        }
        var seen: [String] = []
        for case .workout(let listed) in entries where !seen.contains(listed.workout.name) { seen.append(listed.workout.name) }
        names = Array(seen.prefix(Self.mostNames))
        group()
    }

    private func group() {
        let shown = entries.filter { entry in
            switch (filter, entry) {
            case (.all, _), (.cardio, .cardio): true
            case (.name(let name), .workout(let listed)): listed.workout.name == name
            default: false
            }
        }
        let calendar = Calendar.current
        months = Dictionary(grouping: shown) { calendar.dateInterval(of: .month, for: $0.date)?.start ?? $0.date }
            .map { Month(id: $0.key, entries: $0.value) }
            .sorted { $0.id > $1.id }
    }
}

/// A workout from the list. Its sets are read when it opens.
private struct WorkoutPage: View {
    @Environment(AppModel.self) private var model
    let workout: Workout

    var body: some View {
        if let log = model.read({ try $0.log(of: workout) }) ?? nil { WorkoutDetail(log: log) }
    }
}
