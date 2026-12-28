import SwiftUI
import TrainingCore
import TrainingStore

/// What was done, how it felt, and what follows from that.
struct CardioDone: View {
    let kind: CardioKind
    let load: CardioLoad
    let minutes: Int
    let rounds: Int?
    let entry: CardioEntry?
    /// Back to the numbers. `nil` after a session with the clock, that one is over.
    let onBack: (() -> Void)?
    /// Another session. Only when today's is looked at again.
    var onAgain: (() -> Void)?
    let onSave: (CardioFeeling) -> Void
    let onDiscard: () -> Void

    @State private var feeling = CardioFeeling.moderate
    @State private var isConfirmingDiscard = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    topBar
                    Text("\(minutes) minutes done")
                        .textStyle(.display)
                        .minimumScaleFactor(0.6)
                        .accessibilityAddTraits(.isHeader)
                    if load.intervals != nil { IntervalBars(load: load).frame(height: 110) }
                    stats
                    feelings
                }
                .padding(.vertical, 8)
            }
            .scrollBounceBehavior(.basedOnSize)
            if let onAgain {
                Button("Another session", action: onAgain)
                    .textStyle(.headline)
                    .underline()
                    .buttonStyle(.plain)
                    .frame(maxWidth: .infinity, minHeight: Metrics.Height.touch)
            }
            Button("Save") { onSave(feeling) }.buttonStyle(.training).padding(.vertical, 8)
        }
        .padding(.horizontal, Metrics.screenMargin)
        .onAppear { if let entry { feeling = entry.feeling } }
        .confirmationDialog("Discard this session?", isPresented: $isConfirmingDiscard, titleVisibility: .visible) {
            Button("Discard", role: .destructive, action: onDiscard)
        }
    }

    private var topBar: some View {
        HStack {
            if onAgain != nil {
                Button(action: onDiscard) {
                    Image(systemName: "chevron.down").textStyle(.section).frame(
                        width: Metrics.Height.touch, height: Metrics.Height.touch)
                }
                .accessibilityLabel(Text("Back to Today"))
            }
            Text(load.intervals == nil ? kind.name : localized("\(kind.name), intervals"))
                .textStyle(.body)
                .foregroundStyle(Palette.steel)
            Spacer(minLength: 0)
            if let onBack {
                Button(action: onBack) { Text("Edit").darkChip() }
            } else {
                Button { isConfirmingDiscard = true } label: { Text("Discard").darkChip() }
            }
        }
        .buttonStyle(.plain)
        .frame(minHeight: Metrics.Height.touch)
    }

    private var stats: some View {
        HStack(alignment: .top, spacing: 16) {
            if let rounds {
                stat("\(rounds)", "Rounds")
            }
            if let meters = load.distance(after: minutes * 60) {
                let kilometers = (Double(meters) / 1000).formatted(
                    .number.precision(.fractionLength(1)).locale(AppLanguage.current.locale))
                stat("\(kilometers) km", "Distance")
            }
            if rounds == nil, let speed = load.speed {
                stat(speedNumber(speed), "km/h")
            }
            if let pulse = entry?.pulse { stat("\(pulse)", "Average pulse") }
        }
    }

    private func stat(_ value: String, _ name: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).textStyle(.numberTitle).lineLimit(1).minimumScaleFactor(0.6)
            Text(name).textStyle(.caption).foregroundStyle(Palette.steel)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var feelings: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("How was it?").textStyle(.section).accessibilityAddTraits(.isHeader)
            HStack(spacing: 8) {
                ForEach(CardioFeeling.allCases, id: \.self) { option in
                    Button { feeling = option } label: {
                        Text(option.name).lineLimit(1).minimumScaleFactor(0.7)
                            .frame(maxWidth: .infinity).darkChip(isOn: option == feeling)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(option == feeling ? .isSelected : [])
                }
            }
            TwoLineLabelOnDark(
                title: Text("Next time"), detail: Text(CardioAdvisor.next(after: load, feeling: feeling).summary)
            )
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.raised, in: .rect(cornerRadius: Metrics.Radius.card))
        }
    }
}
