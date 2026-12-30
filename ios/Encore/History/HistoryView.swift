import SwiftUI
import TrainingStore

/// What was done and where it leads.
struct HistoryView: View {
    @Environment(AppModel.self) private var model
    /// Lives here, because the empty state disappears as soon as the import is saved.
    @State private var isImporting = false

    var body: some View {
        @Bindable var model = model

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    SegmentBar(options: options, selection: $model.historyPage)
                    switch model.historyPage {
                    case .aim: AimSection()
                    case .week: WeekSection { isImporting = true }
                    case .exercises: ExercisesSection { isImporting = true }
                    case .year: YearSection { isImporting = true }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Metrics.screenMargin)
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

    private var options: [(value: AppModel.HistoryPage, title: String)] {
        var options = [
            (value: AppModel.HistoryPage.week, title: localized("Week")), (.exercises, localized("Exercises")),
            (.year, localized("Year")),
        ]
        if model.settings.showsBody { options.append((.aim, localized("Goal"))) }
        return options
    }
}

/// Shown as long as there is nothing to look at.
struct EmptyHistory: View {
    let onImport: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Your history starts with the first set").textStyle(.title).accessibilityAddTraits(.isHeader)
            Text("Or bring it along from another app. Then Encore knows your weights from day one.")
                .textStyle(.body)
                .foregroundStyle(Palette.quiet)
            Button("Import history", action: onImport).buttonStyle(.primary)
        }
        .foregroundStyle(Palette.ink)
    }
}
