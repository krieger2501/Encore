import CoreText
import SwiftUI

/// Archivo is a variable font: weight and width are free values instead of separate files.
enum Archivo {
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
