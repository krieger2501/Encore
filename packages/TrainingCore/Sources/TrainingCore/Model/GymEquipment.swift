/// The free weights of one gym: which dumbbells there are, which plates, how heavy the bars.
public struct GymEquipment: Hashable, Codable, Sendable {
    public var bar: Weight
    public var ezBar: Weight
    /// Plate sizes, heaviest first.
    public var plates: [Weight]
    public var lightestDumbbell: Weight
    public var heaviestDumbbell: Weight
    public var dumbbellStep: Weight

    public init(
        bar: Weight = .kilograms(20), ezBar: Weight = .kilograms(10),
        plates: [Weight] = PlatePlanner.standardPlates,
        lightestDumbbell: Weight = .kilograms(2), heaviestDumbbell: Weight = .kilograms(50),
        dumbbellStep: Weight = .kilograms(2)
    ) {
        self.bar = bar
        self.ezBar = ezBar
        self.plates = plates
        self.lightestDumbbell = lightestDumbbell
        self.heaviestDumbbell = heaviestDumbbell
        self.dumbbellStep = dumbbellStep
    }

    public var isValid: Bool {
        bar > .zero && ezBar > .zero && !plates.isEmpty && plates.allSatisfy { $0 > .zero }
            && lightestDumbbell > .zero && heaviestDumbbell >= lightestDumbbell && dumbbellStep > .zero
            && (heaviestDumbbell - lightestDumbbell).grams / dumbbellStep.grams <= 200
    }

    public var dumbbells: LoadLadder {
        LoadLadder(from: lightestDumbbell, through: heaviestDumbbell, step: dumbbellStep)
    }

    /// Everything from the empty bar up to 200 kg of plates in the smallest possible steps.
    public func barbell(_ bar: Weight) -> LoadLadder {
        let step = (plates.min() ?? .kilograms(1.25)) * 2
        return LoadLadder(from: bar, through: bar + .kilograms(200), step: step)
    }
}
