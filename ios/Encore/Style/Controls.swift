import SwiftUI

/// Two to four fixed options in one bar.
struct SegmentBar<Value: Hashable>: View {
    let options: [(value: Value, title: String)]
    @Binding var selection: Value
    var isOnDark = false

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
                        .background(
                            isOn ? (isOnDark ? Palette.card : Palette.ink) : .clear,
                            in: .rect(cornerRadius: Metrics.Radius.control))
                        .foregroundStyle(isOn == isOnDark ? Palette.ink : Palette.card)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .foregroundStyle(isOnDark ? Palette.card : Palette.ink)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(4)
        .background(isOnDark ? Palette.raised : Palette.steel, in: .rect(cornerRadius: Metrics.Radius.group))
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
            .overlay {
                RoundedRectangle(cornerRadius: Metrics.Radius.card)
                    .strokeBorder(isOn ? Palette.ink : .clear, lineWidth: Metrics.selectionLine)
            }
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
                Capsule().fill(step <= current ? Palette.ink : Palette.steel).frame(height: 8)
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
    var isOnDark = true
    var width = Metrics.Height.stepper
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .textStyle(.section)
                .frame(width: width, height: Metrics.Height.stepper)
                .background(isOnDark ? Palette.raised : Palette.ground, in: .rect(cornerRadius: Metrics.Radius.group))
                .foregroundStyle(isOnDark ? Palette.card : Palette.ink)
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
            withAnimation { editMode?.wrappedValue = isEditing ? .inactive : .active }
        }
    }
}
