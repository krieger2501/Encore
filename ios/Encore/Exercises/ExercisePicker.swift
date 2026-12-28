import SwiftUI
import TrainingCore

/// Finds an exercise by picture, part of the body or name. When swapping, the closest matches come first.
struct ExercisePicker: View {
    @Environment(\.dismiss) private var dismiss
    let title: LocalizedStringKey
    var replacing: ExerciseDefinition?
    /// Where to start without an exercise to replace.
    var near: BodyRegion?
    /// Exercises for this muscle come first.
    var training: Muscle?
    /// Only offers exercises that need a machine.
    var onlyMachines = false
    let onPick: (ExerciseDefinition) -> Void

    @Environment(AppModel.self) private var model
    @State private var results: [String: String] = [:]
    @State private var search = ""
    @State private var region: BodyRegion

    init(
        title: LocalizedStringKey, replacing: ExerciseDefinition? = nil, near: BodyRegion? = nil, training: Muscle? = nil,
        onlyMachines: Bool = false, onPick: @escaping (ExerciseDefinition) -> Void
    ) {
        self.title = title
        self.replacing = replacing
        self.near = near
        self.training = training
        self.onlyMachines = onlyMachines
        self.onPick = onPick
        _region = State(initialValue: replacing?.region ?? near ?? training?.region ?? .chest)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if search.isEmpty { RegionChips(selection: $region) }
                    LazyVGrid(columns: [GridItem(spacing: 8), GridItem()], spacing: 8) {
                        ForEach(matches) { exercise in
                            Button {
                                onPick(exercise)
                                dismiss()
                            } label: {
                                FigureTile(
                                    exerciseID: exercise.id, title: exercise.localizedName,
                                    detail: results[exercise.id].map { localized("last \($0)") } ?? exercise.equipment.name)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Hint(text: Text("Blue shows which muscle works."))
                }
                .padding(.horizontal, Metrics.screenMargin)
                .padding(.vertical, 8)
            }
            .background(Palette.ground)
            .overlay {
                if matches.isEmpty { ContentUnavailableView.search(text: search) }
            }
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("Search"))
            .navigationTitle(title)
            .task { results = model.lastResults() }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }

    private var matches: [ExerciseDefinition] {
        let offered = ExerciseCatalog.all.filter { !onlyMachines || $0.needsMachine }
        guard search.isEmpty else {
            let found = byName(offered.filter { $0.localizedName.localizedStandardContains(search) })
            guard let replacing else { return found }
            return found.filter { $0.region == replacing.region } + found.filter { $0.region != replacing.region }
        }
        let here = offered.filter { $0.region == region }
        guard let replacing, replacing.region == region else {
            guard let training else { return byName(here) }
            return byName(here.filter { $0.direct.contains(training) }) + byName(here.filter { !$0.direct.contains(training) })
        }
        let close = ExerciseCatalog.alternatives(to: replacing).filter { $0.region == region }
        return close + byName(here.filter { $0.id != replacing.id && !close.contains($0) })
    }

    private func byName(_ exercises: [ExerciseDefinition]) -> [ExerciseDefinition] {
        exercises.sorted { $0.localizedName.localizedStandardCompare($1.localizedName) == .orderedAscending }
    }
}

extension Muscle {
    /// Where most exercises for it are.
    fileprivate var region: BodyRegion? {
        let regions = Dictionary(grouping: ExerciseCatalog.all.filter { $0.direct.contains(self) }, by: \.region)
        return regions.max { $0.value.count < $1.value.count }?.key
    }
}
