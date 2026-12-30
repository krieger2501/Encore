import SwiftUI
import TrainingCore
import TrainingStore

/// All machines of one gym.
struct GymView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let gymID: UUID

    @State private var isPicking = false
    @State private var hasSetPlace = false
    @State private var isRenaming = false
    @State private var isEditingWeights = false
    @State private var isConfirmingRemoval = false
    @State private var newMachine: NewMachine?
    @State private var pickedExercise: ExerciseDefinition?
    @State private var editedMachine: Machine?

    private var gym: Gym? {
        model.setup.gyms.first { $0.id == gymID }
    }

    var body: some View {
        List {
            Section {} header: {
                PageTitle(title: Text(gym?.name ?? ""), detail: Text("\(model.setup.stationCount(in: gymID)) machines")).listHeader()
            }
            Section {
                Button("Dumbbells and plates", systemImage: "scalemass") { isEditingWeights = true }
                Button("Add machine", systemImage: "plus") { isPicking = true }
            }
            .textStyle(.headline)
            if model.settings.showsCrew, !model.crew.crews.isEmpty, let gym {
                Section { SharingRows(gym: gym) } header: { SectionTitle("Crews that can use this gym").listHeader() }
            }
            ForEach(BodyRegion.allCases, id: \.self) { region in
                let machines = machines(for: region)
                if !machines.isEmpty {
                    Section {
                        ForEach(machines) { machine in
                            Button {
                                editedMachine = machine
                            } label: {
                                HStack(spacing: 12) {
                                    ExerciseFigure(exerciseID: machine.exerciseID).frame(width: 60, height: 52)
                                    TwoLineLabel(title: .hyphenated(title(of: machine)), detail: Text(detail(of: machine)))
                                }
                            }
                        }
                    } header: {
                        SectionTitle(Text(region.name)).listHeader()
                    }
                }
            }
            if model.settings.detectsGym, let gym {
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
        }
        .groundedList()
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Remove this gym?", isPresented: $isConfirmingRemoval, titleVisibility: .visible) {
            Button("Remove gym", role: .destructive, action: remove)
        } message: {
            Text("It disappears from your lists together with its machines.")
        }
        .sheet(isPresented: $isPicking, onDismiss: openEditor) {
            ExercisePicker(title: "What is it for?", action: localized("Continue"), onlyMachines: true) { pickedExercise = $0 }
        }
        .sheet(isPresented: $isRenaming) { if let gym { GymEditor(gym: gym) } }
        .sheet(isPresented: $isEditingWeights) { if let gym { FreeWeightsEditor(gym: gym) } }
        .sheet(item: $newMachine) { MachineEditor(gym: $0.gym, exercise: $0.exercise) }
        .sheet(item: $editedMachine) { MachineEditor(machine: $0) }
    }

    private func machines(for region: BodyRegion) -> [Machine] {
        model.setup.machines(in: gymID).filter {
            ExerciseCatalog.definition(id: $0.exerciseID)?.region == region
        }
    }

    private func title(of machine: Machine) -> String {
        ExerciseCatalog.definition(id: machine.exerciseID)?.localizedName ?? machine.name
    }

    private func detail(of machine: Machine) -> String {
        machine.name == title(of: machine) ? machine.loadSummary : "\(machine.name), \(machine.loadSummary)"
    }

    /// The editor can only open after the picker is gone.
    private func openEditor() {
        guard let gym, let exercise = pickedExercise else { return }
        pickedExercise = nil
        newMachine = NewMachine(gym: gym, exercise: exercise)
    }

    private func remove() {
        guard let gym, model.save({ try $0.archive(gym) }) else { return }
        dismiss()
    }
}
