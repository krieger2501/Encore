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
            .background(isEnabled ? Palette.pin : Palette.track, in: .rect(cornerRadius: Metrics.Radius.card))
            .foregroundStyle(isEnabled ? Palette.onPin : Palette.ink)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// The main action while training: taller and with larger letters.
struct TrainingButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .textStyle(.training)
            .lineLimit(2)
            .minimumScaleFactor(0.7)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: Metrics.Height.training)
            .background(isEnabled ? Palette.pin : Palette.track, in: .rect(cornerRadius: Metrics.Radius.card))
            .foregroundStyle(isEnabled ? Palette.onPin : Palette.ink)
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
            .foregroundStyle(Palette.onInk)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// A second choice next to the main action.
struct OutlinedButtonStyle: ButtonStyle {
    var height = Metrics.Height.primary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .textStyle(.action)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: height)
            .overlay {
                RoundedRectangle(cornerRadius: Metrics.Radius.card)
                    .strokeBorder(Palette.ink, lineWidth: Metrics.selectionLine)
            }
            .contentShape(.rect)
            .foregroundStyle(Palette.ink)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

extension ButtonStyle where Self == OutlinedButtonStyle {
    static var outlined: OutlinedButtonStyle { .init() }
    /// As high as the main action while training.
    static var trainingOutlined: OutlinedButtonStyle { .init(height: Metrics.Height.training) }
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
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            // A navigation bar would squeeze it otherwise.
            (kind == .cancel ? Text("Cancel") : Text("Done")).fixedSize().chip()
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
        Image(systemName: "chevron.right").textStyle(.caption).foregroundStyle(Palette.line).accessibilityHidden(true)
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

/// One day of the plan as a plate. Yellow is today, `ink` is training, and a day without training is only a line.
struct DayPlate: View {
    enum Look {
        case training, rest, today
    }

    let look: Look

    var body: some View {
        RoundedRectangle(cornerRadius: Metrics.Radius.plate)
            .fill(look == .today ? Palette.pin : look == .training ? Palette.ink : Palette.line)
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
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "repeat").imageScale(.small).accessibilityHidden(true)
            Text("In turns")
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

private struct FeatureCard: ViewModifier {
    let radius: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .foregroundStyle(Palette.ink)
            .environment(\.surface, colorScheme == .dark ? .featureInTheDark : .feature)
            .environment(\.colorScheme, .dark)
            .background(Palette.feature, in: .rect(cornerRadius: radius))
    }
}

extension EnvironmentValues {
    /// What the iPhone is set to, also inside of a cover that chose its own look.
    @Entry fileprivate var iPhoneColorScheme = ColorScheme.light
}

private struct ColorSchemeSource: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content.environment(\.iPhoneColorScheme, colorScheme)
    }
}

private struct AfterCelebration: ViewModifier {
    @Environment(\.iPhoneColorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content.preferredColorScheme(colorScheme)
    }
}

extension View {
    /// Around the whole app, for `afterCelebration()`.
    func sharesColorScheme() -> some View {
        modifier(ColorSchemeSource())
    }

    /// For what follows a celebration in the same cover. The cover would stay light otherwise.
    func afterCelebration() -> some View {
        modifier(AfterCelebration())
    }

    /// The line around whatever is chosen.
    func selectionLine(_ isOn: Bool, _ color: Color = Palette.ink, radius: CGFloat = Metrics.Radius.card) -> some View {
        overlay {
            RoundedRectangle(cornerRadius: radius).strokeBorder(isOn ? color : .clear, lineWidth: Metrics.selectionLine)
        }
    }

    func card() -> some View {
        environment(\.surface, .card).background(Palette.card, in: .rect(cornerRadius: Metrics.Radius.card))
    }

    /// The one card that counts. It is dark in both looks, so everything on it takes its dark value. Nothing on it has to know.
    func featureCard(radius: CGFloat = Metrics.Radius.card) -> some View {
        modifier(FeatureCard(radius: radius))
    }

    /// A page to be proud of. It is yellow in both looks, so everything on it takes its light value, and so does the status bar.
    /// Only for a page that covers the whole screen. What replaces it there needs `afterCelebration()`.
    func celebration() -> some View {
        environment(\.surface, .celebration)
            .foregroundStyle(Palette.ink)
            .environment(\.colorScheme, .light)
            .background(Palette.celebration)
            .preferredColorScheme(.light)
    }

    /// The look of small buttons and menus.
    func chip(isOn: Bool = false) -> some View {
        textStyle(.headline)
            .padding(.horizontal, 14)
            .frame(minHeight: Metrics.Height.touch)
            .background(isOn ? Palette.ink : Palette.card, in: .rect(cornerRadius: Metrics.Radius.control))
            .foregroundStyle(isOn ? Palette.onInk : Palette.ink)
    }

    /// Lifting and cardio take the whole screen.
    func trainingScreen() -> some View {
        environment(\.surface, .ground)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Palette.ground)
            .foregroundStyle(Palette.ink)
    }

    /// The heading of a list or of one of its groups, in line with every other page.
    func listHeader() -> some View {
        textCase(nil).listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 8, trailing: 0))
    }

    /// The common look of lists and forms. Rows only get their color inside of the list, so its content is a `Group` with
    /// `.listRowBackground(Palette.card)`.
    func groundedList() -> some View {
        contentMargins(.horizontal, Metrics.screenMargin, for: .scrollContent)
            .scrollContentBackground(.hidden)
            .background(Palette.ground)
    }
}
