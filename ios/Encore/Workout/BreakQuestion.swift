import SwiftUI
import TrainingCore
import TrainingStore

/// After ten days without any training: a step lighter, or as before? One answer for all exercises.
struct BreakQuestion: View {
    let session: SetSession
    let comeback: Comeback

    var body: some View {
        TrainingQuestion(
            title: localized("How do you want to start again?"),
            detail: localized("Your last training was \(AppModel.days(since: comeback.lastTrainedAt)) days ago. The answer counts for all exercises.")
        ) {
            picture
        } answers: {
            Button("As before") { session.comeBack(comeback, lighter: false) }.buttonStyle(.outlinedOnDark).frame(width: Metrics.menuWidth)
            Button("A bit lighter") { session.comeBack(comeback, lighter: true) }.buttonStyle(.training)
        }
    }

    @ViewBuilder
    private var picture: some View {
        let (lighter, before) = (session.plan?.load ?? .zero, session.sessionAsBefore.load)
        if lighter == before {
            ExerciseFigure(exerciseID: session.definition.id, isOnDark: true, isMoving: true)
        } else {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(steps(around: lighter, before), id: \.self) { load in
                    HStack(spacing: 0) {
                        Text(load.number(in: session.loading.unit))
                            .textStyle(.plate)
                            .frame(width: Metrics.Stack.plateWidth, height: Metrics.Height.touch)
                            .background(load <= lighter ? Palette.steel : Palette.raised, in: .rect(cornerRadius: Metrics.Radius.plate))
                            .foregroundStyle(load <= lighter ? Palette.ink : Palette.steel)
                        if load == lighter {
                            Pin(isFilled: true)
                            Text("A bit lighter").textStyle(.headline).padding(.leading, 12)
                        } else if load == before {
                            Pin(isFilled: false)
                            Text("As before").textStyle(.headline).foregroundStyle(Palette.steel).padding(.leading, 12)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityHidden(true)
        }
    }

    /// Two steps on each side of both loads.
    private func steps(around lighter: Weight, _ before: Weight) -> [Weight] {
        let loads = session.loading.ladder.loads
        let (low, high) = (min(lighter, before), max(lighter, before))
        return Array(loads.filter { $0 < low }.suffix(1)) + loads.filter { $0 >= low && $0 <= high } + Array(loads.filter { $0 > high }.prefix(1))
    }
}
