import SwiftUI

extension Text {
    /// A name with long words. If one does not fit, it breaks at a syllable and never just anywhere. VoiceOver gets the
    /// plain name.
    static func hyphenated(_ name: String) -> Text {
        Text(verbatim: Hyphenation.softened(name)).accessibilityLabel(Text(verbatim: name))
    }
}

/// Puts invisible hyphens into long words, where a German would divide them.
enum Hyphenation {
    /// Shorter words always fit.
    private static let shortest = 10
    private static let softHyphen: Character = "\u{00AD}"
    /// Parts that long names are built from. The hyphenation of iOS divides them in the wrong places.
    private static let parts = [
        "drücken", "beugen", "kniebeugen", "strecken", "strecker", "heben", "maschine", "roller", "presse", "auflage", "bank", "hantel",
        "rudern", "griff", "rotation", "curls", "hacker", "schritte", "stütze", "stützung", "duktoren", "nisches", "armige", "beinige",
        "zentrations", "holungen", "gebeugtes", "rechtes", "schmidt", "züge", "zug", "hilfe", "beuger",
    ]
    /// The same names come again with every update of a list.
    private static var known: [String: String] = [:]

    static func softened(_ text: String) -> String {
        if let result = known[text] { return result }
        let result = text.split(separator: " ", omittingEmptySubsequences: false).map { softened(word: String($0)) }.joined(separator: " ")
        known[text] = result
        return result
    }

    /// For narrow tiles: the last part of a long word on a line of its own. iOS would fill the first line and divide inside a part.
    static func divided(_ text: String) -> String {
        let softened = softened(text)
        guard let last = softened.lastIndex(of: softHyphen) else { return text }
        return (softened[..<last] + "-\n" + softened[softened.index(after: last)...]).filter { $0 != softHyphen }
    }

    private static func softened(word: String) -> String {
        guard word.count >= shortest else { return word }
        let lowercased = word.lowercased()
        // Never less than two letters on a line of their own.
        let breaks = Set(
            parts.flatMap { lowercased.ranges(of: $0) }.map { lowercased.distance(from: lowercased.startIndex, to: $0.lowerBound) }
                .filter { $0 >= 2 })
        var result = ""
        for (index, letter) in word.enumerated() {
            if breaks.contains(index), result.last != "-" { result.append(softHyphen) }
            result.append(letter)
        }
        return result
    }
}
