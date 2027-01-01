import SwiftUI
import WatchKit

/// One set: load and repetitions with the Digital Crown, then done.
struct SetView: View {
    private enum Value {
        case load, reps
    }

    @Environment(WatchModel.self) private var model
    let next: WatchState.NextSet

    @State private var picked = Value.reps
    @State private var load: Double
    @State private var reps: Double
    @State private var hasCounted = false
    @FocusState private var focused: Value?

    init(next: WatchState.NextSet) {
        self.next = next
        _load = State(initialValue: Double(next.load))
        _reps = State(initialValue: Double(next.reps))
    }

    var body: some View {
        WatchScreen {
            Text(next.name).watchText(.headline).lineLimit(1).minimumScaleFactor(0.7).fixedSize(horizontal: false, vertical: true)
            if !next.detail.isEmpty { Text(next.detail).watchText(.body).foregroundStyle(Palette.quiet).lineLimit(1) }
            HStack(spacing: WatchMetrics.gap) {
                card(.load, next.loads[index].label, unit: next.unit, $load, upTo: next.loads.count - 1)
                card(.reps, needsCount ? "?" : "\(Int(reps.rounded()))", unit: next.isTimed ? "s" : localized("reps"), $reps, from: 1, upTo: next.isTimed ? 300 : 60)
            }
            .padding(.top, WatchMetrics.gap)
            Spacer(minLength: WatchMetrics.gap)
            Button(localized("Set \(next.number) done"), action: finish).buttonStyle(PillStyle()).disabled(model.isWaiting || needsCount)
        }
        .onAppear { focused = .reps }
        .onChange(of: focused) { _, new in if let new { picked = new } }
        // On the iPhone something else may have been picked meanwhile.
        .onChange(of: next) { _, new in (load, reps, hasCounted) = (Double(new.load), Double(new.reps), false) }
        .onChange(of: reps) { _, new in if new != Double(next.reps) { hasCounted = true } }
    }

    private var needsCount: Bool { next.needsCount && !hasCounted }

    private var index: Int { min(next.loads.count - 1, max(0, Int(load.rounded()))) }

    private func card(_ value: Value, _ text: String, unit: String, _ crown: Binding<Double>, from first: Int = 0, upTo last: Int)
        -> some View
    {
        VStack(spacing: 0) {
            Text(text).watchText(.value).lineLimit(1).minimumScaleFactor(0.5)
            Text(unit).watchText(.body).foregroundStyle(Palette.quiet)
        }
        .padding(.horizontal, WatchMetrics.gap)
        .frame(maxWidth: .infinity, minHeight: WatchMetrics.card)
        .background(Palette.card, in: .rect(cornerRadius: WatchMetrics.cardRadius))
        .overlay {
            RoundedRectangle(cornerRadius: WatchMetrics.cardRadius).strokeBorder(picked == value ? Palette.ink : .clear, lineWidth: 2)
        }
        .focusable()
        .focused($focused, equals: value)
        .focusEffectDisabled()
        .digitalCrownRotation(
            crown, from: Double(first), through: Double(max(first, last)), by: 1, sensitivity: .low, isContinuous: false,
            isHapticFeedbackEnabled: true)
        .onTapGesture { focused = value }
        .accessibilityElement(children: .combine)
        .accessibilityAdjustableAction { direction in
            let step = direction == .increment ? 1.0 : -1.0
            crown.wrappedValue = min(Double(last), max(Double(first), crown.wrappedValue.rounded() + step))
        }
    }

    private func finish() {
        let action = WatchAction.finishSet(
            slotID: next.slotID, number: next.number, grams: next.loads[index].grams, reps: Int(reps.rounded()))
        Task {
            if await model.perform(action) { WKInterfaceDevice.current().play(.success) }
        }
    }
}

/// The clock until the next set.
struct RestView: View {
    @Environment(WatchModel.self) private var model
    let next: WatchState.NextSet
    let rest: ClosedRange<Date>

    var body: some View {
        TimelineView(.periodic(from: rest.lowerBound, by: 1)) { context in
            let left = max(0, rest.upperBound.timeIntervalSince(context.date))
            let total = max(1, rest.upperBound.timeIntervalSince(rest.lowerBound))
            WatchScreen {
                HStack {
                    Text(localized("Rest"))
                    Spacer(minLength: 0)
                    if let pulse = model.pulse.pulse { PulseLabel(pulse: pulse) }
                }
                .watchText(.headline)
                Text(clockLabel(Int(left.rounded(.up))))
                    .watchText(.clock)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity)
                    .foregroundStyle(left > 0 ? Palette.ink : Palette.pin)
                HStack(spacing: 3) {
                    ForEach(0..<10, id: \.self) { index in
                        RoundedRectangle(cornerRadius: WatchMetrics.plateRadius)
                            .fill(Double(index) < left / total * 10 ? Palette.plate : Palette.card)
                            .frame(height: WatchMetrics.bar)
                    }
                }
                .accessibilityHidden(true)
                Text(localized("Next: \(next.loads[min(next.load, next.loads.count - 1)].label) × \(next.needsCount ? "?" : "\(next.reps)")"))
                    .watchText(.body)
                    .foregroundStyle(Palette.quiet)
                    .frame(maxWidth: .infinity)
                    .padding(.top, WatchMetrics.gap)
                Spacer(minLength: WatchMetrics.gap)
                HStack(spacing: WatchMetrics.gap) {
                    Button { Task { await model.perform(.extendRest) } } label: { Text(verbatim: "+30") }
                        .buttonStyle(PillStyle(isMain: false))
                        .frame(width: 58 * WatchMetrics.scale)
                        .accessibilityLabel(Text(localized("30 seconds more")))
                    Button(localized("Set \(next.number)")) { Task { await model.perform(.endRest) } }.buttonStyle(PillStyle())
                }
                .disabled(model.isWaiting)
            }
        }
    }
}

/// "1:48"
func clockLabel(_ seconds: Int) -> String {
    String(format: "%d:%02d", seconds / 60, seconds % 60)
}
