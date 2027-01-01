import SwiftUI
import TrainingCore

/// Only the machines that the plan needs. Everything else can wait until somebody stands in front of it.
struct PlanMachinesStep: View {
    @Binding var draft: SetupDraft
    let planned: [PlannedMachine]

    var body: some View {
        StepHeader(title: "Is something missing here?", text: "Your plan needs these. Tap what this gym does not have.")
        VStack(spacing: 0) {
            ForEach(planned) { machine in
                if machine.id != planned.first?.id { Divider() }
                row(machine)
            }
        }
        .card()
    }

    private func row(_ machine: PlannedMachine) -> some View {
        let isHere = draft.has(machine)
        return Button {
            animate(Motion.quick) { draft.toggle(machine) }
        } label: {
            HStack(spacing: 12) {
                ExerciseFigure(exerciseID: machine.exercise.id).frame(width: 60, height: 52).opacity(isHere ? 1 : 0.4)
                TwoLineLabel(title: .hyphenated(machine.name), detail: Text(detail(of: machine, isHere: isHere)))
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: isHere ? "checkmark" : "xmark").textStyle(.headline).accessibilityHidden(true)
            }
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .frame(minHeight: Metrics.Height.row)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isHere ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("planned-\(machine.id)")
    }

    private func detail(of machine: PlannedMachine, isHere: Bool) -> String {
        if isHere { return localized("It is here") }
        guard let other = substitutes[machine.id] else { return localized("Not here") }
        return localized("Instead: \(other.localizedName)")
    }

    /// Two missing machines never get the same substitute.
    private var substitutes: [String: ExerciseDefinition] {
        var taken = Set(planned.map(\.exercise.id))
        var result: [String: ExerciseDefinition] = [:]
        for machine in planned where !draft.has(machine) {
            let other = ExerciseCatalog.substitute(for: machine.exercise, excluding: taken) { exercise in
                guard exercise.needsMachine else { return exercise.equipment != .smith || draft.hasSmithMachine }
                return Station.station(for: exercise.id).map { draft.stationIDs.contains($0.id) } ?? false
            }
            guard let other else { continue }
            taken.insert(other.id)
            result[machine.id] = other
        }
        return result
    }
}
