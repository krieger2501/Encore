import AudioToolbox
import SwiftUI
import TrainingCore

/// The clock while cardio is running. Readable from a treadmill.
struct CardioRunning: View {
    @Environment(AppModel.self) private var model
    let running: RunningCardio
    let onFinish: (RunningCardio) -> Void
    let onClose: () -> Void

    @State private var pulse: Int?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            let clock = running.clock
            let time = context.date.timeIntervalSinceReferenceDate
            let position = clock.position(at: time)
            let phases = clock.load.phases
            VStack(alignment: .leading, spacing: 0) {
                topBar
                Text(title(of: phases[position.index])).textStyle(.numberMedium).padding(.top, 24)
                Text(clockLabel(Int(position.left.rounded(.up))))
                    .textStyle(.clock)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .contentTransition(.numericText(countsDown: true))
                HStack(alignment: .firstTextBaseline) {
                    if let speed = phases[position.index].speed {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(speedNumber(speed)).textStyle(.numberTitle)
                            Text(verbatim: "km/h").textStyle(.headline).foregroundStyle(Palette.steel)
                        }
                    }
                    Spacer(minLength: 0)
                    if let pulse { PulseLabel(pulse: pulse) }
                }
                .padding(.top, 8)
                course(clock, at: time, position).padding(.top, 24)
                next(phases, position).padding(.top, 20)
                Spacer(minLength: 0)
                buttons(clock, isLast: position.index == phases.count - 1)
            }
            .onChange(of: position.index) { old, new in
                if new > old { AudioServicesPlayAlertSound(1007) }
            }
            .onChange(of: clock.isOver(at: time), initial: true) { _, isOver in
                if isOver { onFinish(running) }
            }
        }
        .padding(.horizontal, Metrics.screenMargin)
        .padding(.vertical, 8)
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .task {
            while !Task.isCancelled {
                pulse = await model.currentPulse()
                try? await Task.sleep(for: .seconds(10))
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            Button(action: onClose) {
                Image(systemName: "chevron.down").textStyle(.section).frame(
                    width: Metrics.Height.touch, height: Metrics.Height.touch).contentShape(.rect)
            }
            .accessibilityLabel(Text("Back to Today"))
            Text(running.clock.load.intervals == nil ? running.kind.name : localized("\(running.kind.name), intervals"))
                .textStyle(.body)
                .foregroundStyle(Palette.steel)
                .lineLimit(1)
            Spacer(minLength: 0)
            Button { onFinish(running) } label: { Text("Finish").darkChip() }
        }
        .buttonStyle(.plain)
        .padding(.leading, -12)
    }

    @ViewBuilder
    private func course(_ clock: CardioClock, at time: Double, _ position: CardioClock.Position) -> some View {
        if clock.load.intervals != nil {
            IntervalBars(load: clock.load, current: position.index).frame(height: 120)
        } else {
            let plates = max(1, min(12, clock.load.minutes / 5))
            let done = clock.elapsed(at: time) / Double(max(1, clock.totalSeconds)) * Double(plates)
            VStack(spacing: 8) {
                HStack(spacing: 4) {
                    ForEach(0..<plates, id: \.self) { index in
                        RoundedRectangle(cornerRadius: Metrics.Radius.plate)
                            .fill(index < Int(done) ? Palette.work : index == Int(done) ? Palette.pin : Palette.raised)
                            .frame(height: Metrics.Height.touch)
                    }
                }
                HStack {
                    Text("\(Int(clock.elapsed(at: time) / 60)) min done")
                    Spacer()
                    Text(verbatim: "\(clock.load.minutes) min")
                }
                .textStyle(.caption)
                .foregroundStyle(Palette.steel)
            }
            .accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder
    private func next(_ phases: [CardioPhase], _ position: CardioClock.Position) -> some View {
        if phases.count > 1 {
            VStack(alignment: .leading, spacing: 16) {
                if position.index + 1 < phases.count {
                    let next = phases[position.index + 1]
                    HStack {
                        TwoLineLabelOnDark(title: Text("\(durationLabel(next.seconds)) \(name(of: next).lowercasedFirst)"), detail: Text("After that"))
                        Spacer(minLength: 0)
                        if let speed = next.speed {
                            Text(verbatim: "\(speedNumber(speed)) km/h").textStyle(.number).fixedSize()
                        }
                    }
                    .padding(16)
                    .background(Palette.raised, in: .rect(cornerRadius: Metrics.Radius.card))
                    .accessibilityElement(children: .combine)
                }
                Text("A sound tells you when to change, also with the iPhone locked.")
                    .textStyle(.body)
                    .foregroundStyle(Palette.steel)
            }
        }
    }

    private func buttons(_ clock: CardioClock, isLast: Bool) -> some View {
        HStack(spacing: 8) {
            // Small, so that nobody skips a part by accident.
            if !isLast {
                Button { model.changeCardio { $0.skipPhase(at: $1) } } label: { Text("Skip").lineLimit(1).minimumScaleFactor(0.7) }
                    .buttonStyle(.outlinedOnDark)
                    .frame(width: Metrics.menuWidth)
            }
            Button {
                model.changeCardio { clock.isPaused ? $0.resume(at: $1) : $0.pause(at: $1) }
            } label: {
                Text(clock.isPaused ? "Go on" : "Pause")
                    .textStyle(.training)
                    .frame(maxWidth: .infinity, minHeight: Metrics.Height.training)
                    .background(Palette.raised, in: .rect(cornerRadius: Metrics.Radius.card))
            }
            .buttonStyle(.plain)
        }
    }

    private func title(of phase: CardioPhase) -> String {
        guard let round = phase.round, let rounds = running.clock.load.intervals?.rounds else { return name(of: phase) }
        return phase.kind == .fast ? localized("Fast, round \(round) of \(rounds)") : localized("Gentle, after round \(round)")
    }

    private func name(of phase: CardioPhase) -> String {
        switch phase.kind {
        case .steady: localized("Left")
        case .warmUp: localized("Warm-up")
        case .fast: localized("Fast")
        case .easy: localized("Gentle")
        case .coolDown: localized("Cool-down")
        }
    }
}

struct PulseLabel: View {
    let pulse: Int

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "heart.fill").foregroundStyle(Palette.heart)
            Text(pulse, format: .number).textStyle(.numberMedium)
            Text("Pulse").textStyle(.body).foregroundStyle(Palette.steel)
        }
        .accessibilityElement(children: .combine)
    }
}
