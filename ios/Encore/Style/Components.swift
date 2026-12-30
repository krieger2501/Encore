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

/// Underlined words for the way around. The whole height reacts, not only the letters.
struct TextLinkStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .textStyle(.headline)
            .underline()
            .frame(minHeight: Metrics.Height.touch)
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

extension ButtonStyle where Self == TextLinkStyle {
    static var textLink: TextLinkStyle { .init() }
}

/// Red words for something that deletes. It always asks before it does.
struct DangerButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .textStyle(.headline)
            .foregroundStyle(Palette.danger)
            .frame(maxWidth: .infinity, minHeight: Metrics.Height.touch)
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

extension ButtonStyle where Self == DangerButtonStyle {
    static var danger: DangerButtonStyle { .init() }
}

/// Leaves whatever opened on top. "Cancel" if something would be lost, otherwise "Done".
struct CloseButton: View {
    enum Kind {
        case cancel, done
    }

    var kind = Kind.done
    var isOnDark = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            let title = kind == .cancel ? Text("Cancel") : Text("Done")
            // A navigation bar would squeeze it otherwise.
            if isOnDark { title.fixedSize().darkChip() } else { title.fixedSize().chip() }
        }
        .buttonStyle(.plain)
    }
}

/// The same button in a navigation bar, without the glass of iOS around it.
struct CloseItem: ToolbarContent {
    var kind = CloseButton.Kind.done
    let action: () -> Void

    var body: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) { CloseButton(kind: kind, action: action) }
            .sharedBackgroundVisibility(.hidden)
    }
}

/// The headline of a page, part of its content.
struct PageTitle: View {
    let title: Text
    var detail: Text?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            title.textStyle(.title).lineLimit(3).minimumScaleFactor(0.6).accessibilityAddTraits(.isHeader)
            if let detail { detail.textStyle(.body).foregroundStyle(Palette.quiet) }
        }
        .foregroundStyle(Palette.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A heading between two groups.
struct SectionTitle: View {
    let title: Text

    init(_ title: LocalizedStringKey) { self.title = Text(title) }
    init(_ title: Text) { self.title = title }

    var body: some View {
        title.textStyle(.section).foregroundStyle(Palette.ink).accessibilityAddTraits(.isHeader)
    }
}

/// One or two words behind a name. It says something and wants nothing, so it is never yellow.
struct Badge: View {
    let text: Text
    var background = Palette.ground

    var body: some View {
        text
            .textStyle(.dayStrong)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(background, in: .rect(cornerRadius: Metrics.Radius.plate))
            .foregroundStyle(Palette.ink)
    }
}

/// The arrow of a row that opens something.
struct Chevron: View {
    var body: some View {
        Image(systemName: "chevron.right").textStyle(.caption).foregroundStyle(Palette.darkSteel).accessibilityHidden(true)
    }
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

/// One day of the plan as a plate. Yellow is today, black is training, and a day without training is only a line.
struct DayPlate: View {
    enum Look {
        case training, rest, today
    }

    let look: Look

    var body: some View {
        RoundedRectangle(cornerRadius: Metrics.Radius.plate)
            .fill(look == .today ? Palette.pin : look == .training ? Palette.ink : Palette.darkSteel)
            .frame(height: look == .rest ? 4 : 14)
            .frame(height: 14)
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
    /// The line around whatever is chosen.
    func selectionLine(_ isOn: Bool, _ color: Color = Palette.ink, radius: CGFloat = Metrics.Radius.card) -> some View {
        overlay {
            RoundedRectangle(cornerRadius: radius).strokeBorder(isOn ? color : .clear, lineWidth: Metrics.selectionLine)
        }
    }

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

    /// The heading of a list or of one of its groups, in line with every other page.
    func listHeader() -> some View {
        textCase(nil).listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 8, trailing: 0))
    }

    /// The common look of lists and forms.
    func groundedList() -> some View {
        listRowBackground(Palette.card)
            .contentMargins(.horizontal, Metrics.screenMargin, for: .scrollContent)
            .scrollContentBackground(.hidden)
            .background(Palette.ground)
    }
}
