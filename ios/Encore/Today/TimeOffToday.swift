import SwiftUI
import TrainingCore
import TrainingStore

/// The Today tab during time off. Nothing here asks for anything.
struct TimeOffToday: View {
    @Environment(AppModel.self) private var model
    let timeOff: TimeOff

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(caption).textStyle(.headline)
                Text("Time off").textStyle(.display).lineLimit(1).minimumScaleFactor(0.6).accessibilityAddTraits(.isHeader)
                Text(detail).textStyle(.body).foregroundStyle(Palette.quiet)
            }
            DayStrip(days: model.strip())
            VStack(alignment: .leading, spacing: 4) {
                Text(afterwards).textStyle(.headline)
                Text("With every set. After ten days Encore asks if you want to start lighter.").textStyle(.caption).foregroundStyle(Palette.quiet)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
        }
        .foregroundStyle(Palette.ink)
    }

    private var caption: String {
        guard let end = timeOff.end else {
            let days = AppModel.days(since: timeOff.startedAt)
            return days == 0 ? localized("Since today") : localized("For \(days) days")
        }
        let left = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: .now), to: end).day ?? 0
        return left <= 1 ? localized("Until tomorrow") : localized("\(left) days left")
    }

    private var afterwards: String {
        guard let day = model.dueTrainingDay else { return localized("Afterwards you just go on") }
        return localized("Afterwards \(day.day.displayName) is up")
    }

    private var detail: String {
        let weeks = model.streak.count
        let isWorthAWord = weeks >= WeekStreak.worthShowing
        guard let end = timeOff.end else {
            return isWorthAWord ? localized("Your \(weeks) weeks wait for you.") : localized("Everything waits for you.")
        }
        let day = end.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(AppLanguage.current.locale))
        return isWorthAWord ? localized("Your \(weeks) weeks wait, until \(day).") : localized("Everything waits for you, until \(day).")
    }
}
