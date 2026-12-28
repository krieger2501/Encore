import SwiftUI
import WatchKit

/// The Archivo styles of the Watch. Sizes belong to the 46 mm case, smaller cases shrink everything alike.
enum WatchText {
    /// The clock of the rest, and of cardio.
    case clock
    /// Load and repetitions.
    case value
    case pulse
    /// Name of the training day.
    case display
    case title
    case action
    case headline
    case body

    fileprivate var spec: (size: CGFloat, weight: CGFloat, width: CGFloat) {
        switch self {
        case .clock: (72, 850, 78)
        case .value: (50, 850, 75)
        case .pulse: (36, 850, 78)
        case .display: (36, 850, 105)
        case .title: (27, 850, 100)
        case .action: (17, 850, 100)
        case .headline: (15, 800, 100)
        case .body: (14, 500, 100)
        }
    }
}

enum WatchMetrics {
    /// 1 on a 46 mm case.
    static let scale = min(1.05, WKInterfaceDevice.current().screenBounds.width / 208)
    static let margin = 10 * scale
    static let gap = 6 * scale
    static let button = 50 * scale
    static let smallButton = 42 * scale
    static let card = 92 * scale
    static let cardRadius = 17 * scale
    static let plateRadius = 3 * scale
    static let bar = 11 * scale
}

extension View {
    func watchText(_ style: WatchText) -> some View {
        let spec = style.spec
        return font(Archivo.font(size: spec.size * WatchMetrics.scale, weight: spec.weight, width: spec.width))
    }
}

/// Yellow for the one next step, grey for everything else.
struct PillStyle: ButtonStyle {
    var isMain = true
    var height = WatchMetrics.button
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .watchText(.action)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, WatchMetrics.gap)
            .frame(maxWidth: .infinity, minHeight: height)
            .foregroundStyle(isMain ? Palette.ink : Palette.card)
            .background(isMain ? Palette.pin : Palette.raised, in: .capsule)
            .opacity(configuration.isPressed || !isEnabled ? 0.6 : 1)
    }
}

struct PulseLabel: View {
    let pulse: Int
    var isLarge = false

    var body: some View {
        HStack(spacing: isLarge ? 7 : 4) {
            Image(systemName: "heart.fill").imageScale(isLarge ? .medium : .small).foregroundStyle(Palette.heart)
            Text(pulse, format: .number)
        }
        .watchText(isLarge ? .pulse : .headline)
        .accessibilityElement()
        .accessibilityLabel(Text("Pulse \(pulse)"))
    }
}

/// Everything on the Watch has the same edges.
struct WatchScreen<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(.horizontal, WatchMetrics.margin)
            .padding(.bottom, WatchMetrics.margin)
            .ignoresSafeArea(edges: .bottom)
            .foregroundStyle(Palette.card)
    }
}
