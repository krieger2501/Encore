import SwiftUI
import TrainingStore

/// All gyms, opened from the gym menu on the Today screen.
struct GymsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var isAdding = false

    var body: some View {
        NavigationStack {
            List {
                Group {
                    if !model.setup.gyms.isEmpty { Section {} header: { PageTitle(title: Text("Your gyms")).listHeader() } }
                    Section {
                        ForEach(model.setup.gyms) { gym in
                            NavigationLink(value: gym.id) {
                                TwoLineLabel(title: Text(gym.name), detail: Text("\(model.setup.stationCount(in: gym.id)) machines"))
                            }
                        }
                    }
                }
                .listRowBackground(Palette.card)
            }
            .groundedList()
            .overlay {
                if model.isLoaded, model.setup.gyms.isEmpty {
                    ContentUnavailableView(
                        "No gym yet", systemImage: "dumbbell",
                        description: Text("Every gym has its own machines, and every machine its own history."))
                }
            }
            .safeAreaInset(edge: .bottom) {
                if model.isLoaded, model.setup.gyms.isEmpty {
                    Button("Set up your gym") { isAdding = true }.buttonStyle(.primary).padding(Metrics.screenMargin)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseItem { dismiss() }
                ToolbarItem(placement: .primaryAction) {
                    Button("New gym", systemImage: "plus") { isAdding = true }
                }
            }
            .navigationDestination(for: UUID.self) { GymView(gymID: $0) }
            .fullScreenCover(isPresented: $isAdding) { SetupGuide(mode: .newGym) }
        }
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
