import Foundation
import TrainingCore
import TrainingStore

// What the set screen says. The rules are in `SetSession`.
extension SetSession {
    private var unit: WeightUnit { loading.unit }

    private func label(_ record: SetRecord) -> String { setLabel(record, of: definition, in: unit) }

    // MARK: - Below the name

    /// The machine and how it is set, or the one thing to know about this exercise.
    func place(in group: [WorkoutLog.Exercise]) -> String {
        if case .edits(let set) = phase { return localized("Change set \(number(of: set))") }
        // With two machines for the exercise, the name always says which one it is.
        let named = model.setup.machines(for: definition.id, in: gym.id).count > 1 ? machine?.name ?? "" : ""
        func line(_ parts: String...) -> String { ([named] + parts).filter { !$0.isEmpty }.joined(separator: ". ") }
        if definition.isAssisted { return line(localized("Help, less is stronger")) }
        if group.count > 1 {
            let order = id != group.last?.id ? localized("Both first, then rest") : localized("Then rest, then \(group[0].slot.name)")
            return line(machine?.setup ?? "", order)
        }
        let isFirst = plan?.reason == .firstTime && definition.needsMachine
        if !named.isEmpty { return line(isFirst ? localized("First time here") : "", machine?.setup ?? "") }
        let name = isFirst ? localized("First time here") : machine?.name
        let place = [name, machine?.setup].compactMap(\.self).filter { !$0.isEmpty && $0 != definition.localizedName }
        if !place.isEmpty { return place.joined(separator: ". ") }
        if definition.isTimed { return localized("Hold it as long as it stays clean") }
        if definition.isOneSided { return localized("One side after the other, both are one set") }
        if let machine, !machine.usesPlates, machine.unit != .current {
            let heavy = machine.unit.weight(100)
            return localized("Labelled in \(machine.unit.name), \(heavy.formatted(in: machine.unit)) are \(heavy.rough(in: .current))")
        }
        // Another number would only confuse while the test asks for as many as possible.
        if test != nil { return localized("First time here") }
        return localized("For \(exercise.slot.minReps) to \(exercise.slot.maxReps) reps")
    }

    // MARK: - The sets

    var fields: [SetStrip.Field] {
        if case .warmsUp(let stage) = phase { return warmUpFields(at: stage) }
        let editedSet: SetEntry? = if case .edits(let set) = phase { set } else { nil }
        let planned = exercise.slot.sets
        let real = (0..<max(planned, exercise.sets.count + (isEncore ? 1 : 0))).map { index in
            let title = index < planned ? localized("Set \(index + 1)") : localized("Encore")
            if exercise.sets.indices.contains(index) {
                let set = exercise.sets[index]
                let isEdited = editedSet?.id == set.id
                return SetStrip.Field(
                    id: "set-\(index + 1)", title: title, value: label(isEdited ? record : set.record),
                    state: isEdited ? .current : .done, hint: localized("Change set \(index + 1)"), onTap: { self.edit(set) })
            }
            let isNext = index == exercise.sets.count && editedSet == nil
            return SetStrip.Field(
                id: "open-\(index + 1)", title: title,
                value: openLabel(of: index, isNext: isNext), state: isNext ? .current : .open)
        }
        return warmUpChip + real
    }

    /// What a set will be. The test has no number until somebody counted, and what follows depends on it.
    private func openLabel(of index: Int, isNext: Bool) -> String {
        if isNext, needsCount { return testLabel(plannedLoad, of: definition, in: unit) }
        if !isNext, test != nil { return localized("Open") }
        return label(SetRecord(load: plannedLoad, reps: isNext ? reps : target(for: index)))
    }

    /// The light sets, and in one field what they lead to.
    private func warmUpFields(at current: Int) -> [SetStrip.Field] {
        let count = exercise.slot.sets
        return warmUps.enumerated().map { index, stage in
            SetStrip.Field(
                id: "warm-\(index + 1)", title: localized("Warm \(index + 1)"),
                value: label(SetRecord(load: stage.load, reps: stage.reps)),
                state: index == current ? .current : index < current ? .done : .open,
                hint: localized("Warm up with this"), onTap: { self.warmUp(with: index) })
        } + [
            SetStrip.Field(id: "then", title: localized("Then \(count) sets"), value: definition.label(for: plannedLoad, in: unit), state: .open)
        ]
    }

    /// Afterwards the light sets need no more than a tick. Before the first set a tap brings them back.
    private var warmUpChip: [SetStrip.Field] {
        guard !warmUps.isEmpty, isWarm || exercise.sets.isEmpty else { return [] }
        return [
            SetStrip.Field(
                id: "warm", title: localized("Warm"), value: "", state: isWarm ? .done : .open, isMark: true,
                hint: localized("Warm up with this"), onTap: exercise.sets.isEmpty ? { self.warmUp(with: 0) } : nil)
        ]
    }

    /// "Set 2", or the encore
    var nextTitle: String { isEncore ? localized("Encore") : localized("Set \(exercise.sets.count + 1)") }

    /// "45 kg × 6"
    private var nextLabel: String {
        let load = plannedLoad
        if definition.isTimed || load == .zero { return label(record) }
        let name = definition.label(for: load, in: unit)
        return needsCount ? name : name + " × \(reps)"
    }

    /// What follows a light set.
    var afterWarmUp: String {
        guard case .warmsUp(let stage) = phase, stage + 1 < warmUps.count else { return localized("Then rest for a minute") }
        return localized("Warm \(stage + 2) right after it")
    }

    // MARK: - The line below them

    /// What comes when the rest is over.
    func afterRest(next: WorkoutLog.Exercise?, isFree: Bool) -> String {
        if phase != .finished { return localized("Then \(nextLabel)") }
        if next != nil { return localized("Then it goes on") }
        return isFree ? localized("Then you choose what comes next") : localized("That was the last one")
    }

    /// Last time, and what is new today. The set itself already stands above and below this line.
    var goal: GoalNote.Goal? {
        guard let plan, plan.reason != .firstTime, plan.reason != .lastTime, let final = setsBefore.last else { return nil }
        let index = exercise.sets.count
        let last = setsBefore.indices.contains(index) ? setsBefore[index] : final
        if currentLoad != plan.load {
            return GoalNote.Goal(
                last: label(last), gain: localized("Your weight"), reason: localized("Tap for \(plan.load.formatted(in: unit))"))
        }
        let today = SetRecord(load: currentLoad, reps: target(for: index))
        guard today != last else {
            // Mostly there is nothing to explain about the same again.
            return GoalNote.Goal(last: label(last), gain: plan.reason == .moreReps ? "" : plan.reason.brief)
        }
        // "+1 rep" needs no reason.
        return GoalNote.Goal(
            last: label(last), gain: gain(from: last, to: today), reason: plan.reason == .moreReps ? "" : plan.reason.brief)
    }

    private func gain(from last: SetRecord, to today: SetRecord) -> String {
        if today.load != last.load {
            let step = today.load - last.load
            return (step > .zero ? "+" : "") + step.formatted(in: unit)
        }
        let more = today.reps - last.reps
        return (more > 0 ? "+" : "−") + "\(abs(more)) \(abs(more) == 1 && !definition.isTimed ? localized("rep") : definition.countUnit)"
    }

    /// For the first time, when there is nothing to compare with.
    var explanation: String {
        guard let plan else { return "" }
        if let test {
            if asksForCount { return localized("How many did you do?") }
            return test.isCareful ? localized("As many as you can do safely") : localized("As many as you can do cleanly")
        }
        if plan.reason == .firstTime {
            if exercise.sets.count == 1, let afterTest, currentLoad == afterTest.load {
                let (done, load) = (exercise.sets[0].reps, exercise.sets[0].load)
                if currentLoad > load { return localized("\(done) done, now heavier") }
                return currentLoad < load ? localized("\(done) done, now lighter") : localized("\(done) done, that fits")
            }
            if mayBeTooHard { return localized("Can't do \(exercise.slot.minReps)?") }
            if currentLoad != plan.load { return localized("Your weight") }
        }
        return plan.reason.explanation
    }

    /// The body alone cannot be made lighter, only another exercise is.
    private var mayBeTooHard: Bool {
        isFirstEver && definition.equipment == .bodyWeight && !definition.isTimed && currentLoad == .zero
    }

    var firstHint: String {
        if mayBeTooHard { return localized("Then swap the exercise") }
        guard let test else { return exercise.slot.target }
        if asksForCount { return localized("Enter it below with plus or minus") }
        return localized("\(test.limit) at most, then enter them")
    }

    /// "40 × 8, 7", the sets with the heaviest load.
    func summary(of sets: [SetRecord]) -> String {
        guard let load = sets.map(\.load).max() else { return "" }
        return setLabel(load, counts: sets.filter { $0.load == load }.map(\.reps), of: definition, in: unit)
    }

    func savedLabel(of set: SetEntry) -> String { localized("Saved: \(label(set.record))") }

    /// The load of the last time, marked in the picture.
    var lastLoad: Weight? {
        guard warmUp == nil else { return loading.plates.closest(notAbove: plate) }
        guard let load = setsBefore.map(\.load).max() else { return nil }
        return loading.plates.closest(notAbove: load)
    }

    /// "8", or a question mark until the test is counted
    var countNumber: String { needsCount ? "?" : "\(warmUp?.reps ?? reps)" }

    /// "+15", as large as it gets
    var loadNumber: String {
        let load = warmUp?.load ?? currentLoad
        return (definition.movesBodyWeight && load > .zero ? "+" : "") + load.number(in: unit)
    }
}
