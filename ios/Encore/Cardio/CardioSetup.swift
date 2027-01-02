import SwiftUI
import TrainingCore
import TrainingStore

/// What to do and how fast. From here it starts, or it is only written down.
struct CardioSetup: View {
    @Environment(AppModel.self) private var model
    let kind: CardioKind
    @Binding var load: CardioLoad
    /// What the bar on top says, like the day of an entry.
    let bar: String
    let closeLabel: LocalizedStringKey
    let entry: CardioEntry?
    let onOtherKind: () -> Void
    let onStart: () -> Void
    let onDone: () -> Void
    let onClose: () -> Void

    @State private var last: CardioEntry?
    @State private var isConfirmingRemoval = false
    /// Grows with the text, so the words keep their distance to the edge.
    @ScaledMetric private var switchWidth = 260.0

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    topBar
                    header
                    SegmentBar(
                        options: [(false, localized("Steady")), (true, localized("Intervals"))],
                        selection: Binding { load.intervals != nil } set: { change(toIntervals: $0) }
                    )
                    .frame(maxWidth: switchWidth)
                    if load.intervals != nil {
                        IntervalBars(load: load).frame(height: 118)
                        shapes
                    } else {
                        CardioFigure(kind: kind, incline: load.incline ?? 0)
                            .frame(maxWidth: .infinity)
                            .containerRelativeFrame(.vertical) { height, _ in figureHeight(in: height) }
                    }
                    dials
                }
                .padding(.vertical, 8)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
            if entry == nil {
                Button("Start", action: onStart).buttonStyle(.training).padding(.top, 8)
                Button("Already done? Only write it down", action: onDone)
                    .buttonStyle(.textLink)
            } else {
                Button("Continue", action: onDone).buttonStyle(.training).padding(.vertical, 8)
            }
        }
        .padding(.horizontal, Metrics.screenMargin)
        .onAppear { last = model.lastCardio(kind) }
        .sensoryFeedback(.selection, trigger: load)
        .confirmationDialog("Delete this entry?", isPresented: $isConfirmingRemoval, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                if let entry, model.save({ try $0.delete(entry) }) {
                    model.deleted(entry.id)
                    onClose()
                }
            }
        }
    }

    /// As large as the space that the text and the dials leave. Without speed and incline that is more.
    private func figureHeight(in height: CGFloat) -> CGFloat {
        kind.hasSpeed ? min(156, max(120, height - 476)) : min(264, max(120, height - 330))
    }

    private var topBar: some View {
        CardioBar(title: bar, icon: "chevron.down", label: closeLabel, action: onClose) {
            if entry != nil {
                Button { isConfirmingRemoval = true } label: { Image(systemName: "trash").chip() }
                    .accessibilityLabel(Text("Delete"))
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(kind.name).textStyle(.title).lineLimit(1).minimumScaleFactor(0.5).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Button(action: onOtherKind) { Text("Other kind").chip() }.buttonStyle(.plain)
            }
            Text(subtitle).textStyle(.body).foregroundStyle(Palette.quiet)
        }
    }

    private var subtitle: String {
        if let intervals = load.intervals {
            return localized("\(load.minutes) min with warm-up and cool-down, \(intervals.rounds * intervals.fastSeconds / 60) of them fast")
        }
        guard let last else { return localized("The first time is for finding out") }
        return localized("Last time: \(last.load.summary)")
    }

    /// The two proven kinds of intervals. Everything else follows from the dials.
    private var shapes: some View {
        HStack(spacing: 8) {
            ForEach([Intervals.long, .short], id: \.self) { shape in
                let isOn = load.intervals?.hasSameShape(as: shape) == true
                Button {
                    var new = shape
                    new.easySpeed = kind.hasSpeed ? load.intervals?.easySpeed ?? shape.easySpeed : nil
                    animate { load.intervals = new }
                } label: {
                    Text(shape.label).frame(maxWidth: .infinity).chip(isOn: isOn)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }

    @ViewBuilder
    private var dials: some View {
        VStack(spacing: 0) {
            if let intervals = load.intervals {
                Dial(
                    name: "Rounds", value: "\(intervals.rounds)", unit: "",
                    less: { load.intervals?.rounds = max(1, intervals.rounds - 1) },
                    more: { load.intervals?.rounds = min(20, intervals.rounds + 1) })
                if let speed = load.speed {
                    Dial(
                        name: "Fast, \(durationLabel(intervals.fastSeconds))", value: speedNumber(speed), unit: "km/h",
                        less: { load.speed = max(1000, speed - 100) }, more: { load.speed = min(25_000, speed + 100) })
                } else {
                    lengthDial("Fast", intervals.fastSeconds) { load.intervals?.fastSeconds = $0 }
                }
                if let speed = intervals.easySpeed {
                    Dial(
                        name: "Gentle, \(durationLabel(intervals.easySeconds))", value: speedNumber(speed), unit: "km/h",
                        less: { load.intervals?.easySpeed = max(1000, speed - 100) },
                        more: { load.intervals?.easySpeed = min(25_000, speed + 100) })
                } else {
                    lengthDial("Gentle", intervals.easySeconds) { load.intervals?.easySeconds = $0 }
                }
            } else {
                Dial(
                    name: "Duration", value: "\(load.minutes)", unit: "min",
                    less: { load.setMinutes(max(5, load.minutes - 5)) }, more: { load.setMinutes(min(240, load.minutes + 5)) })
                if let speed = load.speed {
                    Dial(
                        name: "Speed", value: speedNumber(speed), unit: "km/h",
                        less: { load.speed = max(1000, speed - 100) }, more: { load.speed = min(25_000, speed + 100) })
                }
                if let incline = load.incline {
                    Dial(
                        name: "Incline", value: inclineNumber(incline), unit: "%",
                        less: { load.incline = max(0, incline - 5) }, more: { load.incline = min(300, incline + 5) })
                }
            }
        }
    }

    private func lengthDial(_ name: LocalizedStringKey, _ seconds: Int, set: @escaping (Int) -> Void) -> some View {
        Dial(
            name: name, value: "\(seconds)", unit: "s",
            less: { set(max(15, seconds - 15)) }, more: { set(min(900, seconds + 15)) })
    }

    private func change(toIntervals isOn: Bool) {
        animate { load = model.nextLoad(for: kind, after: last, withIntervals: isOn) }
    }
}

/// One value with plus and minus.
private struct Dial: View {
    let name: LocalizedStringKey
    let value: String
    let unit: String
    let less: () -> Void
    let more: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(name).textStyle(.body).foregroundStyle(Palette.quiet)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(value).textStyle(.numberMedium).contentTransition(.numericText())
                    Text(unit).textStyle(.headline).foregroundStyle(Palette.quiet)
                }
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            RoundStepButton(systemImage: "minus", label: Text("Less"), action: less)
            RoundStepButton(systemImage: "plus", label: Text("More"), action: more)
        }
        .padding(.vertical, 8)
        .overlay(alignment: .bottom) { Palette.card.frame(height: 1) }
    }
}
