import SwiftUI

/// Headline and one explaining sentence of a step.
struct StepHeader: View {
    let title: LocalizedStringKey
    var text: LocalizedStringKey?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).textStyle(.title).accessibilityAddTraits(.isHeader)
            if let text { Text(text).textStyle(.body).foregroundStyle(Palette.quiet) }
        }
        .foregroundStyle(Palette.ink)
    }
}
