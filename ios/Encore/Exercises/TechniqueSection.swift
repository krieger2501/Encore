import SwiftUI
import TrainingCore

/// Two sentences per exercise: how to get into position, and what to look for while moving.
enum Technique {
    private static let all: [String: [String: [String]]] = {
        guard let url = Bundle.main.url(forResource: "Technique", withExtension: "json"), let data = try? Data(contentsOf: url)
        else { return [:] }
        return (try? JSONDecoder().decode([String: [String: [String]]].self, from: data)) ?? [:]
    }()

    /// Empty for own exercises.
    static func sentences(for exerciseID: String) -> [String] {
        all[exerciseID]?[AppLanguage.current.rawValue] ?? []
    }
}

/// How an exercise is done and what it trains.
struct TechniqueSection: View {
    @Environment(AppModel.self) private var model
    let exercise: ExerciseDefinition
    @State private var isWritingNote = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ExerciseFigure(exerciseID: exercise.id, isMoving: true)
                .frame(maxWidth: .infinity)
                .frame(height: 220)
                .padding(12)
                .card()
            sentences
            muscles
            note
        }
        .sheet(isPresented: $isWritingNote) { NoteSheet(exercise: exercise, machine: nil) }
    }

    @ViewBuilder
    private var sentences: some View {
        let sentences = Technique.sentences(for: exercise.id)
        if !sentences.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(sentences.indices, id: \.self) { index in
                    HStack(alignment: .top, spacing: 12) {
                        Text("\(index + 1)")
                            .textStyle(.plate)
                            .foregroundStyle(Palette.onInk)
                            .frame(width: Metrics.iconWidth, height: Metrics.iconWidth)
                            .background(Palette.ink, in: .rect(cornerRadius: Metrics.Radius.plate))
                        Text(sentences[index]).textStyle(.headline).fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .accessibilityIdentifier("technique")
        }
    }

    private var muscles: some View {
        HStack(spacing: 16) {
            MuscleMap(work: work).frame(width: 104).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                line("Works", names(exercise.direct))
                if !exercise.indirect.isEmpty { line("Helps", names(exercise.indirect)) }
                line("Equipment", exercise.equipment.name)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .card()
    }

    private var note: some View {
        Button { isWritingNote = true } label: {
            HStack(spacing: 12) {
                TwoLineLabel(title: Text("Your note"), detail: Text(model.setup.notes[exercise.id]?.text ?? localized("Nothing yet")))
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Chevron()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .card()
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("exercise-note")
    }

    private var work: [Muscle: MuscleWork] {
        var work = Dictionary(uniqueKeysWithValues: Muscle.allCases.map { ($0, MuscleWork.open) })
        exercise.indirect.forEach { work[$0] = .started }
        exercise.direct.forEach { work[$0] = .enough }
        return work
    }

    private func names(_ muscles: Set<Muscle>) -> String {
        Muscle.allCases.filter(muscles.contains).map(\.name).formatted(.list(type: .and).locale(AppLanguage.current.locale))
    }

    private func line(_ title: LocalizedStringKey, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).textStyle(.caption).foregroundStyle(Palette.quiet)
            Text(value).textStyle(.headline).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
