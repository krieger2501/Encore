import SwiftUI
import TrainingCore
import TrainingStore

/// Dumbbells and plates of a gym, drawn as they stand there.
struct FreeWeights: View {
    @Binding var equipment: GymEquipment

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Dumbbells").textStyle(.section).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Text("\(equipment.lightestDumbbell.number) to \(equipment.heaviestDumbbell.formatted)").textStyle(.number)
            }
            DumbbellShelf(loads: equipment.dumbbells.loads)
            SegmentBar(
                options: [1, 2, 2.5].map(Weight.kilograms).map { ($0, $0.formatted) },
                selection: Binding { equipment.dumbbellStep } set: { use(step: $0) }
            )
            .accessibilityLabel(Text("Dumbbells go up in steps of"))
            heaviest
        }
        VStack(alignment: .leading, spacing: 12) {
            Text("Plates").textStyle(.section).accessibilityAddTraits(.isHeader)
            plates
            Hint(text: Text("Tap a plate if there is none."))
        }
    }

    private var heaviest: some View {
        HStack(spacing: 12) {
            Text("Heaviest").textStyle(.headline)
            Spacer(minLength: 0)
            step("minus", Text("Lighter")) { change(by: -1) }
            Text(equipment.heaviestDumbbell.formatted).textStyle(.number).contentTransition(.numericText())
                .frame(minWidth: 72)
            step("plus", Text("Heavier")) { change(by: 1) }
        }
        .padding(.leading, 16)
        .padding(6)
        .card()
    }

    private func step(_ icon: String, _ label: Text, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.snappy) { action() }
        } label: {
            Image(systemName: icon)
                .textStyle(.headline)
                .frame(width: Metrics.Height.touch, height: Metrics.Height.touch)
                .background(Palette.ink, in: .rect(cornerRadius: Metrics.Radius.control))
                .foregroundStyle(Palette.card)
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(label)
    }

    private var plates: some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: Metrics.Radius.plate).fill(Palette.darkSteel).frame(width: 10, height: 46)
            ForEach(PlatePlanner.standardPlates, id: \.self) { plate in
                let isOn = equipment.plates.contains(plate)
                let share = (plate.kilograms / 25).squareRoot()
                Button {
                    withAnimation(.snappy) { toggle(plate) }
                } label: {
                    Text(plate.number)
                        .textStyle(share > 0.5 ? .plate : .caption)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40 + 92 * share)
                        .background(isOn ? Palette.ink : Palette.ground, in: .rect(cornerRadius: Metrics.Radius.plate * 2))
                        .overlay {
                            RoundedRectangle(cornerRadius: Metrics.Radius.plate * 2)
                                .strokeBorder(isOn ? Palette.ink : Palette.darkSteel, style: .init(lineWidth: 2, dash: isOn ? [] : [5]))
                        }
                        .foregroundStyle(isOn ? Palette.card : Palette.quiet)
                        .frame(height: 136)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(plate.formatted))
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(.horizontal, 20)
        .background { Rectangle().fill(Palette.darkSteel).frame(height: 10) }
    }

    private func use(step: Weight) {
        let count = max(1, equipment.heaviestDumbbell.grams / step.grams)
        withAnimation(.snappy) {
            equipment.dumbbellStep = step
            equipment.lightestDumbbell = step
            equipment.heaviestDumbbell = step * count
        }
    }

    private func change(by steps: Int) {
        let heaviest = equipment.heaviestDumbbell + equipment.dumbbellStep * steps
        guard heaviest >= equipment.lightestDumbbell, heaviest <= .kilograms(100) else { return }
        equipment.heaviestDumbbell = heaviest
    }

    private func toggle(_ plate: Weight) {
        if equipment.plates.contains(plate) {
            guard equipment.plates.count > 1 else { return }
            equipment.plates.removeAll { $0 == plate }
        } else {
            equipment.plates = (equipment.plates + [plate]).sorted(by: >)
        }
    }
}

/// Three rows of dumbbells. Long rows leave some out, the first and last are always right.
private struct DumbbellShelf: View {
    let loads: [Weight]

    var body: some View {
        VStack(spacing: 8) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                VStack(spacing: 2) {
                    HStack(alignment: .bottom, spacing: 4) {
                        ForEach(row.indices, id: \.self) { index in
                            let load = row[index]
                            Text(load.number)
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
                VStack(alignment: .leading, spacing: 24) { FreeWeights(equipment: $gym.equipment) }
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
