import SwiftUI
import TrainingCore

/// The exercise itself in large, with quick choices for extra weight.
struct BodyWeightPicker: View {
    let exerciseID: String
    @Binding var load: Weight
    /// A smaller picture and no quick choices.
    var isCompact = false
    var canChange = true
    let onInfo: () -> Void

    private static let common = [0, 2.5, 5, 7.5, 10, 15, 20, 25, 30]

    var body: some View {
        VStack(spacing: 12) {
            InfoFigure(exerciseID: exerciseID, scale: nil, action: onInfo).frame(height: isCompact ? 120 : 200)
            if !isCompact { quickChoices.allowsHitTesting(canChange) }
        }
        .frame(maxWidth: .infinity)
    }

    private var quickChoices: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(Self.common.map(WeightUnit.current.weight), id: \.self) { extra in
                    Button { load = extra } label: {
                        Text(extra == .zero ? localized("None") : extra.number)
                            .textStyle(.plate)
                            .frame(minWidth: 32, minHeight: Metrics.Height.touch)
                            .padding(.horizontal, 6)
                            .background(
                                extra == load ? Palette.ink : Palette.card,
                                in: .rect(cornerRadius: Metrics.Radius.control))
                            .foregroundStyle(extra == load ? Palette.onInk : Palette.quiet)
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
