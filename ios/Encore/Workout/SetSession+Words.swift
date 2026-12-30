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
        if definition.isAssisted { return localized("Help, less is stronger") }
        if group.count > 1 {
            let order = id != group.last?.id ? localized("Both first, then rest") : localized("Then rest, then \(group[0].slot.name)")
            return [machine?.setup ?? "", order].filter { !$0.isEmpty }.joined(separator: ". ")
        }
        let name = plan?.reason == .firstTime && definition.needsMachine ? localized("First time here") : machine?.name
        let place = [name, machine?.setup].compactMap(\.self).filter { !$0.isEmpty && $0 != definition.localizedName }
        if !place.isEmpty { return place.joined(separator: ". ") }
        if definition.isTimed { return localized("Hold it as long as it stays clean") }
        if definition.isOneSided { return localized("One side after the other, both are one set") }
        if let machine, !machine.usesPlates, machine.unit != .current {
            let heavy = machine.unit.weight(100)
            return localized("Labelled in \(machine.unit.name), \(heavy.formatted(in: machine.unit)) are \(heavy.rough(in: .current))")
        }
        return localized("For \(exercise.slot.minReps) to \(exercise.slot.maxReps) reps")
    }

    // MARK: - The sets

    var fields: [SetStrip.Field] {
        let currentStage: Int? = if case .warmsUp(let stage) = phase { stage } else { nil }
        let editedSet: SetEntry? = if case .edits(let set) = phase { set } else { nil }
        let light = warmUps.enumerated().map { index, stage in
            SetStrip.Field(
                id: "warm-\(index + 1)", title: localized("Warm \(index + 1)"),
                value: label(SetRecord(load: stage.load, reps: stage.reps)),
                state: index == currentStage ? .current : index < currentStage ?? (isWarm ? warmUps.count : 0) ? .done : .open,
                hint: localized("Warm up with this"), onTap: exercise.sets.isEmpty ? { self.warmUp(with: index) } : nil)
        }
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
            let isNext = index == exercise.sets.count && editedSet == nil && currentStage == nil
            return SetStrip.Field(
                id: "open-\(index + 1)", title: title,
                value: label(SetRecord(load: plannedLoad, reps: isNext ? reps : target(for: index))), state: isNext ? .current : .open)
        }
        return light + real
    }

    // MARK: - The line below them

    /// What comes when the rest is over.
    func afterRest(next: WorkoutLog.Exercise?, isFree: Bool) -> String {
        if phase != .finished { return isEncore ? localized("Then the encore") : localized("Then set \(exercise.sets.count + 1)") }
        if next != nil { return localized("Then it goes on") }
        return isFree ? localized("Then you choose what comes next") : localized("That was the last one")
    }

    /// Last time and today, for the set that is next.
    var goal: GoalNote.Goal? {
        guard let plan, plan.reason != .firstTime, plan.reason != .lastTime, let sets = lastSession?.sets, let final = sets.last
        else { return nil }
        let index = exercise.sets.count
        let last = sets.indices.contains(index) ? sets[index] : final
        let today = SetRecord(load: plan.load, reps: target(for: index))
        let isOwn = currentLoad != plan.load
        return GoalNote.Goal(
            last: label(last), today: label(today),
            gain: isOwn ? localized("Your weight today") : gain(from: last, to: today) + (definition.isTimed ? " s" : ""),
            reason: isOwn
                ? localized("Tap for \(plan.load.formatted(in: unit))")
                : reason(of: plan, isSame: today == last))
    }

    /// Why this set. The first one gets the extra repetition, the ones after it stay as they were.
    private func reason(of plan: SessionPlanner.Session, isSame: Bool) -> String {
        guard plan.reason == .moreReps else { return plan.reason.brief }
        if isSame { return SessionPlanner.Reason.lastTime.brief }
        return definition.isTimed ? localized("Hold longer") : plan.reason.brief
    }

    private func gain(from last: SetRecord, to today: SetRecord) -> String {
        if today.load != last.load {
            let step = today.load - last.load
            return (step > .zero ? "+" : "") + step.formatted(in: unit)
        }
        return today.reps == last.reps ? "=" : today.reps > last.reps ? "+\(today.reps - last.reps)" : "−\(last.reps - today.reps)"
    }

    /// For the first time, when there is nothing to compare with.
    var explanation: String {
        guard let plan else { return "" }
        if let effort = model.firstEfforts[id], exercise.sets.count == 1,
            currentLoad == effort.nextLoad(after: exercise.sets[0].load, on: loading.ladder) {
            switch effort {
            case .easy: return localized("Set 2, a bit heavier")
            case .right: return localized("Set 2, the same again")
            case .hard: return localized("Set 2, a bit lighter")
            }
        }
        return plan.reason.explanation
    }

    var firstHint: String {
        exercise.sets.isEmpty && exercise.slot.sets > 1 && currentLoad != .zero
            ? localized("Encore asks after the first set") : exercise.slot.target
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
        guard let load = lastSession?.sets.map(\.load).max() else { return nil }
        return loading.plates.closest(notAbove: load)
    }

    /// "+15", as large as it gets
    var loadNumber: String {
        let load = warmUp?.load ?? currentLoad
        return (definition.movesBodyWeight && load > .zero ? "+" : "") + load.number(in: unit)
    }
}
