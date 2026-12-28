import SwiftUI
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
                Text("Afterwards it starts easier").textStyle(.headline)
                Text("From ten days on, the weights start one step lighter. All sets stay, your strength comes back fast.").textStyle(.caption).foregroundStyle(Palette.quiet)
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

    private var detail: String {
        guard let end = timeOff.end else { return localized("Everything waits for you.") }
        let day = end.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(AppLanguage.current.locale))
        return localized("Everything waits for you, until \(day).")
    }
}
