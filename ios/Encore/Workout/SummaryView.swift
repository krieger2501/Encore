import SwiftUI
import TrainingCore
import TrainingStore

/// What a workout achieved, compared with the last time on the same machines.
struct WorkoutSummary {
    struct Item: Identifiable {
        let id: UUID
        let name: String
        let mark: SessionMark
        /// "40 × 8, 7"
        let performance: String
        let result: SessionResult
        /// What the next workout suggests, if that is known already.
        let next: SessionPlanner.Session?
    }

    let name: String
    let minutes: Int
    let sets: Int
    /// Loads times repetitions, with body weight where it counts.
    let moved: Weight
    /// Wins first, otherwise in training order.
    let items: [Item]

    var isEmpty: Bool { items.isEmpty }
    var wins: [Item] { items.filter(\.result.isWin) }
    var isFirstTime: Bool { items.allSatisfy { $0.result == .first } }

    /// - Parameters:
    ///   - history: Sessions before this one.
    ///   - next: The suggestion that follows from this session. It has to be saved already.
    init(
        log: WorkoutLog, minutes: Int, bodyWeight: Weight, history: [WorkoutLog.Exercise.ID: SessionMark],
        next: (WorkoutLog.Exercise) -> SessionPlanner.Session?
    ) {
        name = log.workout.name
        self.minutes = minutes
        let done = log.exercises.filter { !$0.sets.isEmpty }
        sets = done.reduce(0) { $0 + $1.sets.count }
        moved = done.flatMap(\.sets).reduce(.zero) { sum, set in
            let isOwnWeight = ExerciseCatalog.definition(id: set.exerciseID)?.movesBodyWeight == true
            return sum + (isOwnWeight ? set.load + bodyWeight : set.load) * set.reps
        }
        let items = done.compactMap { exercise -> Item? in
            guard let mark = SessionMark(exercise.sets.map(\.record)) else { return nil }
            return Item(
                id: exercise.id, name: exerciseName(exercise.sets[0].exerciseID), mark: mark,
                performance: Self.performance(of: exercise.sets, mark), result: SessionResult(today: mark, before: history[exercise.id]), next: next(exercise))
        }
        self.items = items.filter(\.result.isWin) + items.filter { !$0.result.isWin }
    }

    /// Repetitions at the heaviest load. Body weight alone needs no number.
    private static func performance(of sets: [SetEntry], _ mark: SessionMark) -> String {
        let reps = sets.filter { $0.load == mark.load }.map { "\($0.reps)" }.joined(separator: ", ")
        guard let exercise = ExerciseCatalog.definition(id: sets[0].exerciseID), exercise.movesBodyWeight else {
            return "\(mark.load.number) × \(reps)"
        }
        return mark.load == .zero ? "× \(reps)" : "\(mark.load > .zero ? "+" : "")\(mark.load.number) × \(reps)"
    }
}

struct SummaryView: View {
    let summary: WorkoutSummary
    /// What the rhythm brings after this workout.
    let upNext: TrainingSetup.Day?
    /// Offers cardio right after lifting.
    let onCardio: (() -> Void)?
    let onClose: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(summary.name).textStyle(.headline)
                    Text(headline)
                        .textStyle(.display)
                        .lineLimit(2)
                        .minimumScaleFactor(0.5)
                        .accessibilityAddTraits(.isHeader)
                }
                LoadedBar(items: summary.items).padding(.horizontal, -Metrics.screenMargin)
                HStack(alignment: .top, spacing: 8) {
                    number("\(summary.sets)", summary.sets == 1 ? "Set" : "Sets")
                    number(tonnes, "moved")
                    number("\(summary.minutes)", summary.minutes == 1 ? "minute" : "minutes")
                }
                VStack(spacing: 0) {
                    ForEach(summary.items) { item in
                        if item.id != summary.items.first?.id { Palette.raised.frame(height: 1) }
                        ResultRow(item: item)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 4)
                .background(Palette.ink, in: .rect(cornerRadius: Metrics.Radius.card))
                if let upNext { nextDay(upNext) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Metrics.screenMargin)
        }
        .scrollIndicators(.hidden)
        .foregroundStyle(Palette.ink)
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: 8) {
                if let onCardio {
                    Button("Cardio", action: onCardio).buttonStyle(.outlined).frame(width: 128)
                }
                Button("Done", action: onClose).buttonStyle(.quiet)
            }
            .padding(.horizontal, Metrics.screenMargin)
            .padding(.vertical, 12)
            .background(Palette.pin)
        }
        .background(Palette.pin)
        .sensoryFeedback(.success, trigger: summary.wins.count, condition: { _, new in new > 0 })
    }

    private func nextDay(_ day: TrainingSetup.Day) -> some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Up next").textStyle(.caption)
                Text(day.day.displayName).textStyle(.section)
                Text(day.day.isRest ? "Your muscles grow then." : "Tomorrow or whenever it suits you").textStyle(.caption)
            }
            Spacer(minLength: 0)
            if let first = day.slots.first {
                ExerciseFigure(exerciseID: first.exerciseID, isOnYellow: true).frame(width: 112, height: 88)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var headline: LocalizedStringKey {
        if !summary.wins.isEmpty { return "\(summary.wins.count) wins today" }
        return summary.isFirstTime ? "Strong start" : "Good work"
    }

    /// "5.2 t", or kilograms below a tonne
    private var tonnes: String {
        let kilograms = summary.moved.kilograms
        guard kilograms >= 1000 else { return Weight.kilograms(kilograms.rounded()).formatted }
        return (kilograms / 1000).formatted(
            .number.precision(.fractionLength(1)).locale(AppLanguage.current.locale)) + " t"
    }

    private func number(_ value: String, _ title: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).textStyle(.numberTitle).lineLimit(1).minimumScaleFactor(0.6)
            Text(title).textStyle(.caption)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// The workout as a loaded bar. Every exercise is a plate, wins are the large black ones.
private struct LoadedBar: View {
    let items: [WorkoutSummary.Item]
    @State private var isLoaded = false

    var body: some View {
        HStack(spacing: 4) {
            Spacer().frame(width: 36)
            RoundedRectangle(cornerRadius: Metrics.Radius.plate).fill(Palette.ink).frame(width: 12, height: 46)
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                plate(item)
                    .offset(x: isLoaded ? 0 : 420)
                    .animation(.spring(duration: 0.5, bounce: 0.25).delay(0.2 + 0.08 * Double(index)), value: isLoaded)
            }
            Spacer(minLength: 0)
        }
        .frame(height: 144)
        .background { Rectangle().fill(Palette.ink).frame(height: 12) }
        .clipped()
        .onAppear { isLoaded = true }
        .accessibilityHidden(true)
    }

    private func plate(_ item: WorkoutSummary.Item) -> some View {
        let isLarge = item.result.isWin || item.result == .first
        return Text(label(item.result))
            .textStyle(.plate)
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            .frame(maxWidth: 36)
            .frame(height: isLarge ? 144 : item.result == .below ? 80 : 104)
            .background(isLarge ? Palette.ink : Palette.card, in: .rect(cornerRadius: Metrics.Radius.plate * 2))
            .overlay {
                RoundedRectangle(cornerRadius: Metrics.Radius.plate * 2)
                    .strokeBorder(Palette.ink, lineWidth: Metrics.selectionLine)
            }
            .foregroundStyle(isLarge ? Palette.card : Palette.ink)
    }

    private func label(_ result: SessionResult) -> String {
        switch result {
        case .heavier(let weight): "+" + weight.number
        case .moreReps(let reps): "+\(reps)"
        case .first, .held, .below: ""
        }
    }
}

private struct ResultRow: View {
    let item: WorkoutSummary.Item

    var body: some View {
        HStack(spacing: 12) {
            TwoLineLabelOnDark(title: Text(item.name), detail: Text(detail))
            Spacer(minLength: 0)
            Text(value)
                .textStyle(item.result.isWin ? .numberMedium : .number)
                .foregroundStyle(item.result.isWin ? Palette.card : Palette.steel)
                .fixedSize()
        }
        .padding(.vertical, 8)
        .frame(minHeight: Metrics.Height.touch)
        .accessibilityElement(children: .combine)
    }

    private var value: String {
        switch item.result {
        case .heavier(let weight): "+" + weight.formatted
        case .moreReps(let reps): "+\(reps)"
        case .first, .held, .below: item.performance
        }
    }

    private var detail: String {
        switch item.result {
        case .heavier: localized("New step: \(item.mark.load.formatted)")
        case .moreReps: localized("More reps with \(item.mark.load.formatted)")
        case .first, .held, .below: nextTime
        }
    }

    private var nextTime: String {
        switch item.next?.reason {
        case .heavier: localized("Next time \(item.next?.load.formatted ?? "")")
        case .moreReps: localized("Next time one more rep")
        case .allSets: localized("Next time with every set")
        case .lighter: localized("Next time one step lighter")
        case .afterBreak, .firstTime, .lastTime, nil: item.result == .held ? localized("Held") : localized("Saved")
        }
    }
}
