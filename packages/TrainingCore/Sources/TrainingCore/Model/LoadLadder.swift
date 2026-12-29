/// The loads a machine or dumbbell rack really offers, in ascending order.
public struct LoadLadder: Hashable, Codable, Sendable {
    public let loads: [Weight]

    public init(_ loads: some Sequence<Weight>) {
        self.loads = Set(loads).sorted()
    }

    /// A regular weight stack, optionally with a small add-on weight that fits between two plates.
    public init(from first: Weight, through last: Weight, step: Weight, addOn: Weight? = nil) {
        precondition(step > .zero, "A ladder needs a positive step")
        var loads: [Weight] = []
        var load = first
        while load <= last {
            loads.append(load)
            if let addOn { loads.append(load + addOn) }
            load = load + step
        }
        self.init(loads)
    }

    /// Corrects what the unit loses in whole grams.
    public func exact(in unit: WeightUnit) -> LoadLadder {
        LoadLadder(loads.map(unit.exact))
    }

    public func next(after load: Weight) -> Weight? {
        loads.first { $0 > load }
    }

    public func previous(before load: Weight) -> Weight? {
        loads.last { $0 < load }
    }

    /// The heaviest load that is not above `load`, or the lightest one there is.
    public func closest(notAbove load: Weight) -> Weight? {
        loads.last { $0 <= load } ?? loads.first
    }

    /// The same steps as help instead of load: 20 kg of assistance is -20 kg.
    public var asAssistance: LoadLadder {
        LoadLadder(loads.map { Weight(grams: -$0.grams) })
    }
}
