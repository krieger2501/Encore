import SwiftUI
import TrainingCore
import TrainingStore

/// Looks back at the end of a goal and asks what comes next.
struct AimReview: View {
    private struct Option: Hashable {
        let phase: Phase
        let weeks: Int
    }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let aim: Aim

    @State private var result: AimResult?
    @State private var picked: Option?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Button { dismiss() } label: { Text("Later").chip() }.buttonStyle(.plain)
                if let result {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(aim.weeks) weeks of \(aim.phase.name)").textStyle(.caption).foregroundStyle(Palette.quiet)
                        Text(headline(result)).textStyle(.title).accessibilityAddTraits(.isHeader)
                    }
                    HStack(alignment: .top, spacing: 8) {
                        if let change = result.weightChange {
                            number((change > .zero ? "+" : "") + change.oneDecimal, Text("\(WeightUnit.current.label) on average"))
                        }
                        if result.exercises > 0 { number("\(result.held) / \(result.exercises)", Text("exercises held")) }
                        if let waist = result.waistChange {
                            number((waist > 0 ? "+" : waist < 0 ? "−" : "") + centimeters(abs(waist)), Text("cm at the waist"))
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                Text("What comes next?").textStyle(.section).accessibilityAddTraits(.isHeader).padding(.top, 8)
                VStack(spacing: 8) {
                    ForEach(options, id: \.self) { option in
                        AimCard(phase: option.phase, title: title(option), detail: detail(option), isOn: option == current) {
                            withAnimation(.snappy) { picked = option }
                        }
                    }
                }
                if aim.phase == .leaner {
                    Text("After a while of losing weight, a break does you good. Your training adapts.")
                        .textStyle(.body)
                        .foregroundStyle(Palette.quiet)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Metrics.screenMargin)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) {
            Button("Go with this") {
                model.startAim(current.phase, weeks: current.weeks)
                dismiss()
            }
            .buttonStyle(.primary)
            .padding(.horizontal, Metrics.screenMargin)
            .padding(.vertical, 12)
            .background(Palette.ground)
        }
        .foregroundStyle(Palette.ink)
        .background(Palette.ground)
        .task { result = model.result(of: aim) }
    }

    private var current: Option { picked ?? options[0] }

    /// The sensible one first.
    private var options: [Option] {
        switch aim.phase {
        case .leaner: [.init(phase: .hold, weeks: 4), .init(phase: .build, weeks: 12), .init(phase: .leaner, weeks: 8)]
        case .hold: [.init(phase: .build, weeks: 12), .init(phase: .leaner, weeks: 12), .init(phase: .hold, weeks: 12)]
        case .build: [.init(phase: .hold, weeks: 4), .init(phase: .build, weeks: 12), .init(phase: .leaner, weeks: 12)]
        }
    }

    private func title(_ option: Option) -> String {
        option.phase == aim.phase ? localized("Go on: \(option.phase.name)") : option.phase.name
    }

    private func detail(_ option: Option) -> String {
        switch option.phase {
        case .hold where option.weeks == 4: localized("Four weeks to settle, then on")
        case .hold: localized("Stay strong without much effort")
        case .build: localized("More muscle, set by set")
        case .leaner: localized("Another \(option.weeks) weeks")
        }
    }

    private func headline(_ result: AimResult) -> LocalizedStringKey {
        let isStrong = result.exercises > 0 && Double(result.held) >= 0.8 * Double(result.exercises)
        guard let change = result.weightChange, abs(change.grams) >= 500 else {
            return isStrong ? "Your strength is all there" : "You kept at it"
        }
        let amount = Weight(grams: abs(change.grams)).oneDecimal + " " + WeightUnit.current.label
        if change < .zero { return isStrong ? "\(amount) lighter, and the strength is still there" : "\(amount) lighter" }
        return isStrong ? "\(amount) more, and stronger" : "\(amount) more"
    }

    private func number(_ value: String, _ title: Text) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).textStyle(.numberMedium).lineLimit(1).minimumScaleFactor(0.6)
            title.textStyle(.caption).foregroundStyle(Palette.quiet)
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        .accessibilityElement(children: .combine)
    }
}
