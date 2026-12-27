/// A mass stored as whole grams, so 1.25 kg and 2.5 kg steps never pick up rounding errors.
///
/// Negative values are valid: an assisted pull-up with 20 kg of help is `-20 kg` on top of body weight.
public struct Weight: Hashable, Comparable, Sendable {
    public var grams: Int

    public init(grams: Int) {
        self.grams = grams
    }

    public static let zero = Weight(grams: 0)

    public static func kilograms(_ value: Double) -> Weight {
        Weight(grams: Int((value * 1000).rounded()))
    }

    public var kilograms: Double {
        Double(grams) / 1000
    }

    /// Reads "37,5", "37.5", "+15" or "-32" as kilograms. Returns `nil` for anything else.
    public init?(parsing text: String) {
        var digits = Substring(text)
        var sign = 1
        if let first = digits.first, first == "+" || first == "-" {
            sign = first == "-" ? -1 : 1
            digits = digits.dropFirst()
        }
        let parts = digits.split(omittingEmptySubsequences: false) { $0 == "." || $0 == "," }
        guard (1...2).contains(parts.count), let whole = Self.digitsOnly(parts[0]) else { return nil }

        var fraction = 0
        if parts.count == 2 {
            guard parts[1].count <= 3, let value = Self.digitsOnly(parts[1]) else { return nil }
            fraction = value * [100, 10, 1][parts[1].count - 1]
        }
        self.init(grams: sign * (whole * 1000 + fraction))
    }

    private static func digitsOnly(_ text: Substring) -> Int? {
        guard !text.isEmpty, text.allSatisfy({ ("0"..."9").contains($0) }) else { return nil }
        return Int(text)
    }

    public static func < (lhs: Weight, rhs: Weight) -> Bool { lhs.grams < rhs.grams }
    public static func + (lhs: Weight, rhs: Weight) -> Weight { Weight(grams: lhs.grams + rhs.grams) }
    public static func - (lhs: Weight, rhs: Weight) -> Weight { Weight(grams: lhs.grams - rhs.grams) }
    public static func * (lhs: Weight, rhs: Int) -> Weight { Weight(grams: lhs.grams * rhs) }
}

/// Saved as a plain number of grams.
extension Weight: Codable {
    public init(from decoder: any Decoder) throws {
        self.init(grams: try decoder.singleValueContainer().decode(Int.self))
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(grams)
    }
}
