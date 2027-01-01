import CrewKit
import SwiftUI
import TrainingCore

/// Everybody of this week next to each other, the most plates first.
struct CrewDuel: View {
    let crew: Crew

    var body: some View {
        CrewColumns(crew: crew, height: 13, numberStyle: .numberMedium) { member in
            member.id == crew.me ? Palette.ink : Palette.line
        }
    }
}

/// What a workout brought in the duel, as plates that were just earned.
struct DuelGainRow: View {
    @Environment(AppModel.self) private var model
    let gain: DuelGain

    var body: some View {
        HStack(spacing: 16) {
            PlateStack(plates: gain.plates, height: gain.plates > 4 ? 5 : 9).frame(width: Metrics.Height.touch)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(gain.plates) plates earned").textStyle(.section)
                Text(verbatim: detail).textStyle(.body)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(minHeight: Metrics.Height.touch)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("duel-gain")
    }

    private var detail: String {
        let sentence = switch gain.standing {
        case .passed(let name): localized("You are ahead of \(name) now.")
        case .level(let name): localized("You are level with \(name) now.")
        case .behind(let name, let plates): localized("\(plates) plates to \(name).")
        case .stillAhead: localized("You are still ahead.")
        case nil: localized("In the weekly duel.")
        }
        return model.crew.hasSeveralDuels ? "\(gain.crew): \(sentence)" : sentence
    }
}

/// What brings plates, in the words of `CrewScore`.
struct CrewDuelRules: View {
    @Environment(\.dismiss) private var dismiss
    @State private var height: CGFloat = 480

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                CloseButton { dismiss() }
                Text("How plates work")
                    .textStyle(.title)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                VStack(spacing: 0) {
                    row(1, "Workout done", "Every planned one brings plates")
                    Divider()
                    row(2, "One exercise better", "More weight or more repetitions")
                    Divider()
                    row(3, "Three exercises better", "New exercises count as well")
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 4)
                .card()
                Text(
                    """
                    Three better exercises in every planned workout bring all \(CrewScore.plates). \
                    It does not matter if you plan two workouts or five.
                    """)
                    .textStyle(.body)
                    .foregroundStyle(Palette.quiet)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, Metrics.screenMargin)
            .padding(.vertical, 20)
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .foregroundStyle(Palette.ink)
        .presentationDetents([.height(height)])
        .presentationBackground(Palette.ground)
    }

    private func row(_ plates: Int, _ title: LocalizedStringKey, _ detail: LocalizedStringKey) -> some View {
        HStack(spacing: 16) {
            VStack(spacing: 4) {
                ForEach(0..<3, id: \.self) { index in
                    RoundedRectangle(cornerRadius: Metrics.Radius.plate)
                        .fill(index >= 3 - plates ? Palette.ink : Palette.track)
                        .frame(height: 9)
                }
            }
            .frame(width: 44)
            .accessibilityHidden(true)
            TwoLineLabel(title: Text(title), detail: Text(detail))
            Spacer(minLength: 0)
        }
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }
}

/// One column of plates per person.
struct CrewColumns: View {
    let crew: Crew
    var isLastWeek = false
    /// Of one plate together with the gap above it.
    let height: CGFloat
    let numberStyle: TextStyle
    /// `nil` only draws the outline.
    let color: (Crew.Member) -> Color?

    var body: some View {
        let ranking = crew.ranking(lastWeek: isLastWeek)
        // Up to four fit next to each other, more of them scroll.
        ViewThatFits(in: .horizontal) {
            columns(ranking, width: nil)
            ScrollView(.horizontal) { columns(ranking, width: 72) }.scrollIndicators(.hidden)
        }
    }

    private func columns(_ members: [Crew.Member], width: CGFloat?) -> some View {
        HStack(alignment: .bottom, spacing: 12) {
            ForEach(members) { member in
                let isAway = !isLastWeek && member.isAway
                let plates = min(CrewScore.plates, (isLastWeek ? member.platesLastWeek : member.plates) ?? 0)
                VStack(spacing: 8) {
                    VStack(spacing: 4) {
                        if isAway {
                            Text("Time off").textStyle(.caption).foregroundStyle(Palette.quiet).lineLimit(1).minimumScaleFactor(0.7)
                        } else {
                            Text(plates, format: .number).textStyle(numberStyle)
                        }
                        VStack(spacing: 4) {
                            ForEach(0..<plates, id: \.self) { _ in plate(isAway ? Palette.track : color(member)) }
                            // Keeps the names on one line.
                            if plates == 0 { RoundedRectangle(cornerRadius: Metrics.Radius.plate).fill(.clear).frame(height: 1) }
                        }
                    }
                    Text(member.id == crew.me ? localized("You") : member.name)
                        .textStyle(.headline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .frame(minWidth: 60, maxWidth: width ?? .infinity)
                .frame(width: width)
                .accessibilityElement(children: .combine)
            }
        }
    }

    @ViewBuilder
    private func plate(_ color: Color?) -> some View {
        let shape = RoundedRectangle(cornerRadius: Metrics.Radius.plate)
        if let color {
            shape.fill(color).frame(height: height - 4)
        } else {
            shape.strokeBorder(Palette.ink, lineWidth: Metrics.selectionLine).frame(height: height - 4)
        }
    }
}

/// On which days somebody trained. For crews that only want to be there for each other.
struct CrewDays: View {
    let crew: Crew

    private static let square: CGFloat = 22

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 6) {
                Spacer(minLength: 0)
                ForEach(weekdays, id: \.self) { Text($0).textStyle(.caption).foregroundStyle(Palette.quiet).frame(width: Self.square) }
            }
            .accessibilityHidden(true)
            ForEach(crew.members) { member in
                HStack(spacing: 6) {
                    Avatar(name: member.name, isMe: member.id == crew.me)
                    Text(member.id == crew.me ? localized("You") : member.name).textStyle(.headline).lineLimit(1).padding(.leading, 6)
                    Spacer(minLength: 4)
                    if member.isAway, member.days?.isEmpty != false {
                        Text("Time off").textStyle(.caption).foregroundStyle(Palette.quiet)
                    } else if let days = member.days {
                        ForEach(0..<7, id: \.self) { day in
                            RoundedRectangle(cornerRadius: Metrics.Radius.plate)
                                .fill(days.contains(day: day) ? Palette.ink : Palette.card)
                                .frame(width: Self.square, height: Self.square)
                        }
                    } else {
                        Text("does not share days").textStyle(.caption).foregroundStyle(Palette.quiet)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("\(member.name), \(member.days?.count ?? 0) days"))
            }
        }
    }

    /// Two letters, Monday first.
    private var weekdays: [String] {
        let calendar = Calendar.crew
        let monday = calendar.monday(of: .now)
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: monday) }.map {
            String($0.formatted(.dateTime.weekday(.abbreviated).locale(AppLanguage.current.locale)).prefix(2))
        }
    }
}

/// Something heavy that everybody moves together.
struct CrewGoalCard: View {
    let crew: Crew

    var body: some View {
        let goal = CrewScore.goal(kilogramsLastMonth: crew.kilogramsLastMonth, members: crew.members.count)
        let moved = crew.kilograms / 1000
        VStack(spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                TwoLineLabel(
                    title: Text(title(goal.yardstick, goal.count)),
                    detail: moved >= goal.tonnes ? Text("Done together") : Text("Moved together"))
                Spacer(minLength: 0)
                Text("\(moved) of \(goal.tonnes) t").textStyle(.number).fixedSize()
            }
            HStack(spacing: 4) {
                ForEach(0..<20, id: \.self) { index in
                    RoundedRectangle(cornerRadius: Metrics.Radius.plate)
                        .fill(index < moved * 20 / goal.tonnes ? Palette.ink : Palette.track)
                        .frame(height: 16)
                }
            }
            .accessibilityHidden(true)
        }
        .padding(16)
        .featureCard()
        .accessibilityElement(children: .combine)
    }

    private func title(_ yardstick: Yardstick, _ count: Int) -> LocalizedStringKey {
        let month = Date.now.formatted(.dateTime.month(.wide).locale(AppLanguage.current.locale))
        return switch yardstick {
        case .car: "\(count) small cars in \(month)"
        case .elephant: "\(count) elephants in \(month)"
        case .bus: "\(count) buses in \(month)"
        case .locomotive: "\(count) locomotives in \(month)"
        case .whale: "\(count) blue whales in \(month)"
        case .jumbo: "\(count) jumbo jets in \(month)"
        case .rocket: "\(count) moon rockets in \(month)"
        }
    }
}

/// The first letter of a name.
struct Avatar: View {
    let name: String
    var isMe = false

    var body: some View {
        Text(name.prefix(1).uppercased())
            .textStyle(.headline)
            .frame(width: Metrics.Height.touch, height: Metrics.Height.touch)
            .background(isMe ? Palette.ink : Palette.line, in: .rect(cornerRadius: Metrics.Radius.control))
            .foregroundStyle(Palette.onInk)
            .accessibilityHidden(true)
    }
}

/// The plate next to a goal somebody reached. The weight is nobody's business.
struct DoneDisc: View {
    var body: some View {
        Image(systemName: "checkmark")
            .textStyle(.headline)
            .frame(width: Metrics.Height.touch, height: Metrics.Height.touch)
            .background(Palette.ink, in: .circle)
            .foregroundStyle(Palette.onInk)
            .accessibilityHidden(true)
    }
}

/// A few plates on top of each other.
struct PlateStack: View {
    let plates: Int
    let height: CGFloat
    var color = Palette.ink

    var body: some View {
        VStack(spacing: 2) {
            ForEach(0..<plates, id: \.self) { _ in
                RoundedRectangle(cornerRadius: Metrics.Radius.plate).fill(color).frame(height: height)
            }
        }
        .accessibilityHidden(true)
    }
}

/// A name in large letters inside of a card.
struct CrewField: View {
    let title: LocalizedStringKey
    var prompt: LocalizedStringKey = ""
    @Binding var text: String
    var most = 24

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).textStyle(.caption).foregroundStyle(Palette.quiet)
            TextField(text: $text, prompt: Text(prompt).foregroundStyle(Palette.quiet)) { Text(prompt) }
                .textStyle(.section)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .accessibilityLabel(Text(title))
                .onChange(of: text) { if text.count > most { text = String(text.prefix(most)) } }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

/// The main button of a crew screen, with the reason above it if something went wrong.
struct CrewAction: View {
    @Environment(AppModel.self) private var model
    let title: LocalizedStringKey
    var isEnabled = true
    let action: () async -> Void

    var body: some View {
        VStack(spacing: 8) {
            if let failure = model.crew.failure {
                Text(failure).textStyle(.headline).multilineTextAlignment(.center).foregroundStyle(Palette.ink)
            }
            Button { Task { await action() } } label: {
                if model.crew.isWorking { ProgressView() } else { Text(title) }
            }
            .buttonStyle(.primary)
            .disabled(!isEnabled || model.crew.isWorking)
        }
        .padding(.horizontal, Metrics.screenMargin)
        .padding(.vertical, 12)
        .background(Palette.ground)
    }
}

extension View {
    /// A small button inside of a card.
    /// - Parameter fills: Shares the whole width with the buttons next to it.
    func smallAction(isOn: Bool = false, fills: Bool = false) -> some View {
        textStyle(.headline)
            .fixedSize(horizontal: !fills, vertical: true)
            .padding(.horizontal, 12)
            .frame(maxWidth: fills ? .infinity : nil, minHeight: Metrics.Height.touch)
            .background(isOn ? Palette.ink : Palette.ground, in: .rect(cornerRadius: Metrics.Radius.control))
            .foregroundStyle(isOn ? Palette.onInk : Palette.ink)
    }
}

extension String {
    /// Without spaces around it, as it is sent.
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
