import SwiftUI
import TrainingCore
import TrainingStore

extension Phase? {
    /// Plates per column: going down, staying, growing, or just as it comes.
    fileprivate var columns: [Int] {
        switch self {
        case .leaner: [5, 4, 4, 3, 3]
        case .hold: [3, 3, 3, 3, 3]
        case .build: [2, 3, 3, 4, 5]
        case nil: [2, 4, 3, 5, 3]
        }
    }
}

/// A goal as small stacks of plates.
struct AimIcon: View {
    let phase: Phase?
    var isOn = false

    var body: some View {
        HStack(alignment: .bottom, spacing: 4) {
            ForEach(phase.columns.indices, id: \.self) { column in
                VStack(spacing: 2) {
                    ForEach(0..<phase.columns[column], id: \.self) { _ in
                        RoundedRectangle(cornerRadius: Metrics.Radius.plate / 2)
                            .fill(isOn ? Palette.ink : Palette.darkSteel)
                            .frame(width: 10, height: 7)
                    }
                }
            }
        }
        .frame(width: 66, height: Metrics.sparkHeight, alignment: .bottom)
        .accessibilityHidden(true)
    }
}

/// One goal to choose, with its picture.
struct AimCard: View {
    let phase: Phase?
    let title: String
    let detail: String
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                AimIcon(phase: phase, isOn: isOn)
                TwoLineLabel(title: Text(title), detail: Text(detail)).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
            .overlay {
                RoundedRectangle(cornerRadius: Metrics.Radius.card)
                    .strokeBorder(isOn ? Palette.ink : .clear, lineWidth: Metrics.selectionLine)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// The goal on the Today tab, with six plates for the way there. A yellow dot says that Encore has an idea.
struct AimChip: View {
    @Environment(AppModel.self) private var model
    let aim: Aim

    var body: some View {
        Button {
            model.historyPage = .aim
            model.tab = .history
        } label: {
            HStack(spacing: 8) {
                Text(aim.phase.name)
                HStack(spacing: 2) {
                    ForEach(0..<6, id: \.self) { index in
                        RoundedRectangle(cornerRadius: Metrics.Radius.plate / 2)
                            .fill(index < filled ? Palette.ink : Palette.steel)
                            .frame(width: 6, height: 16)
                    }
                }
            }
            .chip()
            .overlay(alignment: .topTrailing) {
                if model.suggestion != nil || model.isReviewDue {
                    Circle().fill(Palette.pin).frame(width: 14, height: 14).offset(x: 4, y: -4)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Goal: \(aim.phase.name)"))
        .accessibilityValue(Text("Week \(min(model.week(of: aim), aim.weeks)) of \(aim.weeks)"))
    }

    private var filled: Int { min(6, (model.week(of: aim) * 6 + aim.weeks - 1) / max(1, aim.weeks)) }
}

/// Portions of protein, one tap each.
struct ProteinCard: View {
    @Environment(AppModel.self) private var model
    @State private var done = 0
    @State private var isAddingWeight = false

    var body: some View {
        let portions = model.proteinPortions
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                TwoLineLabel(title: Text("Protein today"), detail: amount(portions))
                Spacer(minLength: 0)
                Text("\(done) of \(portions)").textStyle(.number)
            }
            if !model.knowsBodyWeight {
                Button("Not your weight? Enter it once.") { isAddingWeight = true }
                    .textStyle(.headline)
                    .underline()
                    .buttonStyle(.plain)
                    .frame(minHeight: Metrics.Height.touch)
            }
            HStack(spacing: 8) {
                ForEach(0..<portions, id: \.self) { index in
                    let isDone = index < done
                    Button {
                        // Tapping the last tick takes it away again.
                        let new = index == done - 1 ? index : index + 1
                        if model.save({ try $0.setProtein(new) }) { done = new }
                    } label: {
                        Image(systemName: isDone ? "checkmark" : "plus")
                            .textStyle(.headline)
                            .frame(maxWidth: .infinity, minHeight: Metrics.Height.stepper)
                            .background(isDone ? Palette.ink : .clear, in: .rect(cornerRadius: Metrics.Radius.group))
                            .overlay {
                                if !isDone {
                                    RoundedRectangle(cornerRadius: Metrics.Radius.group)
                                        .strokeBorder(Palette.darkSteel, style: StrokeStyle(lineWidth: 2, dash: [6, 6]))
                                }
                            }
                            .foregroundStyle(isDone ? Palette.card : Palette.ink)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Portion \(index + 1)"))
                    .accessibilityAddTraits(isDone ? .isSelected : [])
                }
            }
        }
        .padding(16)
        .card()
        .sheet(isPresented: $isAddingWeight) { WeightEntry(last: nil) }
        .sensoryFeedback(.impact(weight: .light), trigger: done)
        .task(id: model.revision) { done = model.proteinToday }
    }

    /// How much it is depends on the person, so say whom it is for.
    private func amount(_ portions: Int) -> Text {
        let kilograms = Int(model.bodyWeight.kilograms.rounded())
        return Text("\(portions) × \(Protein.gramsPerPortion) g, enough for \(kilograms) kg")
    }
}

/// One change that would fit the goal, with its reason. Nothing happens without a tap.
struct SuggestionCard: View {
    @Environment(AppModel.self) private var model
    let suggestion: AimSuggestion

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).textStyle(.section)
                Text(reason).textStyle(.body).foregroundStyle(Palette.steel)
            }
            HStack(spacing: 8) {
                if let action {
                    Button { withAnimation(.snappy) { model.snooze(suggestion) } } label: {
                        Text("Not now").frame(maxWidth: .infinity).darkChip()
                    }
                    Button { withAnimation(.snappy) { model.accept(suggestion) } } label: {
                        Text(action).frame(maxWidth: .infinity).darkChip(isOn: true)
                    }
                } else {
                    Button { withAnimation(.snappy) { model.snooze(suggestion) } } label: {
                        Text("Got it").frame(maxWidth: .infinity).darkChip(isOn: true)
                    }
                }
            }
            .buttonStyle(.plain)
        }
        .foregroundStyle(Palette.card)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.ink, in: .rect(cornerRadius: Metrics.Radius.card))
    }

    private var title: String {
        switch suggestion {
        case .slower: localized("Lose a little slower")
        case .protectStrength: localized("Hold for four weeks")
        case .moreCardio(let count): localized("Cardio \(count) times a week")
        case .eatMore: localized("Eat a little more")
        case .oneMoreSet(let muscle): localized("One more set of \(model.slot(for: muscle)?.name ?? muscle.name)")
        }
    }

    private var reason: String {
        switch suggestion {
        case .slower(nil): localized("Your weight drops faster than planned. That costs strength and muscle, so eat a little more.")
        case .slower: localized("Your weight drops faster than planned, and that costs strength. Eat a little more, and one cardio session less is fine too.")
        case .protectStrength: localized("Several exercises got weaker while you lost weight. A few weeks at the same weight help.")
        case .moreCardio: localized("Your weight has not moved for a while. More movement is easier than less food.")
        case .eatMore: localized("Your weight is not going up. Muscles need something to grow from.")
        case .oneMoreSet(let muscle):
            localized("\(muscle.name): about \(Int((model.plannedVolumePerWeek[muscle] ?? 0).rounded())) sets in your week. A little more helps it grow.")
        }
    }

    /// `nil` if there is nothing Encore could change.
    private var action: String? {
        switch suggestion {
        case .slower(nil), .eatMore: nil
        case .slower(let count?): localized("Cardio \(count) times")
        case .protectStrength: localized("Hold now")
        case .moreCardio: localized("Do that")
        case .oneMoreSet: localized("Into the plan")
        }
    }
}
