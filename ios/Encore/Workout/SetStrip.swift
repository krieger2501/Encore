import SwiftUI

/// All sets of an exercise next to each other: warm-up, planned ones and encores.
struct SetStrip: View {
    struct Field: Identifiable {
        enum State {
            case done, current, open
        }

        /// "warm-1", "set-1"
        let id: String
        let title: String
        /// "45 × 8", what was done or what comes
        let value: String
        let state: State
        /// Goes to a warm-up or corrects a finished set.
        var hint: String?
        var onTap: (() -> Void)?
    }

    let fields: [Field]

    private static let shownAtOnce = 4

    var body: some View {
        ScrollViewReader { reader in
            ScrollView(.horizontal) {
                HStack(spacing: 4) {
                    ForEach(fields) { field in
                        view(of: field)
                            .containerRelativeFrame(.horizontal, count: min(fields.count, Self.shownAtOnce), spacing: 4)
                            .id(field.id)
                    }
                }
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .onChange(of: current, initial: true) { _, current in
                if let current { withAnimation { reader.scrollTo(current, anchor: .trailing) } }
            }
        }
    }

    private var current: String? { fields.first { $0.state == .current }?.id ?? fields.last?.id }

    @ViewBuilder
    private func view(of field: Field) -> some View {
        if let onTap = field.onTap {
            Button(action: onTap) { label(of: field) }
                .buttonStyle(.plain)
                .accessibilityHint(Text(verbatim: field.hint ?? ""))
                .accessibilityIdentifier(field.id)
        } else {
            label(of: field).accessibilityElement(children: .combine)
        }
    }

    private func label(of field: Field) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(field.title).textStyle(.caption)
            Text(field.value).textStyle(.plate).contentTransition(.numericText())
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.horizontal, fields.count < Self.shownAtOnce ? 12 : 8)
        .frame(maxWidth: .infinity, minHeight: Metrics.Height.stepper, alignment: .leading)
        .background(field.state == .done ? Palette.steel : Palette.raised, in: .rect(cornerRadius: Metrics.Radius.control))
        .overlay {
            if field.state == .current {
                RoundedRectangle(cornerRadius: Metrics.Radius.control)
                    .strokeBorder(Palette.card, lineWidth: Metrics.selectionLine)
            }
        }
        .foregroundStyle(field.state == .done ? Palette.ink : field.state == .current ? Palette.card : Palette.steel)
        .contentShape(.rect)
    }
}
