import SwiftUI
import TrainingCore
import TrainingStore

/// The first exercise of a workout without a plan.
struct FreeStart: View {
    @Environment(AppModel.self) private var model
    let gym: Gym
    let onCancel: () -> Void
    let onStart: () -> Void

    @State private var pickedID: String?
    @State private var isSearching = false
    @State private var open: [FreeSuggestion] = []
    @State private var often: [FreeSuggestion] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Button(action: onCancel) { Text("Cancel").chip() }.buttonStyle(.plain)
            Text("What do you start with?").textStyle(.title).accessibilityAddTraits(.isHeader)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    SearchLink { isSearching = true }
                    group("Still open this week", open)
                    group("You do it often", often)
                    if open.isEmpty, often.isEmpty { Hint(text: Text("Pick one exercise. Afterwards Encore asks what comes next.")) }
                }
            }
            .scrollIndicators(.hidden)
            if let picked {
                Button("Let's go") { start(picked.exercise) }.buttonStyle(.primary).accessibilityIdentifier("start-free")
            }
        }
        .foregroundStyle(Palette.ink)
        .padding(.horizontal, Metrics.screenMargin)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Palette.ground)
        .task { (open, often) = model.freeSuggestions(in: gym) }
        .sheet(isPresented: $isSearching) {
            ExercisePicker(title: "Find an exercise", action: localized("Start with it")) { start($0) }
        }
    }

    private var picked: FreeSuggestion? {
        let all = open + often
        return all.first { $0.id == pickedID } ?? all.first
    }

    @ViewBuilder
    private func group(_ title: LocalizedStringKey, _ suggestions: [FreeSuggestion]) -> some View {
        if !suggestions.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).textStyle(.section).accessibilityAddTraits(.isHeader)
                ForEach(suggestions) { suggestion in
                    ExerciseCard(
                        exercise: suggestion.exercise, detail: suggestion.detail, value: suggestion.load, isOn: suggestion.id == picked?.id
                    ) { pickedID = suggestion.id }
                }
            }
        }
    }

    private func start(_ exercise: ExerciseDefinition) {
        model.train(exercise, in: gym)
        onStart()
    }
}

/// After every exercise of a workout without a plan: what was done, and what would go well with it.
struct FreeNext: View {
    @Environment(AppModel.self) private var model
    let log: WorkoutLog
    let gym: Gym
    let onFinish: () -> Void

    @State private var pickedID: String?
    @State private var isSearching = false
    @State private var suggestions: [FreeSuggestion] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let minutes = max(0, Int(context.date.timeIntervalSince(log.workout.startedAt) / 60))
                let left = model.rest(in: log).map { max(0, Int($0.upperBound.timeIntervalSince(context.date).rounded(.up))) } ?? 0
                HStack {
                    Text("\(log.workout.name), \(minutes) min").textStyle(.headline)
                    Spacer(minLength: 0)
                    if left > 0 {
                        Text(clockLabel(left)).textStyle(.numberTitle).monospacedDigit().accessibilityLabel(Text("Rest \(clockLabel(left))"))
                    }
                }
                .frame(minHeight: Metrics.Height.touch)
            }
            Text("What do you do next?").textStyle(.title).accessibilityAddTraits(.isHeader)
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(log.exercises.filter { !$0.sets.isEmpty }) { done($0) }
                    if !suggestions.isEmpty {
                        Text("Goes well with it").textStyle(.section).padding(.top, 8).accessibilityAddTraits(.isHeader)
                        ForEach(suggestions) { suggestion in
                            ExerciseCard(
                                exercise: suggestion.exercise, detail: suggestion.detail, value: suggestion.load,
                                isOn: suggestion.id == picked?.id
                            ) { pickedID = suggestion.id }
                        }
                    }
                    SearchLink { isSearching = true }.padding(.top, 8)
                }
            }
            .scrollIndicators(.hidden)
            HStack(spacing: 8) {
                Button("Finish", action: onFinish).buttonStyle(.outlined).frame(width: Metrics.menuWidth)
                Button("Continue") { if let picked { model.train(picked.exercise, in: gym) } else { isSearching = true } }
                    .buttonStyle(.primary)
                    .accessibilityIdentifier("next-exercise")
            }
        }
        .foregroundStyle(Palette.ink)
        .padding(.horizontal, Metrics.screenMargin)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Palette.ground)
        .preferredColorScheme(.light)
        .task {
            let found = model.freeSuggestions(in: gym)
            suggestions = found.open + found.often
        }
        .sheet(isPresented: $isSearching) {
            ExercisePicker(title: "Find an exercise", action: localized("Do this one"), near: log.exercises.last?.slot.exercise?.region) {
                model.train($0, in: gym)
            }
        }
    }

    private var picked: FreeSuggestion? { suggestions.first { $0.id == pickedID } ?? suggestions.first }

    private func done(_ exercise: WorkoutLog.Exercise) -> some View {
        Button { model.focusID = exercise.id } label: {
            HStack(spacing: 12) {
                Image(systemName: "checkmark").textStyle(.headline).accessibilityHidden(true)
                TwoLineLabelOnDark(
                    title: Text(exercise.slot.name), detail: Text(setList(exercise.sets.map(\.record), of: exercise.slot.exercise)))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .foregroundStyle(Palette.card)
            .background(Palette.ink, in: .rect(cornerRadius: Metrics.Radius.card))
        }
        .buttonStyle(.plain)
    }
}
