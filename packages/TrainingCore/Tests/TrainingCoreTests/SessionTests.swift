import Testing

@testable import TrainingCore

struct SessionPlannerTests {
    private let kg = Weight.kilograms
    private let planner = SessionPlanner(
        advisor: ProgressionAdvisor(
            range: 5...8, plannedSets: 2,
            ladder: LoadLadder(from: .kilograms(20), through: .kilograms(60), step: .kilograms(2))))

    private func past(_ load: Double, _ reps: Int...) -> SessionPlanner.PastSession {
        .init(sets: reps.map { SetRecord(load: kg(load), reps: $0) })
    }

    @Test func startsCarefullyWithoutHistory() {
        #expect(planner.session(after: [], firstLoad: kg(25)) == .init(load: kg(24), reps: [5, 5], reason: .firstTime))
    }

    @Test func followsTheAdvisor() {
        #expect(planner.session(after: [past(32, 8, 8)], firstLoad: kg(20)) == .init(load: kg(34), reps: [5, 5], reason: .heavier))
        #expect(planner.session(after: [past(32, 7, 6)], firstLoad: kg(20)) == .init(load: kg(32), reps: [8, 6], reason: .moreReps))
    }

    @Test func startsLighterAfterABreak() {
        #expect(planner.session(after: [past(32, 8, 8)], firstLoad: kg(20), isRestarting: true) == .init(load: kg(30), reps: [5, 5], reason: .afterBreak))
    }

    @Test func stoppingEarlyHoldsNothingBack() {
        // The first set still leads. The one that was left out keeps what it had before.
        #expect(planner.session(after: [past(32, 7), past(32, 7, 6)], firstLoad: kg(20)) == .init(load: kg(32), reps: [8, 6], reason: .moreReps))
        #expect(planner.session(after: [past(32, 8), past(32, 7, 6)], firstLoad: kg(20)) == .init(load: kg(34), reps: [5, 5], reason: .heavier))
        #expect(planner.session(after: [past(32, 6)], firstLoad: kg(20)).reps == [7, 6])
    }

    @Test func givesOneTargetPerPlannedSet() {
        #expect(planner.session(after: [past(32, 8, 6, 5)], firstLoad: kg(20)).reps.count == 2)
    }

    @Test func lessHelpIsProgress() {
        let ladder = LoadLadder(from: kg(5), through: kg(50), step: kg(5)).asAssistance
        let planner = SessionPlanner(
            advisor: ProgressionAdvisor(
                range: 5...8, plannedSets: 2, ladder: ladder, baseLoad: SessionPlanner.assumedBodyWeight))
        let next = planner.session(after: [past(-20, 10, 10)], firstLoad: kg(-40))
        #expect(next.load == kg(-15))
        #expect(next.reason == .heavier)
    }

    @Test(arguments: [60.0, 100.0])
    func assumedBodyWeightHardlyMatters(bodyWeight: Double) throws {
        let assumed = try #require(Strength.repsNeeded(
            at: kg(15), toReach: kg(17.5), minimumReps: 5, baseLoad: SessionPlanner.assumedBodyWeight))
        let real = try #require(Strength.repsNeeded(
            at: kg(15), toReach: kg(17.5), minimumReps: 5, baseLoad: kg(bodyWeight)))
        #expect(abs(assumed - real) <= 1)
    }
}

struct SessionResultTests {
    private func mark(_ load: Double, _ reps: Int...) -> SessionMark {
        SessionMark(reps.map { SetRecord(load: .kilograms(load), reps: $0) })!
    }

    @Test func comparesWithTheLastTime() {
        #expect(SessionResult(today: mark(40, 8), before: nil) == .first)
        #expect(SessionResult(today: mark(45, 5, 5), before: mark(40, 8, 8)) == .heavier(by: .kilograms(5)))
        #expect(SessionResult(today: mark(40, 8, 7), before: mark(40, 8, 6)) == .moreReps(1))
        #expect(SessionResult(today: mark(40, 8, 6), before: mark(40, 8, 6)) == .held)
        #expect(SessionResult(today: mark(40, 7, 6), before: mark(40, 8, 6)) == .below)
        #expect(SessionResult(today: mark(35, 12), before: mark(40, 8)) == .below)
    }
}

struct RhythmTests {
    /// Torso A, Limbs A, rest, Torso B, Limbs B, rest.
    private let twoOnOneOff = [false, false, true, false, false, true]

    private func rhythm(_ trained: (day: Int, daysAgo: Int, keepsDue: Bool)...) -> Rhythm {
        Rhythm(isRest: twoOnOneOff, trained: trained.map { .init(day: $0.day, daysAgo: $0.daysAgo, keepsDue: $0.keepsDue) })
    }

    @Test func startsWithTheFirstTrainingDay() {
        #expect(rhythm().today == 0)
        #expect(Rhythm(isRest: [true, false], trained: []).today == 1)
        #expect(Rhythm(isRest: [], trained: []).today == nil)
        #expect(Rhythm(isRest: [true, true], trained: [.init(day: 0, daysAgo: 30)]).today != nil)
        #expect(Rhythm(isRest: [true, true], trained: []).due == nil)
    }

    @Test func waitsForTheNextTrainingDay() {
        #expect(rhythm((0, 0, false)).today == 1)
        #expect(rhythm((0, 9, false)).today == 1)
    }

    @Test func restTakesOneDay() {
        #expect(rhythm((1, 0, false)).today == 2)
        #expect(rhythm((1, 1, false)).today == 2)
        #expect(rhythm((1, 1, false)).due == 3)
        #expect(rhythm((1, 2, false)).today == 3)
        #expect(rhythm((4, 5, false)).today == 0)
    }

    @Test func knowsWhatIsLeftOfTheRound() {
        #expect(rhythm().left == [0, 1, 3, 4] && rhythm().round == 0)
        #expect(rhythm((0, 0, false), (1, 0, false)).left == [3, 4])
        // Limbs A was done early, so it does not come again.
        #expect(rhythm((1, 1, true)).left == [0, 3, 4])
        // The rest day at the end still belongs to the round.
        let done = [(0, 9, false), (1, 8, false), (3, 6, false)]
        #expect(rhythm(done[0], done[1], done[2], (4, 1, false)).left.isEmpty)
        #expect(rhythm(done[0], done[1], done[2], (4, 1, false)).round == 0)
        #expect(rhythm(done[0], done[1], done[2], (4, 2, false)).round == 1)
        #expect(rhythm((1, 2, false)).coming(5, hasTrained: false, until: 0) == [4, 5])
        #expect(rhythm((4, 0, false)).coming(5, hasTrained: true, until: 0) == [5])
    }

    @Test func theNextDaysFollowTheRhythm() {
        // Limbs A was yesterday, so today is rest.
        #expect(rhythm((1, 1, false)).coming(5, hasTrained: false) == [3, 4, 5, 0, 1])
        // Torso B is up today, or done already.
        #expect(rhythm((1, 2, false)).coming(5, hasTrained: false) == [4, 5, 0, 1, 2])
        #expect(rhythm((1, 2, false), (3, 0, false)).coming(5, hasTrained: true) == [4, 5, 0, 1, 2])
        #expect(rhythm().coming(3, hasTrained: false) == [1, 2, 3])
    }

    @Test func aSwappedDayComesAfterwards() {
        // Torso B was up, but it became Limbs B.
        let swapped = rhythm((1, 3, false), (4, 0, true))
        #expect(swapped.due == 3)
        // Limbs B does not come a second time, so the rest follows after Torso B.
        #expect(swapped.coming(6, hasTrained: true) == [3, 5, 0, 1, 2, 3])
    }

    @Test func aSkippedDayIsGone() {
        #expect(rhythm((1, 3, false), (4, 0, false)).coming(4, hasTrained: true) == [5, 0, 1, 2])
    }

    @Test func anExtraDayChangesNothing() {
        // Limbs A once more although Torso B was up.
        #expect(rhythm((0, 4, false), (1, 3, false), (1, 0, true)).coming(4, hasTrained: true) == [3, 4, 5, 0])
    }

    @Test func swappingWorksAcrossTheEndOfTheRound() {
        // A new round starts with Torso A, but Limbs A came first.
        let swapped = rhythm((4, 2, false), (1, 0, true))
        #expect(swapped.coming(4, hasTrained: true) == [0, 2, 3, 4])
        // Both were done ahead.
        #expect(rhythm((0, 5, false), (3, 1, true), (4, 0, true)).coming(4, hasTrained: true) == [1, 2, 5, 0])
    }
}

struct WeekPlanTests {
    /// Monday, Tuesday, Thursday, Friday.
    private let days = [0, 1, nil, 2, 3, nil, nil]

    @Test func knowsWhatIsUp() {
        #expect(WeekPlan(days: days, today: 0, trained: []).due == 0)
        #expect(WeekPlan(days: days, today: 2, trained: [(0, 0), (1, 1)]).due == nil)
        #expect(WeekPlan(days: days, today: 0, trained: [(0, 0)]).due == nil)
    }

    @Test func aMissedDayStaysOpenUntilItIsCaughtUp() {
        #expect(WeekPlan(days: days, today: 2, trained: [(0, 0)]).missed == [1])
        #expect(WeekPlan(days: days, today: 2, trained: [(0, 0), (2, 1)]).status == [.done, .done, .free, .open, .open, .free, .free])
        #expect(WeekPlan(days: days, today: 2, trained: [], excused: [0, 1]).missed.isEmpty)
    }

    @Test func aDayDoneEarlyIsFree() {
        #expect(WeekPlan(days: days, today: 3, trained: [(0, 0), (1, 1), (2, 2)]).due == nil)
        // The same day twice a week counts once per weekday.
        #expect(WeekPlan(days: [0, nil, 0, nil, nil, nil, nil], today: 2, trained: [(0, 0)]).due == 0)
    }

    @Test(arguments: 0...9) func spreadsWorkoutsOverTheWeek(count: Int) {
        let spread = WeekPlan.spread(count)
        #expect(spread.count == min(7, count))
        #expect(Set(spread).count == spread.count && spread.allSatisfy((0..<7).contains))
    }
}

struct GymPresetTests {
    @Test func everyMachineExerciseHasExactlyOneStation() {
        let covered = Station.all.flatMap(\.exerciseIDs)
        #expect(Set(covered).count == covered.count)
        #expect(Set(covered) == Set(ExerciseCatalog.all.filter(\.needsMachine).map(\.id)))
    }

    @Test func presetsAreUsable() {
        let known = Set(Station.all.map(\.id))
        for preset in GymPreset.all {
            #expect(preset.stationIDs.isSubset(of: known))
            #expect(preset.equipment.isValid)
            #expect(!preset.equipment.dumbbells.loads.isEmpty)
        }
    }

    @Test func largeGymFitsEveryTemplate() {
        let available = Set(Station.all.filter { GymPreset.large.stationIDs.contains($0.id) }.flatMap(\.exerciseIDs))
        for slot in PlanTemplate.all.flatMap(\.days).flatMap(\.slots) {
            let exercise = ExerciseCatalog.definition(id: slot.exerciseID)
            #expect(exercise?.needsMachine == false || available.contains(slot.exerciseID), "\(slot.exerciseID)")
        }
    }

    @Test func onlyTheLargeGymLeavesOpenWhatIsMissing() {
        #expect(GymPreset.home.listsEverything)
        #expect(GymPreset.small.listsEverything)
        #expect(!GymPreset.large.listsEverything)
    }

    @Test func aChangedGymIsNoPresetAnymore() {
        for preset in GymPreset.all { #expect(GymPreset.matching(preset.stationIDs, equipment: preset.equipment) == preset) }
        #expect(GymPreset.matching(GymPreset.small.stationIDs.union(["pec-deck"])) == nil)
        // An imported gym has no machines yet, which says nothing.
        #expect(GymPreset.matching([]) == nil)
    }

    @Test(arguments: [false, true]) func homeHasSomethingInsteadOfNearlyEverything(withBarbell: Bool) throws {
        var equipment = GymPreset.home.equipment
        equipment.use(dumbbells: [4, 7.5, 12, 20].map(Weight.kilograms))
        equipment.set(.barbell, isHere: withBarbell)
        for day in PlanTemplate.all.flatMap(\.days) {
            var taken = Set(day.slots.map(\.exerciseID))
            for slot in day.slots {
                let exercise = try #require(ExerciseCatalog.definition(id: slot.exerciseID))
                guard exercise.needsMachine || !equipment.has(exercise.equipment) else { continue }
                let other = ExerciseCatalog.substitute(for: exercise, excluding: taken) {
                    !$0.needsMachine && equipment.has($0.equipment)
                }
                // No exercise for the calves gets by without a machine so far.
                #expect(other != nil || exercise.direct == [.calves], "\(day.name): \(exercise.id)")
                if let other { taken.insert(other.id) }
            }
        }
    }

    @Test func smallGymHasSomethingInsteadOfEveryMissingMachine() throws {
        let available = Set(Station.all.filter { GymPreset.small.stationIDs.contains($0.id) }.flatMap(\.exerciseIDs))
        for day in PlanTemplate.all.flatMap(\.days) {
            var taken = Set(day.slots.map(\.exerciseID))
            for slot in day.slots {
                let exercise = try #require(ExerciseCatalog.definition(id: slot.exerciseID))
                guard exercise.needsMachine, !available.contains(exercise.id) else { continue }
                let other = ExerciseCatalog.substitute(for: exercise, excluding: taken) {
                    !$0.needsMachine || available.contains($0.id)
                }
                #expect(other != nil, "\(exercise.id)")
                if let other { taken.insert(other.id) }
            }
        }
    }

    @Test func barbellStepsUseTheSmallestPlateTwice() {
        #expect(GymEquipment().barbell(.kilograms(20)).next(after: .kilograms(60)) == .kilograms(62.5))
        #expect(GymEquipment(plates: [.kilograms(5)]).barbell(.kilograms(20)).next(after: .kilograms(60)) == .kilograms(70))
    }
}

struct MachineKindTests {
    @Test func everyStationBelongsToExactlyOneKind() {
        let stations = MachineKind.all.flatMap(\.variants).map(\.station.id)
        #expect(Set(stations).count == stations.count)
        #expect(Set(stations) == Set(Station.all.map(\.id)))
        #expect(Set(MachineKind.all.map(\.id)).count == MachineKind.all.count)
    }

    @Test func allKindsFitOnOneScreen() {
        // With the Smith machine and the tile for something else that is 21. More of a kind belongs behind its tile.
        #expect(MachineKind.all.count <= 19)
    }

    @Test func knowsTheStationOfAnExercise() {
        #expect(Station.station(for: "one-arm-lat-pulldown")?.id == "lat-pulldown")
        #expect(Station.station(for: "hammer-curl") == nil)
    }

    @Test func newMachinesSitInAKindThatExists() throws {
        for (exerciseID, kind) in [
            ("belt-squat", "squat"), ("pullover-machine", "lat-pulldown"), ("triceps-extension-machine", "triceps"),
            ("standing-hip-abduction-machine", "hips"),
        ] {
            let station = try #require(Station.station(for: exerciseID))
            #expect(MachineKind.kind(of: station)?.id == kind)
            #expect(!GymPreset.small.stationIDs.contains(station.id))
        }
    }

    @Test func machinesThatUsuallyGetPlatesStartWithThem() throws {
        for station in Station.all {
            for id in station.exerciseIDs {
                #expect(ExerciseCatalog.definition(id: id)?.usesPlates == station.usesPlates, "\(id)")
            }
        }
    }

    @Test func substituteTrainsTheSameWithWhatIsThere() throws {
        let butterfly = try #require(ExerciseCatalog.definition(id: "pec-deck"))
        let first = try #require(ExerciseCatalog.substitute(for: butterfly) { !$0.needsMachine })
        #expect(first.region == .chest && !first.needsMachine)
        let second = try #require(ExerciseCatalog.substitute(for: butterfly, excluding: [first.id]) { !$0.needsMachine })
        #expect(second.id != first.id)
        #expect(ExerciseCatalog.substitute(for: butterfly) { _ in false } == nil)
    }
}

struct MuscleVolumeTests {
    @Test func findsTheGapsOfAPlan() {
        var planned = Dictionary(uniqueKeysWithValues: Muscle.allCases.map { ($0, 6.0) })
        #expect(WeekBalance.gaps(planned: planned) == ([], []))
        planned[.calves] = nil
        planned[.abs] = 2
        planned[.lowerBack] = 0
        #expect(WeekBalance.gaps(planned: planned) == ([.calves], [.abs]))
        #expect(WeekBalance.work(planned: planned)[.lowerBack] == .open)
    }

    @Test(arguments: PlanTemplate.all) func noSuggestionLeavesAMuscleOut(plan: PlanTemplate) {
        let sets = MuscleVolume.sets(
            plan.days.flatMap(\.slots).compactMap { slot in ExerciseCatalog.definition(id: slot.exerciseID).map { ($0, slot.sets) } })
        let gaps = WeekBalance.gaps(planned: sets.mapValues { $0 * 7 / Double(plan.days.count) })
        #expect(gaps.missing.isEmpty)
        // Two workouts are too few to give every small muscle its four sets.
        if plan != .fullBodyTwice { #expect(gaps.little.isEmpty, "\(plan.id)") }
    }

    @Test func helpersCountHalf() throws {
        let press = try #require(ExerciseCatalog.definition(id: "chest-press-machine"))
        let fly = try #require(ExerciseCatalog.definition(id: "pec-deck"))
        let volume = MuscleVolume.sets([(press, 2), (fly, 3)])
        #expect(volume[.chest] == 5)
        #expect(volume[.triceps] == 1)
        #expect(volume[.frontDelts] == 2.5)
        #expect(volume[.quads] == nil)
    }
}

struct CardioAdvisorTests {
    @Test func changesOneThingAtATime() {
        let walk = CardioLoad(minutes: 25, speed: 5500, incline: 30)
        #expect(CardioAdvisor.next(after: walk, feeling: .easy) == .init(minutes: 25, speed: 5700, incline: 30))
        #expect(CardioAdvisor.next(after: walk, feeling: .moderate) == walk)
        #expect(CardioAdvisor.next(after: walk, feeling: .hard) == .init(minutes: 25, speed: 5300, incline: 30))
    }

    @Test func usesTimeWithoutASpeed() {
        #expect(CardioAdvisor.next(after: .init(minutes: 20), feeling: .easy) == .init(minutes: 25))
        #expect(CardioAdvisor.next(after: .init(minutes: 5), feeling: .hard) == .init(minutes: 5))
        #expect(CardioAdvisor.next(after: .init(minutes: 20, speed: 2100), feeling: .hard).speed == 2000)
    }
}

struct IntervalTests {
    private let load = CardioLoad(minutes: 0, speed: 9500, intervals: .long)

    @Test func addsUp() {
        #expect(load.minutes == 35)
        #expect(load.phases.map(\.kind) == [.warmUp, .fast, .easy, .fast, .easy, .fast, .easy, .fast, .coolDown])
        #expect(load.phases.reduce(0) { $0 + $1.seconds } == 35 * 60)
        // 16 minutes at 9.5 km/h and 19 at 5.5.
        #expect(abs((load.distance() ?? 0) - 4275) < 10)
        #expect(load.distance(after: 300) == 458)
        #expect(CardioLoad(minutes: 20).distance() == nil)
    }

    @Test func adviceKeepsTheShape() {
        #expect(CardioAdvisor.next(after: load, feeling: .easy).speed == 9700)
        #expect(CardioAdvisor.next(after: load, feeling: .easy).intervals == .long)
        let bike = CardioLoad(minutes: 0, intervals: .short)
        #expect(CardioAdvisor.next(after: bike, feeling: .easy).intervals?.rounds == 9)
        #expect(CardioAdvisor.next(after: bike, feeling: .hard).intervals?.rounds == 7)
    }

    @Test func clockKnowsThePhase() {
        var clock = CardioClock(load: load, startedAt: 1000)
        #expect(clock.position(at: 1000) == .init(index: 0, left: 300))
        #expect(clock.position(at: 1000 + 300 + 60) == .init(index: 1, left: 180))
        #expect(clock.changes(at: 1000).count == 9)
        #expect(clock.changes(at: 1000).first?.seconds == 300 && clock.changes(at: 1000).last?.seconds == 2100)

        clock.pause(at: 1100)
        #expect(clock.elapsed(at: 5000) == 100)
        clock.resume(at: 5000)
        #expect(clock.elapsed(at: 5010) == 110)
        clock.skipPhase(at: 5010)
        #expect(clock.position(at: 5010) == .init(index: 1, left: 240))
        #expect(clock.finishedRounds(at: 5010 + 239) == 0)
        #expect(clock.finishedRounds(at: 5010 + 240) == 1)
        #expect(!clock.isOver(at: 5010) && clock.isOver(at: 9999))
        #expect(clock.position(at: 9999) == .init(index: 8, left: 0))
        #expect(clock.finishedRounds(at: 9999) == 4)
    }
}

struct BodyWeightTrendTests {
    private func trend(perWeek change: Double, days: Int = 28) -> BodyWeightTrend {
        BodyWeightTrend((0..<days).map { daysAgo in
            // Goes up and down by 300 g like a real scale.
            let noise = daysAgo.isMultiple(of: 2) ? 0.3 : -0.3
            return .init(daysAgo: daysAgo, weight: .kilograms(80 - change * Double(daysAgo) / 7 + noise))
        })
    }

    @Test func seesTheDirectionThroughTheNoise() throws {
        let change = try #require(trend(perWeek: -0.4).changePerWeek)
        #expect(abs(change.grams + 400) < 30)
        #expect(trend(perWeek: -0.4).average().map { abs($0.grams - 80_170) < 60 } == true)
    }

    @Test(arguments: [
        (Phase.leaner, -0.4, BodyWeightTrend.Verdict.onTrack), (.leaner, -1.0, .tooLow), (.leaner, 0.1, .tooHigh),
        (.hold, 0, .onTrack), (.hold, -0.4, .tooLow), (.build, 0.25, .onTrack), (.build, 0.8, .tooHigh),
    ])
    func comparesWithThePhase(phase: Phase, change: Double, verdict: BodyWeightTrend.Verdict) {
        #expect(trend(perWeek: change).verdict(for: phase) == verdict)
    }

    @Test func staysQuietWithFewValues() {
        #expect(trend(perWeek: -0.4, days: 7).verdict(for: .leaner) == .tooEarly)
        #expect(BodyWeightTrend([]).average() == nil)
        #expect(BodyWeightTrend([.init(daysAgo: 0, weight: .kilograms(80))]).changePerWeek == nil)
    }

    @Test func knowsWhetherStrengthIsHeld() {
        #expect(ExerciseTrend.isHeld(index: [1, 1.1, 1.08], daysAgo: [40, 25, 3]) == true)
        #expect(ExerciseTrend.isHeld(index: [1, 1.1, 1.0], daysAgo: [40, 25, 3]) == false)
        #expect(ExerciseTrend.isHeld(index: [1, 1.1], daysAgo: [10, 3]) == nil)
        #expect(ExerciseTrend.isHeld(index: [1, 1.1], daysAgo: [60, 30]) == nil)
    }
}

struct WorkoutTimeTests {
    @Test func countsSetupSetsAndRest() {
        #expect(WorkoutTime.minutes(sets: [2], restSeconds: 150) == 8)
        #expect(WorkoutTime.minutes(sets: [2, 2], restSeconds: 150) == 11)
    }

    @Test func aPairSharesItsRest() throws {
        var day = try ["pec-deck", "cable-lateral-raise", "chest-press-machine"].map {
            WorkoutTime.Exercise(definition: try #require(ExerciseCatalog.definition(id: $0)), sets: 2)
        }
        #expect(WorkoutTime.blocks(of: day, restInTurns: 150).map(\.indices) == [[0], [1], [2]])
        day[0].pairsWithNext = true
        #expect(WorkoutTime.blocks(of: day, restInTurns: 150).map(\.indices) == [[0, 1], [2]])
        #expect(WorkoutTime.total(WorkoutTime.blocks(of: day, restInTurns: 150)) == 19)
    }
}

struct RepeatedSessionTests {
    @Test func offersTheLastNumbersWithoutASuggestion() throws {
        let ladder = LoadLadder(from: .kilograms(5), through: .kilograms(100), step: .kilograms(5))
        let planner = SessionPlanner(advisor: ProgressionAdvisor(range: 5...8, plannedSets: 2, ladder: ladder))
        let past = SessionPlanner.PastSession(
            sets: [.init(load: .kilograms(40), reps: 8), .init(load: .kilograms(40), reps: 7)])
        #expect(planner.repetition(of: [past], firstLoad: .kilograms(20)) == .init(load: .kilograms(40), reps: [8, 7], reason: .lastTime))
        #expect(planner.repetition(of: [], firstLoad: .kilograms(20)).reason == .firstTime)
    }
}

/// The same exercise with few and with many repetitions, for example in two plans.
struct LevelTests {
    private let ladder = LoadLadder(from: .kilograms(5), through: .kilograms(100), step: .kilograms(5))

    private func planner(_ level: RepLevel) -> SessionPlanner {
        SessionPlanner(advisor: ProgressionAdvisor(range: level.range, plannedSets: 2, ladder: ladder))
    }

    private func past(_ load: Double, _ reps: Int..., at level: RepLevel?) -> SessionPlanner.PastSession {
        .init(sets: reps.map { .init(load: .kilograms(load), reps: $0) }, range: level?.range)
    }

    @Test func worksOutTheLoadOfAnotherLevel() {
        let heavy = past(60, 8, 7, at: .heavy)
        #expect(planner(.light).session(after: [heavy], firstLoad: .kilograms(20)) == .init(load: .kilograms(55), reps: [10, 10], reason: .otherLevel))
        let light = past(40, 15, 13, at: .light)
        #expect(planner(.heavy).session(after: [light], firstLoad: .kilograms(20)) == .init(load: .kilograms(50), reps: [5, 5], reason: .otherLevel))
    }

    @Test func eachLevelGoesOnWhereItWas() {
        let history = [past(40, 12, 11, at: .light), past(60, 7, 6, at: .heavy)]
        #expect(planner(.heavy).session(after: history, firstLoad: .kilograms(20)) == .init(load: .kilograms(60), reps: [8, 6], reason: .moreReps))
        #expect(planner(.light).session(after: history, firstLoad: .kilograms(20)).load == .kilograms(40))
    }

    /// The very first set was far too heavy, so the next level builds on the set after it.
    @Test func theFirstTestDoesNotCountForAnotherLevel() {
        var first = past(60, 3, at: .heavy)
        first.sets.append(.init(load: .kilograms(50), reps: 8))
        let settled = past(50, 8, 8, at: .heavy)
        let next = planner(.light).session(after: [first], firstLoad: .kilograms(20))
        #expect(next == planner(.light).session(after: [settled], firstLoad: .kilograms(20)))
        #expect(next.reason == .otherLevel)
    }

    @Test func anUnknownLevelFitsEveryOne() {
        #expect(planner(.heavy).session(after: [past(40, 6, 5, at: nil)], firstLoad: .kilograms(20)).reason == .moreReps)
    }

    @Test func helpCountsWithTheBody() {
        let help = LoadLadder((1...10).map { .kilograms(Double(-5 * $0)) })
        let advisor = ProgressionAdvisor(range: 10...15, plannedSets: 2, ladder: help, baseLoad: .kilograms(75))
        let next = SessionPlanner(advisor: advisor).session(after: [past(-20, 8, 7, at: .heavy)], firstLoad: .kilograms(-25))
        // More repetitions need more help.
        #expect(next.reason == .otherLevel && next.load < .kilograms(-20))
    }
}

struct PulseTrendTests {
    private func walk(_ pulse: Int, speed: Int = 5500) -> PulseTrend.Session {
        .init(kind: .treadmill, load: .init(minutes: 25, speed: speed, incline: 30), pulse: pulse)
    }

    @Test func comparesOnlyEqualSessions() {
        let sessions = [walk(131), walk(150, speed: 6500), walk(132), walk(133), walk(138), walk(137), walk(139)]
        #expect(PulseTrend.change(in: sessions) == .init(before: 138, now: 132))
    }

    @Test func staysQuietWithoutEnoughSessions() {
        #expect(PulseTrend.change(in: [walk(131), walk(132), walk(133), walk(138), walk(137)]) == nil)
        #expect(PulseTrend.change(in: []) == nil)
        let bike = PulseTrend.Session(kind: .bike, load: .init(minutes: 20), pulse: 130)
        #expect(PulseTrend.change(in: Array(repeating: bike, count: 6)) == nil)
    }
}

struct WeekBalanceTests {
    private let planned: [Muscle: Double] = Dictionary(uniqueKeysWithValues: Muscle.allCases.map { ($0, 6.0) })

    private func work(_ muscles: Set<Muscle>, sets: Double) -> [Muscle: MuscleWork] {
        WeekBalance.work(done: Dictionary(uniqueKeysWithValues: muscles.map { ($0, sets) }), planned: planned)
    }

    @Test func comparesWithThePlan() {
        #expect(work([.chest], sets: 5)[.chest] == .enough)
        #expect(work([.chest], sets: 2)[.chest] == .started)
        #expect(work([.chest], sets: 2)[.quads] == .open)
        #expect(WeekBalance.work(done: [.chest: 5], planned: [:])[.chest] == .started)
    }

    @Test func saysWhatIsMissing() {
        #expect(WeekBalance.verdict(work([], sets: 0)) == .nothing)
        #expect(WeekBalance.verdict(work(WeekBalance.upper, sets: 6)) == .upperDone)
        #expect(WeekBalance.verdict(work(WeekBalance.lower, sets: 6)) == .lowerDone)
        #expect(WeekBalance.verdict(work([.chest], sets: 6)) == .started)
        #expect(WeekBalance.verdict(work(Set(Muscle.allCases), sets: 6)) == .full)
    }
}

struct MedalTests {
    @Test func findsTheHighestAndTheNext() {
        let values: [Medal.Kind: Int] = [.workouts: 103, .tonnes: 240, .pullUps: 0]
        #expect(Medals.earned(values) == [Medal(kind: .workouts, value: 100), Medal(kind: .tonnes, value: 100)])
        #expect(Medals.next(values).map(\.medal) == [Medal(kind: .tonnes, value: 250), Medal(kind: .workouts, value: 200)])
    }

    @Test func comparesWithHeavyThings() {
        #expect(Yardstick.fitting(742)?.yardstick == .jumbo && Yardstick.fitting(742)?.count == 2)
        #expect(Yardstick.fitting(13)?.yardstick == .elephant)
        #expect(Yardstick.fitting(1) == nil)
    }

    @Test func buildsAStaircase() {
        let step = Weight.kilograms(5)
        #expect(Staircase.plates(for: [35, 40, 45].map(Weight.kilograms), step: step) == [4, 5, 6])
        #expect(Staircase.plates(for: [20, 90].map(Weight.kilograms), step: step) == [4, 11])
        #expect(Staircase.plates(for: [], step: step).isEmpty)
    }
}

struct GoalForecastTests {
    @Test func looksAheadCarefully() {
        // One kilogram per week, so ten more take ten weeks, or fifteen at two thirds of the pace.
        let points = (0..<8).map { GoalForecast.Point(daysAgo: (7 - $0) * 7, strength: 50 + Double($0)) }
        #expect(GoalForecast.weeks(points: points, goal: 67) == 15)
        #expect(GoalForecast.weeks(points: points, goal: 50) == nil)
        #expect(GoalForecast.weeks(points: points, goal: 500) == nil)
        #expect(GoalForecast.weeks(points: Array(points.prefix(3)), goal: 67) == nil)
        #expect(GoalForecast.weeks(points: points.map { .init(daysAgo: $0.daysAgo, strength: 50) }, goal: 67) == nil)
    }

    @Test func measuresTheWay() {
        #expect(GoalForecast.progress(start: 50, now: 75, goal: 100) == 0.5)
        #expect(GoalForecast.progress(start: 50, now: 40, goal: 100) == 0)
        #expect(GoalForecast.progress(start: 50, now: 120, goal: 100) == 1)
    }
}

struct CrewScoreTests {
    @Test func isFairForEveryPlan() {
        #expect(CrewScore.plates(wins: [3, 4], planned: 2) == 12)
        #expect(CrewScore.plates(wins: [3, 3, 5, 8, 3], planned: 5) == 12)
        #expect(CrewScore.plates(wins: [0], planned: 2) == 2)
        #expect(CrewScore.plates(wins: [1, 0], planned: 2) == 6)
        #expect(CrewScore.plates(wins: [], planned: 3) == 0)
    }

    @Test func extraWorkoutsBringNothing() {
        #expect(CrewScore.plates(wins: [0, 0, 0, 3, 3], planned: 2) == 12)
        #expect(CrewScore.plates(wins: [1, 1, 1, 1], planned: 2) == 8)
    }

    @Test func theGoalIsAlwaysABitHeavier() {
        for last in [0, 40_000, 286_000, 1_100_000] {
            let goal = CrewScore.goal(kilogramsLastMonth: last, members: 4)
            #expect(goal.tonnes * 1000 > last)
            #expect(last == 0 || Double(goal.tonnes) < Double(last) / 1000 * 1.6)
        }
        let goal = CrewScore.goal(kilogramsLastMonth: 286_000, members: 4)
        #expect(goal.yardstick == .jumbo && goal.count == 1)
    }
}

struct InTheGymTests {
    private let stack = LoadLadder(from: .kilograms(5), through: .kilograms(100), step: .kilograms(5))

    private func exercise(_ id: String) throws -> ExerciseDefinition { try #require(ExerciseCatalog.definition(id: id)) }

    @Test(arguments: [
        ("barbell-squat", Rest.large), ("leg-press", Rest.large), ("chest-press-machine", Rest.medium), ("pull-up-wide", Rest.medium),
        ("pec-deck", Rest.small), ("cable-lateral-raise", Rest.small), ("leg-extension", Rest.small),
    ]) func restFitsTheExercise(id: String, seconds: Int) throws {
        #expect(Rest.seconds(for: try exercise(id)) == seconds)
    }

    @Test func warmsUpInTwoSteps() {
        #expect(WarmUp.stages(for: .kilograms(45), on: stack) == [.init(load: .kilograms(20), reps: 8), .init(load: .kilograms(30), reps: 4)])
        // Both shares end at the same plate.
        let coarse = LoadLadder(from: .kilograms(10), through: .kilograms(100), step: .kilograms(10))
        #expect(WarmUp.stages(for: .kilograms(20), on: coarse).map(\.load) == [.kilograms(10)])
        #expect(WarmUp.stages(for: .kilograms(10), on: stack).isEmpty)
        #expect(WarmUp.stages(for: .zero, on: stack).isEmpty)
    }

    @Test func warmsUpOncePerMuscle() throws {
        let (press, row, curl, fly) = (
            try exercise("chest-press-machine"), try exercise("chest-supported-row-wide"), try exercise("hammer-curl"), try exercise("pec-deck"))
        #expect(WarmUp.isUseful(for: press, after: []))
        #expect(!WarmUp.isUseful(for: fly, after: [press]))
        #expect(WarmUp.isUseful(for: row, after: [press]))
        #expect(!WarmUp.isUseful(for: curl, after: [press, row]))
        #expect(!WarmUp.isUseful(for: try exercise("cable-lateral-raise"), after: [press]))
        #expect(WarmUp.isUseful(for: try exercise("cable-lateral-raise"), after: [curl]))
        #expect(!WarmUp.isUseful(for: try exercise("ab-crunch-machine"), after: []))
    }

    @Test func effortChangesTheNextStep() {
        let planner = SessionPlanner(advisor: ProgressionAdvisor(range: 8...12, plannedSets: 2, ladder: stack))
        func next(_ load: Double, _ reps: Int, _ effort: Effort?) -> SessionPlanner.Session {
            let set = SetRecord(load: .kilograms(load), reps: reps)
            return planner.session(after: [.init(sets: [set, set], effort: effort)], firstLoad: .kilograms(20))
        }
        // 20 to 25 kg is a quarter more.
        #expect(next(20, 20, nil).load == .kilograms(25))
        #expect(next(20, 20, .hard) == .init(load: .kilograms(20), reps: [20, 20], reason: .onceMore))
        // 80 to 85 kg is not worth waiting.
        #expect(next(80, 15, .hard).load == .kilograms(85))
        #expect(next(20, 20, .right).load == .kilograms(25))
    }
}

struct AimTests {
    private func trend(perWeek change: Double, days: Int = 28, noise: Double = 0.3) -> BodyWeightTrend {
        BodyWeightTrend((0..<days).map { daysAgo in
            .init(daysAgo: daysAgo, weight: .kilograms(80 - change * Double(daysAgo) / 7 + (daysAgo.isMultiple(of: 2) ? noise : -noise)))
        })
    }

    @Test func estimatesEnergyFromTheScale() throws {
        let estimate = try #require(EnergyEstimate(trend(perWeek: -0.4)))
        #expect(abs(estimate.middle + 440) <= 50)
        #expect(estimate.range.contains(-440) && estimate.range.upperBound < 0)
        // A nervous scale makes the range wider.
        let nervous = try #require(EnergyEstimate(trend(perWeek: -0.4, noise: 1.2)))
        #expect(nervous.range.count > estimate.range.count)
        #expect(EnergyEstimate(trend(perWeek: -0.4, days: 14)) == nil)
        #expect(EnergyEstimate.range(for: .leaner, at: .kilograms(80)) == -900 ... -200)
    }

    @Test(arguments: [(50.0, 3), (75, 4), (81, 4), (95, 5), (140, 6)]) func portionsFollowTheWeight(kilograms: Double, portions: Int) {
        #expect(Protein.portions(for: .kilograms(kilograms)) == portions)
    }

    private func suggestion(
        _ phase: Phase, _ days: Int, _ verdict: BodyWeightTrend.Verdict, held: Int = 9, cardio: Int? = 2, planned: [Muscle: Double] = [:]
    ) -> AimSuggestion? {
        AimAdvisor.suggestion(for: phase, days: days, verdict: verdict, held: held, exercises: 10, cardio: cardio, planned: planned)
    }

    @Test func suggestsOneThingAtATime() {
        #expect(suggestion(.leaner, 7, .tooLow) == nil)
        // Too fast comes before everything else.
        #expect(suggestion(.leaner, 30, .tooLow, held: 2) == .slower(cardio: nil))
        #expect(suggestion(.leaner, 30, .tooLow, cardio: 3) == .slower(cardio: 2))
        #expect(suggestion(.leaner, 30, .onTrack, held: 5) == .protectStrength)
        #expect(suggestion(.leaner, 30, .tooHigh) == .moreCardio(3))
        #expect(suggestion(.leaner, 30, .tooHigh, cardio: 4) == nil)
        #expect(suggestion(.leaner, 30, .tooHigh, cardio: nil) == nil)
        #expect(suggestion(.leaner, 30, .onTrack) == nil)
        #expect(suggestion(.hold, 30, .tooLow) == nil)
        #expect(suggestion(.build, 30, .tooLow) == .eatMore)
        #expect(suggestion(.build, 30, .onTrack, planned: [.chest: 9, .biceps: 4, .quads: 6]) == .oneMoreSet(.biceps))
        #expect(suggestion(.build, 30, .onTrack, planned: [.chest: 9]) == nil)
    }

    @Test func aNewGoalStartsWithoutTheOldTrend() {
        #expect(trend(perWeek: -0.4).verdict(for: .hold) == .tooLow)
        #expect(trend(perWeek: -0.4).since(daysAgo: 5).verdict(for: .hold) == .tooEarly)
    }

    @Test func holdingCountsWhileGettingLeaner() {
        #expect(SessionResult.held.isWin(countsHeld: true) && !SessionResult.held.isWin(countsHeld: false))
        #expect(!SessionResult.below.isWin(countsHeld: true))
    }

    @Test func comparesStrengthWithTheStart() {
        #expect(ExerciseTrend.isHeld(index: [1, 1.1, 1.0], daysAgo: [60, 40, 3], since: 50) == true)
        #expect(ExerciseTrend.isHeld(index: [1, 1.1, 1.0], daysAgo: [60, 52, 3], since: 50) == false)
        #expect(ExerciseTrend.isHeld(index: [1, 1.1], daysAgo: [30, 3], since: 50) == true)
        #expect(ExerciseTrend.isHeld(index: [1], daysAgo: [3], since: 50) == nil)
    }
}

struct PulseZoneTests {
    /// The highest pulse at 30 is 187.
    @Test func followsTheAge() {
        #expect(PulseZone(pulse: 110, age: 30) == .easy)
        #expect(PulseZone(pulse: 132, age: 30) == .moderate)
        #expect(PulseZone(pulse: 160, age: 30) == .hard)
        #expect(PulseZone(pulse: 132, age: 60) == .hard)
    }

    @Test func theZonesShareTheScale() {
        #expect(PulseZone.position(pulse: 60, age: 30) == 0)
        #expect(PulseZone.position(pulse: 200, age: 30) == 1)
        #expect((0.3...0.7).contains(PulseZone.position(pulse: 132, age: 30)))
    }
}

struct DayMusclesTests {
    private func day(_ name: String, of template: PlanTemplate) -> DayMuscles {
        let slots = template.days.first { $0.name == name }?.slots ?? []
        return DayMuscles(slots.compactMap { ExerciseCatalog.definition(id: $0.exerciseID) })
    }

    @Test(arguments: [("Leg Day", PlanTemplate.fiveDays), ("Lower Body", .fiveDays), ("Legs A", .pushPullLegs), ("Legs B", .pushPullLegs)])
    func legDaysLeaveTheUpperBodyOut(name: String, template: PlanTemplate) {
        let legs = day(name, of: template)
        #expect(legs.trained.contains(.quads))
        #expect(legs.trained.isDisjoint(with: [.chest, .frontDelts, .sideDelts, .rearDelts, .lats, .upperBack, .biceps, .triceps]))
        #expect(!legs.isSeenFromBehind)
    }

    @Test func onlyABackDayIsSeenFromBehind() {
        #expect(day("Pull", of: .fiveDays).isSeenFromBehind)
        #expect(!day("Push", of: .fiveDays).isSeenFromBehind)
        #expect(!day("Upper Body", of: .fiveDays).isSeenFromBehind)
        #expect(!DayMuscles([]).isSeenFromBehind)
    }
}
