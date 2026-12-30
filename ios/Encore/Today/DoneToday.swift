import SwiftUI
import TrainingStore

/// The Today tab after the workout: what was achieved, and what comes next.
struct DoneToday: View {
    @Environment(AppModel.self) private var model
    @State private var log: WorkoutLog?
    @State private var cardioMinutes = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Done for today")
                    .textStyle(.display)
                    .lineLimit(2)
                    .minimumScaleFactor(0.5)
                    .accessibilityAddTraits(.isHeader)
                if let log {
                    Text(cardioMinutes > 0 ? localized("\(log.workout.name) and \(cardioMinutes) minutes of cardio") : log.workout.name)
                        .textStyle(.body)
                        .foregroundStyle(Palette.quiet)
                }
            }
            DayStrip(days: model.strip())
            if let log { result(log) }
            if let next = model.tomorrow { upNext(next) }
        }
        .task(id: model.revision) {
            let today = Calendar.current.startOfDay(for: .now)
            log = model.read { try $0.finishedWorkouts(since: today, limit: 1) }?.first
            cardioMinutes = (model.read { try $0.cardio(since: today) } ?? []).reduce(0) { $0 + $1.minutes }
        }
    }

    private func result(_ log: WorkoutLog) -> some View {
        let wins = model.wins(in: log, countsHeld: model.countsHeld(on: log.workout.startedAt))
        var stats = [Stat("\(log.setCount)", log.setCount == 1 ? "Set" : "Sets"), Stat(tonnesLabel(model.moved(in: log)), "moved")]
        if let minutes = log.minutes { stats.append(Stat("\(minutes)", minutes == 1 ? "minute" : "minutes")) }
        return VStack(alignment: .leading, spacing: 12) {
            Text(wins > 0 ? "\(wins) wins" : "Good work").textStyle(.section)
            StatRow(stats: stats, look: .onDark)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Palette.ink, in: .rect(cornerRadius: Metrics.Radius.card))
        .foregroundStyle(Palette.card)
        .accessibilityElement(children: .combine)
    }

    private func upNext(_ next: TrainingSetup.Day) -> some View {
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
