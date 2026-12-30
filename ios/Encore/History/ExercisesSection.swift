import SwiftUI
import TrainingCore
import TrainingStore

/// All trained exercises with their picture and how they develop, the best one on top.
struct ExercisesSection: View {
    private struct Item: Identifiable {
        let id: String
        let region: BodyRegion?
        /// The best load of the last session.
        let load: String
        /// Percent against four weeks ago. `nil` without anything to compare with.
        let change: Int?
        let columns: [Int]
    }

    @Environment(AppModel.self) private var model
    let onImport: () -> Void
    @State private var items: [Item] = []
    @State private var region: BodyRegion?
    @State private var search = ""
    @FocusState private var isSearching: Bool
    @State private var isReady = false

    /// With fewer exercises everything is in sight anyway.
    private static let searchableFrom = 10
    /// Days to look back for the comparison.
    private static let period = 28

    var body: some View {
        // Not a `Group`: an empty one would never appear and therefore never load.
        VStack(alignment: .leading, spacing: 0) {
            if isReady, items.isEmpty {
                EmptyHistory(onImport: onImport)
            } else if isReady {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(headline).textStyle(.title).accessibilityAddTraits(.isHeader)
                        Text("Compared with four weeks ago").textStyle(.body).foregroundStyle(Palette.quiet)
                    }
                    if let best, search.isEmpty { hero(best) }
                    if items.count >= Self.searchableFrom {
                        SearchField(prompt: "Find an exercise", text: $search, isFocused: $isSearching)
                    }
                    if search.isEmpty { chips }
                    if shown.isEmpty { Hint(text: Text("No exercise with that name in your history.")) }
                    LazyVGrid(columns: [GridItem(spacing: 8), GridItem()], spacing: 8) {
                        ForEach(shown) { item in
                            NavigationLink(value: ExerciseLink(exerciseID: item.id)) { tile(item) }.buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(Palette.ink)
        .task(id: model.revision) { load() }
    }

    private var headline: LocalizedStringKey {
        let compared = items.filter { $0.change != nil }
        guard compared.count > 1 else { return "Your exercises" }
        let rising = compared.count { ($0.change ?? 0) > 0 }
        return rising == 0 ? "Your exercises hold their level" : "\(rising) of \(compared.count) exercises are rising"
    }

    private var best: Item? {
        items.filter { ($0.change ?? 0) > 1 }.max { ($0.change ?? 0) < ($1.change ?? 0) }
    }

    private var shown: [Item] {
        let name = search.trimmingCharacters(in: .whitespacesAndNewlines)
        guard name.isEmpty else { return items.filter { matches(name, $0.id) } }
        return items.filter { item in region.map { $0 == item.region } ?? (item.id != best?.id) }
    }

    private func matches(_ name: String, _ exerciseID: String) -> Bool {
        ExerciseCatalog.definition(id: exerciseID)?.matches(name, localizedName: exerciseName(exerciseID))
            ?? exerciseName(exerciseID).localizedStandardContains(name)
    }

    private func hero(_ item: Item) -> some View {
        NavigationLink(value: ExerciseLink(exerciseID: item.id)) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Your biggest jump").textStyle(.caption).foregroundStyle(Palette.steel)
                        Text.hyphenated(exerciseName(item.id)).textStyle(.section).multilineTextAlignment(.leading)
                        Text(changeLabel(item.change)).textStyle(.numberLarge).padding(.top, 8)
                    }
                    Spacer(minLength: 0)
                    ExerciseFigure(exerciseID: item.id, isOnDark: true, isMoving: true).frame(width: 132, height: 114)
                }
                PlateSpark(columns: item.columns, color: Palette.card)
            }
            .padding(16)
            .background(Palette.ink, in: .rect(cornerRadius: Metrics.Radius.card))
            .foregroundStyle(Palette.card)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    private var chips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ChipButton(title: Text("All"), isOn: region == nil) { region = nil }
                ForEach(BodyRegion.allCases.filter { region in items.contains { $0.region == region } }, id: \.self) { option in
                    ChipButton(title: Text(option.name), isOn: region == option) { region = option }
                }
            }
            .padding(.horizontal, Metrics.screenMargin)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -Metrics.screenMargin)
    }

    private func tile(_ item: Item) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ZStack {
                if ExerciseCatalog.definition(id: item.id) == nil {
                    Image(systemName: "dumbbell").textStyle(.numberTitle).foregroundStyle(Palette.steel).accessibilityHidden(true)
                }
                ExerciseFigure(exerciseID: item.id)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 92)
            Text.hyphenated(exerciseName(item.id))
                .textStyle(.headline)
                .lineLimit(2, reservesSpace: true)
                .minimumScaleFactor(0.8)
                .multilineTextAlignment(.leading)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(item.load).textStyle(.number).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                Text(changeLabel(item.change)).textStyle(.caption).foregroundStyle(Palette.quiet).fixedSize()
            }
            PlateSpark(columns: item.columns).padding(.top, 4)
        }
        .padding(12)
        .card()
        .accessibilityElement(children: .combine)
    }

    /// Without any weight the repetitions or seconds say more than a zero.
    private static func label(_ best: SetRecord, of exercise: ExerciseDefinition?) -> String {
        if exercise?.movesBodyWeight == true, best.load == .zero { return setLabel(best, of: exercise) }
        return exercise?.label(for: best.load) ?? best.load.formatted
    }

    private func changeLabel(_ change: Int?) -> String {
        guard let change else { return localized("new") }
        return change == 0 ? localized("holds") : change > 0 ? "+\(change) %" : "−\(-change) %"
    }

    private func load() {
        defer { isReady = true }
        items = (model.read { try $0.trainedExerciseIDs() } ?? []).compactMap { id in
            let sessions = model.read { try $0.sessions(of: id) } ?? []
            guard let last = sessions.last, let best = last.sets.max(by: { ($0.load, $0.reps) < ($1.load, $1.reps) }) else { return nil }
            let index = model.strengthIndex(of: id, in: sessions)
            // The last session before the period, otherwise the first one in it.
            let old = sessions.lastIndex { AppModel.days(since: $0.date) >= Self.period }
            let change = (old ?? (sessions.count > 2 ? 0 : nil)).flatMap { old -> Int? in
                guard old < index.count - 1, index[old] > 0, let now = index.last else { return nil }
                return Int(((now / index[old] - 1) * 100).rounded())
            }
            let definition = ExerciseCatalog.definition(id: id)
            return Item(
                id: id, region: definition?.region, load: Self.label(best, of: definition), change: change,
                columns: PlateSpark.columns(for: Array(index.suffix(9))))
        }
    }
}
