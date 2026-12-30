import SwiftUI

/// A total: the number and what it counts.
struct Stat {
    let value: String
    let title: Text

    /// "500 kg" in two parts, because units are smaller than their number.
    var number: Substring { unit == nil ? value[...] : value[..<(value.lastIndex(of: " ") ?? value.endIndex)] }

    var unit: Substring? {
        guard let space = value.lastIndex(of: " "), value[value.index(after: space)...].allSatisfy({ $0.isLetter || $0 == "%" }) else {
            return nil
        }
        return value[value.index(after: space)...]
    }

    init(_ value: String, _ title: LocalizedStringKey) { self.init(value, Text(title)) }

    init(_ value: String, _ title: Text) {
        self.value = value
        self.title = title
    }
}

/// Two or three totals in columns of the same width, so long ones never touch.
struct StatRow: View {
    enum Look {
        /// Large and free on the background.
        case plain
        /// Smaller, on a dark card.
        case onDark
        /// Each on a card of its own.
        case cards
    }

    let stats: [Stat]
    var look = Look.plain

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            ForEach(Array(stats.enumerated()), id: \.offset) { _, stat in
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(stat.number).textStyle(look == .plain ? .numberTitle : .number)
                        if let unit = stat.unit { Text(unit).textStyle(look == .plain ? .plate : .headline) }
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    stat.title
                        .textStyle(.caption)
                        .foregroundStyle(look == .onDark ? Palette.steel : look == .cards ? Palette.quiet : Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(look == .cards ? 12 : 0)
                .frame(maxWidth: .infinity, maxHeight: look == .cards ? .infinity : nil, alignment: .topLeading)
                .background(look == .cards ? Palette.card : .clear, in: .rect(cornerRadius: Metrics.Radius.card))
                .accessibilityElement(children: .combine)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
