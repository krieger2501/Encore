import Testing

@testable import TrainingCore

struct PlanGapTests {
    /// The trainings of a plan without some exercises, by name.
    private func trainings(_ plan: PlanTemplate, without removed: Set<String> = []) -> [(name: String, exercises: [ExerciseDefinition])] {
        plan.days.filter { !$0.slots.isEmpty }.map { day in
            (day.name, day.slots.map(\.exerciseID).filter { !removed.contains($0) }.compactMap(ExerciseCatalog.definition))
        }
    }

    private func suggestion(_ muscle: Muscle, _ plan: PlanTemplate, without removed: Set<String> = []) -> String? {
        let days = trainings(plan, without: removed)
        return PlanGap.day(for: muscle, in: days.map(\.exercises)).map { days[$0].name }
    }

    @Test func calvesGoToTheLegs() {
        #expect(suggestion(.calves, .torsoLimbs, without: ["standing-calf-raise", "seated-calf-raise"]) == "Limbs A")
        #expect(suggestion(.calves, .pushPullLegs, without: ["standing-calf-raise", "seated-calf-raise"]) == "Legs A")
    }

    @Test func theOtherDayComesFirst() {
        #expect(suggestion(.calves, .torsoLimbs, without: ["standing-calf-raise"]) == "Limbs A")
        #expect(suggestion(.calves, .torsoLimbs, without: ["seated-calf-raise"]) == "Limbs B")
    }

    @Test func upperBodyGoesWhereItsHelpersAre() {
        #expect(suggestion(.chest, .torsoLimbs, without: ["pec-deck"])?.hasPrefix("Torso") == true)
        #expect(suggestion(.biceps, .pushPullLegs, without: ["preacher-curl-machine", "hammer-curl", "incline-dumbbell-curl"]) == "Pull A")
        #expect(suggestion(.triceps, .pushPullLegs)?.hasPrefix("Push") == true)
    }

    @Test func aTieGoesToTheShorterTraining() {
        let days = trainings(.fullBody).map(\.exercises)
        // Nothing in them is for the abs any more, so only the length counts.
        let without = days.map { $0.filter { !$0.direct.union($0.indirect).contains(.abs) } }
        let shortest = without.indices.min { (without[$0].count, $0) < (without[$1].count, $1) }
        #expect(PlanGap.day(for: .abs, in: without) == shortest)
        #expect(PlanGap.day(for: .abs, in: []) == nil)
        #expect(PlanGap.day(for: .abs, in: [[]]) == 0)
    }

    @Test func suggestsAnExerciseFromOurPlans() {
        #expect(PlanGap.exercise(for: .calves, among: ExerciseCatalog.all)?.id == "standing-calf-raise")
        #expect(PlanGap.exercise(for: .calves, among: ExerciseCatalog.all, planned: ["standing-calf-raise"])?.id == "seated-calf-raise")
        #expect(PlanGap.exercise(for: .abs, among: ExerciseCatalog.all)?.id == "kneeling-cable-crunch")
        #expect(PlanGap.exercise(for: .calves, among: []) == nil)
    }

    @Test(arguments: Muscle.allCases) func everyMuscleHasASuggestion(muscle: Muscle) {
        #expect(PlanGap.exercise(for: muscle, among: ExerciseCatalog.all)?.direct.contains(muscle) == true)
    }
}
