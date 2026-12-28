import SwiftUI

/// The way from the light sets to the real one.
struct StageCards: View {
    /// "25 × 8"
    let warmUps: [String]
    let work: String
    /// The last one is the work.
    @Binding var selection: Int

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0...warmUps.count, id: \.self) { index in
                let isOn = index == min(selection, warmUps.count)
                Button { selection = index } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(index == warmUps.count ? "Work" : "Warm-up").textStyle(.caption)
                        Text(index == warmUps.count ? work : warmUps[index])
                            .textStyle(.number)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(isOn ? Palette.card : Palette.raised, in: .rect(cornerRadius: Metrics.Radius.group))
                    .foregroundStyle(isOn ? Palette.ink : Palette.card)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }
}
