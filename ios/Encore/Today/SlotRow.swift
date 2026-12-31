import SwiftUI
import TrainingCore
import TrainingStore

/// One exercise of today: what to lift and why. A tap opens whatever helps most with it.
struct SlotRow: View {
    /// What a tap opens.
    private enum Target: Identifiable {
        case newMachine(NewMachine)
        case page

        var id: String {
            switch self {
            case .newMachine: "machine"
            case .page: "page"
            }
        }
    }

    @Environment(AppModel.self) private var model
    let slot: PlanSlot
    let gym: Gym?

    @State private var opened: Target?
    @State private var isShowingStall = false

    var body: some View {
        let next = nextSession
        let isStalled = !needsMachine && replacement == nil && model.isStalled(today.exerciseID, on: machine)
        Button { open(isStalled: isStalled) } label: {
            HStack(spacing: 12) {
                ExerciseFigure(exerciseID: today.exerciseID).frame(width: 60, height: 52)
                TwoLineLabel(
                    title: .hyphenated(today.name), detail: Text(isStalled ? localized("On a plateau, tap for ideas") : detail(next)))
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let load = next.flatMap(load(of:)) {
                    Text(load).textStyle(.number).fixedSize()
                } else if gym != nil {
                    Text("New").textStyle(.headline).foregroundStyle(Palette.quiet).fixedSize()
                }
            }
            .foregroundStyle(Palette.ink)
            .padding(.vertical, 8)
            .frame(minHeight: Metrics.Height.row)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .sheet(item: $opened) { opened in
            switch opened {
            case .newMachine(let new): MachineEditor(gym: new.gym, exercise: new.exercise)
            case .page: ExerciseSheet(exerciseID: today.exerciseID, machineID: machine?.id)
            }
        }
        .fullScreenCover(isPresented: $isShowingStall) { StallView(slot: today, machine: machine) }
    }

    private func open(isStalled: Bool) {
        guard let exercise = today.exercise else { return }
        if let gym, needsMachine {
            opened = .newMachine(NewMachine(gym: gym, exercise: exercise))
        } else if isStalled {
            isShowingStall = true
        } else {
            opened = .page
        }
    }

    // MARK: - What it says

    /// The planned exercise, or the one that takes its place because this gym does not have the machine.
    private var today: PlanSlot {
        var today = slot
        if let replacement { today.exerciseID = replacement.id }
        return today
    }

    private var replacement: ExerciseDefinition? {
        gym.flatMap { model.replacement(for: slot.exerciseID, in: $0.id) }
    }

    private var machine: Machine? { gym.flatMap { model.setup.machines(for: today.exerciseID, in: $0.id).first } }

    private var needsMachine: Bool { gym != nil && today.exercise?.needsMachine == true && machine == nil }

    /// With the number of sets for the next workout.
    private var planned: PlanSlot {
        var today = today
        today.sets = model.setsToday(of: today)
        return today
    }

    /// Only with a history. A guess would look like a recommendation.
    private var nextSession: SessionPlanner.Session? {
        guard let gym, let exercise = today.exercise, !needsMachine else { return nil }
        let session = model.nextSession(
            of: exercise, on: machine, in: gym, sets: planned.sets, reps: today.minReps...today.maxReps)
        return session.reason == .firstTime ? nil : session
    }

    private func load(of session: SessionPlanner.Session) -> String? {
        today.exercise.map { exercise in
            // Without any weight the repetitions or seconds say more than a zero.
            if exercise.movesBodyWeight, session.load == .zero, let reps = session.reps.first {
                return setLabel(SetRecord(load: .zero, reps: reps), of: exercise)
            }
            return exercise.label(for: session.load, in: model.unit(of: exercise, on: machine, in: gym))
        }
    }

    private func detail(_ next: SessionPlanner.Session?) -> String {
        if needsMachine { return localized("No machine here yet") }
        if replacement != nil { return localized("Instead of \(slot.name), which is not here") }
        if let next { return "\(planned.target), \(next.reason.explanation.lowercasedFirst)" }
        // Nobody knows how to read "2 × 8–12" on the first day.
        return planned.targetInWords
    }
}
