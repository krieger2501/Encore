import SwiftUI
import TrainingCore
import TrainingStore

/// The way into cardio on the Today tab, with a suggestion for the next session.
struct CardioCard: View {
    @Environment(AppModel.self) private var model
    /// Another day of the plan is on screen, so what was done today does not belong here.
    let isBrowsing: Bool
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
            .frame(maxWidth: .infinity, minHeight: Metrics.Height.row)
            .card()
        }
        .buttonStyle(.plain)
        .task(id: model.revision) { last = model.read { try $0.lastCardio() } ?? nil }
        .fullScreenCover(isPresented: $isLogging) { CardioView { isLogging = false } }
    }

    private var planned: CardioPlan? {
        isBrowsing ? nil : model.cardioPlan.flatMap { $0.isToday ? $0 : nil }
    }

    private var isDoneToday: Bool {
        !isBrowsing && last.map { Calendar.current.isDateInToday($0.endedAt) } == true
    }

    private var title: Text {
        guard let planned else { return Text("Cardio") }
        return Text(planned.load.intervals == nil ? planned.kind.name : localized("\(planned.kind.name), intervals"))
    }

    private var detail: Text {
        if model.runningCardio != nil { return Text("Running, tap to get back") }
        if let planned { return Text("Today: \(planned.load.summary)") }
        guard let last else { return Text("After the workout or on a rest day") }
        if isDoneToday { return Text("Done today: \(last.load.summary)") }
        let (kind, load) = model.nextCardio()
        return Text("\(kind.name), \(load.summary)")
    }
}

/// Cardio of the last seven days on the History tab.
struct CardioWeek: View {
    let entries: [CardioEntry]
    @State private var edited: CardioEntry?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("Cardio").textStyle(.section).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Text("\(entries.reduce(0) { $0 + $1.minutes }) min").textStyle(.number).foregroundStyle(Palette.workText)
            }
            VStack(spacing: 0) {
                ForEach(entries) { entry in
                    if entry.id != entries.first?.id { Divider() }
                    Button { edited = entry } label: {
                        HStack(spacing: 12) {
                            TwoLineLabel(
                                title: Text(entry.kind.name),
                                detail: Text(detail(of: entry)))
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").textStyle(.caption).foregroundStyle(Palette.darkSteel)
                        }
                        .frame(minHeight: Metrics.Height.row)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .card()
        }
        .fullScreenCover(item: $edited) { entry in CardioView(entry: entry) { edited = nil } }
    }

    private func detail(of entry: CardioEntry) -> String {
        let summary = "\(entry.endedAt.shortDay), \(entry.load.summary)" + (entry.intervals == nil ? "" : ", \(entry.minutes) min")
        return entry.pulse.map { "\(summary), " + localized("pulse \($0)") } ?? summary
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
                        withAnimation(.snappy) { 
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
        model.isTomorrowRest ? Text("Tomorrow is a rest day, that fits.") : Text("After the workout or whenever it suits you.")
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
