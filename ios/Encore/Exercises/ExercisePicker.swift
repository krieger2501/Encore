import SwiftUI
import TrainingCore
import TrainingStore

/// Finds an exercise by picture, part of the body, name or muscle. What Encore does not know can be added.
struct ExercisePicker: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let title: LocalizedStringKey
    /// "Add to Torso B"
    var action: String?
    var replacing: ExerciseDefinition?
    /// Where to start without an exercise to replace.
    var near: BodyRegion?
    /// Exercises for this muscle come first.
    var training: Muscle?
    /// Only offers exercises that need a machine, for a new machine.
    var onlyMachines = false
    let onPick: (ExerciseDefinition) -> Void

    @State private var results: [String: String] = [:]
    @State private var search = ""
    @State private var region: BodyRegion
    @State private var pickedID: String?
    @State private var newExercise: OwnExerciseDraft?
    /// What this gym does not have would only be in the way while training.
    @AppStorage("onlyThisGym") private var onlyThisGym = true
    @FocusState private var isSearching: Bool

    init(
        title: LocalizedStringKey, action: String? = nil, replacing: ExerciseDefinition? = nil, near: BodyRegion? = nil,
        training: Muscle? = nil, onlyMachines: Bool = false, onPick: @escaping (ExerciseDefinition) -> Void
    ) {
        self.title = title
        self.action = action
        self.replacing = replacing
        self.near = near
        self.training = training
        self.onlyMachines = onlyMachines
        self.onPick = onPick
        _region = State(initialValue: replacing?.region ?? near ?? training?.region ?? .chest)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button { dismiss() } label: { Text("Cancel").chip() }.buttonStyle(.plain)
            StepHeader(title: title)
            searchField
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if !words.isEmpty {
                        if found.isEmpty { unknown } else { list(found) }
                    } else {
                        RegionChips(selection: $region)
                        if let gym, !onlyMachines {
                            Toggle(isOn: $onlyThisGym) { Text("Only what \(gym.name) has").textStyle(.headline) }
                                .padding(.horizontal, 16)
                                .frame(minHeight: Metrics.Height.row)
                                .card()
                        }
                        grid
                    }
                }
                .padding(.bottom, 12)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.immediately)
        }
        .foregroundStyle(Palette.ink)
        .padding(.horizontal, Metrics.screenMargin)
        .padding(.top, 16)
        .background(Palette.ground)
        .safeAreaInset(edge: .bottom) { confirmation }
        .sensoryFeedback(.selection, trigger: pickedID)
        .task { results = model.lastResults() }
        .sheet(item: $newExercise) { draft in
            OwnExerciseEditor(draft: draft, action: action) { if draft.isNew { pick($0) } }
        }
    }

    // MARK: - Parts

    private var searchField: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass").textStyle(.headline).accessibilityHidden(true)
            TextField(text: $search, prompt: Text("Name or muscle").foregroundStyle(Palette.quiet)) { Text("Search") }
                .textStyle(.headline)
                .focused($isSearching)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .accessibilityIdentifier("search")
            if !search.isEmpty {
                Button { search = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Palette.darkSteel)
                        .frame(width: Metrics.Height.touch, height: Metrics.Height.touch)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Clear"))
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, search.isEmpty ? 16 : 4)
        .frame(minHeight: Metrics.Height.row)
        .card()
        .overlay {
            RoundedRectangle(cornerRadius: Metrics.Radius.card)
                .strokeBorder(isSearching ? Palette.ink : .clear, lineWidth: Metrics.selectionLine)
        }
        .onChange(of: search) { pickedID = nil }
    }

    private var grid: some View {
        LazyVGrid(columns: [GridItem(spacing: 8), GridItem()], spacing: 8) {
            ForEach(shown) { exercise in
                Button { pickedID = exercise.id } label: {
                    FigureTile(
                        exerciseID: exercise.id, title: exercise.localizedName,
                        detail: results[exercise.id].map { localized("last \($0)") } ?? exercise.equipment.name, isOn: exercise.id == pickedID)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("exercise-\(exercise.id)")
                .accessibilityAddTraits(exercise.id == pickedID ? .isSelected : [])
                .contextMenu { menu(for: exercise) }
            }
        }
    }

    private func list(_ exercises: [ExerciseDefinition]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            VStack(spacing: 0) {
                ForEach(exercises) { exercise in
                    if exercise.id != exercises.first?.id { Divider() }
                    row(exercise)
                }
            }
            .card()
            Button { newExercise = OwnExerciseDraft(name: search) } label: {
                HStack(spacing: 6) {
                    Text("Not there?").textStyle(.body).foregroundStyle(Palette.quiet)
                    Text("Add your own exercise").textStyle(.headline).underline()
                }
                .frame(minHeight: Metrics.Height.touch)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("own-exercise")
        }
    }

    private func row(_ exercise: ExerciseDefinition) -> some View {
        Button {
            pickedID = exercise.id
            isSearching = false
        } label: {
            ExerciseLine(exercise: exercise, detail: detail(of: exercise))
                .padding(.trailing, 16)
                .padding(.vertical, 8)
                .overlay {
                    RoundedRectangle(cornerRadius: Metrics.Radius.card)
                        .strokeBorder(exercise.id == pickedID ? Palette.ink : .clear, lineWidth: Metrics.selectionLine)
                }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("exercise-\(exercise.id)")
        .accessibilityAddTraits(exercise.id == pickedID ? .isSelected : [])
        .contextMenu { menu(for: exercise) }
    }

    /// Nothing fits, so it gets added.
    private var unknown: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 8) {
                Text("Encore does not know “\(name)” yet").textStyle(.section)
                Text("Add it. Then it counts like any other, with suggestions, history and week balance.")
                    .textStyle(.body)
                    .foregroundStyle(Palette.quiet)
            }
            .multilineTextAlignment(.center)
            .padding(20)
            .frame(maxWidth: .infinity)
            .overlay {
                RoundedRectangle(cornerRadius: Metrics.Radius.card)
                    .strokeBorder(Palette.darkSteel, style: .init(lineWidth: 2, dash: [6]))
            }
            if !similar.isEmpty {
                Text("Or do you mean").textStyle(.section).padding(.top, 8).accessibilityAddTraits(.isHeader)
                VStack(spacing: 0) {
                    ForEach(similar) { exercise in
                        if exercise.id != similar.first?.id { Divider() }
                        row(exercise)
                    }
                }
                .card()
            }
        }
    }

    @ViewBuilder
    private var confirmation: some View {
        Group {
            if let picked = model.setup.exercises.first(where: { $0.id == pickedID }) {
                primary(action ?? localized("Take this one"), id: "take") { pick(picked) }
            } else if !words.isEmpty, found.isEmpty, !isSearching || similar.isEmpty {
                primary(localized("Add it yourself"), id: "own-exercise") { newExercise = OwnExerciseDraft(name: name) }
            }
        }
    }

    private func primary(_ title: String, id: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(.primary)
            .accessibilityIdentifier(id)
            .padding(.horizontal, Metrics.screenMargin)
            .padding(.vertical, 12)
            .background(Palette.ground)
    }

    /// Own exercises can be changed where they are found.
    @ViewBuilder
    private func menu(for exercise: ExerciseDefinition) -> some View {
        if let own = model.setup.ownExercises.first(where: { $0.id == exercise.id }) {
            Button("Change exercise", systemImage: "pencil") { newExercise = OwnExerciseDraft(own) }
            Button("Remove exercise", systemImage: "archivebox", role: .destructive) { model.save { try $0.archive(own) } }
        }
    }

    // MARK: - What to show

    private var name: String { search.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var words: [String] { name.split(separator: " ").map(String.init) }
    private var gym: Gym? { model.currentGym }

    private var offered: [ExerciseDefinition] { model.setup.exercises.filter { !onlyMachines || $0.needsMachine } }

    private func isHere(_ exercise: ExerciseDefinition) -> Bool {
        guard let gym, exercise.needsMachine else { return true }
        return !model.setup.machines(for: exercise.id, in: gym.id).isEmpty
    }

    /// One part of the body, the closest matches first.
    private var shown: [ExerciseDefinition] {
        let filters = onlyThisGym && !onlyMachines && gym != nil
        let here = offered.filter { $0.region == region && (!filters || isHere($0)) }
        guard let replacing, replacing.region == region else {
            guard let training else { return byName(here) }
            return byName(here.filter { $0.direct.contains(training) }) + byName(here.filter { !$0.direct.contains(training) })
        }
        let close = ExerciseCatalog.alternatives(to: replacing, among: here)
        return close + byName(here.filter { $0.id != replacing.id && !close.contains($0) })
    }

    /// The search looks everywhere, or something that exists would seem to be missing.
    private var found: [ExerciseDefinition] {
        let found = byName(offered.filter { $0.matches(name, localizedName: $0.localizedName, muscles: muscles(of: $0)) })
        // The name says more than a muscle that also works.
        let named = found.filter { $0.matches(name, localizedName: $0.localizedName) }
        let sorted = named + found.filter { !named.contains($0) }
        guard let region = replacing?.region else { return sorted }
        return sorted.filter { $0.region == region } + sorted.filter { $0.region != region }
    }

    /// Exercises that share a word with the search.
    private var similar: [ExerciseDefinition] {
        let words = words.filter { $0.count > 3 }
        return Array(offered.filter { exercise in words.contains { exercise.matches($0, localizedName: exercise.localizedName) } }.prefix(3))
    }

    private func muscles(of exercise: ExerciseDefinition) -> [String] {
        exercise.direct.map(\.name) + [exercise.region.name]
    }

    /// "EZ bar, last 30 × 9" or "EZ bar, also called Scott curls"
    private func detail(of exercise: ExerciseDefinition) -> String {
        var parts = [exercise.equipment.name]
        if let result = results[exercise.id] {
            parts.append(localized("last \(result)"))
        } else if !isHere(exercise), let gym {
            parts.append(localized("not in \(gym.name)"))
        } else if !exercise.localizedName.localizedStandardContains(name),
            let alias = ([exercise.name] + exercise.aliases).first(where: { $0.localizedStandardContains(name) }) {
            parts.append(localized("also called \(alias)"))
        }
        return parts.joined(separator: ", ")
    }

    private func byName(_ exercises: [ExerciseDefinition]) -> [ExerciseDefinition] {
        exercises.sorted { $0.localizedName.localizedStandardCompare($1.localizedName) == .orderedAscending }
    }

    private func pick(_ exercise: ExerciseDefinition) {
        onPick(exercise)
        dismiss()
    }
}

extension Muscle {
    /// Where most exercises for it are.
    fileprivate var region: BodyRegion? {
        let regions = Dictionary(grouping: ExerciseCatalog.all.filter { $0.direct.contains(self) }, by: \.region)
        return regions.max { $0.value.count < $1.value.count }?.key
    }
}
