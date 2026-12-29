import SwiftUI
import TrainingCore
import TrainingStore

/// What to do and how fast. From here it starts, or it is only written down.
struct CardioSetup: View {
    @Environment(AppModel.self) private var model
    @Binding var kind: CardioKind
    @Binding var load: CardioLoad
    let context: String?
    let entry: CardioEntry?
    let onStart: () -> Void
    let onDone: () -> Void
    let onClose: () -> Void

    @State private var last: CardioEntry?
    @State private var isConfirmingRemoval = false

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    topBar
                    SegmentBar(
                        options: [(false, localized("Steady")), (true, localized("Intervals"))],
                        selection: Binding { load.intervals != nil } set: { change(toIntervals: $0) }, isOnDark: true)
                    header
                    if load.intervals != nil {
                        IntervalBars(load: load).frame(height: 118)
                        shapes
                    } else if kind == .treadmill {
                        TreadmillFigure(incline: load.incline ?? 0)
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
                    .textStyle(.headline)
                    .underline()
                    .buttonStyle(.plain)
                    .frame(minHeight: Metrics.Height.touch)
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

    private var topBar: some View {
        HStack(spacing: 8) {
            Button(action: onClose) {
                Image(systemName: "chevron.down").textStyle(.section).frame(
                    width: Metrics.Height.touch, height: Metrics.Height.touch)
            }
            .accessibilityLabel(Text(context == nil ? "Cancel" : "Skip"))
            Text(entry?.endedAt.shortDay ?? context.map { localized("After \($0)") } ?? localized("Cardio for today"))
                .textStyle(.body)
                .foregroundStyle(Palette.steel)
                .lineLimit(1)
            Spacer(minLength: 0)
            if entry != nil {
                Button { isConfirmingRemoval = true } label: { Image(systemName: "trash").darkChip() }
                    .accessibilityLabel(Text("Delete"))
            } else if context == nil {
                Button {
                    model.cardioPlan = CardioPlan(kind: kind, load: load, day: .now)
                    onClose()
                } label: {
                    Text("Do it later").darkChip()
                }
                .accessibilityHint(Text("Keeps it on the Today tab"))
            }
        }
        .buttonStyle(.plain)
        .padding(.leading, -12)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(kind.name).textStyle(.title).lineLimit(1).minimumScaleFactor(0.5).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Menu {
                    Picker("Kind", selection: Binding { kind } set: { change(to: $0) }) {
                        ForEach(CardioKind.allCases, id: \.self) { Text($0.name).tag($0) }
                    }
                } label: {
                    HStack(spacing: 8) {
                        Text("Other kind")
                        Image(systemName: "chevron.down").imageScale(.small)
                    }
                    .darkChip()
                }
                .buttonStyle(.plain)
            }
            Text(subtitle).textStyle(.body).foregroundStyle(Palette.steel)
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
                    withAnimation(.snappy) { load.intervals = new }
                } label: {
                    Text(shape.label).frame(maxWidth: .infinity).darkChip(isOn: isOn)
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

    private func change(to kind: CardioKind) {
        self.kind = kind
        last = model.lastCardio(kind)
        load = model.nextLoad(for: kind, after: last)
    }

    private func change(toIntervals isOn: Bool) {
        withAnimation(.snappy) { load = model.nextLoad(for: kind, after: last, withIntervals: isOn) }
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
                Text(name).textStyle(.body).foregroundStyle(Palette.steel)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(value).textStyle(.numberMedium).contentTransition(.numericText())
                    Text(unit).textStyle(.headline).foregroundStyle(Palette.steel)
                }
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            RoundStepButton(systemImage: "minus", label: Text("Less"), action: less)
            RoundStepButton(systemImage: "plus", label: Text("More"), action: more)
        }
        .padding(.vertical, 8)
        .overlay(alignment: .bottom) { Palette.raised.frame(height: 1) }
    }
}

/// A treadmill that rises with the incline.
private struct TreadmillFigure: View {
    /// Tenths of a percent.
    let incline: Int

    var body: some View {
        Canvas { context, size in
            let scale = size.width / 350
            let front = 126 - CGFloat(min(incline, 200)) * 0.22
            func line(_ points: [(CGFloat, CGFloat)], _ color: Color, _ width: CGFloat) {
                var path = Path()
                path.addLines(points.map { CGPoint(x: $0.0 * scale, y: $0.1 * scale) })
                let style = StrokeStyle(lineWidth: width * scale, lineCap: .round, lineJoin: .round)
                context.stroke(path, with: .color(color), style: style)
            }
            line([(0, 142), (350, 142)], Palette.quiet, 3)
            line([(52, 130), (52, 140)], Palette.darkSteel, 7)
            line([(262, front), (262, 140)], Palette.darkSteel, 7)
            line([(262, front), (286, front - 76)], Palette.steel, 8)
            line([(276, front - 44), (214, front - 44)], Palette.steel, 8)
            line([(40, 126), (262, front)], Palette.work, 20)
            line([(280, front - 84), (292, front - 66)], Palette.card, 14)
        }
        .aspectRatio(350 / 146, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
