import SwiftUI
import TrainingCore
import TrainingStore

/// How the exercise looks, what it trains and what happened lately.
struct ExerciseInfo: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let exercise: ExerciseDefinition

    @State private var sessions: [ExerciseSession] = []

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(exercise.localizedName).textStyle(.title).accessibilityAddTraits(.isHeader)
                    ExerciseFigure(exerciseID: exercise.id, isMoving: true)
                        .padding(16)
                        .frame(maxWidth: .infinity)
                        .card()
                    VStack(spacing: 0) {
                        muscles("Works", exercise.direct)
                        if !exercise.indirect.isEmpty {
                            Divider()
                            muscles("Helps", exercise.indirect)
                        }
                        Divider()
                        row("Equipment", exercise.equipment.name)
                    }
                    .padding(.horizontal, 16)
                    .card()
                    if !sessions.isEmpty { latest }
                }
                .foregroundStyle(Palette.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Metrics.screenMargin)
            }
            .background(Palette.ground)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
            }
        }
        .onAppear { sessions = Array((model.read { try $0.sessions(of: exercise.id) } ?? []).suffix(5).reversed()) }
    }

    private var latest: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Latest workouts").textStyle(.section).accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(Array(sessions.enumerated()), id: \.offset) { index, session in
                    if index > 0 { Divider() }
                    row(
                        Text(session.date.shortDay),
                        session.sets.map { "\($0.load.number) × \($0.reps)" }.joined(separator: ", "))
                }
            }
            .padding(.horizontal, 16)
            .card()
        }
    }

    private func muscles(_ title: LocalizedStringKey, _ muscles: Set<Muscle>) -> some View {
        let names = Muscle.allCases.filter(muscles.contains).map(\.name)
        return row(title, names.formatted(.list(type: .and).locale(AppLanguage.current.locale)))
    }

    private func row(_ title: LocalizedStringKey, _ value: String) -> some View {
        row(Text(title), value)
    }

    private func row(_ title: Text, _ value: String) -> some View {
        HStack(spacing: 12) {
            title.textStyle(.body).foregroundStyle(Palette.quiet)
            Spacer(minLength: 0)
            Text(value).textStyle(.headline).multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 8)
        .frame(minHeight: Metrics.Height.touch)
        .accessibilityElement(children: .combine)
    }
}
