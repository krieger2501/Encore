import SwiftUI
import TrainingCore
import TrainingStore

/// One calendar week: which muscles had enough, what happened on which day, and what got better.
struct WeekSection: View {
    @Environment(AppModel.self) private var model
    let onImport: () -> Void

    /// 0 is this week, -1 the one before.
    @State private var offset = 0
    @State private var logs: [WorkoutLog] = []
    @State private var cardio: [CardioEntry] = []
    @State private var wins: [Win] = []
    @State private var steps: Int?
    @State private var pulse: PulseTrend.Change?
    @State private var hasHistory = false
    @State private var isReady = false
    @State private var editedCardio: CardioEntry?
    @State private var pickedDay: PickedDay?

    /// Minutes per week. The WHO recommends at least 150 minutes of moderate activity.
    private static let cardioGoal = 150
    /// Per day. Most of the benefit is reached around here.
    private static let stepGoal = 8000

    private struct PickedDay: Identifiable {
        let id: Date
        let logs: [WorkoutLog]
        let cardio: [CardioEntry]
    }

    private struct Win: Identifiable {
        let id: String
        let mark: SessionMark
        let result: SessionResult
    }

    var body: some View {
        // Not a `Group`: an empty one would never appear and therefore never load.
        VStack(alignment: .leading, spacing: 0) {
            if isReady, !hasHistory {
                EmptyHistory(onImport: onImport)
            } else if isReady {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    if model.settings.showsMuscles { muscles }
                    days
                    if offset == 0, let next = model.nextTrainingDay { nextCard(next) }
                    if !wins.isEmpty { winCard }
                    tiles
                    if model.settings.showsCardio, offset == 0 {
                        if let pulse, pulse.now < pulse.before { PulseCard(change: pulse) }
                        CardioIdea(missing: Self.cardioGoal - minutes)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(Palette.ink)
        .task(id: "\(model.revision) \(offset)") { load() }
        .task {
            guard model.settings.usesHealth else { return }
            steps = await Health.dailySteps()
            await model.readPulse()
        }
        .fullScreenCover(item: $editedCardio) { entry in CardioView(entry: entry) { editedCardio = nil } }
        .sheet(item: $pickedDay) { DaySheet(date: $0.id, logs: $0.logs, cardio: $0.cardio) }
    }

    // MARK: - Parts

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 0) {
                Text(period).textStyle(.body).foregroundStyle(Palette.quiet)
                Spacer(minLength: 0)
                Button { offset -= 1 } label: { arrow("chevron.left") }.accessibilityLabel(Text("Week before"))
                Button { offset += 1 } label: { arrow("chevron.right") }
                    .disabled(offset == 0)
                    .opacity(offset == 0 ? 0.3 : 1)
                    .accessibilityLabel(Text("Week after"))
            }
            .buttonStyle(.plain)
            Text(headline).textStyle(.title).accessibilityAddTraits(.isHeader)
        }
    }

    private func arrow(_ name: String) -> some View {
        Image(systemName: name).textStyle(.headline).frame(width: Metrics.Height.touch, height: Metrics.Height.touch)
            .contentShape(.rect)
    }

    private var muscles: some View {
        HStack(spacing: 20) {
            MuscleMap(work: work).frame(maxWidth: 236)
            VStack(alignment: .leading, spacing: 12) {
                legend(Palette.work, "Enough")
                legend(Palette.workLight, "Started")
                legend(Palette.steel, "Still open")
            }
            .fixedSize()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func legend(_ color: Color, _ title: LocalizedStringKey) -> some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: Metrics.Radius.plate).fill(color).frame(width: 16, height: 16)
            Text(title).textStyle(.caption).foregroundStyle(Palette.quiet)
        }
        .accessibilityHidden(true)
    }

    private var days: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(daysTitle).textStyle(.headline)
            PlateColumns(columns: columns, height: 104) { index in
                guard let date = date(of: index) else { return }
                pickedDay = PickedDay(id: date, logs: logs(on: date), cardio: cardio(on: date))
            }
            Divider()
            NavigationLink(value: AllWorkoutsLink()) {
                HStack {
                    Text("All workouts").textStyle(.headline)
                    Spacer(minLength: 0)
                    Chevron()
                }
                .frame(minHeight: Metrics.Height.touch)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .padding(.vertical, -12)
        }
        .padding(16)
        .card()
    }

    private func nextCard(_ day: TrainingSetup.Day) -> some View {
        HStack(spacing: 12) {
            TwoLineLabel(title: Text("Next: \(day.day.displayName)"), detail: missing(on: day))
            Spacer(minLength: 0)
            if let first = day.slots.first { ExerciseFigure(exerciseID: first.exerciseID).frame(width: 72, height: 62) }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .card()
        .accessibilityElement(children: .combine)
    }

    private var winCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(offset == 0 ? "New this week" : "New in this week").textStyle(.section).accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(wins) { win in
                    if win.id != wins.first?.id { Palette.raised.frame(height: 1) }
                    NavigationLink(value: ExerciseLink(exerciseID: win.id)) {
                        HStack(spacing: 12) {
                            ExerciseFigure(exerciseID: win.id, isOnDark: true).frame(width: 64, height: 55)
                            TwoLineLabelOnDark(title: .hyphenated(exerciseName(win.id)), detail: Text(detail(of: win)))
                                .multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                            Text(win.result.gain).textStyle(.numberMedium).foregroundStyle(Palette.card).fixedSize()
                        }
                        .padding(.vertical, 8)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .background(Palette.ink, in: .rect(cornerRadius: Metrics.Radius.card))
        }
    }

    @ViewBuilder
    private var tiles: some View {
        let showsSteps = steps != nil && offset == 0
        if model.settings.showsCardio && (offset == 0 || minutes > 0) || showsSteps {
            HStack(spacing: 8) {
                if model.settings.showsCardio {
                    tile(
                        "Cardio", "\(minutes) min", Text("of \(Self.cardioGoal) min"),
                        filled: min(8, minutes * 8 / Self.cardioGoal), Palette.work)
                }
                if showsSteps, let steps {
                    tile(
                        "Steps", number(steps), Text("a day, goal \(number(Self.stepGoal))"),
                        filled: min(8, steps * 8 / Self.stepGoal), Palette.ink)
                }
            }
        }
    }

    private func tile(_ title: LocalizedStringKey, _ value: String, _ goal: Text, filled: Int, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).textStyle(.caption).foregroundStyle(Palette.quiet)
            Text(value).textStyle(.numberMedium).lineLimit(1).minimumScaleFactor(0.6)
            goal.textStyle(.caption).foregroundStyle(Palette.quiet)
            PlateProgress(filled: filled, total: 8, color: color).padding(.top, 8)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        .accessibilityElement(children: .combine)
    }

    private func number(_ value: Int) -> String {
        value.formatted(.number.locale(AppLanguage.current.locale))
    }

    // MARK: - Texts

    private var period: String {
        guard let first = date(of: 0), let last = date(of: 6) else { return "" }
        if offset == 0 { return localized("This week") }
        if offset == -1 { return localized("Last week") }
        let format = Date.FormatStyle.dateTime.day().month(.abbreviated).locale(AppLanguage.current.locale)
        return "\(first.formatted(format)) – \(last.formatted(format))"
    }

    private var headline: LocalizedStringKey {
        guard model.settings.showsMuscles else {
            return logs.isEmpty ? "Ready when you are" : "\(logs.count) of \(model.plannedPerWeek) workouts"
        }
        if offset < 0 { return logs.isEmpty ? "A quiet week" : "\(logs.count) workouts, \(setCount) sets" }
        return switch WeekBalance.verdict(work) {
        case .nothing: "Ready when you are"
        case .started: "Off to a good start"
        case .upperDone: "Upper body done, legs are open"
        case .lowerDone: "Legs done, upper body is open"
        case .full: "Your week is full"
        }
    }

    private var daysTitle: LocalizedStringKey {
        if offset == 0, minutes == 0 || !model.settings.showsCardio { return "\(logs.count) of \(model.plannedPerWeek) workouts" }
        if minutes == 0 { return "\(logs.count) workouts" }
        return logs.isEmpty ? "\(minutes) minutes of cardio" : "\(logs.count) workouts, \(minutes) minutes of cardio"
    }

    private func detail(of win: Win) -> String {
        if case .heavier = win.result { return localized("New step: \(win.mark.load.formatted)") }
        return moreLabel(win.mark.load, of: ExerciseCatalog.definition(id: win.id))
    }

    /// What the next workout fills up.
    private func missing(on day: TrainingSetup.Day) -> Text {
        let trained = day.slots.compactMap(\.exercise).reduce(into: Set<Muscle>()) { $0.formUnion($1.direct) }
        let work = work
        let names = Muscle.allCases.filter { trained.contains($0) && work[$0] == .open }.prefix(3).map(\.name)
        guard !names.isEmpty else { return Text("\(day.slots.count) exercises") }
        return Text("Still open there: \(names.formatted(.list(type: .and).locale(AppLanguage.current.locale)))")
    }

    // MARK: - Data

    private var minutes: Int { cardio.reduce(0) { $0 + $1.minutes } }
    private var setCount: Int { logs.reduce(0) { $0 + $1.setCount } }

    private var work: [Muscle: MuscleWork] {
        let done = logs.flatMap(\.exercises).flatMap(\.sets).compactMap { ExerciseCatalog.definition(id: $0.exerciseID) }
        return WeekBalance.work(done: MuscleVolume.sets(done.map { ($0, 1) }), planned: model.plannedVolumePerWeek)
    }

    private func date(of index: Int) -> Date? {
        let calendar = Calendar.current
        return calendar.dateInterval(of: .weekOfYear, for: .now)
            .flatMap { calendar.date(byAdding: .day, value: 7 * offset + index, to: $0.start) }
    }

    private func logs(on date: Date) -> [WorkoutLog] {
        logs.filter { Calendar.current.isDate($0.workout.startedAt, inSameDayAs: date) }
    }

    private func cardio(on date: Date) -> [CardioEntry] {
        cardio.filter { Calendar.current.isDate($0.endedAt, inSameDayAs: date) }
    }

    /// A plate stands for an exercise, or for ten minutes of cardio.
    private var columns: [PlateColumns.Column] {
        (0..<7).compactMap { index in
            guard let date = date(of: index) else { return nil }
            let locale = AppLanguage.current.locale
            let exercises = logs(on: date).flatMap(\.exercises).count { !$0.sets.isEmpty }
            let cardio = cardio(on: date).reduce(0) { $0 + ($1.minutes + 9) / 10 }
            return PlateColumns.Column(
                id: index,
                label: String(date.formatted(.dateTime.weekday(.abbreviated).locale(locale)).prefix(2)),
                plates: min(12, exercises), cardio: min(6, cardio), isNow: Calendar.current.isDateInToday(date),
                accessibilityText: "\(date.shortDay), \(localized("\(exercises) exercises"))")
        }
    }

    private func load() {
        defer { isReady = true }
        guard let start = date(of: 0), let end = date(of: 7) else { return }
        logs = model.read { try $0.finishedWorkouts(since: start, until: end) } ?? []
        cardio = (model.read { try $0.cardio(since: start) } ?? []).filter { $0.endedAt < end }
        hasHistory = !logs.isEmpty || !cardio.isEmpty || model.read { try $0.finishedWorkoutCount() } ?? 0 > 0
            || model.lastCardio() != nil
        let withPulse = (model.read { try $0.cardio(limit: 60) } ?? []).compactMap { entry in
            entry.pulse.map { PulseTrend.Session(kind: entry.kind, load: entry.load, pulse: $0) }
        }
        pulse = PulseTrend.change(in: withPulse)
        wins = findWins()
    }

    /// The best result per exercise in this week against the last session before it, on the same machine.
    private func findWins() -> [Win] {
        guard let start = date(of: 0) else { return [] }
        var wins: [Win] = []
        for exercise in logs.flatMap(\.exercises) {
            guard let set = exercise.sets.first, let mark = SessionMark(exercise.sets.map(\.record)) else { continue }
            let result = SessionResult(today: mark, before: SessionMark(model.sets(before: start, like: exercise)))
            guard result.isWin else { continue }
            if let index = wins.firstIndex(where: { $0.id == set.exerciseID }) {
                if wins[index].mark < mark { wins[index] = Win(id: set.exerciseID, mark: mark, result: result) }
            } else {
                wins.append(Win(id: set.exerciseID, mark: mark, result: result))
            }
        }
        func isHeavier(_ win: Win) -> Bool { if case .heavier = win.result { true } else { false } }
        return Array((wins.filter(isHeavier) + wins.filter { !isHeavier($0) }).prefix(4))
    }
}

/// Everything of one day, opened from its column.
private struct DaySheet: View {
    @Environment(\.dismiss) private var dismiss
    let date: Date
    let logs: [WorkoutLog]
    let cardio: [CardioEntry]
    @State private var edited: CardioEntry?

    var body: some View {
        NavigationStack {
            Group {
                if logs.count == 1, let log = logs.first {
                    WorkoutDetail(log: log, cardio: cardio) { edited = $0 }
                } else {
                    ScrollView {
                        VStack(spacing: 8) {
                            ForEach(logs) { log in
                                NavigationLink(value: log) {
                                    // Two on the same day often share a name, so the time tells them apart.
                                    row(Text(log.workout.name), Text("\(log.workout.startedAt.clockTime), \(log.setCount) sets"))
                                }
                            }
                            ForEach(cardio) { entry in
                                Button { edited = entry } label: {
                                    row(Text(entry.kind.name), Text("\(entry.load.summary), \(entry.minutes) min"))
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .padding(Metrics.screenMargin)
                    }
                    .background(Palette.ground)
                    .navigationTitle(date.shortDay)
                    .navigationBarTitleDisplayMode(.inline)
                }
            }
            .navigationDestination(for: WorkoutLog.self) { WorkoutDetail(log: $0) }
            .navigationDestination(for: ExerciseLink.self) { ExercisePage(exerciseID: $0.exerciseID, start: .progress) }
            .toolbar { CloseItem { dismiss() } }
        }
        .fullScreenCover(item: $edited) { entry in
            CardioView(entry: entry) {
                edited = nil
                dismiss()
            }
        }
    }

    private func row(_ title: Text, _ detail: Text) -> some View {
        HStack(spacing: 12) {
            TwoLineLabel(title: title, detail: detail)
            Spacer(minLength: 0)
            Chevron()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .frame(minHeight: Metrics.Height.row)
        .card()
    }
}
