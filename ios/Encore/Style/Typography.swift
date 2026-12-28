import CoreText
import SwiftUI

/// The Archivo styles of the app. All of them grow with the text size set on the iPhone.
enum TextStyle {
    /// Name of the training day or a big win. Once per screen.
    case display
    /// Headline of a screen, at most two lines.
    case title
    /// Title inside a large card.
    case section
    /// Names in lists and cards, chips and small buttons.
    case headline
    /// Primary buttons.
    case action
    /// The primary button while training.
    case training
    case body
    /// Second line and hints. Nothing is smaller.
    case caption
    /// Days in a narrow row. The strong one is today.
    case day, dayStrong
    /// The number on a plate.
    case plate
    /// Weights, repetitions, times. Always narrow.
    case number, numberMedium, numberTitle, numberLarge
    /// The load of the current set. `numberHeroSmall` is for loads with a decimal or a sign.
    case numberHeroSmall, numberHero
    /// The clock during cardio, readable while running.
    case clock

    fileprivate var spec: (size: CGFloat, weight: CGFloat, width: CGFloat, relativeTo: Font.TextStyle) {
        switch self {
        case .display: (56, 850, 112, .largeTitle)
        case .title: (36, 850, 108, .largeTitle)
        case .section: (20, 850, 100, .title3)
        case .headline: (17, 750, 100, .headline)
        case .action: (18, 850, 100, .headline)
        case .training: (22, 850, 100, .title3)
        case .body: (16, 500, 100, .body)
        case .caption: (14, 500, 100, .subheadline)
        case .day: (14, 500, 84, .subheadline)
        case .dayStrong: (14, 850, 84, .subheadline)
        case .plate: (20, 850, 78, .title3)
        case .number: (24, 850, 78, .title2)
        case .numberMedium: (32, 850, 78, .title)
        case .numberTitle: (40, 850, 78, .title)
        case .numberLarge: (56, 850, 78, .largeTitle)
        case .numberHeroSmall: (76, 850, 78, .largeTitle)
        case .numberHero: (104, 850, 78, .largeTitle)
        case .clock: (136, 850, 78, .largeTitle)
        }
    }
}

extension View {
    func textStyle(_ style: TextStyle) -> some View {
        modifier(ArchivoModifier(style: style))
    }
}

/// Gives the large titles of navigation bars the headline style.
func applyNavigationTitleStyle() {
    let spec = TextStyle.title.spec
    guard let font = Archivo.coreTextFont(size: spec.size, weight: spec.weight, width: spec.width) else { return }
    UINavigationBar.appearance().largeTitleTextAttributes = [
        .font: UIFontMetrics(forTextStyle: .largeTitle).scaledFont(for: font as UIFont),
        .foregroundColor: UIColor(Palette.ink),
    ]
}

private struct ArchivoModifier: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let style: TextStyle

    init(style: TextStyle) {
        self.style = style
        _size = ScaledMetric(wrappedValue: style.spec.size, relativeTo: style.spec.relativeTo)
    }

    func body(content: Content) -> some View {
        content.font(Archivo.font(size: size, weight: style.spec.weight, width: style.spec.width))
    }
}

/// Archivo is a variable font: weight and width are free values instead of separate files.
private enum Archivo {
    private static let base: CTFontDescriptor? = {
        guard let url = Bundle.main.url(forResource: "Archivo", withExtension: "ttf"),
            let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor]
        else { return nil }
        return descriptors.first
    }()

    static func font(size: CGFloat, weight: CGFloat, width: CGFloat) -> Font {
        guard let font = coreTextFont(size: size, weight: weight, width: width) else {
            return .system(size: size, weight: weight > 600 ? .bold : .regular)
        }
        return Font(font)
    }

    static func coreTextFont(size: CGFloat, weight: CGFloat, width: CGFloat) -> CTFont? {
        guard let base else { return nil }
        let axes: [Int: CGFloat] = [axis("wght"): weight, axis("wdth"): width]
        let attributes = [kCTFontVariationAttribute: axes] as CFDictionary
        let descriptor = CTFontDescriptorCreateCopyWithAttributes(base, attributes)
        return CTFontCreateWithFontDescriptor(descriptor, size, nil)
    }

    /// Font axes are identified by four letters packed into one number.
    private static func axis(_ tag: String) -> Int {
        tag.utf8.reduce(0) { $0 << 8 | Int($1) }
    }
}
