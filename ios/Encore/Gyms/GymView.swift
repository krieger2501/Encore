import SwiftUI
import TrainingCore
import TrainingStore

/// One gym: the way to everything in it, then the machines of the plan, which can be many.
struct GymView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let gymID: UUID
    /// Only for a single gym. Otherwise the list of gyms offers it.
    var onNewGym: (() -> Void)?

    @State private var hasSetPlace = false
    @State private var isRenaming = false
    @State private var isEditingWeights = false
    @State private var isConfirmingRemoval = false
    @State private var newMachine: NewMachine?
    @State private var editedMachine: Machine?
    @State private var openedKind: MachineKind?

    private var gym: Gym? {
        model.setup.gyms.first { $0.id == gymID }
    }

    var body: some View {
        let planned = model.plannedMachines
        List {
            Group {
                Section {} header: { PageTitle(title: Text(gym?.name ?? "")).listHeader() }
                if let gym {
                    Section {
                        NavigationLink {
                            GymOverview(gym: gym)
                        } label: {
                            HStack {
                                Text("All machines").textStyle(.headline)
                                Spacer(minLength: 8)
                                Text("\(model.setup.stationCount(in: gymID))").textStyle(.number)
                            }
                        }
                        .accessibilityIdentifier("all-machines")
                        Button("Dumbbells and plates", systemImage: "scalemass") { isEditingWeights = true }.textStyle(.headline)
                    }
                }
                if !planned.isEmpty {
                    Section {
                        ForEach(planned) { row($0) }
                    } header: {
                        SectionTitle("For your plan").listHeader()
                    }
                }
                if model.settings.showsCrew, !model.crew.crews.isEmpty, let gym {
                    Section { SharingRows(gym: gym) } header: { SectionTitle("Crews that can use this gym").listHeader() }
                }
                if model.settings.detectsGym, model.setup.gyms.count > 1, let gym {
                    Section {
                        Button("I am here right now", systemImage: "location") {
                            Task { hasSetPlace = await model.setPlace(of: gym) }
                        }
                        .textStyle(.headline)
                    } footer: {
                        Hint(text: Text(hasSetPlace ? "Encore knows this place now." : "Tells Encore where this gym is."))
                    }
                }
                Section {
                    Button("Rename gym", systemImage: "pencil") { isRenaming = true }
                    Button("Remove gym", systemImage: "archivebox", role: .destructive) { isConfirmingRemoval = true }
                }
                .textStyle(.headline)
                if let onNewGym {
                    Section {
                        NewGymField(action: onNewGym)
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Palette.ground)
                    }
                }
            }
            .listRowBackground(Palette.card)
        }
        .groundedList()
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Remove this gym?", isPresented: $isConfirmingRemoval, titleVisibility: .visible) {
            Button("Remove gym", role: .destructive, action: remove)
        } message: {
            Text("It disappears from your lists together with its machines.")
        }
        .sheet(isPresented: $isRenaming) { if let gym { GymEditor(gym: gym) } }
        .sheet(isPresented: $isEditingWeights) { if let gym { FreeWeightsEditor(gym: gym) } }
        .sheet(item: $newMachine) { MachineEditor(gym: $0.gym, exercise: $0.exercise) }
        .sheet(item: $editedMachine) { MachineEditor(machine: $0) }
        .sheet(item: $openedKind) { kind in if let gym { KindSheet(kind: kind, gym: gym) } }
    }

    private func row(_ planned: PlannedMachine) -> some View {
        let devices = model.devices(for: planned, in: gymID)
        return Button { open(planned, devices) } label: {
            HStack(spacing: 12) {
                ExerciseFigure(exerciseID: planned.exercise.id).frame(width: 60, height: 52).opacity(devices.isEmpty ? 0.4 : 1)
                TwoLineLabel(title: .hyphenated(planned.name), detail: Text(detail(of: planned, devices)))
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Chevron()
            }
        }
        .accessibilityIdentifier("planned-\(planned.id)")
    }

    /// One machine opens right away. If there are several or none, its kind shows what else there is.
    private func open(_ planned: PlannedMachine, _ devices: [Device]) {
        guard let gym else { return }
        let kind = MachineKind.all.first { $0.variants.contains { $0.station == planned.station } }
        if devices.count == 1 {
            editedMachine = devices[0].machine
        } else if let kind {
            openedKind = kind
        } else {
            newMachine = NewMachine(gym: gym, exercise: planned.exercise)
        }
    }

    private func detail(of planned: PlannedMachine, _ devices: [Device]) -> String {
        guard let device = devices.first else {
            let other = model.replacement(for: planned.exercise.id, in: gymID)
            return other.map { localized("Not here, instead: \($0.localizedName)") } ?? localized("No machine here yet")
        }
        if devices.count > 1 {
            let last = model.setup.machines(for: planned.exercise.id, in: gymID).first?.name ?? device.name
            return localized("\(devices.count) here, \(last)")
        }
        if device.machine.checkedAt == nil { return localized("Encore asks at the first set") }
        let isNamed = planned.station.map { !$0.isUsualName(device.name) } ?? (device.name != planned.name)
        return isNamed ? "\(device.name), \(device.machine.loadSummary)" : device.machine.loadSummary
    }

    private func remove() {
        guard let gym, model.save({ try $0.archive(gym) }) else { return }
        dismiss()
    }
}
