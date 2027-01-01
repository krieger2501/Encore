import SwiftUI
import TrainingCore
import TrainingStore

/// Whether the gym has a Smith machine, and how heavy its bar is. It looks like the sheet of every other kind.
struct SmithSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let gym: Gym

    @State private var isEditingBars = false

    /// The weight of the bar can change while this is open.
    private var current: Gym { model.setup.gyms.first { $0.id == gym.id } ?? gym }

    var body: some View {
        let bar = current.equipment.smithBar.formatted(in: current.equipment.unit)
        let isHere = model.setup.hasSmithMachine(in: gym.id)
        VStack(alignment: .leading, spacing: 12) {
            CloseButton { dismiss() }
            Text("Smith machine").textStyle(.title).lineLimit(2).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader)
            MachineRow(
                id: "smith", exerciseID: "smith-squat", title: localized("Smith machine"),
                detail: isHere ? localized("The bar weighs \(bar)") : localized("Not here"),
                isOn: Binding { isHere } set: { isOn in
                    animate(Motion.quick) { _ = model.save { try $0.setSmithMachine(isHere: isOn, in: gym.id) } }
                }
            ) { isEditingBars = true }
            .card()
        }
        .foregroundStyle(Palette.ink)
        .padding(Metrics.screenMargin)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Palette.ground)
        .presentationDetents([.fraction(0.75), .large])
        .presentationBackground(Palette.ground)
        .sheet(isPresented: $isEditingBars) { BarsEditor(gym: current) }
    }
}
