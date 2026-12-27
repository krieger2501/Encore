/// Strength estimates based on the Epley formula: `load × (1 + reps / 30)`.
///
/// This is an estimate. It is used to compare sets and to judge load jumps, not to predict maximum lifts.
public enum Strength {
    public static func estimatedOneRepMax(load: Weight, reps: Int) -> Double {
        load.kilograms * (1 + Double(reps) / 30)
    }

    /// The repetitions needed at `load` before `nextLoad` is likely to allow `minimumReps`.
    ///
    /// `baseLoad` is moved in every repetition as well, for example body weight in a weighted pull-up.
    /// Returns `nil` if there is no positive load to compare with.
    public static func repsNeeded(
        at load: Weight, toReach nextLoad: Weight, minimumReps: Int, baseLoad: Weight = .zero
    ) -> Int? {
        let current = (load + baseLoad).kilograms
        guard current > 0 else { return nil }
        let ratio = (nextLoad + baseLoad).kilograms / current
        let exact = 30 * (ratio * (1 + Double(minimumReps) / 30) - 1)
        return Int((exact - 1e-9).rounded(.up))
    }
}
