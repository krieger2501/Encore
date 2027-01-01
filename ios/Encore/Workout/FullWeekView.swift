import SwiftUI
import TrainingCore

/// Once a week, after the summary of the workout that made the week full.
struct FullWeekView: View {
    let week: FullWeek
    let onClose: () -> Void

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }.scrollIndicators(.hidden)
        }
        .safeAreaInset(edge: .bottom) {
            Button("Continue", action: onClose)
                .buttonStyle(.quiet)
                .padding(.horizontal, Metrics.screenMargin)
                .padding(.vertical, 12)
                .background(Palette.celebration)
        }
        .celebration()
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                Text(headline)
                    .textStyle(.display)
                    .lineLimit(2)
                    .minimumScaleFactor(0.5)
                    .accessibilityAddTraits(.isHeader)
                Text(detail).textStyle(.body)
            }
            Spacer(minLength: 0)
            VStack(spacing: 12) {
                Disc(value: "\(week.streak.count)", isEarned: true, size: 208)
                Text(week.streak.count == 1 ? "full week" : "weeks in a row").textStyle(.section)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            days
            if week.hasNewJoker {
                TwoLineLabel(title: Text("You earned a joker"), detail: Text("It saves one missed week on its own."))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .featureCard()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Metrics.screenMargin)
    }

    /// The training days of the week, each a plate.
    private var days: some View {
        HStack(spacing: 4) {
            ForEach(week.days, id: \.self) { day in
                VStack(spacing: 4) {
                    Image(systemName: "checkmark")
                        .textStyle(.headline)
                        .foregroundStyle(Palette.onInk)
                        .frame(maxWidth: .infinity, minHeight: Metrics.Height.touch)
                        .background(Palette.ink, in: .rect(cornerRadius: Metrics.Radius.plate))
                    Text(day.formatted(.dateTime.weekday(.abbreviated).locale(AppLanguage.current.locale))).textStyle(.dayStrong).lineLimit(1)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private var isNewRun: Bool { week.streak.count == 1 && week.bestBefore > 0 }

    private var headline: LocalizedStringKey {
        if isNewRun { return "New run" }
        return week.streak.count == 1 ? "Your first full week" : "Week complete"
    }

    /// A run that ended is never mentioned, only what is there to beat.
    private var detail: LocalizedStringKey {
        isNewRun ? "Your best so far: \(week.bestBefore) weeks" : "\(week.workouts) workouts, as planned"
    }
}
