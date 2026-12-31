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
        /// Only a word and a tick, much narrower than a set.
        var isMark = false
        /// Goes to a warm-up or corrects a finished set.
        var hint: String?
        var onTap: (() -> Void)?
    }

    let fields: [Field]

    private static let shownAtOnce = 4
    private static let markWidth: CGFloat = 60
    private static let space: CGFloat = 4

    var body: some View {
        ScrollViewReader { reader in
            ScrollView(.horizontal) {
                HStack(spacing: Self.space) {
                    ForEach(fields) { field in
                        view(of: field)
                            .containerRelativeFrame(.horizontal) { length, _ in width(of: field, in: length) }
                            .id(field.id)
                    }
                }
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .onChange(of: current, initial: true) { _, current in
                if let current { animate { reader.scrollTo(current, anchor: .trailing) } }
            }
        }
    }

    /// All sets are equally wide. Whatever does not fit is scrolled.
    private func width(of field: Field, in length: CGFloat) -> CGFloat {
        if field.isMark { return Self.markWidth }
        let marks = CGFloat(fields.count(where: \.isMark))
        let shown = CGFloat(max(1, min(fields.count, Self.shownAtOnce)) - Int(marks))
        return (length - marks * (Self.markWidth + Self.space) - (shown - 1) * Self.space) / max(1, shown)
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
        VStack(alignment: field.isMark ? .center : .leading, spacing: field.isMark ? 4 : 0) {
            Text(field.title).textStyle(.caption)
            if field.isMark {
                Image(systemName: field.state == .done ? "checkmark" : "arrow.right").textStyle(.caption)
            } else {
                Text(field.value).textStyle(.plate).contentTransition(.numericText())
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.horizontal, fields.count < Self.shownAtOnce ? 12 : 8)
        .frame(maxWidth: .infinity, minHeight: Metrics.Height.stepper, alignment: field.isMark ? .center : .leading)
        .background(field.state == .done ? Palette.plate : Palette.card, in: .rect(cornerRadius: Metrics.Radius.control))
        .overlay {
            if field.state == .current {
                RoundedRectangle(cornerRadius: Metrics.Radius.control)
                    .strokeBorder(Palette.ink, lineWidth: Metrics.selectionLine)
            }
        }
        .foregroundStyle(field.state == .done ? Palette.onPlate : field.state == .current ? Palette.ink : Palette.quiet)
        .contentShape(.rect)
    }
}
