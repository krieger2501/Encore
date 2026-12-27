import SwiftUI
import TrainingCore
import TrainingStore

/// Logs cardio after the workout or on a rest day, or changes an entry.
struct CardioView: View {
    @Environment(AppModel.self) private var model
    /// What came right before, like the name of the workout.
    var context: String?
    /// An existing entry to change.
    var entry: CardioEntry?
    let onClose: () -> Void

    @State private var kind = CardioKind.treadmill
    @State private var load = CardioLoad.start(for: .treadmill)
    @State private var feeling = CardioFeeling.moderate
    @State private var last: CardioEntry?
    @State private var isConfirmingRemoval = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    topBar
                    header
                    if kind == .treadmill { TreadmillFigure(incline: load.incline ?? 0) }
                    dials
                    feelings
                }
                .padding(.vertical, 8)
            }
            .scrollBounceBehavior(.basedOnSize)
            Button(entry == nil ? "Cardio done" : "Save", action: save).buttonStyle(.training).padding(.vertical, 8)
        }
        .padding(.horizontal, Metrics.screenMargin)
        .trainingScreen()
        .onAppear(perform: prepare)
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
        HStack {
            Menu {
                Picker("Kind", selection: Binding { kind } set: { change(to: $0) }) {
                    ForEach(CardioKind.allCases, id: \.self) { Text($0.name).tag($0) }
                }
            } label: {
                HStack(spacing: 8) {
                    Text("Change kind")
                    Image(systemName: "chevron.down").imageScale(.small)
                }
                .darkChip()
            }
            Spacer(minLength: 0)
            if entry != nil {
                Button { isConfirmingRemoval = true } label: { Image(systemName: "trash").darkChip() }
                    .accessibilityLabel(Text("Delete"))
            }
            Button { onClose() } label: { Text(context == nil ? "Cancel" : "Skip").darkChip() }
        }
        .buttonStyle(.plain)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(kind.name).textStyle(.title).minimumScaleFactor(0.6).accessibilityAddTraits(.isHeader)
            Group {
                if let entry {
                    Text(entry.endedAt.shortDay)
                } else if let last {
                    Text("Last time: \(last.load.summary)")
                } else if let context {
                    Text("After \(context)")
                } else {
                    Text("The first time is for finding out")
                }
            }
            .textStyle(.body)
            .foregroundStyle(Palette.steel)
        }
    }

    private var dials: some View {
        VStack(spacing: 0) {
            Dial(
                name: "Duration", value: "\(load.minutes)", unit: "min",
                less: { load.minutes = max(5, load.minutes - 5) },
                more: { load.minutes = min(240, load.minutes + 5) })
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

    private var feelings: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("How did it feel?").textStyle(.headline).accessibilityAddTraits(.isHeader)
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
            Text("Next time: \(CardioAdvisor.next(after: load, feeling: feeling).summary)")
                .textStyle(.body)
                .foregroundStyle(Palette.steel)
        }
    }

    private func prepare() {
        if let entry {
            (kind, load, feeling) = (entry.kind, entry.load, entry.feeling)
        } else {
            let latest = model.read { try $0.lastCardio() } ?? nil
            change(to: latest?.kind ?? .treadmill)
        }
    }

    private func change(to kind: CardioKind) {
        self.kind = kind
        last = model.read { try $0.lastCardio(kind) } ?? nil
        load = last.map { CardioAdvisor.next(after: $0.load, feeling: $0.feeling) } ?? .start(for: kind)
        if let note = model.cardioNote, note.isToday { load.minutes = note.minutes }
    }

    private func save() {
        var changed = CardioEntry(
            id: entry?.id ?? UUID(), kind: kind, load: load, feeling: feeling, endedAt: entry?.endedAt ?? .now)
        // Another duration means another average, so the pulse is read again.
        if let entry, entry.minutes == changed.minutes { changed.pulse = entry.pulse }
        guard model.save({ try $0.save(changed) }) else { return }
        model.saved(changed)
        onClose()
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

/// "5.5"
private func speedNumber(_ metersPerHour: Int) -> String {
    (Double(metersPerHour) / 1000).formatted(
        .number.precision(.fractionLength(1)).locale(AppLanguage.current.locale))
}

private func inclineNumber(_ tenths: Int) -> String {
    (Double(tenths) / 10).formatted(.number.precision(.fractionLength(0...1)).locale(AppLanguage.current.locale))
}

extension CardioLoad {
    static func start(for kind: CardioKind) -> CardioLoad {
        kind.hasSpeed ? CardioLoad(minutes: 20, speed: 5500, incline: 20) : CardioLoad(minutes: 20)
    }

    /// "25 min, 5.5 km/h, 3 %"
    var summary: String {
        var parts = ["\(minutes) min"]
        if let speed { parts.append(speedNumber(speed) + " km/h") }
        if let incline, incline > 0 { parts.append(inclineNumber(incline) + " %") }
        return parts.joined(separator: ", ")
    }
}

extension CardioKind {
    var name: String {
        switch self {
        case .treadmill: localized("Treadmill")
        case .bike: localized("Bike")
        case .crossTrainer: localized("Cross trainer")
        case .stairs: localized("Stairs")
        case .rowing: localized("Rowing machine")
        case .outdoorWalk: localized("Walk outside")
        case .outdoorRun: localized("Run outside")
        }
    }
}

extension CardioFeeling {
    var name: String {
        switch self {
        case .easy: localized("Easy")
        case .moderate: localized("Just right")
        case .hard: localized("Too hard")
        }
    }
}
