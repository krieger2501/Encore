/// Plans which plates go on each side of a barbell or a machine, including the way there from the warm-up.
public struct PlatePlanner: Sendable {
    public struct Stage: Equatable, Sendable {
        public var total: Weight
        /// Plates to add per side in this stage, innermost first.
        public var added: [Weight]

        public init(total: Weight, added: [Weight]) {
            self.total = total
            self.added = added
        }
    }

    public struct Plan: Equatable, Sendable {
        /// All plates on one side for the working load, innermost first.
        public var perSide: [Weight]
        /// Warm-up stages followed by the working load. Plates are only ever added.
        public var stages: [Stage]
        /// What could not be loaded with the available plates. Zero for an exact match.
        public var missing: Weight
    }

    /// Plates of one size next to each other, like 4 × 20.
    public struct Group: Equatable, Sendable {
        public var plate: Weight
        public var count: Int

        public init(_ count: Int, of plate: Weight) {
            (self.count, self.plate) = (count, plate)
        }
    }

    public static func groups(of plates: [Weight]) -> [Group] {
        plates.reduce(into: []) { groups, plate in
            if groups.last?.plate == plate {
                groups[groups.count - 1].count += 1
            } else {
                groups.append(Group(1, of: plate))
            }
        }
    }

    public static let standardPlates = [25, 20, 15, 10, 5, 2.5, 1.25].map(Weight.kilograms)

    /// Pounds in whole grams never add up exactly.
    private static let tolerance = Weight(grams: 10)

    /// A second warm-up lighter than this share of the working load is not worth the time.
    private static let leastWarmUpShare = 0.4

    public var bar: Weight
    /// Plate sizes of this gym. Enough pairs of each size are assumed.
    public var plates: [Weight]
    /// Some machines have only one place for plates.
    public var sides: Int

    public init(bar: Weight = .kilograms(20), plates: [Weight] = PlatePlanner.standardPlates, sides: Int = 2) {
        self.bar = bar
        self.sides = max(1, sides)
        self.plates = Set(plates).filter { $0 > .zero }.sorted(by: >)
    }

    /// - Parameter warmUpShares: Desired warm-up loads as a share of `target`, lightest first.
    /// - Returns: `nil` if `target` is lighter than the bar.
    public func plan(for target: Weight, warmUpShares: [Double] = [0.6, 0.8]) -> Plan? {
        guard target >= bar else { return nil }

        let simplest = heaviestFirst(for: target)
        let loaded = simplest.reduce(Weight.zero, +)
        let missing = target - bar - loaded * sides
        let perSide = combinations(of: loaded, maximumCount: simplest.count)
            .min { effort($0, target: target, shares: warmUpShares) < effort($1, target: target, shares: warmUpShares) }
            ?? simplest

        return Plan(
            perSide: perSide,
            stages: stages(for: perSide, target: target, shares: warmUpShares),
            missing: abs(missing.grams) <= Self.tolerance.grams * sides ? .zero : missing
        )
    }

    private func heaviestFirst(for target: Weight) -> [Weight] {
        var remaining = Weight(grams: (target - bar).grams / sides)
        var result: [Weight] = []
        for plate in plates {
            while plate <= remaining + Self.tolerance {
                result.append(plate)
                remaining = max(.zero, remaining - plate)
            }
        }
        return result
    }

    /// All ways to build exactly `load` with plates in descending order.
    private func combinations(of load: Weight, maximumCount: Int) -> [[Weight]] {
        func build(_ remaining: Weight, from index: Int, current: [Weight]) -> [[Weight]] {
            if abs(remaining.grams) <= Self.tolerance.grams { return [current] }
            guard current.count < maximumCount else { return [] }
            return plates.indices.dropFirst(index).flatMap { next -> [[Weight]] in
                guard plates[next] <= remaining + Self.tolerance else { return [] }
                return build(remaining - plates[next], from: next, current: current + [plates[next]])
            }
        }
        return build(load, from: 0, current: [])
    }

    /// Lower is better: few plates, then few different ones to look for, then warm-up loads close to the wanted ones.
    private func effort(_ perSide: [Weight], target: Weight, shares: [Double]) -> (Int, Int, Double) {
        let totals = prefixTotals(of: perSide)
        let distance = shares.reduce(0.0) { sum, share in
            let wanted = target.kilograms * share
            return sum + (totals.map { abs($0.kilograms - wanted) }.min() ?? 0)
        }
        return (perSide.count, Set(perSide).count, distance)
    }

    private func prefixTotals(of perSide: [Weight]) -> [Weight] {
        var total = bar
        return [bar] + perSide.map { plate in
            total = total + plate * sides
            return total
        }
    }

    private func stages(for perSide: [Weight], target: Weight, shares: [Double]) -> [Stage] {
        let totals = prefixTotals(of: perSide)
        var counts = [perSide.count]
        // From heavy to light. If two warm-ups want the same plates, the lighter one gets a plate less.
        for share in shares.reversed() {
            let wanted = target.kilograms * share
            guard let closest = totals.indices.min(by: { abs(totals[$0].kilograms - wanted) < abs(totals[$1].kilograms - wanted) })
            else { continue }
            if closest < counts[0] {
                counts.insert(closest, at: 0)
            } else if counts[0] > 0, totals[counts[0] - 1].kilograms >= target.kilograms * Self.leastWarmUpShare {
                counts.insert(counts[0] - 1, at: 0)
            }
        }

        var done = -1
        return counts.compactMap { count in
            guard count > done else { return nil }
            let stage = Stage(total: totals[count], added: Array(perSide[max(done, 0)..<count]))
            done = count
            return stage
        }
    }
}
