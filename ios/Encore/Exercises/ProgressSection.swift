import SwiftUI
import TrainingCore
import TrainingStore

/// Where an exercise leads: the staircase on one machine, the next step, a goal, and the trend over all machines.
struct ProgressSection: View {
    let progress: ExerciseProgress
    @State private var isSettingGoal = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Holding longer has no steps, the trend below shows it.
            if progress.definition?.isTimed != true {
                if progress.here.count > 1 {
                    StairsChart(steps: progress.stairs, next: progress.nextStep?.load, goal: progress.goal?.load, plate: progress.step)
                }
                if let next = progress.nextStep { nextCard(next) }
            }
            goalCard
            StatRow(stats: stats, look: .cards)
            latest
            if progress.points.count > 2 { StrengthTrend(progress: progress) }
        }
        .sheet(isPresented: $isSettingGoal) {
            GoalEditor(
                exerciseID: progress.exerciseID, machineID: progress.machineID, last: progress.here.last, goal: progress.goal,
                forecast: progress.forecast)
        }
    }

    private func nextCard(_ next: SessionPlanner.Session) -> some View {
        let isHeavier = next.reason == .heavier
        let (reps, goal) = progress.firstSet(at: next.load)
        let missing = max(1, goal - reps)
        return HStack(spacing: 12) {
            TwoLineLabel(
                title: Text(isHeavier ? "Next time: \(progress.label(next.load))" : "Next step: \(progress.label(progress.stepAfter ?? next.load))"),
                detail: isHeavier ? Text("You have earned it.")
                    : next.reason == .moreReps ? Text("\(missing) more reps in the first set until then") : Text(next.reason.explanation))
            Spacer(minLength: 0)
            PlateProgress(
                filled: isHeavier ? 8 : max(0, min(7, 8 - Int((Double(missing) / Double(max(1, goal)) * 24).rounded(.up)))),
                total: 8, height: 32
            )
            .frame(width: 116)
        }
        .padding(16)
        .card()
        .accessibilityElement(children: .combine)
    }

    private var goalCard: some View {
        Button { isSettingGoal = true } label: {
            HStack(spacing: 16) {
                if let goal = progress.goal {
                    Disc(value: goal.load.number, unit: WeightUnit.current.label, isEarned: goal.reachedAt != nil, size: 72)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(goal.reachedAt != nil ? "Goal reached" : "Your goal: \(setLabel(SetRecord(load: goal.load, reps: goal.reps), of: progress.definition))").textStyle(.headline)
                        Text(progress.goalDetail(goal)).textStyle(.caption).foregroundStyle(Palette.quiet)
                        if goal.reachedAt == nil {
                            PlateProgress(filled: Int((progress.progress(of: goal) * 10).rounded(.down)), total: 10)
                        }
                    }
                    .multilineTextAlignment(.leading)
                } else {
                    Disc(value: "+", unit: nil, isEarned: false, size: 56)
                    TwoLineLabel(title: Text("Set a goal"), detail: Text("A weight you want to lift here one day"))
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    private var stats: [Stat] {
        var stats: [Stat] = []
        if let best = progress.best { stats.append(Stat(setLabel(best, of: progress.definition), "Best set")) }
        if let change = progress.changeSinceStart { stats.append(Stat(change.value, Text(change.title))) }
        return stats + [Stat(tonnesLabel(progress.moved), "moved here")]
    }

    private var latest: some View {
        let shown = Array(progress.here.suffix(5).reversed())
        return VStack(alignment: .leading, spacing: 12) {
            SectionTitle("Latest workouts")
            VStack(spacing: 0) {
                ForEach(shown.indices, id: \.self) { index in
                    if index > 0 { Divider() }
                    HStack(spacing: 12) {
                        Text(shown[index].date.shortDay).textStyle(.body).foregroundStyle(Palette.quiet)
                        Spacer(minLength: 0)
                        Text(progress.summary(shown[index].sets)).textStyle(.number).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(minHeight: Metrics.Height.touch)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .card()
        }
    }
}
