import CrewKit
import SwiftUI
import TrainingCore
import TrainingStore

/// The machines somebody else set up, ready to take over.
struct SharedGymView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let gym: Crew.Gym
    let crewID: UUID
    @State private var content: SharedGym?

    private var crew: Crew? { model.crew.crews.first { $0.id == crewID } }
    private var isKnown: Bool { model.setup.gyms.contains { $0.name == gym.name } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(gym.name)
                        .textStyle(.display)
                        .lineLimit(2)
                        .minimumScaleFactor(0.5)
                        .accessibilityAddTraits(.isHeader)
                    Text("Set up by \(owner), \(localized("\(gym.machineCount) machines")). You do not have to enter them.")
                        .textStyle(.body)
                        .foregroundStyle(Palette.quiet)
                }
                if let content {
                    LazyVGrid(columns: Array(repeating: GridItem(spacing: 8), count: 2), spacing: 8) {
                        ForEach(content.machines.indices, id: \.self) { tile(content.machines[$0]) }
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Your settings stay yours").textStyle(.headline)
                        Hint(text: Text("You enter seat, grip and weights yourself. Nobody else sees them."))
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card()
                } else if model.crew.failure == nil {
                    ProgressView().frame(maxWidth: .infinity)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Metrics.screenMargin)
        }
        .background(Palette.ground)
        .foregroundStyle(Palette.ink)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarVisibility(.visible, for: .navigationBar)
        .toolbarVisibility(.hidden, for: .tabBar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            CrewAction(title: isKnown ? "You have this gym" : "Take over the gym", isEnabled: content != nil && !isKnown) {
                if let content, model.adopt(content) { dismiss() }
            }
        }
        .task {
            model.crew.failure = nil
            guard let crew else { return }
            content = await model.crew.gym(gym, in: crew)
        }
    }

    private var owner: String { crew?.members.first { $0.id == gym.member }?.name ?? "" }

    private func tile(_ machine: SharedGym.Machine) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ExerciseFigure(exerciseID: machine.exerciseID).frame(maxWidth: .infinity).frame(height: 96)
            TwoLineLabel(
                title: Text(ExerciseCatalog.definition(id: machine.exerciseID)?.localizedName ?? machine.name),
                detail: Text("\(machine.lightest.number) to \(machine.heaviest.formatted)"))
                .lineLimit(2)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .card()
        .accessibilityElement(children: .combine)
    }
}

/// Which crews may take over one of the own gyms.
struct SharingRows: View {
    @Environment(AppModel.self) private var model
    let gym: Gym

    var body: some View {
        ForEach(model.crew.crews) { crew in
            Toggle(isOn: Binding { crew.gyms.contains { $0.id == gym.id } } set: { share($0, with: crew) }) {
                Text(crew.name).textStyle(.headline)
            }
            .disabled(model.crew.isWorking)
        }
    }

    private func share(_ isOn: Bool, with crew: Crew) {
        Task {
            if isOn {
                await model.crew.share(model.shared(gym), id: gym.id, with: crew)
            } else {
                await model.crew.unshare(gym.id, from: crew)
            }
        }
    }
}
