import SwiftUI
import TrainingCore
import TrainingStore

/// The apps Encore can read. The choice only shows the way to the export, the file itself says where it comes from.
enum ImportSource {
    case alphaProgression, hevy, strong
    /// A backup from another iPhone. It brings everything, so there is nothing to ask.
    case encore

    static let otherApps: [Self] = [.alphaProgression, .hevy, .strong]

    var name: String {
        switch self {
        case .alphaProgression: "Alpha Progression"
        case .hevy: "Hevy"
        case .strong: "Strong"
        case .encore: "Encore"
        }
    }

    var kind: LocalizedStringKey { self == .encore ? "Backup" : "CSV file" }

    /// One file for each kind of data instead of one for everything.
    var hasSeveralFiles: Bool { self == .alphaProgression }

    var steps: [LocalizedStringKey] {
        switch self {
        case .alphaProgression:
            ["Tap Profile", "Open the settings at the top right", "Account, then data export", "Save the files, then choose them all here"]
        case .hevy:
            ["Tap Profile", "Open the settings", "Export data, then the workouts", "Save the file, then choose it here"]
        case .strong:
            ["Open the settings", "Tap “Export Strong Data”", "Save the file, then choose it here"]
        case .encore:
            ["On the old iPhone: Settings, Your data", "Tap “Save a backup”", "Choose the file here"]
        }
    }
}

struct ImportSourceStep: View {
    @Binding var source: ImportSource
    let sources: [ImportSource]
    let problem: String?

    var body: some View {
        StepHeader(title: "Bring your history along", text: "Your old sets become suggestions and trends.")
        VStack(spacing: 8) {
            ForEach(sources, id: \.self) { card(for: $0) }
        }
        if let problem {
            Text(problem).textStyle(.headline)
        }
        VStack(alignment: .leading, spacing: 4) {
            Text("Your app is missing?").textStyle(.section).accessibilityAddTraits(.isHeader)
            Text("Just start. After the first workout Encore knows your weights.")
                .textStyle(.body)
                .foregroundStyle(Palette.quiet)
        }
    }

    private func card(for app: ImportSource) -> some View {
        Button { source = app } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Text(verbatim: app.name).textStyle(.section)
                    Spacer(minLength: 0)
                    Text(app.kind).textStyle(.caption).foregroundStyle(Palette.quiet)
                }
                if app == source {
                    ForEach(app.steps.indices, id: \.self) { step($0, app.steps[$0]) }
                }
            }
            .multilineTextAlignment(.leading)
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: Metrics.Height.row, alignment: .leading)
            .card()
            .overlay {
                RoundedRectangle(cornerRadius: Metrics.Radius.card)
                    .strokeBorder(app == source ? Palette.ink : .clear, lineWidth: Metrics.selectionLine)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(app == source ? .isSelected : [])
    }

    private func step(_ index: Int, _ text: LocalizedStringKey) -> some View {
        HStack(spacing: 12) {
            Text(index + 1, format: .number)
                .textStyle(.headline)
                .frame(width: 30, height: 30)
                .background(Palette.ink, in: .rect(cornerRadius: Metrics.Radius.control))
                .foregroundStyle(Palette.onInk)
            Text(text).textStyle(.body)
        }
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
            Hint(text: Text("You train by this plan then. The one in Encore stays saved."))
        }
        Hint(text: Text("Old plans, body fat, cardio and empty sets stay behind."))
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
            .padding(.vertical, 8)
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
    /// "March 2024"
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
                .foregroundStyle(isOn ? Palette.onInk : Palette.ink)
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
            title: "Almost everything fits",
            text: "Rare exercises stay in your history under their old name.")
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Matched automatically").textStyle(.headline)
                Spacer(minLength: 0)
                Text("\(Int((draft.matchedShare * 100).rounded())) %").textStyle(.numberMedium)
            }
            GeometryReader { area in
                RoundedRectangle(cornerRadius: Metrics.Radius.plate).fill(Palette.track)
                RoundedRectangle(cornerRadius: Metrics.Radius.plate).fill(Palette.ink)
                    .frame(width: area.size.width * draft.matchedShare)
            }
            .frame(height: 12)
            .accessibilityHidden(true)
        }
        .padding(16)
        .card()
        Text("What are these?").textStyle(.section).accessibilityAddTraits(.isHeader)
        VStack(spacing: 0) {
            ForEach(draft.asked) { exercise in
                if exercise.id != draft.asked.first?.id { Divider() }
                HStack(spacing: 12) {
                    TwoLineLabel(
                        title: Text(exercise.key.name),
                        detail: detail(of: exercise))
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

    /// Many names in Hevy and Strong come without equipment.
    private func detail(of exercise: ImportDraft.UnknownExercise) -> Text {
        let equipment = exercise.key.equipment
        if exercise.count == 0 { return Text("\(equipment), in your plan") }
        return equipment.isEmpty ? Text("\(exercise.count) times") : Text("\(equipment), \(exercise.count) times")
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

struct ImportResult: View {
    let result: ImportSummary
    let draft: ImportDraft
    let onUndo: () -> Void

    private var canUndo: Bool { result.workouts > 0 || result.weights > 0 }

    var body: some View {
        StepHeader(title: result.workouts > 0 ? "Your history is here" : "All done")
        if result.workouts > 0 { moved }
        if let plan {
            note(Text("\(plan.name) is your plan now"), Text("Missing machines are added when you get to them."))
            if !draft.missingInPlan.isEmpty {
                let names = draft.missingInPlan.formatted(.list(type: .and).locale(AppLanguage.current.locale))
                note(Text("Missing in the plan"), Text("Encore does not know: \(names)"))
            }
        }
        if !draft.history.unreadLines.isEmpty {
            note(Text("\(draft.history.unreadLines.count) lines could not be read"), Text("They are left out"))
        }
        if result.weights > 0 {
            Hint(text: Text("\(result.weights) values for your body weight came along."))
        }
        if result.duplicates > 0 {
            Hint(text: Text("\(result.duplicates) workouts were already there."))
        }
        if canUndo {
            VStack(spacing: 4) {
                Button("Undo import", action: onUndo)
                    .buttonStyle(.textLink)
                    .foregroundStyle(Palette.ink)
                if plan != nil { Hint(text: Text("The plan stays.")) }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var plan: PlanTemplate? { draft.takesPlan ? draft.plan : nil }

    private func note(_ title: Text, _ detail: Text) -> some View {
        TwoLineLabel(title: title, detail: detail)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
            .accessibilityElement(children: .combine)
    }

    private var moved: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Moved so far, about").textStyle(.body).foregroundStyle(Palette.quiet)
            Text("\(Int(draft.tonnes.rounded())) t")
                .textStyle(.numberHeroSmall)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text("In \(result.workouts) workouts with \(result.sets) sets. From now on it goes on here.").textStyle(.body)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .featureCard()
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
