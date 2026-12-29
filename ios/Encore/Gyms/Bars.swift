import SwiftUI
import TrainingCore
import TrainingStore

/// How heavy the bars are and which plates there are.
struct Bars: View {
    @Binding var equipment: GymEquipment

    private var unit: WeightUnit { equipment.unit }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            StepHeader(title: "Bars and plates")
            VStack(spacing: 8) {
                bar(.barbell, localized("Nearly always \(usual(20, 45))"), \.bar)
                bar(.ezBar, localized("Mostly \(usual(10, 20))"), \.ezBar)
                bar(.smith, localized("Often between \(usual(10, 20)) and \(usual(25, 45))"), \.smithBar)
                bar(.trapBar, localized("Often between \(usual(20, 45)) and \(usual(30, 65))"), \.trapBar)
            }
            HStack(alignment: .firstTextBaseline) {
                Text("Plates").textStyle(.section).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Text("Tap what is missing").textStyle(.caption).foregroundStyle(Palette.quiet)
            }
            plates
        }
        .foregroundStyle(Palette.ink)
    }

    private func usual(_ kilograms: Double, _ pounds: Double) -> String {
        unit.weight(unit == .kilograms ? kilograms : pounds).formatted(in: unit)
    }

    private func bar(_ kind: Equipment, _ detail: String, _ weight: WritableKeyPath<GymEquipment, Weight>) -> some View {
        let step = unit.weight(unit == .kilograms ? 0.5 : 1)
        func change(_ direction: Int) {
            let new = unit.exact(equipment[keyPath: weight] + step * direction)
            if new > .zero, new <= .kilograms(50) { equipment[keyPath: weight] = new }
        }
        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 8) {
                BarDrawing(kind: kind).frame(width: 120, height: 28)
                TwoLineLabel(title: Text(kind.name), detail: Text(detail)).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            ValueStepper(
                value: equipment[keyPath: weight].formatted(in: unit), lessLabel: Text("Lighter"), moreLabel: Text("Heavier"),
                onLess: { change(-1) }, onMore: { change(1) })
        }
        .padding(16)
        .card()
    }

    private var plates: some View {
        let all = Set(GymEquipment.standardPlates(in: unit) + equipment.plates).sorted(by: >)
        return HStack(alignment: .center, spacing: 6) {
            ForEach(all, id: \.self) { plate in
                let isOn = equipment.plates.contains(plate)
                let share = (plate.kilograms / (all.first?.kilograms ?? 25)).squareRoot()
                Button {
                    withAnimation(.snappy) { toggle(plate) }
                } label: {
                    Text(plate.number(in: unit))
                        .textStyle(share > 0.5 ? .plate : .caption)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40 + 80 * share)
                        .background(isOn ? Palette.ink : Palette.ground, in: .rect(cornerRadius: Metrics.Radius.plate * 2))
                        .overlay {
                            RoundedRectangle(cornerRadius: Metrics.Radius.plate * 2)
                                .strokeBorder(isOn ? Palette.ink : Palette.darkSteel, style: .init(lineWidth: 2, dash: isOn ? [] : [5]))
                        }
                        .foregroundStyle(isOn ? Palette.card : Palette.quiet)
                        .frame(height: 124)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(plate.formatted(in: unit)))
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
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

/// The outline of a bar from the front.
private struct BarDrawing: View {
    let kind: Equipment

    var body: some View {
        Canvas { context, size in
            let (width, middle) = (size.width, size.height / 2)
            var bar = Path()
            switch kind {
            case .ezBar:
                let points = [(0, 0), (0.28, 0), (0.36, -0.3), (0.44, 0.4), (0.5, 0), (0.56, 0.4), (0.64, -0.3), (0.72, 0), (1, 0)]
                bar.addLines(points.map { CGPoint(x: 4 + (width - 8) * $0.0, y: middle + size.height * $0.1) })
            case .trapBar:
                bar.addLines([CGPoint(x: 4, y: middle), CGPoint(x: width * 0.24, y: middle)])
                bar.addLines([
                    CGPoint(x: width * 0.24, y: middle), CGPoint(x: width * 0.36, y: 3), CGPoint(x: width * 0.64, y: 3),
                    CGPoint(x: width * 0.76, y: middle), CGPoint(x: width * 0.64, y: size.height - 3),
                    CGPoint(x: width * 0.36, y: size.height - 3), CGPoint(x: width * 0.24, y: middle),
                ])
                bar.addLines([CGPoint(x: width * 0.76, y: middle), CGPoint(x: width - 4, y: middle)])
            default:
                bar.addLines([CGPoint(x: 4, y: middle), CGPoint(x: width - 4, y: middle)])
            }
            context.stroke(bar, with: .color(Palette.darkSteel), style: .init(lineWidth: 4, lineJoin: .round))
            if kind == .smith {
                for x in [0.2, 0.8] {
                    context.fill(Path(CGRect(x: width * x - 2, y: 0, width: 4, height: size.height)), with: .color(Palette.steel))
                }
            }
            for x in [2, width - 8] {
                context.fill(Path(roundedRect: CGRect(x: x, y: 1, width: 6, height: size.height - 2), cornerRadius: 2), with: .color(Palette.ink))
            }
        }
        .accessibilityHidden(true)
    }
}

/// Part of something that is saved later.
struct BarsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var equipment: GymEquipment

    var body: some View {
        ScrollView { Bars(equipment: $equipment).padding(Metrics.screenMargin) }
            .background(Palette.ground)
            .safeAreaInset(edge: .bottom) {
                Button("Done") { dismiss() }
                    .buttonStyle(.primary)
                    .padding(.horizontal, Metrics.screenMargin)
                    .padding(.vertical, 12)
                    .background(Palette.ground)
            }
    }
}

/// Changes the bars and plates of an existing gym.
struct BarsEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var gym: Gym

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Button { dismiss() } label: { Text("Cancel").chip() }.buttonStyle(.plain)
                Bars(equipment: $gym.equipment)
            }
            .padding(Metrics.screenMargin)
        }
        .background(Palette.ground)
        .safeAreaInset(edge: .bottom) {
            Button("Save") {
                gym.checkedAt = .now
                if model.save({ try $0.save(gym) }) { dismiss() }
            }
            .buttonStyle(.primary)
            .padding(.horizontal, Metrics.screenMargin)
            .padding(.vertical, 12)
            .background(Palette.ground)
        }
    }
}
