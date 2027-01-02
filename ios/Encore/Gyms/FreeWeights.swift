import SwiftUI
import TrainingCore
import TrainingStore

/// Dumbbells of a gym as they stand in the rack, and the way to its bars and plates.
struct FreeWeights: View {
    @Binding var equipment: GymEquipment
    let needs: PlanNeeds
    /// At home the bars have a page of their own.
    var isHome = false
    @State private var isShowingBars = false
    @State private var isAdding = false

    private enum Steps: Hashable {
        case every(Weight), mixed, single
    }

    private var unit: WeightUnit { equipment.unit }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(isHome ? "Your dumbbells" : "Rack").textStyle(.section).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Text(range).textStyle(.number)
            }
            if let singles = equipment.dumbbellLoads {
                SingleDumbbells(loads: singles, unit: unit) { load in
                    animate(Motion.quick) { equipment.use(dumbbells: singles.filter { $0 != load }) }
                }
            } else {
                DumbbellShelf(loads: equipment.dumbbells.loads, unit: unit)
            }
            SegmentBar(
                options: regularSteps.map { (.every($0), $0.formatted(in: unit)) } + [(.mixed, localized("Mixed")), (.single, localized("Single"))],
                selection: Binding { steps } set: { use($0) }
            )
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("Dumbbells go up in steps of"))
            if let singles = equipment.dumbbellLoads { singleActions(singles) } else { rangeRows }
        }
        if !isHome { barsLink }
        HStack(spacing: 12) {
            Text("Labelled in").textStyle(.headline)
            Spacer(minLength: 0)
            SegmentBar(options: WeightUnit.allCases.map { ($0, $0.label) }, selection: Binding { unit } set: { use($0) }).frame(width: 140)
        }
        .padding(.leading, 16)
        .sheet(isPresented: $isAdding) { NewDumbbell(equipment: $equipment, limit: limit) }
    }

    private var steps: Steps {
        if equipment.dumbbellLoads != nil { return .single }
        return equipment.fineStep == nil ? .every(equipment.dumbbellStep) : .mixed
    }

    private var range: String {
        if equipment.dumbbellLoads?.isEmpty == true { return localized("Still empty") }
        let (first, last) = (equipment.lightestDumbbell, equipment.heaviestDumbbell)
        return first == last ? first.formatted(in: unit) : localized("\(first.number(in: unit)) to \(last.formatted(in: unit))")
    }

    @ViewBuilder
    private func singleActions(_ singles: [Weight]) -> some View {
        OneMoreButton(title: "Enter a dumbbell") { isAdding = true }
        Hint(text: singles.isEmpty
            ? Text("If you have none, just go on. Then only exercises without dumbbells come up.")
            : Text("Encore only suggests weights that are here. Tap a dumbbell to remove it."))
        // Whoever comes from a full rack would have to tap each one.
        if singles.count > 5 {
            Button("Remove all") { animate { equipment.use(dumbbells: []) } }.buttonStyle(.textLink)
        }
    }

    private var rangeRows: some View {
        VStack(spacing: 0) {
            if let fineStep = equipment.fineStep, let fineUntil = equipment.fineUntil {
                line(Text("Up to here every \(fineStep.formatted(in: unit))"), fineUntil) { change(fineUntil: $0) }
                Divider()
                line(Text("After that every"), equipment.dumbbellStep) { change(step: $0) }
                Divider()
            }
            line(Text("Heaviest"), equipment.heaviestDumbbell) { change(heaviest: $0) }
        }
        .padding(.leading, 16)
        .padding(.trailing, 8)
        .card()
    }

    private var barsLink: some View {
        Button { isShowingBars = true } label: {
            HStack(spacing: 8) {
                Text("Bars and plates").textStyle(.headline)
                Spacer(minLength: 0)
                if equipment.has(.barbell) {
                    Text(equipment.bar.formatted(in: unit)).textStyle(.body).foregroundStyle(Palette.quiet)
                }
                Chevron()
            }
            .padding(.horizontal, 16)
            .frame(minHeight: Metrics.Height.row)
            .card()
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $isShowingBars) { BarsSheet(equipment: $equipment, needs: needs) }
    }

    private func line(_ title: Text, _ value: Weight, onChange: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 8) {
            title.textStyle(.headline).lineLimit(2)
            Spacer(minLength: 0)
            ValueStepper(
                value: value.formatted(in: unit), lessLabel: Text("Lighter"), moreLabel: Text("Heavier"), onLess: { onChange(-1) },
                onMore: { onChange(1) })
        }
        .frame(minHeight: Metrics.Height.row)
    }

    private var regularSteps: [Weight] { (unit == .kilograms ? [1, 2, 2.5] : [2.5, 5]).map(unit.weight) }
    private var largerSteps: [Weight] { (unit == .kilograms ? [2, 2.5, 4, 5] : [5, 10]).map(unit.weight) }
    private var limit: Weight { unit.weight(unit == .kilograms ? 100 : 200) }

    private func use(_ steps: Steps) {
        animate {
            // What is there now stays, so nobody types in a whole rack because one dumbbell is missing.
            if steps == .single { return equipment.use(dumbbells: equipment.dumbbellLoads ?? equipment.dumbbells.loads) }
            equipment.useDumbbellRange()
            switch steps {
            case .single: break
            case .every(let step):
                (equipment.fineStep, equipment.fineUntil) = (nil, nil)
                (equipment.dumbbellStep, equipment.lightestDumbbell) = (step, step)
            case .mixed:
                let isMetric = unit == .kilograms
                equipment.fineStep = unit.weight(isMetric ? 1 : 2.5)
                equipment.fineUntil = unit.weight(isMetric ? 10 : 25)
                equipment.dumbbellStep = unit.weight(isMetric ? 2 : 5)
                equipment.lightestDumbbell = unit.weight(isMetric ? 1 : 5)
            }
            alignHeaviest()
        }
    }

    /// Another unit is another rack.
    private func use(_ unit: WeightUnit) {
        guard unit != self.unit else { return }
        var other = unit == .pounds ? .pounds : GymEquipment()
        for bar in GymEquipment.bars { other.set(bar, isHere: equipment.has(bar)) }
        if equipment.dumbbellLoads != nil { other.use(dumbbells: []) }
        animate { equipment = other }
    }

    private func change(fineUntil steps: Int) {
        guard let fineStep = equipment.fineStep, let old = equipment.fineUntil else { return }
        let new = unit.exact(old + fineStep * steps)
        guard new > equipment.lightestDumbbell, new + equipment.dumbbellStep <= equipment.heaviestDumbbell else { return }
        equipment.fineUntil = new
        alignHeaviest()
    }

    private func change(step direction: Int) {
        let steps = largerSteps
        let index = (steps.firstIndex(of: equipment.dumbbellStep) ?? 0) + direction
        guard steps.indices.contains(index) else { return }
        equipment.dumbbellStep = steps[index]
        alignHeaviest()
    }

    private func change(heaviest steps: Int) {
        let new = unit.exact(equipment.heaviestDumbbell + equipment.dumbbellStep * steps)
        let lowest = (equipment.fineUntil ?? .zero) + equipment.dumbbellStep
        guard new >= max(lowest, equipment.lightestDumbbell), new <= limit else { return }
        equipment.heaviestDumbbell = new
    }

    /// The heaviest one has to be part of the row.
    private func alignHeaviest() {
        if let last = equipment.dumbbells.loads.last { equipment.heaviestDumbbell = last }
    }
}

/// Three rows of dumbbells. Long rows leave some out, the first and last are always right.
private struct DumbbellShelf: View {
    let loads: [Weight]
    let unit: WeightUnit

    var body: some View {
        VStack(spacing: 8) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                VStack(spacing: 2) {
                    HStack(alignment: .bottom, spacing: 4) {
                        ForEach(row.indices, id: \.self) { index in
                            let load = row[index]
                            Text(load.number(in: unit))
                                .textStyle(.caption)
                                .lineLimit(1)
                                .minimumScaleFactor(0.5)
                                .frame(maxWidth: .infinity)
                                .frame(height: 20 + 14 * share(of: load))
                                .background(Palette.ink, in: .rect(cornerRadius: Metrics.Radius.plate))
                                .foregroundStyle(Palette.onInk)
                        }
                        // Keeps the tiles of a shorter last row as wide as the others.
                        ForEach(0..<(rows[0].count - row.count), id: \.self) { _ in Spacer().frame(maxWidth: .infinity) }
                    }
                    .padding(.horizontal, 8)
                    Capsule().fill(Palette.track).frame(height: 6)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func share(of load: Weight) -> Double {
        load.kilograms / max(1, loads.last?.kilograms ?? 1)
    }

    private var rows: [[Weight]] {
        let every = max(1, (loads.count + 26) / 27)
        var shown = loads.enumerated().filter { $0.offset % every == 0 }.map(\.element)
        if let last = loads.last, shown.last != last { shown[shown.count - 1] = last }
        let perRow = max(1, (shown.count + 2) / 3)
        return stride(from: 0, to: shown.count, by: perRow).map { Array(shown[$0..<min($0 + perRow, shown.count)]) }
    }
}

/// Every dumbbell on its own, five on each shelf. A tap takes it away.
private struct SingleDumbbells: View {
    let loads: [Weight]
    let unit: WeightUnit
    let onRemove: (Weight) -> Void

    private let perRow = 5

    var body: some View {
        VStack(spacing: 8) {
            ForEach(Array(stride(from: 0, to: max(1, loads.count), by: perRow)), id: \.self) { start in
                VStack(spacing: 2) {
                    HStack(spacing: 8) {
                        ForEach(0..<perRow, id: \.self) { offset in
                            if start + offset < loads.count {
                                tile(loads[start + offset])
                            } else {
                                Spacer(minLength: 0).frame(maxWidth: .infinity, minHeight: Metrics.Height.touch)
                            }
                        }
                    }
                    .padding(.horizontal, 8)
                    Capsule().fill(Palette.track).frame(height: 6)
                }
            }
        }
    }

    private func tile(_ load: Weight) -> some View {
        Button { onRemove(load) } label: {
            HStack(spacing: 4) {
                Text(load.number(in: unit)).textStyle(.plate).lineLimit(1).minimumScaleFactor(0.5)
                Image(systemName: "xmark").textStyle(.caption).foregroundStyle(Palette.track)
            }
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, minHeight: Metrics.Height.touch)
            .background(Palette.ink, in: .rect(cornerRadius: Metrics.Radius.plate))
            .foregroundStyle(Palette.onInk)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Remove \(load.formatted(in: unit))"))
        .accessibilityIdentifier("dumbbell-\(load.grams)")
    }
}

/// Types in dumbbells. It stays open, because there is rarely only one.
private struct NewDumbbell: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var equipment: GymEquipment
    let limit: Weight

    @State private var text = ""

    private var unit: WeightUnit { equipment.unit }
    private var loads: [Weight] { equipment.dumbbellLoads ?? [] }
    private var load: Weight? {
        Keypad.value(of: text).map { unit.exact(unit.weight($0)) }.flatMap { $0 > .zero && $0 <= limit ? $0 : nil }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            CloseButton { dismiss() }
            StepHeader(title: "How heavy is it?")
            Text(verbatim: "\(text.isEmpty ? "0" : text) \(unit.label)")
                .textStyle(.numberTitle)
                .foregroundStyle(text.isEmpty ? Palette.quiet : Palette.ink)
                .frame(maxWidth: .infinity)
            Keypad { text = Keypad.text(text, after: $0) }
            Hint(text: loads.isEmpty ? Text("One dumbbell, not the pair.") : Text("Here already: \(names)"))
                .lineLimit(2, reservesSpace: true)
            Button("Add", action: add).buttonStyle(.primary).disabled(load == nil)
        }
        .foregroundStyle(Palette.ink)
        .padding(Metrics.screenMargin)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Palette.ground)
        .presentationDetents([.large])
        .presentationBackground(Palette.ground)
    }

    private var names: String { loads.map { $0.number(in: unit) }.joined(separator: "  ") }

    private func add() {
        guard let load else { return }
        equipment.use(dumbbells: loads + [load])
        text = ""
    }
}

/// Changes the free weights of an existing gym.
struct FreeWeightsEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var gym: Gym

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    StepHeader(title: "Which dumbbells are there?")
                    FreeWeights(equipment: $gym.equipment, needs: model.planNeeds(in: gym))
                }
                .foregroundStyle(Palette.ink)
                .padding(Metrics.screenMargin)
            }
            .background(Palette.ground)
            .safeAreaInset(edge: .bottom) {
                Button("Save") {
                    gym.checkedAt = .now
                    if model.save({ try $0.save(gym) }) { dismiss() }
                }
                .buttonStyle(.primary)
                .padding(Metrics.screenMargin)
            }
            .navigationTitle(gym.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseItem(kind: .cancel) { dismiss() }
            }
        }
    }
}
