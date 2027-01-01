import SwiftUI
import TrainingCore

/// The line below a headline on Today, with the weeks in a row at its end. Without a run there is only the line.
struct WithStreak<Line: View>: View {
    @Environment(AppModel.self) private var model
    @State private var isShowingStreak = false
    @ViewBuilder let line: Line

    var body: some View {
        let streak = model.streak
        if streak.count < WeekStreak.worthShowing {
            line
        } else {
            // A long line, or larger text: then the streak goes below it.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    line.lineLimit(1)
                    Spacer(minLength: 0)
                    button(streak)
                }
                VStack(alignment: .leading, spacing: 4) {
                    line
                    button(streak)
                }
            }
            .sheet(isPresented: $isShowingStreak) { StreakView() }
        }
    }

    private func button(_ streak: WeekStreak) -> some View {
        Button { isShowingStreak = true } label: {
            HStack(spacing: 6) {
                Image(systemName: "square.stack.3d.up.fill").imageScale(.small).accessibilityHidden(true)
                Text(streak.wasJustSaved ? "\(streak.count) weeks, saved by your joker" : "\(streak.count) weeks")
            }
            .textStyle(.headline)
            .foregroundStyle(Palette.ink)
            .lineLimit(1)
            // High enough for a finger, without moving what stands around it.
            .padding(.vertical, 12)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(.vertical, -12)
        .accessibilityLabel(Text("\(streak.count) weeks in a row"))
        .accessibilityIdentifier("streak")
    }
}

/// What is behind the weeks in a row: how they are counted, the last ones, and the joker.
struct StreakView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let streak = model.streak
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                CloseButton { dismiss() }
                PageTitle(
                    title: Text("\(streak.count) weeks in a row"),
                    detail: Text("A week counts when you train as often as in your plan. For you that is \(model.plannedPerWeek) workouts."))
                StreakWeeks(weeks: Array(streak.weeks.suffix(10)))
                VStack(spacing: 0) {
                    if let week = streak.current {
                        row(Text("This week"), detail: Text("Which days is up to you"), value: localized("\(week.trained) of \(week.target)"))
                        Divider()
                    }
                    row(
                        Text("Joker"), detail: Text("Saves one missed week"),
                        value: streak.weeksToJoker.map { localized("in \($0) weeks") } ?? localized("ready"), icon: StreakWeeks.joker)
                    Divider()
                    row(Text("Best run"), detail: bestEnd(of: streak), value: localized("\(streak.best) weeks"))
                }
                .padding(.horizontal, 16)
                .card()
                Hint(text: Text("Ill or on holiday? Time off in the plan keeps your weeks."))
            }
            .padding(Metrics.screenMargin)
        }
        .scrollIndicators(.hidden)
        .foregroundStyle(Palette.ink)
        .background(Palette.ground)
    }

    private func row(_ title: Text, detail: Text, value: String, icon: String? = nil) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    title
                    if let icon { Image(systemName: icon).imageScale(.small).accessibilityHidden(true) }
                }
                .textStyle(.headline)
                detail.textStyle(.caption).foregroundStyle(Palette.quiet)
            }
            Spacer(minLength: 0)
            Text(value).textStyle(.number).lineLimit(1).fixedSize()
        }
        .padding(.vertical, 8)
        .frame(minHeight: Metrics.Height.row)
        .accessibilityElement(children: .combine)
    }

    private func bestEnd(of streak: WeekStreak) -> Text {
        guard streak.best > streak.count, let week = streak.bestEnd else { return Text("Still going") }
        // Thursday decides which month a week belongs to.
        let day = Date(timeIntervalSinceReferenceDate: (Double(week) * 7 + 3) * 86_400)
        return Text("Until \(day.formatted(.dateTime.month(.wide).year().locale(AppLanguage.current.locale)))")
    }
}

/// One column per week, one plate per training day.
private struct StreakWeeks: View {
    static let joker = "lifepreserver"
    let weeks: [WeekStreak.Week]

    var body: some View {
        HStack(alignment: .bottom, spacing: 4) {
            ForEach(weeks, id: \.number) { week in
                VStack(spacing: 4) {
                    ForEach(0..<openPlates(in: week), id: \.self) { _ in plate(isFull: false, isOff: week.state == .paused) }
                    ForEach(0..<week.trained, id: \.self) { _ in plate(isFull: true) }
                    mark(of: week).frame(height: 20)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(16)
        .card()
        .accessibilityElement()
        .accessibilityLabel(Text("Workouts of the last \(weeks.count) weeks"))
        .accessibilityValue(Text(weeks.map { "\($0.trained)" }.joined(separator: ", ")))
    }

    /// A week of time off has no open plates, only a line.
    private func openPlates(in week: WeekStreak.Week) -> Int {
        week.state == .paused ? (week.trained == 0 ? 1 : 0) : max(0, week.target - week.trained)
    }

    private func plate(isFull: Bool, isOff: Bool = false) -> some View {
        RoundedRectangle(cornerRadius: Metrics.Radius.plate)
            .fill(isFull ? Palette.ink : Palette.track)
            .frame(height: isOff ? 4 : 16)
    }

    @ViewBuilder
    private func mark(of week: WeekStreak.Week) -> some View {
        if week.state == .saved {
            Image(systemName: Self.joker).textStyle(.caption)
        } else if week.number == weeks.last?.number {
            Text("Now").textStyle(.dayStrong).fixedSize()
        } else {
            Spacer(minLength: 0)
        }
    }
}
