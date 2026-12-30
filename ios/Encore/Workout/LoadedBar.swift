import SwiftUI
import TrainingCore

/// A workout as a loaded bar. Every exercise is a plate, wins are the large full ones.
struct LoadedBar: View {
    let results: [SessionResult]
    /// While getting leaner, the same again is a large plate too.
    var countsHeld = false
    @State private var isLoaded = false

    var body: some View {
        HStack(spacing: 4) {
            Spacer().frame(width: 36)
            RoundedRectangle(cornerRadius: Metrics.Radius.plate).fill(Palette.pinText).frame(width: 12, height: 46)
            ForEach(results.indices, id: \.self) { index in
                plate(results[index])
                    .offset(x: isLoaded ? 0 : 420)
                    .animation(.spring(duration: 0.5, bounce: 0.25).delay(0.2 + 0.08 * Double(index)), value: isLoaded)
            }
            Spacer(minLength: 0)
        }
        .frame(height: 144)
        .background { Rectangle().fill(Palette.pinText).frame(height: 12) }
        .clipped()
        .onAppear { isLoaded = true }
        .accessibilityHidden(true)
    }

    private func plate(_ result: SessionResult) -> some View {
        let isLarge = result.isWin(countsHeld: countsHeld) || result == .first
        return Text(result.isWin ? result.gain.replacing(" " + WeightUnit.current.label, with: "") : isLarge && result == .held ? "=" : "")
            .textStyle(.plate)
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            .frame(maxWidth: 36)
            .frame(height: isLarge ? 144 : result == .below ? 80 : 104)
            .background(isLarge ? Palette.pinText : Palette.card, in: .rect(cornerRadius: Metrics.Radius.plate * 2))
            .overlay {
                RoundedRectangle(cornerRadius: Metrics.Radius.plate * 2)
                    .strokeBorder(Palette.pinText, lineWidth: Metrics.selectionLine)
            }
            .foregroundStyle(isLarge ? Palette.onInk : Palette.ink)
    }
}

extension SessionResult {
    /// "+5 kg" or "+1", empty without a win
    var gain: String {
        switch self {
        case .heavier(let weight): "+" + weight.formatted
        case .moreReps(let reps): "+\(reps)"
        case .first, .held, .below: ""
        }
    }
}
