import SwiftUI
import TrainingStore

/// The gyms, opened from the gym chip on the Today screen and from the settings. With a single gym there is nothing to choose,
/// so its page opens right away.
struct GymsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    /// Decided when it opens. The page does not change into a list while a second gym is added.
    @State private var onlyGymID: UUID?
    @State private var isAdding = false
    @State private var countBefore = 0

    init(gyms: [Gym]) {
        _onlyGymID = State(initialValue: gyms.count == 1 ? gyms[0].id : nil)
    }

    var body: some View {
        NavigationStack {
            root
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { CloseItem { dismiss() } }
                .navigationDestination(for: UUID.self) { GymView(gymID: $0) }
        }
        // The new gym is selected already, so the way leads back to where it came from.
        .fullScreenCover(isPresented: $isAdding, onDismiss: { if model.setup.gyms.count > countBefore { dismiss() } }) {
            SetupGuide(mode: .newGym)
        }
    }

    @ViewBuilder
    private var root: some View {
        if let onlyGymID {
            GymView(gymID: onlyGymID, onNewGym: add)
        } else if model.setup.gyms.isEmpty {
            ContentUnavailableView(
                "No gym yet", systemImage: "dumbbell",
                description: Text("Every gym has its own machines, and every machine its own history.")
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Palette.ground)
            .safeAreaInset(edge: .bottom) {
                Button("Set up your gym", action: add).buttonStyle(.primary).padding(Metrics.screenMargin)
            }
        } else {
            GymChoice(onPick: { dismiss() }, onNewGym: add)
        }
    }

    private func add() {
        countBefore = model.setup.gyms.count
        isAdding = true
    }
}

/// Renames a gym.
struct GymEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var gym: Gym
    @FocusState private var isFocused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    TextField(text: $gym.name, prompt: Text("Name of the gym").foregroundStyle(Palette.quiet)) { Text("Name of the gym") }
                        .textStyle(.headline)
                        .focused($isFocused)
                        .submitLabel(.done)
                        .onSubmit(save)
                }
                .listRowBackground(Palette.card)
            }
            .groundedList()
            .safeAreaInset(edge: .bottom) {
                Button("Save", action: save)
                    .buttonStyle(.primary)
                    .disabled(trimmedName.isEmpty)
                    .padding(Metrics.screenMargin)
            }
            .navigationTitle("Rename gym")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseItem(kind: .cancel) { dismiss() }
            }
            .onAppear { isFocused = true }
        }
        .presentationDetents([.large])
        .presentationBackground(Palette.ground)
    }

    private var trimmedName: String {
        gym.name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func save() {
        guard !trimmedName.isEmpty else { return }
        gym.name = trimmedName
        if model.save({ try $0.save(gym) }) { dismiss() }
    }
}
