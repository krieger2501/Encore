import SwiftUI
import WidgetKit

/// The next workout, the week and the weeks in a row on the Home Screen.
struct NextWorkoutWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: HomeState.kind, provider: NextWorkoutProvider()) { entry in
            NextWorkoutView(entry: entry).containerBackground(HomePalette.card, for: .widget).widgetURL(HomeState.link)
        }
        .configurationDisplayName("Next workout")
        .description("What is up, your week and your weeks in a row.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

nonisolated struct NextWorkoutEntry: TimelineEntry {
    let date: Date
    /// `nil` before the app was opened with a plan.
    var content: HomeState.Entry?
}

nonisolated struct NextWorkoutProvider: TimelineProvider {
    func placeholder(in context: Context) -> NextWorkoutEntry {
        NextWorkoutEntry(date: .now, content: .example)
    }

    func getSnapshot(in context: Context, completion: @escaping (NextWorkoutEntry) -> Void) {
        completion(entries().first ?? NextWorkoutEntry(date: .now, content: context.isPreview ? .example : nil))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NextWorkoutEntry>) -> Void) {
        let entries = entries()
        // The app reloads it after every change, so there is nothing to ask for in between.
        completion(Timeline(entries: entries.isEmpty ? [NextWorkoutEntry(date: .now)] : entries, policy: .never))
    }

    /// From today on.
    private func entries() -> [NextWorkoutEntry] {
        let today = Calendar.current.startOfDay(for: .now)
        let all = HomeState.saved()?.entries ?? []
        let coming = all.filter { $0.date >= today }
        return (coming.isEmpty ? all.suffix(1) : coming[...]).map { NextWorkoutEntry(date: $0.date, content: $0) }
    }
}

private struct NextWorkoutView: View {
    let entry: NextWorkoutEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        if let content = entry.content {
            HomeWidgetView(entry: content, isWide: family == .systemMedium, isTinted: renderingMode != .fullColor)
        } else {
            Text("Open Encore once to see your next workout here.")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(HomePalette.ink)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }
}

extension HomeState.Entry {
    /// For the gallery of widgets, as long as there is nothing real to show.
    nonisolated fileprivate static var example: Self {
        Self(
            date: .now, title: String(localized: "Today"), name: "Push", detail: String(localized: "5 exercises, 62 min"), shortDetail: "62 min",
            exercises: [], trained: 2, target: 4, isToday: true, week: String(localized: "2 of 4 this week"),
            streak: String(localized: "7 weeks"), longStreak: String(localized: "7 weeks in a row"))
    }
}
