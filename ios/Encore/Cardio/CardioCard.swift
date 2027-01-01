import SwiftUI
import TrainingCore
import TrainingStore

/// The way into cardio on the Today tab, with a suggestion for the next session.
struct CardioCard: View {
    @Environment(AppModel.self) private var model
    var isRestDay = false
    @State private var last: CardioEntry?
    @State private var opened: Opened?

    /// Decided by the tap. A session that ends meanwhile must not turn into a change of the one before it.
    private struct Opened: Identifiable {
        let id = UUID()
        /// What is done today opens to be adjusted, not to start over.
        let review: CardioEntry?
    }

    var body: some View {
        Button {
            opened = Opened(review: isDoneToday && model.runningCardio == nil ? last : nil)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "figure.run").textStyle(.section).foregroundStyle(Palette.workText)
                    .frame(width: Metrics.iconWidth)
                TwoLineLabel(title: title, detail: detail)
                Spacer(minLength: 0)
                Image(systemName: model.runningCardio != nil ? "timer" : isDoneToday ? "checkmark" : "chevron.right")
                    .textStyle(.headline)
            }
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: Metrics.Height.row)
            .card()
        }
        .buttonStyle(.plain)
        .task(id: model.revision) { last = model.read { try $0.lastCardio() } ?? nil }
        .fullScreenCover(item: $opened) { opened in
            CardioView(entry: opened.review, isReview: opened.review != nil) { self.opened = nil }
        }
    }

    private var isDoneToday: Bool {
        last.map { Calendar.current.isDateInToday($0.endedAt) } == true
    }

    private var title: Text { Text(openForGoal > 0 ? "Cardio fits well today" : "Cardio") }

    /// Sessions that are missing this week for the goal. Only on a rest day, the others are full enough.
    private var openForGoal: Int {
        guard isRestDay, !isDoneToday, model.runningCardio == nil, let aim = model.aim else { return 0 }
        return max(0, aim.cardioPerWeek - model.cardioThisWeek)
    }

    private var detail: Text {
        if model.runningCardio != nil { return Text("Running, tap to get back") }
        if openForGoal > 0 { return Text(openForGoal == 1 ? "Once more, then the week is full" : "\(openForGoal) times are open this week") }
        guard let last else { return Text("After the workout or on a rest day") }
        if isDoneToday { return Text("Done today: \(last.load.summary)") }
        let (kind, load) = model.nextCardio()
        return Text("\(kind.name), \(load.summary)")
    }
}

/// A calmer pulse at the same effort.
struct PulseCard: View {
    let change: PulseTrend.Change

    var body: some View {
        HStack(spacing: 12) {
            TwoLineLabel(
                title: Text("Same speed, calmer pulse"),
                detail: Text("\(change.now) instead of \(change.before). A good sign for your endurance."))
            Spacer(minLength: 0)
            Text(verbatim: "−\(change.before - change.now)").textStyle(.numberMedium)
        }
        .padding(16)
        .featureCard()
        .accessibilityElement(children: .combine)
    }
}
