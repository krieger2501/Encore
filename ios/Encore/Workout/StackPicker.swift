import SwiftUI
import TrainingCore

/// A weight stack. The yellow pin marks the chosen load, a hollow one the last time.
struct StackPicker: View {
    let loads: [Weight]
    @Binding var selection: Weight
    let last: Weight?

    var body: some View {
        ScrollViewReader { reader in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 4) {
                    ForEach(loads, id: \.self) { load in
                        plate(load).id(load)
                    }
                }
            }
            .scrollIndicators(.hidden)
            .onAppear { reader.scrollTo(selection, anchor: .center) }
            .onChange(of: selection) { old, new in
                // Only follow jumps, like a new suggestion. A tapped plate is already visible.
                if abs((loads.firstIndex(of: old) ?? 0) - (loads.firstIndex(of: new) ?? 0)) > 8 {
                    withAnimation { reader.scrollTo(new, anchor: .center) }
                }
            }
        }
        .frame(width: Metrics.Stack.width)
        .accessibilityRepresentation {
            Stepper {
                Text("Weight")
            } onIncrement: {
                selection = loads.first { $0 > selection } ?? selection
            } onDecrement: {
                selection = loads.last { $0 < selection } ?? selection
            }
            .accessibilityValue(Text(selection.formatted))
            .accessibilityIdentifier("stack")
        }
    }

    private func plate(_ load: Weight) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.2)) { selection = load }
        } label: {
            HStack(spacing: 0) {
                Text(load.number)
                    .textStyle(.plate)
                    .frame(width: Metrics.Stack.plateWidth, height: Metrics.Height.touch)
                    .background(
                        load <= selection ? Palette.steel : Palette.raised,
                        in: .rect(cornerRadius: Metrics.Radius.plate))
                    .foregroundStyle(load <= selection ? Palette.ink : Palette.steel)
                if load == selection {
                    Pin(isFilled: true)
                } else if load == last {
                    Pin(isFilled: false)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
