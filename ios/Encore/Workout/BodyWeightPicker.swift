import SwiftUI
import TrainingCore

/// The exercise itself in large, with quick choices for extra weight.
struct BodyWeightPicker: View {
    let exerciseID: String
    let ladder: LoadLadder
    let explanation: String
    @Binding var load: Weight
    /// A smaller picture and no quick choices.
    var isCompact = false

    private static let common = [0, 2.5, 5, 7.5, 10, 15, 20, 25, 30].map(Weight.kilograms)

    var body: some View {
        VStack(spacing: 12) {
            ExerciseFigure(exerciseID: exerciseID, isOnDark: true, isMoving: true).frame(height: isCompact ? 120 : 200)
            if !isCompact { quickChoices }
            Text(explanation).textStyle(.body).foregroundStyle(Palette.steel)
            LoadStepper(
                label: load == .zero ? "0" : "+" + load.number, unit: "kg",
                onLess: { load = ladder.previous(before: load) ?? load },
                onMore: { load = ladder.next(after: load) ?? load },
                lessLabel: Text("Less extra weight"), moreLabel: Text("More extra weight"))
        }
        .frame(maxWidth: .infinity)
    }

    private var quickChoices: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(Self.common, id: \.self) { extra in
                    Button { load = extra } label: {
                        Text(extra == .zero ? localized("None") : extra.number)
                            .textStyle(.plate)
                            .frame(minWidth: 32, minHeight: Metrics.Height.touch)
                            .padding(.horizontal, 6)
                            .background(
                                extra == load ? Palette.card : Palette.raised,
                                in: .rect(cornerRadius: Metrics.Radius.control))
                            .foregroundStyle(extra == load ? Palette.ink : Palette.steel)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Extra \(extra.formatted)"))
                    .accessibilityAddTraits(extra == load ? .isSelected : [])
                }
            }
            .padding(.horizontal, Metrics.screenMargin)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -Metrics.screenMargin)
    }
}
