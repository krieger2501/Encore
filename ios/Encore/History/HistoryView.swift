import SwiftUI
import TrainingStore

/// What was done and where it leads.
struct HistoryView: View {
    private enum Section: Hashable {
        case week, exercises, year, body
    }

    @Environment(AppModel.self) private var model
    @State private var section = Section.week
    /// Lives here, because the empty state disappears as soon as the import is saved.
    @State private var isImporting = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    SegmentBar(options: options, selection: $section)
                    switch section {
                    case .body: BodySection()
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
            .navigationDestination(for: ExercisePage.self) { ExerciseDetail(exerciseID: $0.exerciseID) }
        }
        .fullScreenCover(isPresented: $isImporting) { ImportGuide() }
        .onChange(of: model.showsBody) { section = .week }
    }

    private var options: [(value: Section, title: String)] {
        var options = [
            (value: Section.week, title: localized("Week")), (.exercises, localized("Exercises")),
            (.year, localized("Year")),
        ]
        if model.showsBody { options.append((.body, localized("Body"))) }
        return options
    }
}

/// Opens one exercise in the history.
struct ExercisePage: Hashable {
    let exerciseID: String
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
