/// Fills a stack from the numbers on a few of its plates.
///
/// Somebody types what is printed on the first plates, and the rest follows in the same steps. Stacks made for pounds are
/// often labelled in rounded kilograms: 23, 27, 32, 36 are 50, 60, 70 and 80 lb.
public struct StackPattern: Hashable, Sendable {
    /// The plates somebody has typed, by position. The others follow from them.
    public private(set) var typed: [Int: Double]
    /// Typed plates that do not change the ones above them.
    public private(set) var exceptions: Set<Int>
    public var count: Int
    public var unit: WeightUnit

    public static let largest = 60

    public init(typed: [Int: Double] = [:], exceptions: Set<Int> = [], count: Int, unit: WeightUnit = .kilograms) {
        self.typed = typed
        self.exceptions = exceptions
        self.count = count
        self.unit = unit
    }

    /// A stack that exists already. Only the plates that break the pattern count as typed.
    public init(_ loads: [Weight], unit: WeightUnit = .kilograms) {
        let values = loads.map(unit.value)
        self.init(count: values.count, unit: unit)
        for (index, value) in values.enumerated() where index < 3 || self.values[index] != value {
            typed[index] = value
            guard index >= 3, index + 1 < values.count, self.values[index + 1] != values[index + 1] else { continue }
            exceptions.insert(index)
            if self.values[index + 1] != values[index + 1] { exceptions.remove(index) }
        }
    }

    /// The numbers on the plates from top to bottom. `nil` where nobody can know yet.
    public var values: [Double?] { resolved.values }

    /// The steps in pounds behind rounded kilograms, if there are any.
    public var hiddenPounds: Int? { resolved.pounds }

    private var resolved: (values: [Double?], pounds: Int?) {
        var values: [Double?] = []
        var pounds: Int?
        for index in 0..<count {
            if let value = typed[index] {
                values.append(value)
                continue
            }
            guard index > 1, let first = values[0], let second = values[1], second > first else {
                values.append(nil)
                continue
            }
            // The last plate that somebody typed, exceptions aside, sets the step for all above it.
            var anchor = index - 1
            while anchor > 1, typed[anchor] == nil || exceptions.contains(anchor) { anchor -= 1 }
            guard let end = values[anchor], let before = values[anchor - 1], end > before else {
                values.append(nil)
                continue
            }
            if unit == .kilograms, anchor > 1, let start = values[anchor - 2], before - start != end - before,
                let hidden = Self.pounds(behind: [start, before, end]) {
                pounds = hidden.step
                values.append(Self.rounded(pounds: hidden.first + (index - anchor + 2) * hidden.step))
            } else {
                values.append(((end + (end - before) * Double(index - anchor)) * 100).rounded() / 100)
            }
        }
        return (values, pounds)
    }

    /// All plates as weights, or `nil` as long as some are missing or out of order.
    public var loads: [Weight]? {
        let values = self.values.compactMap(\.self)
        guard values.count == count, count > 0, values[0] >= 0, zip(values, values.dropFirst()).allSatisfy({ $0 < $1 }) else {
            return nil
        }
        return values.map(unit.weight)
    }

    /// A plate that is not between its neighbours, as an index.
    public var conflict: Int? {
        let values = self.values
        return values.indices.dropFirst().first { index in
            guard let value = values[index], let before = values[index - 1] else { return false }
            return value <= before
        }
    }

    /// Changes what is on one plate. `nil` lets it follow the pattern again.
    /// - Parameter onlyThis: The plates above keep their numbers.
    public mutating func type(_ value: Double?, at index: Int, onlyThis: Bool = false) {
        // The first three say what the pattern is. Whoever corrects one of them starts it again from there.
        if index < 3 {
            typed = typed.filter { $0.key <= index }
            exceptions = exceptions.filter { $0 <= index }
        }
        typed[index] = value
        if onlyThis, value != nil, index > 2 { exceptions.insert(index) } else { exceptions.remove(index) }
    }

    public mutating func setException(_ isException: Bool, at index: Int) {
        guard typed[index] != nil, index > 2 else { return }
        if isException { exceptions.insert(index) } else { exceptions.remove(index) }
    }

    // MARK: - Pounds behind kilograms

    private static func rounded(pounds: Int) -> Double {
        (WeightUnit.pounds.weight(Double(pounds)).kilograms).rounded()
    }

    /// Whole pounds in steps of 5 whose rounded kilograms are exactly these.
    static func pounds(behind kilograms: [Double]) -> (first: Int, step: Int)? {
        for step in [5, 10, 15, 20] {
            for first in stride(from: 5, through: 600, by: 5)
            where kilograms.indices.allSatisfy({ rounded(pounds: first + $0 * step) == kilograms[$0] }) {
                return (first, step)
            }
        }
        return nil
    }

    /// The stack that weights from the history came from: regular steps, or pounds in rounded kilograms.
    /// - Returns: `nil` if there are too few weights or no pattern fits all of them.
    public static func suggestion(from history: some Sequence<Weight>) -> StackPattern? {
        let used = Set(history).sorted().map(\.kilograms)
        guard used.count >= 4, let first = used.first, let last = used.last, first > 0 else { return nil }

        let gaps = zip(used, used.dropFirst()).map { (($1 - $0) * 100).rounded() / 100 }
        if let step = gaps.min(), step >= 1, gaps.allSatisfy({ ($0 / step).rounded() * step == $0 }) {
            var lowest = first
            while lowest - step > 0 { lowest -= step }
            let count = Int(((last - lowest) / step).rounded()) + 3
            guard count <= largest else { return nil }
            return StackPattern(typed: [0: lowest, 1: lowest + step, 2: lowest + 2 * step], count: count)
        }
        for step in [20, 15, 10, 5] {
            for start in stride(from: 5, through: step, by: 5) {
                let plates = (0..<largest).map { rounded(pounds: start + $0 * step) }
                guard Set(used).isSubset(of: plates), let top = plates.firstIndex(of: last) else { continue }
                // Three plates in a row have to say it, otherwise nearly everything fits.
                var pattern = StackPattern(count: min(largest, top + 3))
                for index in 0..<pattern.count { pattern.typed[index] = plates[index] }
                return StackPattern(pattern.typed.sorted { $0.key < $1.key }.map { Weight.kilograms($0.value) })
            }
        }
        return nil
    }
}
