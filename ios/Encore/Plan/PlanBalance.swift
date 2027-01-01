import SwiftUI
import TrainingCore
import TrainingStore

/// Which muscles the plan reaches in a week, and one tap to close a gap.
struct PlanBalance: View {
    @Environment(AppModel.self) private var model
    @State private var muscle: PickedMuscle?

    private struct PickedMuscle: Identifiable {
        let muscle: Muscle
        var id: Muscle { muscle }
    }

    var body: some View {
        let planned = model.plannedVolumePerWeek
        let gaps = WeekBalance.gaps(planned: planned)
        HStack(spacing: 16) {
            MuscleMap(work: WeekBalance.work(planned: planned)).frame(width: 124)
            VStack(alignment: .leading, spacing: 8) {
                TwoLineLabel(title: Text(title(gaps.missing, gaps.little)), detail: Text(detail(gaps.missing, gaps.little)))
                ForEach((gaps.missing + gaps.little).prefix(3), id: \.self) { muscle in
                    Button { self.muscle = PickedMuscle(muscle: muscle) } label: {
                        Label(muscle.name, systemImage: "plus")
                            .textStyle(.headline)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .padding(.horizontal, 12)
                            .frame(minHeight: Metrics.Height.touch)
                            .background(Palette.ground, in: .rect(cornerRadius: Metrics.Radius.control))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Add an exercise for \(muscle.name)"))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(Palette.ink)
        .padding(.vertical, 8)
        .sheet(item: $muscle) { picker(for: $0.muscle) }
    }

    /// The exercise and the training are suggested, so one tap is enough.
    private func picker(for muscle: Muscle) -> some View {
        let days = trainings
        let suggested = PlanGap.day(for: muscle, in: days.map { $0.slots.compactMap(\.exercise) }).map { days[$0] }
        return ExercisePicker(
            title: "Exercise for \(muscle.name)", action: suggested.map { localized("Add to \($0.day.displayName)") }, training: muscle,
            otherDays: days.filter { $0.id != suggested?.id }
        ) { exercise, dayID in
            if let dayID = dayID ?? suggested?.id { add(exercise, to: dayID) }
        }
    }

    /// With fixed weekdays a training without a day is not part of the week, so it closes no gap.
    private var trainings: [TrainingSetup.Day] {
        model.setup.days.filter { !$0.day.isRest && (!model.setup.hasFixedDays || $0.day.weekdays != 0) }
    }

    private func add(_ exercise: ExerciseDefinition, to dayID: UUID) {
        model.save { try $0.add(PlanSlot(planDayID: dayID, exerciseID: exercise.id, reps: RepLevel.usual(for: exercise).range)) }
    }

    private func names(_ muscles: [Muscle]) -> String {
        muscles.map(\.name).formatted(.list(type: .and).locale(AppLanguage.current.locale))
    }

    private func title(_ missing: [Muscle], _ little: [Muscle]) -> String {
        if missing.count > 3 { return localized("\(missing.count) muscles are missing") }
        if !missing.isEmpty { return localized("Missing: \(names(missing))") }
        return little.isEmpty ? localized("Every muscle gets enough") : localized("Every muscle is in")
    }

    private func detail(_ missing: [Muscle], _ little: [Muscle]) -> String {
        if little.isEmpty { return missing.isEmpty ? localized("At least four sets a week each.") : localized("The rest gets enough.") }
        return little.count > 3 ? localized("\(little.count) get little.") : localized("Little for: \(names(little)).")
    }
}
