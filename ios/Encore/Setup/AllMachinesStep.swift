import SwiftUI
import TrainingCore
import TrainingStore

/// Every kind of machine before the gym is saved. It looks like the page of the gym, but only says what is there: weights and a
/// second machine of a kind can wait until somebody stands in front of them.
struct AllMachinesStep: View {
    @Binding var draft: SetupDraft
    @State private var openedKind: MachineKind?
    @State private var isShowingSmith = false

    var body: some View {
        let hasSmith = draft.equipment.has(.smith)
        HStack(alignment: .firstTextBaseline) {
            StepHeader(title: "All machines", text: "Outlined is what your gym has. Tap anything to change it.")
            Spacer(minLength: 0)
            let count = draft.stationIDs.count + (hasSmith ? 1 : 0)
            Text("\(count)").textStyle(.numberTitle).contentTransition(.numericText())
                .accessibilityLabel(Text("\(count) machines"))
        }
        LazyVGrid(columns: Array(repeating: GridItem(spacing: 8), count: 4), spacing: 8) {
            ForEach(MachineKind.all) { kind in
                tile(kind.id, kind.figure { draft.stationIDs.contains($0.id) }, kind.localizedName, count(of: kind)) { openedKind = kind }
                if kind.id == "squat" {
                    tile("smith", "smith-squat", localized("Smith machine"), hasSmith ? 1 : 0) { isShowingSmith = true }
                }
            }
        }
        .sheet(item: $openedKind) { kind in
            MachineSwitches(title: kind.localizedName) {
                ForEach(kind.variants) { variant in
                    if variant.id != kind.variants.first?.id { Divider() }
                    row(variant)
                }
            }
        }
        .sheet(isPresented: $isShowingSmith) {
            MachineSwitches(title: localized("Smith machine")) {
                MachineRow(
                    id: "smith", exerciseID: "smith-squat", title: localized("Smith machine"),
                    detail: hasSmith
                        ? localized("The bar weighs \(draft.equipment.smithBar.formatted(in: draft.equipment.unit))") : localized("Not here"),
                    isOn: Binding { hasSmith } set: { isOn in animate(Motion.quick) { draft.equipment.set(.smith, isHere: isOn) } })
            }
        }
    }

    private func count(of kind: MachineKind) -> Int {
        kind.variants.count { draft.stationIDs.contains($0.station.id) }
    }

    private func tile(_ id: String, _ figure: String, _ title: String, _ count: Int, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { KindTile(exerciseID: figure, title: title, count: count) }
            .buttonStyle(.plain)
            .accessibilityIdentifier("kind-of-\(id)")
    }

    private func row(_ variant: MachineKind.Variant) -> some View {
        let station = variant.station
        let isHere = draft.stationIDs.contains(station.id)
        // The usual weights, as they will be saved.
        let usual = station.machines(in: Gym(name: "")).first?.loadSummary ?? ""
        return MachineRow(
            id: variant.id, exerciseID: station.exerciseIDs[0], title: variant.localizedName,
            detail: isHere ? usual : localized("Not here"),
            isOn: Binding { isHere } set: { _ in animate(Motion.quick) { draft.stationIDs.formSymmetricDifference([station.id]) } })
    }
}

/// The sheet of one kind of machine in the setup.
private struct MachineSwitches<Rows: View>: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    @ViewBuilder let rows: Rows

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            CloseButton { dismiss() }
            Text(title).textStyle(.title).lineLimit(2).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader)
            ScrollView { VStack(spacing: 0) { rows }.card() }.scrollBounceBehavior(.basedOnSize)
        }
        .foregroundStyle(Palette.ink)
        .padding(Metrics.screenMargin)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Palette.ground)
        .presentationDetents([.fraction(0.6), .large])
        .presentationBackground(Palette.ground)
    }
}
