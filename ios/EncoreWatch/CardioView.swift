import SwiftUI
import TrainingCore
import WatchKit

/// Cardio with the clock on. Swiping left shows pause and finish, so nobody hits them by accident.
struct CardioView: View {
    @Environment(WatchModel.self) private var model
    let cardio: WatchState.Cardio

    var body: some View {
        if let endedAt = model.cardioEndedAt {
            FeelingView(cardio: cardio, endedAt: endedAt)
        } else {
            TabView {
                clock
                controls
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .ignoresSafeArea(edges: .bottom)
        }
    }

    private var clock: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            let phases = cardio.clock.load.phases
            let position = cardio.clock.position(at: time)
            WatchScreen {
                HStack {
                    Text(phases.count > 1 ? name(of: phases[position.index]) : cardio.name).watchText(.headline).lineLimit(1)
                    Spacer(minLength: 0)
                    Text(phases.count > 1 ? "\(position.index + 1) / \(phases.count)" : localized("of \(cardio.clock.load.minutes) min"))
                        .watchText(.body)
                        .foregroundStyle(Palette.steel)
                }
                // Intervals count down to the next part, everything else counts up.
                Text(clockLabel(Int(phases.count > 1 ? position.left.rounded(.up) : cardio.clock.elapsed(at: time))))
                    .watchText(.clock)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .foregroundStyle(cardio.clock.isPaused ? Palette.steel : Palette.card)
                if let pulse = model.pulse.pulse { PulseCourse(pulse: pulse, age: model.pulse.age) }
                Spacer(minLength: WatchMetrics.gap)
                Text(cardio.clock.isPaused ? localized("Paused") : detail(of: phases[position.index]))
                    .watchText(.body)
                    .foregroundStyle(Palette.steel)
                    .lineLimit(1)
            }
            .onChange(of: position.index) { old, new in
                if new > old { WKInterfaceDevice.current().play(phases[new].kind == .fast ? .directionUp : .directionDown) }
            }
            .onChange(of: cardio.clock.isOver(at: time), initial: true) { _, isOver in
                if isOver { stop() }
            }
        }
    }

    private var controls: some View {
        WatchScreen {
            Text(cardio.name).watchText(.headline).lineLimit(1)
            Text(localized("A short break, or enough for today?")).watchText(.body).foregroundStyle(Palette.steel)
                .padding(.top, WatchMetrics.gap)
            Spacer(minLength: WatchMetrics.gap)
            VStack(spacing: WatchMetrics.gap) {
                Button(cardio.clock.isPaused ? localized("Go on") : localized("Pause")) {
                    Task { await model.perform(.toggleCardio) }
                }
                .buttonStyle(PillStyle(isMain: false))
                Button(localized("Finish"), action: stop).buttonStyle(PillStyle())
            }
            .disabled(model.isWaiting)
        }
    }

    private func stop() {
        guard model.cardioEndedAt == nil else { return }
        WKInterfaceDevice.current().play(.stop)
        model.cardioEndedAt = .now
    }

    private func name(of phase: CardioPhase) -> String {
        switch phase.kind {
        case .steady: cardio.name
        case .warmUp: localized("Warm-up")
        case .fast: localized("Fast")
        case .easy: localized("Easy part")
        case .coolDown: localized("Cool-down")
        }
    }

    private func detail(of phase: CardioPhase) -> String {
        guard cardio.clock.load.phases.count > 1 else { return cardio.detail }
        guard let speed = phase.speed else { return cardio.name }
        let number = (Double(speed) / 1000).formatted(.number.precision(.fractionLength(1)).locale(AppLanguage.current.locale))
        return "\(number) km/h"
    }
}

/// The pulse and, if the age is known, where it lies between easy and hard.
private struct PulseCourse: View {
    let pulse: Int
    let age: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: WatchMetrics.gap) {
            HStack {
                PulseLabel(pulse: pulse, isLarge: true)
                Spacer(minLength: 0)
                if let age {
                    Text(name(of: PulseZone(pulse: pulse, age: age))).watchText(.headline).foregroundStyle(Palette.workLight)
                }
            }
            if let age {
                let zone = PulseZone(pulse: pulse, age: age)
                HStack(spacing: 3) {
                    ForEach([PulseZone.easy, .moderate, .hard], id: \.self) { part in
                        RoundedRectangle(cornerRadius: WatchMetrics.plateRadius).fill(part == zone ? Palette.work : Palette.raised).frame(height: 10)
                    }
                }
                .overlay {
                    GeometryReader { space in
                        Capsule()
                            .fill(Palette.card)
                            .frame(width: 7, height: 20)
                            .position(
                                x: 4 + (space.size.width - 8) * PulseZone.position(pulse: pulse, age: age), y: space.size.height / 2)
                    }
                }
                .frame(height: 20)
                .accessibilityHidden(true)
            }
        }
    }

    private func name(of zone: PulseZone) -> String {
        switch zone {
        case .easy: localized("Light")
        case .moderate: localized("Moderate")
        case .hard: localized("Hard")
        }
    }
}

/// The only question after cardio. The answer decides about the next time.
private struct FeelingView: View {
    @Environment(WatchModel.self) private var model
    let cardio: WatchState.Cardio
    let endedAt: Date

    var body: some View {
        let minutes = max(1, Int((cardio.clock.elapsed(at: endedAt.timeIntervalSinceReferenceDate) / 60).rounded()))
        WatchScreen {
            Text(verbatim: "\(minutes) min").watchText(.headline)
            Text(localized("How was it?")).watchText(.title)
            Spacer(minLength: WatchMetrics.gap)
            VStack(spacing: WatchMetrics.gap) {
                answer(.easy, localized("Easy"))
                answer(.moderate, localized("Just right"))
                answer(.hard, localized("Too hard"))
            }
            .disabled(model.isWaiting)
        }
    }

    private func answer(_ feeling: CardioFeeling, _ title: String) -> some View {
        Button(title) {
            Task {
                if await model.perform(.finishCardio(feeling: feeling, endedAt: endedAt)) { WKInterfaceDevice.current().play(.success) }
            }
        }
        .buttonStyle(PillStyle(isMain: false, height: WatchMetrics.smallButton))
    }
}
