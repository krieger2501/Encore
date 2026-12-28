import SwiftUI
import TrainingStore

/// The Today tab after the workout: what was achieved, and what comes next.
struct DoneToday: View {
    @Environment(AppModel.self) private var model
    /// The day that is up next in the rhythm, rest days included.
    let next: TrainingSetup.Day

    @State private var log: WorkoutLog?
    @State private var cardioMinutes = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Done for today")
                    .textStyle(.display)
                    .minimumScaleFactor(0.6)
                    .accessibilityAddTraits(.isHeader)
                if let log {
                    Text(cardioMinutes > 0 ? localized("\(log.workout.name) and \(cardioMinutes) minutes of cardio") : log.workout.name)
                        .textStyle(.body)
                        .foregroundStyle(Palette.quiet)
                }
            }
            RhythmBar(showsCurrent: false)
            if let log { result(log) }
            upNext
        }
        .task(id: model.revision) {
            let today = Calendar.current.startOfDay(for: .now)
            log = model.read { try $0.finishedWorkouts(since: today, limit: 1) }?.first
            cardioMinutes = (model.read { try $0.cardio(since: today) } ?? []).reduce(0) { $0 + $1.minutes }
        }
    }

    private func result(_ log: WorkoutLog) -> some View {
        let wins = model.wins(in: log, countsHeld: model.countsHeld(on: log.workout.startedAt))
        return HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(log.workout.name).textStyle(.caption).foregroundStyle(Palette.steel)
                Text(wins > 0 ? "\(wins) wins" : "\(log.setCount) sets").textStyle(.section)
            }
            Spacer(minLength: 0)
            number(tonnesLabel(model.moved(in: log)), "moved")
            if let minutes = log.minutes { number("\(minutes)", minutes == 1 ? "minute" : "minutes") }
        }
        .padding(16)
        .background(Palette.ink, in: .rect(cornerRadius: Metrics.Radius.card))
        .foregroundStyle(Palette.card)
        .accessibilityElement(children: .combine)
    }

    private func number(_ value: String, _ title: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).textStyle(.number).fixedSize()
            Text(title).textStyle(.caption).foregroundStyle(Palette.steel)
        }
    }

    private var upNext: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Tomorrow").textStyle(.caption).foregroundStyle(Palette.quiet)
                    Text(next.day.displayName).textStyle(.section)
                }
                Spacer(minLength: 0)
                if next.slots.isEmpty {
                    Text("Your muscles grow then.").textStyle(.body).foregroundStyle(Palette.quiet)
                } else {
                    Text("\(next.slots.count) exercises").textStyle(.body).foregroundStyle(Palette.quiet)
                }
            }
            if !next.slots.isEmpty {
                HStack(spacing: 8) {
                    ForEach(next.slots.prefix(3)) { slot in
                        ExerciseFigure(exerciseID: slot.exerciseID).frame(maxWidth: .infinity).frame(height: 80)
                    }
                }
            }
        }
        .padding(16)
        .card()
        .accessibilityElement(children: .combine)
    }
}
