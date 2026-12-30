import SwiftUI
import TrainingCore
import TrainingStore

extension Int {
    /// "2,150"
    fileprivate var grouped: String { formatted(.number.locale(AppLanguage.current.locale)) }
}

/// What the weight trend says about eating, and how sure that is.
struct EnergyPage: View {
    /// Opens the page in the history.
    struct Link: Hashable {}

    @Environment(AppModel.self) private var model
    @State private var trend = BodyWeightTrend([])

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let estimate = EnergyEstimate(trend) {
                    StepHeader(
                        title: headline(estimate),
                        text: "Per day, estimated from your weight of the last four weeks. Without writing down any food.")
                    chart(estimate)
                    if let aim = model.aim { verdict(aim) }
                } else {
                    StepHeader(
                        title: "Not enough values yet",
                        text: "After three weeks with about eight values, Encore can tell whether you eat more or less than you need.")
                }
                food
                VStack(alignment: .leading, spacing: 8) {
                    Text("How exact is this?").textStyle(.section).accessibilityAddTraits(.isHeader)
                    Text("Roughly. Water and salt move the scale by a kilogram quickly. That is why you see a range, and only after three weeks of weight.")
                        .textStyle(.body)
                        .foregroundStyle(Palette.quiet)
                    Text("If you lose weight too fast, Encore says that first.").textStyle(.body).foregroundStyle(Palette.quiet)
                }
                .padding(.top, 8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Metrics.screenMargin)
        }
        .foregroundStyle(Palette.ink)
        .background(Palette.ground)
        .navigationTitle("Energy")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: model.revision) { trend = model.weightTrend }
        .task { await model.readEaten() }
    }

    private func headline(_ estimate: EnergyEstimate) -> LocalizedStringKey {
        if estimate.range.contains(0) { return "You eat about as much as you need" }
        let amount = abs(estimate.middle).grouped
        return estimate.middle < 0 ? "You eat about \(amount) kcal less than you need" : "You eat about \(amount) kcal more than you need"
    }

    private func chart(_ estimate: EnergyEstimate) -> some View {
        let fitting = model.aim.map { EnergyEstimate.range(for: $0.phase, at: trend.average() ?? model.bodyWeight) }
        let low = min(estimate.range.lowerBound, fitting?.lowerBound ?? 0, 0)
        let high = max(estimate.range.upperBound, fitting?.upperBound ?? 0, 0)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(low < 0 ? "Less" : "What you need")
                Spacer()
                Text(high > 0 ? "More" : "What you need")
            }
            .textStyle(.caption)
            .foregroundStyle(Palette.quiet)
            RangeBar(domain: low...max(high, low + 1), fitting: fitting, estimate: estimate)
            HStack {
                Text(signed(low))
                Spacer()
                Text("\(signed(estimate.range.lowerBound)) to \(signed(estimate.range.upperBound))").textStyle(.headline)
                Spacer()
                Text(signed(high))
            }
            .textStyle(.caption)
            if let aim = model.aim {
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: Metrics.Radius.plate).fill(Palette.target).frame(width: 16, height: 16)
                    Text("Range for \(aim.phase.name)").textStyle(.caption).foregroundStyle(Palette.quiet)
                }
            }
        }
        .padding(16)
        .card()
        .accessibilityElement(children: .combine)
    }

    private func signed(_ value: Int) -> String {
        value == 0 ? "0" : (value < 0 ? "−" : "+") + abs(value).grouped
    }

    private func verdict(_ aim: Aim) -> some View {
        let texts: (LocalizedStringKey, LocalizedStringKey) = switch (model.verdict(trend, for: aim), aim.phase) {
        case (.onTrack, .leaner): ("That fits", "At this pace you keep most of your strength. If it is too slow for you, add cardio before you eat less.")
        case (.onTrack, _), (.tooEarly, _): ("That fits", "You can go on just like this.")
        case (.tooLow, .leaner): ("A bit fast", "Eat a little more. Slower costs less strength and is easier to keep up.")
        case (.tooLow, _): ("A bit little", "For this goal you can eat a little more.")
        case (.tooHigh, .leaner): ("Holding steady", "That is fine for a while. For this goal, a little more movement helps first.")
        case (.tooHigh, _): ("A bit much", "For this goal it may go up more slowly.")
        }
        return VStack(alignment: .leading, spacing: 4) {
            Text(texts.0).textStyle(.headline)
            Text(texts.1).textStyle(.caption).foregroundStyle(Palette.quiet)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .card()
    }

    /// Only exists if another app counts calories. Asked once, then one row that names its source.
    @ViewBuilder
    private var food: some View {
        if let eaten = model.eaten, model.settings.showsEaten != false {
            VStack(alignment: .leading, spacing: 12) {
                if model.settings.showsEaten == nil {
                    TwoLineLabel(
                        title: Text("\(eaten.source) counts what you eat"), detail: Text("Encore can show it here. It is only read, never changed."))
                    HStack(spacing: 8) {
                        Button { model.settings.showsEaten = false } label: { Text("No, thanks").frame(maxWidth: .infinity).chip() }
                        Button { model.settings.showsEaten = true } label: { Text("Show").frame(maxWidth: .infinity).chip(isOn: true) }
                    }
                    .buttonStyle(.plain)
                } else {
                    HStack(spacing: 12) {
                        TwoLineLabel(title: Text("Eaten per day"), detail: Text("From \(eaten.source), via Apple Health"))
                        Spacer(minLength: 0)
                        Text("\(eaten.kilocalories.grouped) kcal").textStyle(.number)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(16)
            .card()
        }
    }
}

/// The estimate as a range on a line, with the part that fits the goal behind it.
private struct RangeBar: View {
    let domain: ClosedRange<Int>
    let fitting: ClosedRange<Int>?
    let estimate: EnergyEstimate

    var body: some View {
        GeometryReader { space in
            let width = space.size.width
            let x = { (value: Int) in width * CGFloat(value - domain.lowerBound) / CGFloat(domain.upperBound - domain.lowerBound) }
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: Metrics.Radius.plate).fill(Palette.ground).frame(height: 24)
                if let fitting { part(fitting, Palette.target, x) }
                part(estimate.range, Palette.ink, x)
                Capsule().fill(Palette.pin).frame(width: 6, height: Metrics.Height.touch).offset(x: x(estimate.middle) - 3)
                Rectangle().fill(Palette.ink).frame(width: 3, height: Metrics.Height.touch).offset(x: min(width - 3, max(0, x(0) - 1.5)))
            }
            .frame(height: Metrics.Height.touch)
        }
        .frame(height: Metrics.Height.touch)
        .accessibilityHidden(true)
    }

    private func part(_ range: ClosedRange<Int>, _ color: Color, _ x: (Int) -> CGFloat) -> some View {
        RoundedRectangle(cornerRadius: Metrics.Radius.plate)
            .fill(color)
            .frame(width: max(6, x(range.upperBound) - x(range.lowerBound)), height: 24)
            .offset(x: x(range.lowerBound))
    }
}
