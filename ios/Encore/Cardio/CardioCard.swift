import SwiftUI
import TrainingCore
import TrainingStore

/// The way into cardio on the Today tab, with a suggestion for the next session.
struct CardioCard: View {
    @Environment(AppModel.self) private var model
    @State private var last: CardioEntry?
    @State private var isLogging = false

    var body: some View {
        Button { isLogging = true } label: {
            HStack(spacing: 12) {
                Image(systemName: "figure.run").textStyle(.section).foregroundStyle(Palette.workText)
                    .frame(width: Metrics.iconWidth)
                TwoLineLabel(title: Text("Cardio"), detail: detail)
                Spacer(minLength: 0)
                Image(systemName: "plus").textStyle(.headline)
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

    private var detail: Text {
        guard let last else { return Text("After the workout or on a rest day") }
        if Calendar.current.isDateInToday(last.endedAt) { return Text("Done today: \(last.load.summary)") }
        return Text("\(last.kind.name), \(CardioAdvisor.next(after: last.load, feeling: last.feeling).summary)")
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
                                detail: Text("\(entry.endedAt.shortDay), \(entry.load.summary)"))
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
}
