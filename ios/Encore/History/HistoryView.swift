import SwiftUI
import TrainingStore

/// What was done and where it leads.
struct HistoryView: View {
    @Environment(AppModel.self) private var model
    /// Lives here, because the empty state disappears as soon as the import is saved.
    @State private var isImporting = false
    @State private var isEmpty = false

    var body: some View {
        @Bindable var model = model

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    SegmentBar(options: options, selection: $model.historyPage, marked: model.hasAimHint ? .aim : nil)
                    switch model.historyPage {
                    case .aim: AimSection()
                    case .week: WeekSection()
                    case .exercises: ExercisesSection()
                    case .year: YearSection()
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Metrics.screenMargin)
            }
            .onPreferenceChange(IsHistoryEmpty.self) { [$isEmpty] in $isEmpty.wrappedValue = $0 }
            .safeAreaInset(edge: .bottom) {
                if isEmpty { firstSteps }
            }
            .background(Palette.ground)
            .toolbarVisibility(.hidden, for: .navigationBar)
            .navigationDestination(for: WorkoutLog.self) { WorkoutDetail(log: $0) }
            .navigationDestination(for: ExerciseLink.self) { ExercisePage(exerciseID: $0.exerciseID, start: .progress) }
            .navigationDestination(for: AllWorkoutsLink.self) { _ in AllWorkouts() }
            .navigationDestination(for: EnergyPage.Link.self) { _ in EnergyPage() }
        }
        .fullScreenCover(isPresented: $isImporting) { ImportGuide() }
        .onChange(of: model.settings.showsBody) { _, isOn in if !isOn { model.historyPage = .week } }
    }

    /// Both stay in sight on the smallest iPhone.
    private var firstSteps: some View {
        VStack(spacing: 4) {
            Button("Import history from another app") { isImporting = true }
                .buttonStyle(.textLink)
                .multilineTextAlignment(.center)
                .foregroundStyle(Palette.ink)
            Button("To your workout") { model.tab = .today }.buttonStyle(.primary)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, Metrics.screenMargin)
        .padding(.vertical, 8)
        .background(Palette.ground)
    }

    private var options: [(value: AppModel.HistoryPage, title: String)] {
        var options = [
            (value: AppModel.HistoryPage.week, title: localized("Week")), (.exercises, localized("Exercises")),
            (.year, localized("Year")),
        ]
        if model.settings.showsBody { options.append((.aim, localized("Goal"))) }
        return options
    }
}

/// Tells the page around it to show the way to the first workout.
nonisolated private struct IsHistoryEmpty: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

/// Shown as long as there is nothing to look at.
struct EmptyHistory: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Your history starts with the first set").textStyle(.title).accessibilityAddTraits(.isHeader)
            Text(
                model.settings.showsMuscles
                    ? "After that you see here what gets stronger and which muscle is still missing."
                    : "After that you see here what gets stronger."
            )
            .textStyle(.body)
            .foregroundStyle(Palette.quiet)
            stairs
        }
        .foregroundStyle(Palette.ink)
        .preference(key: IsHistoryEmpty.self, value: true)
    }

    /// The first step is up next, the others will follow.
    private var stairs: some View {
        HStack(alignment: .bottom, spacing: 12) {
            ForEach(1...6, id: \.self) { column in
                VStack(spacing: 4) {
                    ForEach(0..<column, id: \.self) { _ in
                        let plate = RoundedRectangle(cornerRadius: Metrics.Radius.plate)
                        Group {
                            if column == 1 {
                                plate.fill(Palette.pin)
                            } else {
                                plate.strokeBorder(Palette.track, style: StrokeStyle(lineWidth: 2, dash: [4, 4]))
                            }
                        }
                        .frame(height: 24)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(24)
        .card()
        .accessibilityHidden(true)
    }
}
