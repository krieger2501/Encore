import SwiftUI
import TrainingCore
import TrainingStore

/// "in about 6 weeks"
func goalForecastLabel(_ weeks: Int?) -> String {
    guard let weeks else { return localized("Keep going, then Encore can say when") }
    return weeks < 9 ? localized("At your pace in about \(weeks) weeks") : localized("At your pace in about \((weeks + 2) / 4) months")
}

/// Picks a weight to reach, with an honest guess when that could be.
struct GoalEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let exerciseID: String
    let machineID: UUID?
    let last: ExerciseSession?
    /// The goal so far, open or reached.
    let goal: Goal?
    let forecast: (Weight, Int) -> Int?

    @State private var load = Weight.zero
    @State private var reps = 5

    private var definition: ExerciseDefinition? { ExerciseCatalog.definition(id: exerciseID) }
    private var machine: Machine? { model.setup.machines.first { $0.id == machineID } }
    private var isTimed: Bool { definition?.isTimed == true }
    private var isOpen: Bool { goal != nil && goal?.reachedAt == nil }

    private var ladder: LoadLadder? {
        guard let definition, let gym = model.setup.gyms.first(where: { $0.id == machine?.gymID }) ?? model.currentGym else { return nil }
        return Loading(exercise: definition, machine: machine, equipment: gym.equipment).ladder
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Button { dismiss() } label: { Text("Cancel").chip() }.buttonStyle(.plain)
                Spacer(minLength: 0)
                if isOpen, let goal {
                    Button("Remove goal", role: .destructive) { if model.save({ try $0.delete(goal) }) { dismiss() } }
                        .textStyle(.headline)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("What do you want to lift?").textStyle(.title).accessibilityAddTraits(.isHeader)
                Text(exerciseName(exerciseID)).textStyle(.body).foregroundStyle(Palette.quiet)
            }
            Disc(value: load.number, unit: WeightUnit.current.label, isEarned: true, size: 168).frame(maxWidth: .infinity)
            stepper(
                Text(definition?.label(for: load) ?? load.formatted), less: { load = ladder?.previous(before: load) ?? load },
                more: { load = ladder?.next(after: load) ?? load }, lessLabel: Text("Lighter"), moreLabel: Text("Heavier"))
            stepper(
                Text(verbatim: "\(reps) \(definition?.countUnit ?? localized("reps"))"),
                less: { reps = definition?.count(before: reps) ?? max(1, reps - 1) }, more: { reps = definition?.count(after: reps) ?? reps + 1 },
                lessLabel: isTimed ? Text("Shorter") : Text("One rep less"), moreLabel: isTimed ? Text("Longer") : Text("One rep more"))
            Text(isTooEasy ? localized("You can do that already. Aim a bit higher.") : goalForecastLabel(forecast(load, reps)))
                .textStyle(.body)
                .foregroundStyle(Palette.quiet)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
            Spacer(minLength: 0)
            Button("Set goal", action: save).buttonStyle(.primary).disabled(isTooEasy)
        }
        .foregroundStyle(Palette.ink)
        .padding(.horizontal, Metrics.screenMargin)
        .padding(.vertical, 16)
        .background(Palette.ground)
        .sensoryFeedback(.selection, trigger: load)
        .onAppear(perform: prepare)
    }

    private func stepper(
        _ value: Text, less: @escaping () -> Void, more: @escaping () -> Void, lessLabel: Text, moreLabel: Text
    ) -> some View {
        HStack {
            RoundStepButton(systemImage: "minus", label: lessLabel, isOnDark: false, action: less)
            value.textStyle(.numberMedium).contentTransition(.numericText()).frame(maxWidth: .infinity)
            RoundStepButton(systemImage: "plus", label: moreLabel, isOnDark: false, action: more)
        }
    }

    private var isTooEasy: Bool {
        last?.sets.contains { $0.load >= load && $0.reps >= reps } == true
    }

    /// Starts with a round number a little above the last session.
    private func prepare() {
        guard load == .zero else { return }
        if isOpen, let goal { return (load, reps) = (goal.load, goal.reps) }
        let best = last?.sets.map(\.load).max() ?? .zero
        if isTimed {
            // Half a minute more is a good while of holding.
            let longest = last?.sets.map(\.reps).max() ?? HoldAdvisor.first
            return (load, reps) = (best, min(HoldAdvisor.longest, (longest + 30) / 10 * 10))
        }
        let wish = Weight.kilograms(((best.kilograms * 1.15 + 5) / 10).rounded(.up) * 10)
        load = ladder?.closest(notAbove: wish).flatMap { $0 > best ? $0 : nil } ?? ladder?.next(after: best) ?? wish
    }

    private func save() {
        let start = last?.sets.map { model.strength(of: exerciseID, $0) }.max() ?? 0
        let new = Goal(
            id: isOpen ? goal?.id ?? UUID() : UUID(), exerciseID: exerciseID, machineID: machineID, load: load, reps: reps,
            startStrength: isOpen ? goal?.startStrength ?? start : start)
        if model.save({ try $0.save(new) }) { dismiss() }
    }
}
