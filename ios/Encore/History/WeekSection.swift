import SwiftUI
import TrainingCore
import TrainingStore

/// The last seven days: sessions, sets per muscle and the latest workouts.
struct WeekSection: View {
    @Environment(AppModel.self) private var model
    let onImport: () -> Void
    @State private var week: [WorkoutLog] = []
    @State private var recent: [WorkoutLog] = []
    @State private var cardio: [CardioEntry] = []
    @State private var shown: WorkoutLog?
    @State private var steps: Int?
    @State private var pulse: PulseTrend.Change?
    @State private var isReady = false

    var body: some View {
        // Not a `Group`: an empty one would never appear and therefore never load.
        VStack(alignment: .leading, spacing: 0) {
            if isReady, recent.isEmpty, cardio.isEmpty {
                EmptyHistory(onImport: onImport)
            } else if isReady {
                VStack(alignment: .leading, spacing: 24) {
                    sessions
                    if model.showsCardio {
                        CardioIdea(missing: Self.cardioGoal - cardio.reduce(0) { $0 + $1.minutes })
                        if let pulse, pulse.now < pulse.before { PulseCard(change: pulse) }
                    }
                    if model.showsMuscles, !muscles.isEmpty { volume }
                    if model.showsCardio, !cardio.isEmpty { CardioWeek(entries: cardio) }
                    if !recent.isEmpty { latest }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .task(id: model.revision) { load() }
        .task {
            guard model.usesHealth else { return }
            steps = await Health.dailySteps()
            await model.readPulse()
        }
        .sheet(item: $shown) { WorkoutDetail(log: $0) }
    }

    /// Minutes per week. The WHO recommends at least 150 minutes of moderate activity.
    private static let cardioGoal = 150
    /// Per day. Most of the benefit is reached around here.
    private static let stepGoal = 8000

    private var sessions: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text(headline).textStyle(.title).accessibilityAddTraits(.isHeader)
                Text("In the last seven days").textStyle(.body).foregroundStyle(Palette.quiet)
            }
            HStack(alignment: .bottom, spacing: 16) {
                WeekStack(
                    title: "Strength", value: "\(week.count)", goal: Text("of \(planned) workouts"),
                    plates: max(planned, week.count), filled: week.count, color: Palette.ink)
                if model.showsCardio {
                    let minutes = cardio.reduce(0) { $0 + $1.minutes }
                    WeekStack(
                        title: "Cardio", value: "\(minutes) min", goal: Text("of \(Self.cardioGoal) min"), plates: 8,
                        filled: min(8, minutes * 8 / Self.cardioGoal), color: Palette.work)
                }
                if let steps {
                    WeekStack(
                        title: "Steps", value: steps.formatted(.number.locale(AppLanguage.current.locale)),
                        goal: Text("a day, goal \(Self.stepGoal.formatted(.number.locale(AppLanguage.current.locale)))"),
                        plates: 8, filled: min(8, steps * 8 / Self.stepGoal), color: Palette.ink)
                }
            }
        }
    }

    private var headline: LocalizedStringKey {
        let minutes = cardio.reduce(0) { $0 + $1.minutes }
        if week.isEmpty, minutes == 0 { return "Nothing yet this week" }
        let isStrong = week.count >= planned
        guard model.showsCardio else { return isStrong ? "Your week is full" : "\(week.count) of \(planned) workouts" }
        let isFit = minutes >= Self.cardioGoal
        return switch (isStrong, isFit) {
        case (true, true): "Your week is full"
        case (true, false): "Strength is done, cardio is open"
        case (false, true): "Cardio is done, strength is open"
        case (false, false): "Off to a good start"
        }
    }

    private var volume: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Sets per muscle").textStyle(.section).accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(muscles, id: \.muscle) { item in
                    if item.muscle != muscles.first?.muscle { Divider() }
                    HStack(spacing: 12) {
                        Text(item.muscle.name).textStyle(.headline)
                        Spacer(minLength: 0)
                        Text(item.sets.formatted(
                            .number.precision(.fractionLength(0...1)).locale(AppLanguage.current.locale)))
                            .textStyle(.number)
                    }
                    .frame(minHeight: Metrics.Height.touch)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .card()
            Hint(text: Text("Muscles that only help count half."))
        }
    }

    private var latest: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Latest workouts").textStyle(.section).accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(recent) { log in
                    if log.id != recent.first?.id { Divider() }
                    Button { shown = log } label: {
                        HStack(spacing: 12) {
                            TwoLineLabel(
                                title: Text(log.workout.name),
                                detail: Text("\(log.workout.startedAt.shortDay), \(log.setCount) sets"))
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").textStyle(.caption).foregroundStyle(Palette.darkSteel)
                        }
                        .frame(minHeight: Metrics.Height.row)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .card()
        }
    }

    /// Training days that fit into seven days of the rhythm.
    private var planned: Int {
        let days = model.setup.days
        guard !days.isEmpty else { return 1 }
        return max(1, days.count { !$0.day.isRest } * 7 / days.count)
    }

    private var muscles: [(muscle: Muscle, sets: Double)] {
        let done = week.flatMap(\.exercises).flatMap(\.sets).compactMap { ExerciseCatalog.definition(id: $0.exerciseID) }
        let volume = MuscleVolume.sets(done.map { ($0, 1) })
        return Muscle.allCases.compactMap { muscle in volume[muscle].map { (muscle, $0) } }.sorted { $0.sets > $1.sets }
    }

    private func load() {
        let start = Calendar.current.date(byAdding: .day, value: -6, to: Calendar.current.startOfDay(for: .now))
        week = model.read { try $0.finishedWorkouts(since: start) } ?? []
        recent = model.read { try $0.finishedWorkouts(limit: 20) } ?? []
        cardio = model.read { try $0.cardio(since: start) } ?? []
        let withPulse = (model.read { try $0.cardio(limit: 60) } ?? []).compactMap { entry in
            entry.pulse.map { PulseTrend.Session(kind: entry.kind, load: entry.load, pulse: $0) }
        }
        pulse = PulseTrend.change(in: withPulse)
        isReady = true
    }
}

/// A small weight stack that fills up during the week.
private struct WeekStack: View {
    let title: LocalizedStringKey
    let value: String
    let goal: Text
    let plates: Int
    let filled: Int
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 4) {
                ForEach(0..<plates, id: \.self) { index in
                    RoundedRectangle(cornerRadius: Metrics.Radius.plate)
                        .fill(index >= plates - filled ? color : Palette.steel)
                }
            }
            .frame(height: 132)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).textStyle(.headline)
                Text(value).textStyle(.numberMedium)
                goal.textStyle(.caption).foregroundStyle(Palette.quiet)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

extension WorkoutLog {
    var setCount: Int { exercises.reduce(0) { $0 + $1.sets.count } }
}

/// One finished workout with every set.
struct WorkoutDetail: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let log: WorkoutLog
    @State private var isConfirmingRemoval = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(log.exercises.filter { !$0.sets.isEmpty }) { exercise in
                        TwoLineLabel(title: Text(exerciseName(exercise.sets[0].exerciseID)), detail: Text(sets(of: exercise)))
                    }
                } header: {
                    Text(log.workout.startedAt.shortDay)
                }
                Section {
                    Button("Delete workout", systemImage: "trash", role: .destructive) { isConfirmingRemoval = true }
                        .textStyle(.headline)
                }
            }
            .groundedList()
            .navigationTitle(log.workout.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
            }
            .confirmationDialog("Delete this workout?", isPresented: $isConfirmingRemoval, titleVisibility: .visible) {
                Button("Delete workout", role: .destructive) {
                    if model.save({ try $0.discard(log.workout) }) {
                        model.deleted(log.id)
                        dismiss()
                    }
                }
            } message: {
                Text("Its sets no longer count for your next weights.")
            }
        }
    }

    private func sets(of exercise: WorkoutLog.Exercise) -> String {
        exercise.sets.map { "\($0.load.number) × \($0.reps)" }.joined(separator: ", ")
    }
}
