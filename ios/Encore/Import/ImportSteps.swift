import SwiftUI
import TrainingCore
import TrainingStore

struct ImportSourceStep: View {
    let problem: String?

    private let steps: [LocalizedStringKey] = [
        "Open Alpha Progression and tap Profile", "Open the settings at the top right",
        "Account, then data export", "Save the files, then choose them all here",
    ]

    var body: some View {
        StepHeader(title: "Bring your history along", text: "Your old sets become suggestions and trends.")
        VStack(alignment: .leading, spacing: 12) {
            Text(verbatim: "Alpha Progression").textStyle(.section)
            ForEach(steps.indices, id: \.self) { index in
                HStack(spacing: 12) {
                    Text(index + 1, format: .number)
                        .textStyle(.headline)
                        .frame(width: 30, height: 30)
                        .background(Palette.ink, in: .rect(cornerRadius: Metrics.Radius.control))
                        .foregroundStyle(Palette.card)
                    Text(steps[index]).textStyle(.body)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        if let problem {
            Text(problem).textStyle(.headline)
        }
        Hint(text: Text("The files are only read on your iPhone. Other apps follow later."))
    }
}

struct ImportSelectionStep: View {
    @Environment(AppModel.self) private var model
    @Binding var draft: ImportDraft

    var body: some View {
        StepHeader(title: draft.years > 1 ? "\(draft.years) years of training found" : "Your training was found")
        if !draft.history.workouts.isEmpty {
            HStack(spacing: 8) {
                tile(draft.history.workouts.count, "Workouts")
                tile(draft.setCount, "Sets")
            }
        }
        Text("What should come along?").textStyle(.section).accessibilityAddTraits(.isHeader)
        VStack(spacing: 0) {
            row("History", history, isOn: $draft.takesHistory, isThere: !draft.history.workouts.isEmpty)
            Divider()
            row("Current plan", plan, isOn: $draft.takesPlan, isThere: draft.history.currentPlan != nil)
            Divider()
            row("Body weight", weights, isOn: $draft.takesWeights, isThere: !draft.history.weights.isEmpty)
        }
        .padding(.horizontal, 16)
        .card()
        if draft.takesPlan, !model.setup.days.isEmpty {
            Hint(text: Text("The plan replaces the one in Encore. You can change it at any time, also the rest days."))
        }
        Hint(text: Text("Old plans, body fat and empty sets stay behind."))
    }

    private func tile(_ count: Int, _ title: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(count, format: .number.locale(AppLanguage.current.locale))
                .textStyle(.numberLarge)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(title).textStyle(.body).foregroundStyle(Palette.quiet)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        .accessibilityElement(children: .combine)
    }

    private func row(_ title: LocalizedStringKey, _ detail: String, isOn: Binding<Bool>, isThere: Bool) -> some View {
        Toggle(isOn: isOn) { TwoLineLabel(title: Text(title), detail: Text(detail)) }
            .frame(minHeight: Metrics.Height.row)
            .disabled(!isThere)
    }

    private var history: String {
        guard let first = draft.history.workouts.first?.start else { return missing }
        return localized("All sets since \(first.monthAndYear)")
    }

    private var plan: String {
        guard let plan = draft.history.currentPlan else { return missing }
        return localized("\(plan.name), \(plan.days.count) days")
    }

    private var weights: String {
        guard !draft.history.weights.isEmpty else { return missing }
        return localized("\(draft.history.weights.count) values")
    }

    private var missing: String { localized("Not in your files") }
}

extension LocalTimestamp {
    /// "November 2023"
    fileprivate var monthAndYear: String {
        guard let date = Calendar.current.date(from: DateComponents(year: year, month: month, day: 1)) else { return "\(year)" }
        return date.formatted(.dateTime.month(.wide).year().locale(AppLanguage.current.locale))
    }
}

struct ImportGymsStep: View {
    @Environment(AppModel.self) private var model
    @Binding var draft: ImportDraft
    let onAddGym: () -> Void

    var body: some View {
        StepHeader(
            title: "Which gym was it?", text: "The file does not name any gym. Your weights often give it away.")
        VStack(spacing: 8) {
            ForEach(draft.clues, id: \.self) { clue in
                VStack(alignment: .leading, spacing: 12) {
                    CountLabel(title: title(of: clue), detail: Text("Recognised by the weights"), count: draft.count(of: clue))
                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            ForEach(model.setup.gyms) { gym in
                                choice(gym.name, isOn: draft.gyms[clue] == gym.id) { draft.gyms[clue] = gym.id }
                            }
                            choice(localized("Several or unsure"), isOn: draft.gyms[clue] == nil) {
                                draft.gyms[clue] = nil
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                }
                .padding(16)
                .card()
            }
            if draft.count(of: nil) > 0 {
                CountLabel(
                    title: localized("No clear hint"), detail: Text("You settle these later at the machine"),
                    count: draft.count(of: nil)
                )
                .padding(16)
                .card()
            }
        }
        Button("Set up another gym", systemImage: "plus", action: onAddGym)
            .textStyle(.headline)
            .foregroundStyle(Palette.ink)
            .frame(minHeight: Metrics.Height.touch)
    }

    private func title(of clue: GymSuggester.Clue) -> String {
        switch clue {
        case .twoKilogramSteps: localized("Dumbbells in steps of 2 kg")
        case .twoAndAHalfKilogramSteps: localized("Dumbbells in steps of 2.5 kg")
        case .pounds: localized("Weights in pounds")
        }
    }

    private func choice(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .textStyle(.headline)
                .padding(.horizontal, 12)
                .frame(minHeight: Metrics.Height.touch)
                .background(isOn ? Palette.ink : Palette.ground, in: .rect(cornerRadius: Metrics.Radius.control))
                .foregroundStyle(isOn ? Palette.card : Palette.ink)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

struct ImportExercisesStep: View {
    @Binding var draft: ImportDraft
    @State private var searched: ImportDraft.UnknownExercise?

    var body: some View {
        StepHeader(
            title: draft.asked.isEmpty ? "Every exercise fits" : "Almost everything fits",
            text: "Rare exercises stay in your history under their old name.")
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Matched automatically").textStyle(.headline)
                Spacer(minLength: 0)
                Text("\(Int((draft.matchedShare * 100).rounded())) %").textStyle(.numberMedium)
            }
            GeometryReader { area in
                RoundedRectangle(cornerRadius: Metrics.Radius.plate).fill(Palette.steel)
                RoundedRectangle(cornerRadius: Metrics.Radius.plate).fill(Palette.ink)
                    .frame(width: area.size.width * draft.matchedShare)
            }
            .frame(height: 12)
            .accessibilityHidden(true)
        }
        .padding(16)
        .card()
        if !draft.asked.isEmpty {
            Text("What are these?").textStyle(.section).accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(draft.asked) { exercise in
                    if exercise.id != draft.asked.first?.id { Divider() }
                    HStack(spacing: 12) {
                        TwoLineLabel(
                            title: Text(exercise.key.name),
                            detail: exercise.count > 0
                                ? Text("\(exercise.key.equipment), \(exercise.count) times")
                                : Text("\(exercise.key.equipment), in your plan"))
                        Spacer(minLength: 0)
                        menu(for: exercise)
                    }
                    .padding(.vertical, 8)
                    .frame(minHeight: Metrics.Height.row)
                }
            }
            .padding(.horizontal, 16)
            .card()
            .sheet(item: $searched) { exercise in
                ExercisePicker(title: "Which exercise is it?") { draft.answers[exercise.key] = .catalog($0.id) }
            }
        }
    }

    private func menu(for exercise: ImportDraft.UnknownExercise) -> some View {
        Menu {
            Button("Keep the name") { draft.answers[exercise.key] = .keepName }
            Button("Choose from the catalog") { searched = exercise }
            Button("Leave out") { draft.answers[exercise.key] = .skip }
        } label: {
            HStack(spacing: 6) {
                Text(answer(for: exercise)).textStyle(.caption).lineLimit(2).multilineTextAlignment(.trailing)
                Image(systemName: "chevron.down").imageScale(.small)
            }
            .foregroundStyle(Palette.ink)
            .frame(maxWidth: Metrics.menuWidth, minHeight: Metrics.Height.touch, alignment: .trailing)
        }
    }

    private func answer(for exercise: ImportDraft.UnknownExercise) -> String {
        switch draft.answers[exercise.key] ?? .keepName {
        case .catalog(let id): exerciseName(id)
        case .keepName: localized("Keep the name")
        case .skip: localized("Leave out")
        }
    }
}

struct ImportCheckStep: View {
    let draft: ImportDraft

    var body: some View {
        StepHeader(title: "Does this look right?", text: "Nothing has been saved so far.")
        VStack(spacing: 0) {
            if draft.takesHistory {
                CountLabel(
                    title: localized("Workouts"), detail: Text("With \(draft.setCount) sets"),
                    count: draft.history.workouts.count
                )
                .frame(minHeight: Metrics.Height.row)
                Divider()
                CountLabel(
                    title: localized("With a gym"), detail: Text("The rest you settle at the machine"), count: assigned
                )
                .frame(minHeight: Metrics.Height.row)
            }
            if draft.takesPlan, let plan = draft.plan {
                if draft.takesHistory { Divider() }
                CountLabel(
                    title: localized("Training days"), detail: Text(plan.name), count: plan.days.count { !$0.slots.isEmpty }
                )
                .frame(minHeight: Metrics.Height.row)
            }
            if draft.takesWeights {
                if draft.takesHistory || draft.takesPlan { Divider() }
                CountLabel(
                    title: localized("Body weight"), detail: Text("Days with a value stay as they are"),
                    count: draft.history.weights.count
                )
                .frame(minHeight: Metrics.Height.row)
            }
            if !draft.history.unreadLines.isEmpty {
                Divider()
                CountLabel(
                    title: localized("Lines I could not read"), detail: Text("They are left out"),
                    count: draft.history.unreadLines.count
                )
                .frame(minHeight: Metrics.Height.row)
            }
        }
        .padding(.horizontal, 16)
        .card()
        if draft.takesPlan, !draft.missingInPlan.isEmpty {
            let names = draft.missingInPlan.formatted(.list(type: .and).locale(AppLanguage.current.locale))
            Hint(text: Text("Missing in the plan, because Encore does not know them: \(names)"))
        }
        if draft.takesHistory {
            Hint(text: Text("You can undo the import in the settings. Only the plan stays."))
        }
    }

    private var assigned: Int {
        draft.gyms.keys.reduce(0) { $0 + draft.count(of: $1) }
    }
}

struct ImportResult: View {
    let result: ImportSummary
    let tonnes: Double
    let plan: PlanTemplate?
    let onUndo: () -> Void

    var body: some View {
        StepHeader(title: result.workouts > 0 ? "Your history is here" : "All done")
        if result.workouts > 0 { moved }
        if let plan {
            Hint(text: Text("\(plan.name) is your plan now. Missing machines are added when you get to them."))
        }
        if result.weights > 0 {
            Hint(text: Text("\(result.weights) values for your body weight came along."))
        }
        if result.duplicates > 0 {
            Hint(text: Text("\(result.duplicates) workouts were already there."))
        }
        if result.workouts > 0 || result.weights > 0 {
            Button("Undo import", action: onUndo)
                .textStyle(.headline)
                .underline()
                .foregroundStyle(Palette.ink)
                .frame(maxWidth: .infinity, minHeight: Metrics.Height.touch)
        }
    }

    private var moved: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Moved so far, about").textStyle(.body).foregroundStyle(Palette.steel)
            Text("\(Int(tonnes.rounded())) t")
                .textStyle(.numberHeroSmall)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text("In \(result.workouts) workouts with \(result.sets) sets. From now on it goes on here.").textStyle(.body)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.ink, in: .rect(cornerRadius: Metrics.Radius.card))
        .foregroundStyle(Palette.card)
    }
}

/// Name and detail with a count on the right.
private struct CountLabel: View {
    let title: String
    let detail: Text
    let count: Int

    var body: some View {
        HStack(spacing: 12) {
            TwoLineLabel(title: Text(title), detail: detail)
            Spacer(minLength: 0)
            Text(count, format: .number.locale(AppLanguage.current.locale)).textStyle(.numberMedium).fixedSize()
        }
        .accessibilityElement(children: .combine)
    }
}
