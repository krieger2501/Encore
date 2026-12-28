import SwiftUI

/// The explanation below a group in a list or form.
struct Hint: View {
    let text: Text

    var body: some View {
        text.textStyle(.caption).foregroundStyle(Palette.quiet)
    }
}

/// The one yellow button of a screen.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .textStyle(.action)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: Metrics.Height.primary)
            .background(isEnabled ? Palette.pin : Palette.steel, in: .rect(cornerRadius: Metrics.Radius.card))
            .foregroundStyle(Palette.ink)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// The main action while training: taller and with larger letters.
struct TrainingButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .textStyle(.training)
            .lineLimit(2)
            .minimumScaleFactor(0.7)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: Metrics.Height.training)
            .background(Palette.pin, in: .rect(cornerRadius: Metrics.Radius.card))
            .foregroundStyle(Palette.ink)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// The main action where yellow would push or disappear.
struct QuietButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .textStyle(.action)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: Metrics.Height.primary)
            .background(Palette.ink, in: .rect(cornerRadius: Metrics.Radius.card))
            .foregroundStyle(Palette.card)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// A second choice next to the main action.
struct OutlinedButtonStyle: ButtonStyle {
    var isOnDark = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .textStyle(.action)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: isOnDark ? Metrics.Height.training : Metrics.Height.primary)
            .overlay {
                RoundedRectangle(cornerRadius: Metrics.Radius.card)
                    .strokeBorder(isOnDark ? Palette.card : Palette.ink, lineWidth: Metrics.selectionLine)
            }
            .contentShape(.rect)
            .foregroundStyle(isOnDark ? Palette.card : Palette.ink)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

extension ButtonStyle where Self == OutlinedButtonStyle {
    static var outlined: OutlinedButtonStyle { .init() }
    static var outlinedOnDark: OutlinedButtonStyle { .init(isOnDark: true) }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: PrimaryButtonStyle { .init() }
}

extension ButtonStyle where Self == TrainingButtonStyle {
    static var training: TrainingButtonStyle { .init() }
}

extension ButtonStyle where Self == QuietButtonStyle {
    static var quiet: QuietButtonStyle { .init() }
}

/// A small choice that is either on or off.
struct ChipButton: View {
    let title: Text
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            title.chip(isOn: isOn)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// One plate of the rhythm. Yellow is the day on screen, black is training, steel is rest.
struct RhythmPlate: View {
    /// How far the current round is. Lists without a round leave it out.
    enum Progress {
        case done, open
    }

    let isCurrent: Bool
    let isRest: Bool
    var progress: Progress?

    var body: some View {
        let plate = RoundedRectangle(cornerRadius: Metrics.Radius.plate)
        ZStack {
            if isCurrent {
                plate.fill(Palette.pin)
            } else if isRest {
                plate.fill(Palette.steel)
            } else if progress == .open {
                plate.strokeBorder(Palette.ink, lineWidth: 2)
            } else {
                plate.fill(Palette.ink)
            }
            if progress == .done {
                Image(systemName: "checkmark")
                    .textStyle(.caption)
                    .imageScale(.small)
                    .foregroundStyle(isCurrent ? Palette.ink : Palette.card)
            }
        }
        .frame(height: progress == nil ? 14 : 20)
    }
}

/// Name on the left, details below it.
struct TwoLineLabel: View {
    let title: Text
    let detail: Text?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            title.textStyle(.headline).foregroundStyle(Palette.ink)
            if let detail {
                detail.textStyle(.caption).foregroundStyle(Palette.quiet)
            }
        }
    }
}

/// Marks exercises that are done in turns.
struct PairLabel: View {
    var text = Text("In turns")

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "repeat").imageScale(.small).accessibilityHidden(true)
            text
        }
        .textStyle(.caption)
    }
}

/// Between two rows that belong together, in place of the plain line.
struct PairDivider: View {
    var body: some View {
        HStack(spacing: 8) {
            line
            PairLabel().foregroundStyle(Palette.quiet).fixedSize()
            line
        }
    }

    private var line: some View { VStack { Divider() } }
}

/// The same on training screens.
struct TwoLineLabelOnDark: View {
    let title: Text
    let detail: Text

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            title.textStyle(.headline).foregroundStyle(Palette.card)
            detail.textStyle(.caption).foregroundStyle(Palette.steel)
        }
    }
}

extension View {
    func card() -> some View {
        background(Palette.card, in: .rect(cornerRadius: Metrics.Radius.card))
    }

    /// The look of small buttons and menus.
    func chip(isOn: Bool = false) -> some View {
        textStyle(.headline)
            .padding(.horizontal, 14)
            .frame(minHeight: Metrics.Height.touch)
            .background(isOn ? Palette.ink : Palette.card, in: .rect(cornerRadius: Metrics.Radius.control))
            .foregroundStyle(isOn ? Palette.card : Palette.ink)
    }

    /// The same on training screens.
    func darkChip(isOn: Bool = false) -> some View {
        textStyle(.headline)
            .padding(.horizontal, 14)
            .frame(minHeight: Metrics.Height.touch)
            .background(isOn ? Palette.card : Palette.raised, in: .rect(cornerRadius: Metrics.Radius.control))
            .foregroundStyle(isOn ? Palette.ink : Palette.card)
    }

    /// Dark screens for lifting and cardio, with a readable status bar.
    func trainingScreen() -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Palette.ink)
            .foregroundStyle(Palette.card)
            .preferredColorScheme(.dark)
    }

    /// Keeps the status bar readable when only one step of a light screen is dark.
    func statusBarOnDark(_ isDark: Bool) -> some View {
        preferredColorScheme(isDark ? .dark : .light)
    }

    /// The common look of lists and forms.
    func groundedList() -> some View {
        listRowBackground(Palette.card).scrollContentBackground(.hidden).background(Palette.ground)
    }
}
