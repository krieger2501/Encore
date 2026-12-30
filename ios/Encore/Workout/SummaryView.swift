import SwiftUI
import TrainingCore
import TrainingStore

/// What a workout achieved, compared with the last time on the same machines.
struct WorkoutSummary {
    struct Item: Identifiable {
        let id: UUID
        let name: String
        let exercise: ExerciseDefinition?
        let mark: SessionMark
        /// "40 × 8, 7"
        let performance: String
        let result: SessionResult
        /// What the next workout suggests, if that is known already.
        let next: SessionPlanner.Session?
    }

    let name: String
    let minutes: Int
    let sets: Int
    /// Loads times repetitions, with body weight where it counts.
    let moved: Weight
    /// Wins first, otherwise in training order.
    let items: [Item]
    /// Exercises that are not part of the plan.
    let extras: [WorkoutSlot]
    /// While getting leaner, the same again counts too.
    let countsHeld: Bool
    /// Lighter than at the start of the goal, if that is worth a word.
    let lighterBy: Weight?

    var isEmpty: Bool { items.isEmpty }
    var wins: [Item] { items.filter { isWin($0) } }
    var isFirstTime: Bool { items.allSatisfy { $0.result == .first } }

    func isWin(_ item: Item) -> Bool { item.result.isWin(countsHeld: countsHeld) }

    /// - Parameters:
    ///   - history: Sessions before this one.
    ///   - next: The suggestion that follows from this session. It has to be saved already.
    init(
        log: WorkoutLog, minutes: Int, bodyWeight: Weight, history: [WorkoutLog.Exercise.ID: SessionMark],
        countsHeld: Bool = false, lighterBy: Weight? = nil,
        next: (WorkoutLog.Exercise) -> SessionPlanner.Session?
    ) {
        name = log.workout.name
        (self.countsHeld, self.lighterBy) = (countsHeld, lighterBy)
        self.minutes = minutes
        let done = log.exercises.filter { !$0.sets.isEmpty }
        sets = done.reduce(0) { $0 + $1.sets.count }
        moved = done.flatMap(\.sets).reduce(.zero) { sum, set in
            guard let exercise = ExerciseCatalog.definition(id: set.exerciseID) else { return sum + set.load * set.reps }
            // Seconds are not repetitions.
            return exercise.isTimed ? sum : sum + (set.load + exercise.bodyLoad(of: bodyWeight)) * set.reps
        }
        let items = done.compactMap { exercise -> Item? in
            guard let mark = SessionMark(exercise.sets.map(\.record)) else { return nil }
            return Item(
                id: exercise.id, name: exerciseName(exercise.sets[0].exerciseID),
                exercise: ExerciseCatalog.definition(id: exercise.sets[0].exerciseID), mark: mark,
                performance: Self.performance(of: exercise.sets, mark), result: SessionResult(today: mark, before: history[exercise.id]), next: next(exercise))
        }
        extras = done.map(\.slot).filter(\.isExtra)
        self.items = items.filter { $0.result.isWin(countsHeld: countsHeld) }
            + items.filter { !$0.result.isWin(countsHeld: countsHeld) }
    }

    /// Repetitions at the heaviest load. Body weight alone needs no number.
    private static func performance(of sets: [SetEntry], _ mark: SessionMark) -> String {
        setLabel(
            mark.load, counts: sets.filter { $0.load == mark.load }.map(\.reps), of: ExerciseCatalog.definition(id: sets[0].exerciseID))
    }
}

struct SummaryView: View {
    let summary: WorkoutSummary
    /// Goals that were reached today.
    var goals: [Goal] = []
    /// What the rhythm brings after this workout.
    let upNext: TrainingSetup.Day?
    /// The day of the plan that was trained.
    var planDayID: UUID?
    /// Done without a plan. It can become a day of it.
    var freeWorkout: WorkoutLog?
    /// Offers cardio right after lifting.
    let onCardio: (() -> Void)?
    let onClose: () -> Void

    @Environment(AppModel.self) private var model
    /// Extra exercises the user has decided about.
    @State private var answered: Set<WorkoutSlot.ID> = []
    @State private var hasDecidedDay = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(caption).textStyle(.headline)
                    Text(headline)
                        .textStyle(.display)
                        .lineLimit(2)
                        .minimumScaleFactor(0.5)
                        .accessibilityAddTraits(.isHeader)
                }
                LoadedBar(results: summary.items.map(\.result), countsHeld: summary.countsHeld).padding(.horizontal, -Metrics.screenMargin)
                ForEach(goals) { goal in
                    HStack(spacing: 16) {
                        Disc(value: goal.load.number, unit: WeightUnit.current.label, isEarned: true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Goal reached").textStyle(.section)
                            Text.hyphenated(exerciseName(goal.exerciseID)).textStyle(.body)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
                StatRow(stats: stats)
                VStack(spacing: 0) {
                    ForEach(summary.items) { item in
                        if item.id != summary.items.first?.id { Palette.raised.frame(height: 1) }
                        ResultRow(item: item, isWin: summary.isWin(item), lighterBy: summary.lighterBy)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 4)
                .background(Palette.ink, in: .rect(cornerRadius: Metrics.Radius.card))
                ForEach(planDayID == nil ? [] : summary.extras.filter { !answered.contains($0.id) }) { extra($0) }
                if let freeWorkout, !hasDecidedDay { newDay(freeWorkout) }
                if let upNext { nextDay(upNext) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Metrics.screenMargin)
        }
        .scrollIndicators(.hidden)
        .foregroundStyle(Palette.ink)
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: 8) {
                if let onCardio {
                    Button("Cardio", action: onCardio).buttonStyle(.outlined).frame(width: 128)
                }
                Button("Done", action: onClose).buttonStyle(.quiet)
            }
            .padding(.horizontal, Metrics.screenMargin)
            .padding(.vertical, 12)
            .background(Palette.pin)
        }
        .background(Palette.pin)
        .sensoryFeedback(.success, trigger: summary.wins.count, condition: { _, new in new > 0 })
    }

    private func extra(_ slot: WorkoutSlot) -> some View {
        planQuestion(Text("\(slot.name) was new today. Every time from now on?")) { answered.insert(slot.id) } onKeep: { keep(slot) }
    }

    private func newDay(_ log: WorkoutLog) -> some View {
        planQuestion(Text("Do you want to do this more often?"), detail: Text("It becomes a day of its own in your plan.")) {
            hasDecidedDay = true
        } onKeep: {
            let number = model.setup.days.count { !$0.day.isRest } + 1
            if model.save({ _ = try $0.addDay(named: localized("Day \(number)"), from: log) }) { hasDecidedDay = true }
        }
    }

    private func planQuestion(_ title: Text, detail: Text? = nil, onDrop: @escaping () -> Void, onKeep: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                title.textStyle(.headline)
                if let detail { detail.textStyle(.caption).foregroundStyle(Palette.steel) }
            }
            HStack(spacing: 8) {
                Button(action: onDrop) {
                    Text("Only today").frame(maxWidth: .infinity).darkChip()
                }
                Button(action: onKeep) {
                    Text("Into the plan").frame(maxWidth: .infinity).darkChip(isOn: true)
                }
            }
            .buttonStyle(.plain)
        }
        .foregroundStyle(Palette.card)
        .padding(16)
        .background(Palette.ink, in: .rect(cornerRadius: Metrics.Radius.card))
    }

    private func keep(_ slot: WorkoutSlot) {
        guard let planDayID else { return }
        let planned = PlanSlot(
            planDayID: planDayID, exerciseID: slot.exerciseID, sets: slot.sets, reps: slot.minReps...slot.maxReps)
        if model.save({ try $0.add(planned) }) { answered.insert(slot.id) }
    }

    private func nextDay(_ day: TrainingSetup.Day) -> some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Up next").textStyle(.caption)
                Text(day.day.displayName).textStyle(.section)
                Text(day.day.isRest ? "Your muscles grow then." : "Tomorrow or whenever it suits you").textStyle(.caption)
            }
            Spacer(minLength: 0)
            if let first = day.slots.first {
                ExerciseFigure(exerciseID: first.exerciseID, isOnYellow: true).frame(width: 112, height: 88)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var caption: String {
        guard let aim = model.aim else { return summary.name }
        if summary.lighterBy != nil, !summary.wins.isEmpty { return summary.name + ", " + localized("\(summary.wins.count) wins") }
        return localized("\(summary.name), \(aim.phase.name) week \(min(model.week(of: aim), aim.weeks))")
    }

    private var headline: LocalizedStringKey {
        if summary.lighterBy != nil, summary.wins.contains(where: { $0.result == .held }) {
            return "Lighter at the same strength"
        }
        if !summary.wins.isEmpty { return "\(summary.wins.count) wins today" }
        return summary.isFirstTime ? "Strong start" : "Good work"
    }

    private var stats: [Stat] {
        var stats = [Stat("\(summary.sets)", summary.sets == 1 ? "Set" : "Sets")]
        if summary.moved > .zero { stats.append(Stat(tonnesLabel(summary.moved.kilograms), "moved")) }
        return stats + [Stat("\(summary.minutes)", summary.minutes == 1 ? "minute" : "minutes")]
    }
}

private struct ResultRow: View {
    let item: WorkoutSummary.Item
    let isWin: Bool
    let lighterBy: Weight?

    var body: some View {
        HStack(spacing: 12) {
            TwoLineLabelOnDark(title: .hyphenated(item.name), detail: Text(detail))
            Spacer(minLength: 0)
            Text(value)
                .textStyle(isWin ? .numberMedium : .number)
                .foregroundStyle(isWin ? Palette.card : Palette.steel)
                .fixedSize()
        }
        .padding(.vertical, 8)
        .frame(minHeight: Metrics.Height.touch)
        .accessibilityElement(children: .combine)
    }

    private var value: String {
        item.result.isWin ? item.result.gain : item.performance
    }

    private var detail: String {
        switch item.result {
        case .heavier: localized("New step: \(item.mark.load.formatted)")
        case .moreReps: moreLabel(item.mark.load, of: item.exercise)
        case .held where isWin: lighterBy.map { localized("Held, at \($0.oneDecimal + " " + WeightUnit.current.label) less") } ?? localized("Held")
        case .first, .held, .below: nextTime
        }
    }

    private var nextTime: String {
        switch item.next?.reason {
        case .heavier: localized("Next time \(item.next?.load.formatted ?? "")")
        case .moreReps where item.exercise?.isTimed == true: localized("Next time a bit longer")
        case .moreReps: localized("Next time one more rep")
        case .allSets: localized("Next time with every set")
        case .onceMore: localized("Next time the same once more")
        case .lighter: localized("Next time one step lighter")
        case .afterBreak, .firstTime, .lastTime, nil: item.result == .held ? localized("Held") : localized("Saved")
        }
    }
}
