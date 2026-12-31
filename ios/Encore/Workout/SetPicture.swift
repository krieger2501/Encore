import SwiftUI
import TrainingCore

/// Shows what to set up: the pin in the stack, the plates on the bar, the dumbbell, or the time that runs.
struct SetPicture: View {
    let session: SetSession
    let onInfo: () -> Void

    var body: some View {
        let loading = session.loading
        if case .holds(let hold) = session.phase {
            HoldClock(hold: hold, goal: session.reps)
        } else {
            switch loading.kind {
            case .stack(let addOn): stack(loading, addOn)
            case .dumbbells:
                fitted {
                    DumbbellPicker(
                        loads: loading.plates.loads, unit: loading.unit, selection: plate, last: session.lastLoad, isCompact: $0)
                        .allowsHitTesting(canChange)
                }
            case .plates(let load): plates(load)
            case .bodyWeight:
                fitted {
                    BodyWeightPicker(
                        exerciseID: session.definition.id, load: plate, isCompact: $0, canChange: canChange, onInfo: onInfo)
                }
            }
        }
    }

    private var canChange: Bool { session.warmUp == nil && session.phase != .finished }

    /// While warming up, the pin shows the light set. The real one is not touched.
    private var plate: Binding<Weight> {
        Binding { session.warmUp?.load ?? session.plate } set: { session.pick(plate: $0) }
    }

    private func stack(_ loading: Loading, _ addOn: Weight?) -> some View {
        HStack(spacing: 20) {
            StackPicker(loads: loading.plates.loads, unit: loading.unit, selection: plate, last: session.lastLoad).allowsHitTesting(canChange)
            VStack(spacing: 12) {
                InfoFigure(exerciseID: session.definition.id, action: onInfo)
                    .frame(maxWidth: InfoFigure.size.width, maxHeight: InfoFigure.size.height)
                if let addOn {
                    Button(action: session.toggleAddOn) {
                        Text("Extra \(addOn.formatted(in: loading.unit))").chip(isOn: session.hasAddOn)
                    }
                    .buttonStyle(.plain)
                    .disabled(!canChange)
                    .accessibilityAddTraits(session.hasAddOn ? .isSelected : [])
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func plates(_ load: Loading.PlateLoad) -> some View {
        let stages = load.stages(for: session.plate)
        let stage: Int? = if case .warmsUp(let stage) = session.phase { stage } else { nil }
        let shown = stage.map { min($0, stages.count - 1) } ?? stages.count - 1
        return fitted { isCompact in
            BarbellPicture(
                load: load, stages: stages, shown: shown,
                firstNew: !session.exercise.sets.isEmpty ? nil : session.isWarm || stage != nil ? shown : 0, isCompact: isCompact
            ) { InfoFigure(exerciseID: session.definition.id, scale: isCompact ? 0.75 : 1.075, action: onInfo) }
        }
    }

    /// On a small screen the picture gets smaller, the controls never do.
    private func fitted(@ViewBuilder _ picture: (_ isCompact: Bool) -> some View) -> some View {
        ViewThatFits(in: .vertical) {
            picture(false)
            picture(true)
            ScrollView { picture(true) }.scrollIndicators(.hidden)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
