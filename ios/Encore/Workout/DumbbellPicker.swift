import SwiftUI
import TrainingCore

/// The chosen dumbbell and the rack it comes from. The yellow pin marks the choice, a hollow one the last time.
struct DumbbellPicker: View {
    let loads: [Weight]
    var unit = WeightUnit.current
    @Binding var selection: Weight
    let last: Weight?
    /// Leaves the drawing out.
    var isCompact = false

    var body: some View {
        VStack(spacing: 12) {
            if !isCompact {
                DumbbellDrawing(load: selection, unit: unit, share: share(of: selection))
                    .animation(.snappy(duration: 0.25), value: selection)
            }
            rack
        }
    }

    private func share(of load: Weight) -> Double {
        guard let heaviest = loads.last, heaviest > .zero else { return 0 }
        return load.kilograms / heaviest.kilograms
    }

    private var rack: some View {
        ScrollViewReader { reader in
            ScrollView(.horizontal) {
                LazyHStack(alignment: .bottom, spacing: 4) {
                    ForEach(loads, id: \.self) { load in
                        tile(load).id(load)
                    }
                }
                .padding(.horizontal, Metrics.screenMargin)
            }
            .scrollIndicators(.hidden)
            .frame(height: 88)
            .onAppear { reader.scrollTo(selection, anchor: .center) }
            .onChange(of: selection) { withAnimation { reader.scrollTo(selection, anchor: .center) } }
        }
        .padding(.horizontal, -Metrics.screenMargin)
        .accessibilityRepresentation {
            Stepper {
                Text("Weight")
            } onIncrement: {
                selection = loads.first { $0 > selection } ?? selection
            } onDecrement: {
                selection = loads.last { $0 < selection } ?? selection
            }
            .accessibilityValue(Text(selection.formatted(in: unit)))
            .accessibilityIdentifier("rack")
        }
    }

    private func tile(_ load: Weight) -> some View {
        Button {
            selection = load
        } label: {
            VStack(spacing: 0) {
                Text(load.number(in: unit))
                    .textStyle(.plate)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(width: 44, height: 40 + 24 * share(of: load))
                    .background(
                        load <= selection ? Palette.steel : Palette.raised, in: .rect(cornerRadius: Metrics.Radius.plate * 2))
                    .foregroundStyle(load <= selection ? Palette.ink : Palette.steel)
                marker(load)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func marker(_ load: Weight) -> some View {
        let isChosen = load == selection
        VStack(spacing: 0) {
            Rectangle().fill(isChosen ? Palette.pin : .clear).frame(width: 6, height: 8)
            Circle()
                .strokeBorder(
                    isChosen ? Palette.pin : load == last ? Palette.darkSteel : .clear, lineWidth: isChosen ? 8 : 2)
                .frame(width: 16, height: 16)
        }
    }
}

/// A dumbbell seen from the side. Heavier ones are larger.
struct DumbbellDrawing: View {
    let load: Weight
    var unit = WeightUnit.current
    /// Between 0 and 1.
    let share: Double

    var body: some View {
        HStack(spacing: 4) {
            head(isOuter: true)
            head(isOuter: false)
            Capsule().fill(Palette.darkSteel).frame(width: 104, height: 18).padding(.horizontal, -8)
            head(isOuter: false)
            head(isOuter: true)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 128)
        .accessibilityHidden(true)
    }

    private func head(isOuter: Bool) -> some View {
        Text(isOuter ? "" : load.number(in: unit))
            .textStyle(.plate)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .foregroundStyle(Palette.ink)
            .frame(width: isOuter ? 24 : 36, height: (56 + 72 * share) * (isOuter ? 0.78 : 1))
            .background(isOuter ? Palette.darkSteel : Palette.steel, in: .rect(cornerRadius: Metrics.Radius.plate * 2))
            .zIndex(1)
    }
}
