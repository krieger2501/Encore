import SwiftUI
import TrainingCore
import TrainingStore

/// Name, weight steps and personal setup of one machine.
struct MachineEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var machine: Machine
    @State private var hasAddOn: Bool
    @State private var addOn: Weight
    @State private var isConfirmingRemoval = false
    @State private var photo: Data?
    @State private var savedPhoto: Data?
    @FocusState private var isTyping: Bool
    @State private var appliesToStation = true
    private let isNew: Bool
    /// Name before editing. Other exercises at the same station share it.
    private let stationName: String

    init(gym: Gym, exercise: ExerciseDefinition) {
        let machine = Machine(
            gymID: gym.id, exerciseID: exercise.id, name: exercise.localizedName,
            lightest: .kilograms(5), heaviest: .kilograms(100), step: .kilograms(5))
        self.init(machine, isNew: true)
    }

    init(machine: Machine) {
        self.init(machine, isNew: false)
    }

    private init(_ machine: Machine, isNew: Bool) {
        self.isNew = isNew
        stationName = machine.name
        _machine = State(initialValue: machine)
        _hasAddOn = State(initialValue: machine.addOn != nil)
        _addOn = State(initialValue: machine.addOn ?? .kilograms(2.5))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    card.listRowInsets(EdgeInsets()).listRowBackground(Palette.ink)
                }
                Section("Name") {
                    TextField("Name", text: $machine.name).textStyle(.headline).focused($isTyping)
                }
                Section {
                    WeightField(title: "Lightest", weight: $machine.lightest)
                    WeightField(title: "Heaviest", weight: $machine.heaviest)
                    WeightField(title: "Step", weight: $machine.step)
                    Toggle(isOn: $hasAddOn) { Text("Add-on weight").textStyle(.body) }
                    if hasAddOn { WeightField(title: "Add-on", weight: $addOn) }
                } header: {
                    Text("Weights")
                } footer: {
                    Hint(text: Text(preview))
                }
                .focused($isTyping)
                if !siblings.isEmpty {
                    Section {
                        Toggle(isOn: $appliesToStation) {
                            TwoLineLabel(
                                title: Text("Same weights for the whole station"),
                                detail: Text("\(siblings.count + 1) exercises use it"))
                        }
                    }
                }
                Section("My setup") {
                    TextField("Seat 4, narrow grip", text: $machine.setup).textStyle(.body).focused($isTyping)
                }
                if !isNew {
                    Section {
                        Button("Remove machine", systemImage: "archivebox", role: .destructive) {
                            isConfirmingRemoval = true
                        }
                        .textStyle(.headline)
                    }
                }
            }
            .groundedList()
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) {
                Button("Save machine", action: save)
                    .buttonStyle(.primary)
                    .disabled(!isValid)
                    .padding(Metrics.screenMargin)
            }
            .navigationTitle(isNew ? "New machine" : "Machine")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { isTyping = false }
                }
            }
            .task {
                guard !isNew else { return }
                savedPhoto = model.read { try $0.photo(of: machine.id) } ?? nil
                photo = savedPhoto
            }
            .confirmationDialog("Remove this machine?", isPresented: $isConfirmingRemoval, titleVisibility: .visible) {
                Button("Remove machine", role: .destructive) {
                    if model.save({ try $0.archive(machine) }) { dismiss() }
                }
            }
        }
    }

    /// The machine as a card, like the ones the crew will share later.
    private var card: some View {
        VStack(alignment: .leading, spacing: 12) {
            MachinePicture(photo: photo, exerciseID: machine.exerciseID, isMoving: true)
                .frame(maxWidth: .infinity)
                .frame(height: photo == nil ? 168 : 220)
                .overlay(alignment: .topTrailing) { PhotoMenu(photo: $photo).padding(photo == nil ? 0 : 8) }
            HStack(alignment: .lastTextBaseline, spacing: 12) {
                TwoLineLabelOnDark(
                    title: Text(machine.name.isEmpty ? exerciseName(machine.exerciseID) : machine.name),
                    detail: Text(exerciseName(machine.exerciseID)))
                Spacer(minLength: 0)
                Text("\(edited.lightest.number)–\(edited.heaviest.formatted)")
                    .textStyle(.number).foregroundStyle(Palette.card).fixedSize()
            }
        }
        .padding(16)
    }

    private var edited: Machine {
        var edited = machine
        edited.name = machine.name.trimmingCharacters(in: .whitespacesAndNewlines)
        edited.setup = machine.setup.trimmingCharacters(in: .whitespacesAndNewlines)
        edited.addOn = hasAddOn ? addOn : nil
        edited.checkedAt = .now
        return edited
    }

    private var isValid: Bool {
        !edited.name.isEmpty && edited.hasValidLoads
    }

    /// Shows the first loads, so a typo is easy to spot.
    private var preview: String {
        guard edited.hasValidLoads else { return localized("These numbers do not fit together yet.") }
        let loads = edited.ladder.loads.map(\.formatted)
        guard loads.count > 5, let last = loads.last else { return loads.joined(separator: ", ") }
        return loads.prefix(4).joined(separator: ", ") + " … " + last
    }

    /// Other exercises at the same cable tower or bench.
    private var siblings: [Machine] {
        guard !isNew else { return [] }
        return model.setup.machines(in: machine.gymID).filter { $0.id != machine.id && $0.name == stationName }
    }

    private func save() {
        let changed = edited
        let others = appliesToStation ? siblings : []
        let isSaved = model.save { store in
            try store.save(changed)
            if photo != savedPhoto { try store.setPhoto(photo, of: changed.id) }
            for var other in others {
                (other.lightest, other.heaviest) = (changed.lightest, changed.heaviest)
                (other.step, other.addOn, other.name) = (changed.step, changed.addOn, changed.name)
                other.checkedAt = changed.checkedAt
                try store.save(other)
            }
        }
        if isSaved { dismiss() }
    }
}

private struct WeightField: View {
    let title: LocalizedStringKey
    @Binding var weight: Weight

    var body: some View {
        LabeledContent {
            HStack(spacing: 4) {
                TextField(
                    title,
                    value: Binding(get: { weight.kilograms }, set: { weight = .kilograms(min(max($0, 0), 1000)) }),
                    format: .number.precision(.fractionLength(0...2)).locale(AppLanguage.current.locale)
                )
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .textStyle(.number)
                .foregroundStyle(Palette.ink)
                Text(verbatim: "kg").textStyle(.body)
            }
        } label: {
            Text(title).textStyle(.body)
        }
    }
}
