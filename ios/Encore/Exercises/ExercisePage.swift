import SwiftUI
import TrainingCore
import TrainingStore

/// Opens an exercise in the history.
struct ExerciseLink: Hashable {
    let exerciseID: String
}

/// The page of an exercise on top of something else, for example during a set.
struct ExerciseSheet: View {
    @Environment(\.dismiss) private var dismiss
    let exerciseID: String
    var machineID: UUID?

    var body: some View {
        NavigationStack {
            ExercisePage(exerciseID: exerciseID, machineID: machineID, start: .technique).toolbar { CloseItem { dismiss() } }
        }
    }
}

/// One exercise, wherever it is opened: how it is done, and where it leads.
struct ExercisePage: View {
    enum Half: Hashable {
        case technique, progress
    }

    @Environment(AppModel.self) private var model
    let exerciseID: String
    var machineID: UUID?
    /// The half that fits the place it was opened from.
    let start: Half

    var body: some View {
        ExerciseContent(progress: ExerciseProgress(exerciseID, on: machineID, model: model), half: start)
    }
}

private struct ExerciseContent: View {
    @Environment(AppModel.self) private var model
    @State private var progress: ExerciseProgress
    @State private var half: ExercisePage.Half

    init(progress: ExerciseProgress, half: ExercisePage.Half) {
        _progress = State(initialValue: progress)
        _half = State(initialValue: half)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                if progress.isReady {
                    // Without any session there is only one half.
                    if !progress.sessions.isEmpty, progress.definition != nil {
                        SegmentBar(options: [(.technique, localized("How to")), (.progress, localized("History"))], selection: $half)
                    }
                    if shown == .technique, let definition = progress.definition {
                        TechniqueSection(exercise: definition)
                    } else {
                        ProgressSection(progress: progress)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Metrics.screenMargin)
        }
        .foregroundStyle(Palette.ink)
        .background(Palette.ground)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if shown == .progress, progress.machineRows.count > 1 {
                ToolbarItem(placement: .primaryAction) { machineMenu }
            }
        }
        .task(id: "\(model.revision) \(progress.period.rawValue)") { progress.load() }
    }

    private var shown: ExercisePage.Half {
        progress.definition == nil ? .progress : progress.sessions.isEmpty ? .technique : half
    }

    private var header: some View {
        HStack(alignment: .bottom, spacing: 12) {
            PageTitle(title: .hyphenated(exerciseName(progress.exerciseID)), detail: place.map { Text($0) })
            if shown == .progress { ExerciseFigure(exerciseID: progress.exerciseID, isMoving: true).frame(width: 104, height: 90) }
        }
    }

    /// The machine belongs to the numbers, not to the movement.
    private var place: String? {
        guard shown == .progress, let row = progress.machineRows.first(where: { $0.id == progress.machineID }) else { return nil }
        return row.name == exerciseName(progress.exerciseID) ? row.gym : "\(row.name), \(row.gym)"
    }

    private var machineMenu: some View {
        Menu {
            Picker("Machine", selection: $progress.machineID) {
                ForEach(progress.machineRows) { Text("\($0.name), \($0.gym)").tag($0.id) }
            }
        } label: {
            Text("Machine")
        }
        .onChange(of: progress.machineID) { progress.load() }
    }
}
