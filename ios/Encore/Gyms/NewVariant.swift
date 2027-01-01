import SwiftUI
import TrainingCore
import TrainingStore

/// A second machine of the same kind. Only asks what tells the two apart, the first set asks for the rest.
struct NewVariant: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let kind: MachineKind
    let gym: Gym
    /// Of machines that were switched off just now and can still come back.
    let namesInUse: Set<String>

    @State private var stationID: String
    @State private var usesPlates: Bool
    @State private var name = ""
    @State private var photo: Data?
    @FocusState private var isTyping: Bool

    init(kind: MachineKind, gym: Gym, namesInUse: Set<String> = []) {
        self.kind = kind
        self.gym = gym
        self.namesInUse = namesInUse
        _stationID = State(initialValue: kind.variants[0].id)
        _usesPlates = State(initialValue: kind.variants[0].station.usesPlates)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    CloseButton(kind: .cancel) { dismiss() }
                    StepHeader(title: "One more machine", text: "Every machine gets its own weights.")
                    if kind.variants.count > 1 {
                        ChipGrid(options: kind.variants.map { ($0.id, $0.localizedName) }, selection: $stationID)
                    }
                    HStack(spacing: 12) {
                        choice(localized("Stack"), usesPlates: false) { StackMark().frame(width: 72, height: 66) }
                        choice(localized("Plates"), usesPlates: true) { PlatesMark() }
                    }
                    VStack(spacing: 0) {
                        SettingLine(title: "Name") {
                            TextField(text: $name, prompt: Text(suggestedName).foregroundStyle(Palette.quiet)) { Text("Name") }
                                .focused($isTyping)
                                .submitLabel(.done)
                                .accessibilityIdentifier("variant-name")
                        }
                        Divider()
                        PhotoMenu(photo: $photo)
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 16)
                    .card()
                    Hint(text: Text("Name and photo can wait. They help to tell the two apart."))
                }
                .padding(Metrics.screenMargin)
            }
            .scrollDismissesKeyboard(.interactively)
            Button("Add machine", action: save)
                .buttonStyle(.primary)
                .padding(.horizontal, Metrics.screenMargin)
                .padding(.vertical, 12)
        }
        .foregroundStyle(Palette.ink)
        .background(Palette.ground)
        .presentationBackground(Palette.ground)
        .onChange(of: stationID) { usesPlates = station.usesPlates }
    }

    private func choice(_ title: String, usesPlates: Bool, @ViewBuilder picture: () -> some View) -> some View {
        let isOn = usesPlates == self.usesPlates
        return Button { self.usesPlates = usesPlates } label: {
            VStack(spacing: 12) {
                picture().frame(height: 80)
                Text(title).textStyle(.headline).lineLimit(1).minimumScaleFactor(0.7)
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .card()
            .selectionLine(isOn)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier(usesPlates ? "variant-plates" : "variant-stack")
    }

    private var station: Station {
        kind.variants.first { $0.id == stationID }?.station ?? kind.variants[0].station
    }

    /// "Chest press with plates" next to one with a stack. Two cable towers with a stack are "Cable tower" and "Cable tower 2".
    private var suggestedName: String {
        let isSecond = model.setup.devices(in: gym.id).contains { $0.station == station && $0.machine.usesPlates == usesPlates }
        if isSecond { return unused(station.localizedName) }
        return unused(usesPlates ? localized("\(station.localizedName) with plates") : localized("\(station.localizedName) with a stack"))
    }

    private func unused(_ name: String) -> String {
        model.setup.freeName(name, for: station.exerciseIDs[0], in: gym.id, avoiding: namesInUse)
    }

    private func save() {
        let typed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let machines = station.machines(in: gym, name: typed.isEmpty ? suggestedName : unused(typed)).map { machine in
            var machine = machine
            machine.usesPlates = usesPlates
            return machine
        }
        let isSaved = model.save { store in
            for machine in machines { try store.save(machine) }
            if let photo, let first = machines.first { try store.setPhoto(photo, of: first.id) }
        }
        if isSaved { dismiss() }
    }
}
