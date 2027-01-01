import SwiftUI
import WidgetKit

/// What the widget on the Home Screen shows. The app writes the next two weeks in advance, as if nobody trained, so a day
/// that begins or a week that ends needs no app. All texts are in the language of the app already.
nonisolated struct HomeState: Codable, Equatable, Sendable {
    nonisolated struct Entry: Codable, Equatable, Sendable {
        /// The start of the day it is for.
        var date: Date
        /// "Today"
        var title: String
        /// "Torso A"
        var name: String
        /// "5 exercises, 62 min", and the same for half the room.
        var detail: String
        var shortDetail: String
        /// The first exercises.
        var exercises: [String]
        /// Training days of this week, and how many it takes.
        var trained: Int
        var target: Int
        /// The next plate is for today.
        var isToday: Bool
        /// "2 of 4 this week"
        var week: String
        /// "7 weeks" and "7 weeks in a row". Empty without a run.
        var streak: String
        var longStreak: String
    }

    var entries: [Entry] = []

    static let kind = "NextWorkout"
    static let link = URL(string: "encore://today")
    static func isLink(_ url: URL) -> Bool { url == link }

    /// In the folder that the app and its widgets share. `nil` without the entitlement for it.
    private static var file: URL? {
        guard let group = Bundle.main.object(forInfoDictionaryKey: "AppGroup") as? String else { return nil }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?.appending(path: "home.json")
    }

    static func saved() -> HomeState? {
        guard let file, let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(HomeState.self, from: data)
    }

    /// - Returns: Whether the widget has something new to show.
    func save() -> Bool {
        // The iPhone is often locked when the widget looks at it.
        guard let file = Self.file, self != Self.saved(), let data = try? JSONEncoder().encode(self) else { return false }
        return (try? data.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])) != nil
    }
}

/// The widget itself. It is here and not with the other widgets, so a test can look at it inside the app.
struct HomeWidgetView: View {
    let entry: HomeState.Entry
    let isWide: Bool
    /// Tinted and clear Home Screens only know how opaque something is.
    var isTinted = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(entry.title).font(.system(size: 14, weight: .semibold)).foregroundStyle(HomePalette.quiet).lineLimit(1)
                    Text(entry.name)
                        .font(.system(size: isWide ? 28 : 24, weight: .heavy))
                        .lineLimit(2)
                        .minimumScaleFactor(0.6)
                    Text(isWide ? entry.detail : entry.shortDetail)
                        .font(.system(size: 14))
                        .foregroundStyle(HomePalette.quiet)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
                if isWide, !entry.exercises.isEmpty { exercises }
            }
            Spacer(minLength: 4)
            plates
            footer.padding(.top, 8)
        }
        .foregroundStyle(HomePalette.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement()
        .accessibilityLabel(
            Text(verbatim: [entry.title, entry.name, entry.detail, entry.week, entry.longStreak].filter { !$0.isEmpty }.joined(separator: ", ")))
    }

    private var exercises: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(Array(entry.exercises.enumerated()), id: \.offset) { _, name in Text(name).lineLimit(1) }
        }
        .font(.system(size: 14))
        .foregroundStyle(HomePalette.quiet)
        .frame(maxWidth: 136, alignment: .leading)
    }

    private var plates: some View {
        HStack(spacing: 4) {
            ForEach(0..<max(1, entry.target), id: \.self) { index in
                let plate = RoundedRectangle(cornerRadius: 4)
                if index < entry.trained {
                    plate.fill(HomePalette.ink)
                } else if index == entry.trained, entry.isToday {
                    if isTinted { plate.strokeBorder(HomePalette.ink, lineWidth: 2) } else { plate.fill(HomePalette.pin) }
                } else {
                    plate.fill(HomePalette.track).opacity(isTinted ? 0.3 : 1)
                }
            }
        }
        .frame(height: 14)
    }

    /// Small, there is only room for one of the two. The plates show the week already.
    private var footer: some View {
        HStack(spacing: 6) {
            if isWide || entry.streak.isEmpty {
                Text(entry.week).foregroundStyle(HomePalette.quiet)
                Spacer(minLength: 0)
            }
            if !entry.streak.isEmpty {
                Image(systemName: "square.stack.3d.up.fill").imageScale(.small)
                Text(isWide ? entry.longStreak : entry.streak).fontWeight(.bold)
            }
        }
        .font(.system(size: 14))
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }
}
