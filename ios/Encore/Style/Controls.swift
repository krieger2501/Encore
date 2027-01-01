import SwiftUI

/// Two to five fixed options in one bar.
struct SegmentBar<Value: Hashable>: View {
    let options: [(value: Value, title: String)]
    @Binding var selection: Value
    /// Gets a dot until it is open.
    var marked: Value?

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options, id: \.value) { option in
                let isOn = option.value == selection
                Button {
                    selection = option.value
                } label: {
                    Text(option.title)
                        .textStyle(.headline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: Metrics.Height.touch)
                        .background(isOn ? Palette.ink : .clear, in: .rect(cornerRadius: Metrics.Radius.control))
                        .foregroundStyle(isOn ? Palette.onInk : Palette.ink)
                        .overlay(alignment: .topTrailing) {
                            if option.value == marked, !isOn { HintDot().padding(6) }
                        }
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Palette.track, in: .rect(cornerRadius: Metrics.Radius.group))
    }
}

/// A card that can be selected. The chosen one has a thick line.
struct ChoiceCard<Extra: View>: View {
    let title: String
    let detail: String
    let isOn: Bool
    let action: () -> Void
    @ViewBuilder var extra: Extra

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                TwoLineLabel(title: Text(title), detail: Text(detail))
                extra
            }
            .multilineTextAlignment(.leading)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
            .selectionLine(isOn)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Short bars that show how far a guide has come.
struct StepBar: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<count, id: \.self) { step in
                Capsule().fill(step <= current ? Palette.ink : Palette.track).frame(height: 8)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text("Step \(current + 1) of \(count)"))
    }
}

/// Plus or minus, large enough for tired hands.
struct RoundStepButton: View {
    let systemImage: String
    let label: Text
    /// The same button needs another color on a card than on the background.
    var isOnCard = false
    var width = Metrics.Height.stepper
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .textStyle(.section)
                .frame(width: width, height: Metrics.Height.stepper)
                .background(isOnCard ? Palette.ground : Palette.card, in: .rect(cornerRadius: Metrics.Radius.group))
                .foregroundStyle(Palette.ink)
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(label)
    }
}

/// Switches a list between reading and editing, in the language of the app.
struct EditToggle: View {
    @Environment(\.editMode) private var editMode

    var body: some View {
        let isEditing = editMode?.wrappedValue.isEditing == true
        Button(isEditing ? "Done" : "Edit") {
            animate { editMode?.wrappedValue = isEditing ? .inactive : .active }
        }
        // Without the button nobody could stop editing.
        .onDisappear { editMode?.wrappedValue = .inactive }
    }
}

/// A value between a small minus and plus, for the settings of a machine or a plan.
struct ValueStepper: View {
    let value: String
    var lessLabel = Text("Less")
    var moreLabel = Text("More")
    var width: CGFloat = 72
    /// What the number counts, if nothing else says so.
    var caption: Text?
    let onLess: () -> Void
    let onMore: () -> Void

    var body: some View {
        HStack(spacing: 4) {
            button("minus", lessLabel, onLess)
            VStack(spacing: 0) {
                Text(value).textStyle(.number).monospacedDigit().contentTransition(.numericText())
                if let caption { caption.textStyle(.caption).foregroundStyle(Palette.quiet) }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(minWidth: width)
            button("plus", moreLabel, onMore)
        }
    }

    private func button(_ icon: String, _ label: Text, _ action: @escaping () -> Void) -> some View {
        Button {
            animate { action() }
        } label: {
            Image(systemName: icon)
                .textStyle(.headline)
                .frame(width: Metrics.Height.touch, height: Metrics.Height.touch)
                .background(Palette.ground, in: .rect(cornerRadius: Metrics.Radius.control))
                .foregroundStyle(Palette.ink)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(label)
    }
}

/// One line of a card: what it is, and what is set.
struct SettingLine<Value: View>: View {
    let title: LocalizedStringKey
    var isLink = false
    @ViewBuilder let value: Value

    var body: some View {
        HStack(spacing: 8) {
            Text(title).textStyle(.body).foregroundStyle(Palette.quiet).layoutPriority(1)
            Spacer(minLength: 8)
            value.textStyle(.headline).lineLimit(1).minimumScaleFactor(0.7).multilineTextAlignment(.trailing)
            if isLink { Chevron() }
        }
        .frame(minHeight: Metrics.Height.row)
        .contentShape(.rect)
    }
}
