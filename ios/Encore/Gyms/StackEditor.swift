import SwiftUI
import TrainingCore
import TrainingStore

/// What is printed on the plates of a stack. The first three are typed in, the rest follows. Whatever breaks the pattern can
/// be corrected plate by plate.
struct StackEditor: View {
    let isFromHistory: Bool
    let onDone: (StackPattern) -> Void

    @State private var pattern: StackPattern
    @State private var index: Int?
    @State private var text = ""
    @State private var isOnlyThis = false

    init(machine: Machine, suggestion: StackPattern?, onDone: @escaping (StackPattern) -> Void) {
        isFromHistory = suggestion != nil
        self.onDone = onDone
        _pattern = State(initialValue: suggestion ?? StackPattern(machine.stack.loads, unit: machine.unit))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            StepHeader(title: isFromHistory ? "Do the plates match?" : "What is on the plates?")
            HStack(alignment: .top, spacing: 16) {
                column
                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(title).textStyle(.headline)
                        Text(hint)
                            .textStyle(.caption)
                            .foregroundStyle(pattern.conflict == nil ? Palette.quiet : Palette.danger)
                            .lineLimit(3, reservesSpace: true)
                    }
                    keypad.disabled(index == nil).opacity(index == nil ? 0.4 : 1)
                    counter
                    SegmentBar(options: WeightUnit.allCases.map { ($0, $0.label) }, selection: $pattern.unit)
                    if let index, index > 2 {
                        SegmentBar(
                            options: [(true, localized("Only this")), (false, localized("From here"))],
                            selection: Binding { isOnlyThis } set: { change(onlyThis: $0, at: index) })
                    }
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
            Button("That fits") { onDone(pattern) }.buttonStyle(.primary).disabled(pattern.loads == nil)
        }
        .foregroundStyle(Palette.ink)
        .padding(.horizontal, Metrics.screenMargin)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Palette.ground)
        .sensoryFeedback(.selection, trigger: index)
    }

    private var column: some View {
        let values = pattern.values
        return ScrollViewReader { reader in
            ScrollView {
                VStack(spacing: 4) {
                    ForEach(values.indices, id: \.self) { position in
                        plate(values[position], at: position).id(position)
                    }
                }
            }
            .scrollIndicators(.hidden)
            .onChange(of: pattern.count) { old, new in if new > old { animate { reader.scrollTo(new - 1) } } }
        }
        .frame(width: Metrics.Stack.plateWidth)
    }

    /// Black is what somebody typed, gray is what follows from it.
    private func plate(_ value: Double?, at position: Int) -> some View {
        let isTyped = index == nil || pattern.typed[position] != nil
        return Button {
            (index, text) = (position, "")
            isOnlyThis = pattern.exceptions.contains(position)
        } label: {
            Text(position == index && !text.isEmpty ? text : value.map(number) ?? "?")
                .textStyle(.plate)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(width: Metrics.Stack.plateWidth, height: Metrics.Height.touch)
                .background(
                    position == index ? Palette.pin : isTyped ? Palette.ink : Palette.track,
                    in: .rect(cornerRadius: Metrics.Radius.plate))
                .foregroundStyle(position == index ? Palette.onPin : isTyped ? Palette.onInk : Palette.ink)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Plate \(position + 1): \(value.map(number) ?? "?") \(pattern.unit.label)"))
        .accessibilityIdentifier("plate-\(position + 1)")
        .accessibilityAddTraits(position == index ? .isSelected : [])
    }

    private var keypad: some View {
        let rows = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], [separator, "0", "⌫"]]
        return VStack(spacing: 6) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 6) {
                    ForEach(row, id: \.self) { key in
                        Button { press(key) } label: {
                            Group {
                                if key == "⌫" { Image(systemName: "delete.left") } else { Text(verbatim: key) }
                            }
                            .textStyle(.number)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .card()
                            .contentShape(.rect)
                        }
                        .accessibilityLabel(key == "⌫" ? Text("Delete") : Text(verbatim: key))
                        .accessibilityIdentifier("key-\(key)")
                    }
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var counter: some View {
        HStack(spacing: 4) {
            Text("\(pattern.count) plates").textStyle(.body).lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            count("minus", Text("One plate less")) {
                pattern.count = max(3, pattern.count - 1)
                if let index, index >= pattern.count { self.index = nil }
            }
            count("plus", Text("One plate more")) {
                pattern.count = min(StackPattern.largest, pattern.count + 1)
            }
        }
    }

    private func count(_ icon: String, _ label: Text, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .textStyle(.headline)
                .frame(width: Metrics.Height.touch, height: Metrics.Height.touch)
                .background(Palette.card, in: .rect(cornerRadius: Metrics.Radius.control))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(label)
    }

    private var separator: String { AppLanguage.current.locale.decimalSeparator ?? "." }

    private var title: String {
        if let index { return localized("Plate \(index + 1)") }
        return isFromHistory ? localized("From your workouts") : localized("All plates")
    }

    private var hint: String {
        if let conflict = pattern.conflict { return localized("Plate \(conflict + 1) has to be heavier than the one before.") }
        if let index {
            if index < 3 { return localized("Type in the first three, the rest follows by itself.") }
            return isOnlyThis ? localized("The others stay as they are.") : localized("All plates after it go on in this step.")
        }
        if let pounds = pattern.hiddenPounds { return localized("Steps of \(pounds) lb, rounded to kg.") }
        return localized("Tap what is not right.")
    }

    private func number(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)).locale(AppLanguage.current.locale))
    }

    private func press(_ key: String) {
        guard let index else { return }
        switch key {
        case "⌫": text = String(text.dropLast())
        case separator:
            guard !text.contains(separator) else { return }
            text = text.isEmpty ? "0" + separator : text + separator
        default:
            guard text.count < 5 else { return }
            text += key
        }
        pattern.type(Double(text.replacing(separator, with: ".")), at: index, onlyThis: isOnlyThis)
    }

    private func change(onlyThis: Bool, at index: Int) {
        isOnlyThis = onlyThis
        // Without a number of its own the plate follows the others anyway.
        if pattern.typed[index] == nil, let value = pattern.values[index], onlyThis { pattern.type(value, at: index, onlyThis: true) }
        pattern.setException(onlyThis, at: index)
    }
}
