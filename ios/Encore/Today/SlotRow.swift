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
        let isStalled = !needsMachine && model.isStalled(slot.exerciseID, on: machine)
        Button { open(isStalled: isStalled) } label: {
            HStack(spacing: 12) {
                ExerciseFigure(exerciseID: slot.exerciseID).frame(width: 60, height: 52)
                TwoLineLabel(
                    title: .hyphenated(slot.name), detail: Text(isStalled ? localized("On a plateau, tap for ideas") : detail(next)))
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(next.flatMap(load(of:)) ?? target).textStyle(.number).fixedSize()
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
            case .page: ExerciseSheet(exerciseID: slot.exerciseID, machineID: machine?.id)
            }
        }
        .fullScreenCover(isPresented: $isShowingStall) { StallView(slot: slot, machine: machine) }
    }

    private func open(isStalled: Bool) {
        guard let exercise = slot.exercise else { return }
        if let gym, needsMachine {
            opened = .newMachine(NewMachine(gym: gym, exercise: exercise))
        } else if isStalled {
            isShowingStall = true
        } else {
            opened = .page
        }
    }

    // MARK: - What it says

    private var machine: Machine? { gym.flatMap { model.setup.machines(for: slot.exerciseID, in: $0.id).first } }

    private var needsMachine: Bool { gym != nil && slot.exercise?.needsMachine == true && machine == nil }

    private var target: String {
        var slot = slot
        slot.sets = model.setsToday(of: slot)
        return slot.target
    }

    /// Only with a history. A guess would look like a recommendation.
    private var nextSession: SessionPlanner.Session? {
        guard let gym, let exercise = slot.exercise, !needsMachine else { return nil }
        let session = model.nextSession(
            of: exercise, on: machine, in: gym, sets: model.setsToday(of: slot), reps: slot.minReps...slot.maxReps)
        return session.reason == .firstTime ? nil : session
    }

    private func load(of session: SessionPlanner.Session) -> String? {
        slot.exercise.map { exercise in
            // Without any weight the repetitions or seconds say more than a zero.
            if exercise.movesBodyWeight, session.load == .zero, let reps = session.reps.first {
                return setLabel(SetRecord(load: .zero, reps: reps), of: exercise)
            }
            return exercise.label(for: session.load, in: model.unit(of: exercise, on: machine, in: gym))
        }
    }

    private func detail(_ next: SessionPlanner.Session?) -> String {
        if needsMachine { return localized("No machine here yet") }
        if let next { return "\(target), \(next.reason.explanation.lowercasedFirst)" }
        guard let exercise = slot.exercise else { return "" }
        guard let machine else { return exercise.equipment.name }
        let ownName = machine.name == slot.name ? exercise.equipment.name : machine.name
        return machine.setup.isEmpty ? ownName : "\(ownName), \(machine.setup)"
    }
}
