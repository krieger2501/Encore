import CrewKit
import SwiftUI
import TrainingCore

/// Who filled the most plates last week. Shown once, with the first look in a new week.
struct CrewWeekResult: View {
    let crew: Crew
    let onClose: () -> Void

    private var best: Int { crew.members.compactMap(\.platesLastWeek).max() ?? 0 }
    private var winners: [Crew.Member] { crew.ranking(lastWeek: true).filter { $0.platesLastWeek == best } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(crew.name), last week").textStyle(.headline)
                    Text(headline)
                        .textStyle(.display)
                        .lineLimit(3)
                        .minimumScaleFactor(0.5)
                        .accessibilityAddTraits(.isHeader)
                }
                CrewColumns(crew: crew, isLastWeek: true, height: 20, numberStyle: .numberTitle) { member in
                    member.platesLastWeek == best ? Palette.ink : nil
                }
                VStack(spacing: 8) {
                    if let mine = crew.myself?.platesLastWeek {
                        fact("Your week", Text("\(mine) of \(CrewScore.plates)"))
                    }
                    if crew.hasGoal {
                        fact("Moved together this month", Text(tonnesLabel(Double(crew.kilograms))))
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Metrics.screenMargin)
        }
        .safeAreaInset(edge: .bottom) {
            Button("New week", action: onClose)
                .buttonStyle(.quiet)
                .padding(.horizontal, Metrics.screenMargin)
                .padding(.vertical, 12)
                .background(Palette.pin)
        }
        .background(Palette.pin)
        .foregroundStyle(Palette.ink)
        .sensoryFeedback(.success, trigger: true) { _, _ in winners.contains { $0.id == crew.me } }
    }

    private var headline: LocalizedStringKey {
        if winners.contains(where: { $0.id == crew.me }) {
            return winners.count == 1 ? "The week is yours" : "You share the win"
        }
        guard winners.count == 1, let winner = winners.first else { return "A tie at the top" }
        return "\(winner.name) takes the week"
    }

    private func fact(_ title: LocalizedStringKey, _ value: Text) -> some View {
        HStack(spacing: 12) {
            Text(title).textStyle(.headline)
            Spacer(minLength: 0)
            value.textStyle(.number)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: Metrics.Height.row)
        .background(Palette.ink, in: .rect(cornerRadius: Metrics.Radius.card))
        .foregroundStyle(Palette.card)
        .accessibilityElement(children: .combine)
    }
}
