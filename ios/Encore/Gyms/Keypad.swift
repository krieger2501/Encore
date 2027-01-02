import SwiftUI

/// Digits for a weight. Larger than the keyboard of iOS and without anything that no weight needs.
struct Keypad: View {
    let onPress: (String) -> Void

    private static let delete = "⌫"
    private static var separator: String { AppLanguage.current.locale.decimalSeparator ?? "." }

    var body: some View {
        let rows = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], [Self.separator, "0", Self.delete]]
        VStack(spacing: 6) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 6) {
                    ForEach(row, id: \.self) { key in
                        Button { onPress(key) } label: {
                            Group {
                                if key == Self.delete { Image(systemName: "delete.left") } else { Text(verbatim: key) }
                            }
                            .textStyle(.number)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .card()
                            .contentShape(.rect)
                        }
                        .accessibilityLabel(key == Self.delete ? Text("Delete") : Text(verbatim: key))
                        .accessibilityIdentifier("key-\(key)")
                    }
                }
            }
        }
        .buttonStyle(.plain)
    }

    /// What stands there after a key was pressed.
    static func text(_ text: String, after key: String) -> String {
        switch key {
        case delete: return String(text.dropLast())
        case separator:
            guard !text.contains(separator) else { return text }
            return text.isEmpty ? "0" + separator : text + separator
        default: return text.count < 5 ? text + key : text
        }
    }

    static func value(of text: String) -> Double? {
        Double(text.replacing(separator, with: "."))
    }
}
