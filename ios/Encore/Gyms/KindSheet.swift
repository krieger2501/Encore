import SwiftUI
import TrainingCore
import TrainingStore

/// Leads to a second machine. Stands below what is there already.
struct OneMoreButton: View {
    let title: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: "plus")
                .textStyle(.headline)
                .foregroundStyle(Palette.ink)
                .frame(maxWidth: .infinity, minHeight: Metrics.Height.row)
                .overlay {
                    RoundedRectangle(cornerRadius: Metrics.Radius.card)
                        .strokeBorder(Palette.line, style: .init(lineWidth: 2, dash: [6]))
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("one-more")
    }
}

/// One machine: a tap leads to its weights if there is a way, the switch says whether it stands here.
struct MachineRow: View {
    let id: String
    let exerciseID: String
    let title: String
    let detail: String
    @Binding var isOn: Bool
    var onEdit: (() -> Void)?

    var body: some View {
        HStack(spacing: 8) {
            Button { onEdit?() } label: {
                HStack(spacing: 12) {
                    ExerciseFigure(exerciseID: exerciseID).frame(width: 60, height: 52).opacity(isOn ? 1 : 0.4)
                    TwoLineLabel(title: .hyphenated(title), detail: Text(detail)).multilineTextAlignment(.leading)
                    if isOn, onEdit != nil { Chevron() }
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(!isOn || onEdit == nil)
            .accessibilityIdentifier("edit-\(id)")
            Toggle(isOn: $isOn) { Text(title) }
                .labelsHidden()
                .accessibilityIdentifier("has-\(id)")
        }
        .padding(.leading, 12)
        .padding(.trailing, 16)
        .padding(.vertical, 8)
    }
}

/// All versions of one kind of machine: which of them stand here, and what is on their plates.
struct KindSheet: View {
    private struct Row: Identifiable {
        let variant: MachineKind.Variant
        /// `nil` if there is none here.
        let device: Device?
        let isOn: Bool
        var id: String { device?.id ?? variant.id }
    }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let kind: MachineKind
    let gym: Gym

    /// Switched off just now. They stay in sight until the sheet closes, so a slip is one tap to undo.
    @State private var removed: [Device] = []
    @State private var editedMachine: Machine?
    @State private var isAdding = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            CloseButton { dismiss() }
            Text(kind.localizedName).textStyle(.title).lineLimit(2).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader)
            ScrollView {
                VStack(spacing: 12) {
                    VStack(spacing: 0) {
                        let rows = self.rows
                        ForEach(rows) { row in
                            if row.id != rows.first?.id { Divider() }
                            line(row)
                        }
                    }
                    .card()
                    OneMoreButton(title: "One more of this kind") { isAdding = true }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .foregroundStyle(Palette.ink)
        .padding(Metrics.screenMargin)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Palette.ground)
        .presentationDetents([.fraction(0.75), .large])
        .presentationBackground(Palette.ground)
        .sheet(item: $editedMachine) { MachineEditor(machine: $0) }
        .sheet(isPresented: $isAdding) { NewVariant(kind: kind, gym: gym, namesInUse: Set(removed.map(\.name))) }
    }

    private func line(_ row: Row) -> some View {
        MachineRow(
            id: row.variant.id, exerciseID: row.variant.station.exerciseIDs[0], title: title(of: row), detail: detail(of: row),
            isOn: Binding { row.isOn } set: { set($0, row) }
        ) { editedMachine = row.device?.machine }
    }

    private var rows: [Row] {
        let here = model.setup.devices(in: gym.id)
        return kind.variants.flatMap { variant -> [Row] in
            let known = here + removed.filter { gone in !here.contains { $0.id == gone.id } }
            let own = known.filter { $0.station == variant.station }.sorted { $0.id < $1.id }
            guard !own.isEmpty else { return [Row(variant: variant, device: nil, isOn: false)] }
            return own.map { device in Row(variant: variant, device: device, isOn: here.contains { $0.id == device.id }) }
        }
    }

    private func title(of row: Row) -> String {
        guard let device = row.device, !row.variant.station.isUsualName(device.name) else { return row.variant.localizedName }
        return device.name
    }

    private func detail(of row: Row) -> String {
        guard row.isOn, let device = row.device else { return localized("Not here") }
        let load = device.machine.loadSummary
        // Its own name does not say which version it is.
        let isNamed = kind.variants.count > 1 && !row.variant.station.isUsualName(device.name)
        return isNamed ? "\(row.variant.localizedName), \(load)" : load
    }

    private func set(_ isOn: Bool, _ row: Row) {
        guard let device = row.device else {
            if isOn { animate(Motion.quick) { model.addDevice(at: row.variant.station, in: gym) } }
            return
        }
        animate(Motion.quick) {
            if isOn {
                // They were read before they were removed, so saving them brings them back.
                _ = model.save { store in for machine in device.machines { try store.save(machine) } }
            } else {
                removed = removed.filter { $0.id != device.id } + [device]
                _ = model.save { try $0.archive(device.machines) }
            }
        }
    }
}
