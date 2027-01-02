/// The free weights of one gym: which dumbbells there are, which plates, how heavy the bars.
public struct GymEquipment: Hashable, Codable, Sendable {
    public var bar: Weight
    public var ezBar: Weight
    /// The bar on rails. Many are lighter than a normal one.
    public var smithBar: Weight
    public var trapBar: Weight
    /// Plate sizes, heaviest first.
    public var plates: [Weight]
    public var lightestDumbbell: Weight
    public var heaviestDumbbell: Weight
    public var dumbbellStep: Weight
    /// Many racks start in smaller steps. Up to `fineUntil` they go up by `fineStep`.
    public var fineStep: Weight?
    public var fineUntil: Weight?
    /// Every single dumbbell, if they do not go up in equal steps, lightest first. Empty if there is none at all.
    /// The range above still holds the first and the last, for versions of the app that only know that.
    public private(set) var dumbbellLoads: [Weight]?
    /// Bars that are not here. `nil` if all of them are, so it is only saved and shared when it says something.
    private var missing: [Equipment]?
    /// What is printed on everything here.
    public var unit: WeightUnit

    public init(
        bar: Weight = .kilograms(20), ezBar: Weight = .kilograms(10), smithBar: Weight = .kilograms(15),
        trapBar: Weight = .kilograms(25), plates: [Weight] = PlatePlanner.standardPlates,
        lightestDumbbell: Weight = .kilograms(2), heaviestDumbbell: Weight = .kilograms(50),
        dumbbellStep: Weight = .kilograms(2), fineStep: Weight? = nil, fineUntil: Weight? = nil, unit: WeightUnit = .kilograms
    ) {
        self.bar = bar
        self.ezBar = ezBar
        self.smithBar = smithBar
        self.trapBar = trapBar
        self.plates = plates
        self.lightestDumbbell = lightestDumbbell
        self.heaviestDumbbell = heaviestDumbbell
        self.dumbbellStep = dumbbellStep
        self.fineStep = fineStep
        self.fineUntil = fineUntil
        self.unit = unit
    }

    /// What a gym with pounds usually has.
    public static let pounds: GymEquipment = {
        func lb(_ value: Double) -> Weight { WeightUnit.pounds.weight(value) }
        return GymEquipment(
            bar: lb(45), ezBar: lb(20), smithBar: lb(30), trapBar: lb(55), plates: standardPlates(in: .pounds),
            lightestDumbbell: lb(5), heaviestDumbbell: lb(100), dumbbellStep: lb(5), unit: .pounds)
    }()

    /// Everything that plates go on and that is no machine of its own.
    public static let bars: [Equipment] = [.barbell, .ezBar, .smith, .trapBar]

    public static func standardPlates(in unit: WeightUnit) -> [Weight] {
        switch unit {
        case .kilograms: PlatePlanner.standardPlates
        case .pounds: [45, 35, 25, 10, 5, 2.5].map(unit.weight)
        }
    }

    /// Gyms that were saved before the Smith machine and pounds existed miss some of the values.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        func weight(_ key: CodingKeys) throws -> Weight { try values.decode(Weight.self, forKey: key) }
        self.init(
            bar: try weight(.bar), ezBar: try weight(.ezBar),
            smithBar: try values.decodeIfPresent(Weight.self, forKey: .smithBar) ?? .kilograms(15),
            trapBar: try values.decodeIfPresent(Weight.self, forKey: .trapBar) ?? .kilograms(25),
            plates: try values.decode([Weight].self, forKey: .plates),
            lightestDumbbell: try weight(.lightestDumbbell), heaviestDumbbell: try weight(.heaviestDumbbell),
            dumbbellStep: try weight(.dumbbellStep), fineStep: try values.decodeIfPresent(Weight.self, forKey: .fineStep),
            fineUntil: try values.decodeIfPresent(Weight.self, forKey: .fineUntil),
            unit: try values.decodeIfPresent(WeightUnit.self, forKey: .unit) ?? .kilograms)
        dumbbellLoads = try values.decodeIfPresent([Weight].self, forKey: .dumbbellLoads)
        missing = try values.decodeIfPresent([Equipment].self, forKey: .missing)
    }

    /// Whether this kind of free weight is here. Machines are saved one by one, so they always count as here.
    public func has(_ equipment: Equipment) -> Bool {
        equipment == .dumbbell ? dumbbellLoads?.isEmpty != true : missing?.contains(equipment) != true
    }

    /// Says whether a bar is here. Its weight stays as it is.
    public mutating func set(_ bar: Equipment, isHere: Bool) {
        let others = (missing ?? []).filter { $0 != bar }
        let all = isHere ? others : others + [bar]
        missing = all.isEmpty ? nil : all
    }

    /// Takes each dumbbell on its own instead of a range with equal steps.
    public mutating func use(dumbbells: some Sequence<Weight>) {
        let loads = Set(dumbbells).sorted()
        dumbbellLoads = loads
        guard let first = loads.first, let last = loads.last else { return }
        (lightestDumbbell, heaviestDumbbell) = (first, last)
        (fineStep, fineUntil) = (nil, nil)
    }

    /// Back to a range with equal steps.
    public mutating func useDumbbellRange() {
        dumbbellLoads = nil
    }

    public var isValid: Bool {
        [bar, ezBar, smithBar, trapBar, lightestDumbbell, dumbbellStep].allSatisfy { $0 > .zero }
            && !plates.isEmpty && plates.allSatisfy { $0 > .zero }
            && heaviestDumbbell >= lightestDumbbell && (fineStep ?? dumbbellStep) > .zero
            && (heaviestDumbbell - lightestDumbbell).grams / min(dumbbellStep, fineStep ?? dumbbellStep).grams <= 200
            && dumbbellLoads.map { $0.count <= 200 && $0.allSatisfy { $0 > .zero } } ?? true
    }

    /// Never empty. Somebody without dumbbells can still look at an exercise with them.
    public var dumbbells: LoadLadder {
        if let dumbbellLoads, !dumbbellLoads.isEmpty { return LoadLadder(dumbbellLoads).exact(in: unit) }
        guard let fineStep, let fineUntil, fineUntil > lightestDumbbell, fineUntil < heaviestDumbbell else {
            return LoadLadder(from: lightestDumbbell, through: heaviestDumbbell + slack, step: dumbbellStep).exact(in: unit)
        }
        let fine = LoadLadder(from: lightestDumbbell, through: fineUntil, step: fineStep).loads
        let start = fine.last ?? lightestDumbbell
        return LoadLadder(fine + LoadLadder(from: start, through: heaviestDumbbell, step: dumbbellStep).loads).exact(in: unit)
    }

    /// The last weight must not get lost to a gram of rounding.
    private var slack: Weight { unit == .pounds ? Weight(grams: 50) : .zero }

    /// Everything from the empty bar up to 200 kg of plates in the smallest possible steps.
    public func barbell(_ bar: Weight) -> LoadLadder {
        plateLoaded(empty: bar, sides: 2, plates: .kilograms(200))
    }

    /// A machine that gets plates.
    /// - Parameters:
    ///   - empty: What the machine weighs without plates, if it counts.
    ///   - plates: How much fits on it.
    public func plateLoaded(empty: Weight, sides: Int, plates limit: Weight = .kilograms(400)) -> LoadLadder {
        let step = (plates.min() ?? .kilograms(1.25)) * sides
        return LoadLadder(from: empty, through: empty + limit, step: step).exact(in: unit)
    }

    public func bar(for equipment: Equipment) -> Weight? {
        switch equipment {
        case .barbell: bar
        case .ezBar: ezBar
        case .smith: smithBar
        case .trapBar: trapBar
        case .machine, .cable, .dumbbell, .bodyWeight: nil
        }
    }
}
