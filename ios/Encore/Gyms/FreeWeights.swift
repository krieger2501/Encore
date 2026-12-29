import SwiftUI
import TrainingCore
import TrainingStore

/// Dumbbells of a gym as they stand in the rack, and the way to its bars and plates.
struct FreeWeights: View {
    @Binding var equipment: GymEquipment
    @State private var isShowingBars = false

    private enum Steps: Hashable {
        case every(Weight), mixed
    }

    private var unit: WeightUnit { equipment.unit }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Rack").textStyle(.section).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Text("\(equipment.lightestDumbbell.number(in: unit)) to \(equipment.heaviestDumbbell.formatted(in: unit))").textStyle(.number)
            }
            DumbbellShelf(loads: equipment.dumbbells.loads, unit: unit)
            SegmentBar(
                options: regularSteps.map { (.every($0), $0.formatted(in: unit)) } + [(.mixed, localized("Mixed"))],
                selection: Binding { equipment.fineStep == nil ? .every(equipment.dumbbellStep) : .mixed } set: { use($0) }
            )
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("Dumbbells go up in steps of"))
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
        Button { isShowingBars = true } label: {
            HStack(spacing: 8) {
                Text("Bars and plates").textStyle(.headline)
                Spacer(minLength: 0)
                Text(equipment.bar.formatted(in: unit)).textStyle(.body).foregroundStyle(Palette.quiet)
                Image(systemName: "chevron.right").textStyle(.caption).foregroundStyle(Palette.darkSteel)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: Metrics.Height.row)
            .card()
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $isShowingBars) { BarsSheet(equipment: $equipment) }
        HStack(spacing: 12) {
            Text("Labelled in").textStyle(.headline)
            Spacer(minLength: 0)
            SegmentBar(options: WeightUnit.allCases.map { ($0, $0.label) }, selection: Binding { unit } set: { use($0) }).frame(width: 140)
        }
        .padding(.leading, 16)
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
        withAnimation(.snappy) {
            switch steps {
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
        withAnimation(.snappy) { equipment = unit == .pounds ? .pounds : GymEquipment() }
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
                                .foregroundStyle(Palette.card)
                        }
                        // Keeps the tiles of a shorter last row as wide as the others.
                        ForEach(0..<(rows[0].count - row.count), id: \.self) { _ in Spacer().frame(maxWidth: .infinity) }
                    }
                    .padding(.horizontal, 8)
                    Capsule().fill(Palette.steel).frame(height: 6)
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
                    FreeWeights(equipment: $gym.equipment)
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
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }
}
