import SwiftUI
import TrainingCore
import TrainingStore

/// The way into cardio on the Today tab, with a suggestion for the next session.
struct CardioCard: View {
    @Environment(AppModel.self) private var model
    var isRestDay = false
    @State private var last: CardioEntry?
    @State private var isLogging = false

    var body: some View {
        Button { isLogging = true } label: {
            HStack(spacing: 12) {
                Image(systemName: "figure.run").textStyle(.section).foregroundStyle(Palette.workText)
                    .frame(width: Metrics.iconWidth)
                TwoLineLabel(title: title, detail: detail)
                Spacer(minLength: 0)
                if let planned {
                    Text(verbatim: "\(planned.load.minutes) min").textStyle(.number).foregroundStyle(Palette.workText).fixedSize()
                } else {
                    Image(systemName: model.runningCardio != nil ? "timer" : isDoneToday ? "checkmark" : "chevron.right")
                        .textStyle(.headline)
                }
            }
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: Metrics.Height.row)
            .card()
        }
        .buttonStyle(.plain)
        .task(id: model.revision) { last = model.read { try $0.lastCardio() } ?? nil }
        .fullScreenCover(isPresented: $isLogging) {
            // What is done today opens to be adjusted, not to start over.
            let isReview = isDoneToday && model.runningCardio == nil && planned == nil
            CardioView(entry: isReview ? last : nil, isReview: isReview) { isLogging = false }
        }
    }

    private var planned: CardioPlan? {
        model.cardioPlan.flatMap { $0.isToday ? $0 : nil }
    }

    private var isDoneToday: Bool {
        last.map { Calendar.current.isDateInToday($0.endedAt) } == true
    }

    private var title: Text {
        guard let planned else { return Text(openForGoal > 0 ? "Cardio fits well today" : "Cardio") }
        return Text(planned.load.intervals == nil ? planned.kind.name : localized("\(planned.kind.name), intervals"))
    }

    /// Sessions that are missing this week for the goal. Only on a rest day, the others are full enough.
    private var openForGoal: Int {
        guard isRestDay, !isDoneToday, model.runningCardio == nil, let aim = model.aim else { return 0 }
        return max(0, aim.cardioPerWeek - model.cardioThisWeek)
    }

    private var detail: Text {
        if model.runningCardio != nil { return Text("Running, tap to get back") }
        if let planned { return Text("Today: \(planned.load.summary)") }
        if openForGoal > 0 { return Text(openForGoal == 1 ? "Once more, then the week is full" : "\(openForGoal) times are open this week") }
        guard let last else { return Text("After the workout or on a rest day") }
        if isDoneToday { return Text("Done today: \(last.load.summary)") }
        let (kind, load) = model.nextCardio()
        return Text("\(kind.name), \(load.summary)")
    }
}

/// What would complete the week, with a note for tomorrow.
struct CardioIdea: View {
    @Environment(AppModel.self) private var model
    /// Minutes until the weekly goal.
    let missing: Int

    var body: some View {
        if missing > 0 {
            VStack(alignment: .leading, spacing: 12) {
                TwoLineLabel(title: title, detail: detail)
                if model.cardioPlan == nil {
                    Button("Note for tomorrow") {
                        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: .now) ?? .now
                        animate { 
                            var (kind, load) = model.nextCardio()
                            load.intervals = nil
                            load.setMinutes(minutes)
                            model.cardioPlan = CardioPlan(kind: kind, load: load, day: tomorrow)
                        }
                    }
                    .buttonStyle(.primary)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
        }
    }

    /// Never more than fits into one evening.
    private var minutes: Int { min(45, max(10, (missing + 4) / 5 * 5)) }

    private var title: Text {
        if let plan = model.cardioPlan, !plan.isToday { return Text("Noted: \(plan.load.minutes) minutes tomorrow") }
        return missing <= 45
            ? Text("\(minutes) minutes of brisk walking complete your week")
            : Text("\(minutes) minutes of brisk walking are a good next step")
    }

    private var detail: Text {
        model.tomorrow?.day.isRest != false ? Text("Tomorrow is a rest day, that fits.") : Text("After the workout or whenever it suits you.")
    }
}

/// A calmer pulse at the same effort.
struct PulseCard: View {
    let change: PulseTrend.Change

    var body: some View {
        HStack(spacing: 12) {
            TwoLineLabelOnDark(
                title: Text("Same speed, calmer pulse"),
                detail: Text("\(change.now) instead of \(change.before). A good sign for your endurance."))
            Spacer(minLength: 0)
            Text(verbatim: "−\(change.before - change.now)").textStyle(.numberMedium).foregroundStyle(Palette.card)
        }
        .padding(16)
        .background(Palette.ink, in: .rect(cornerRadius: Metrics.Radius.card))
        .accessibilityElement(children: .combine)
    }
}
