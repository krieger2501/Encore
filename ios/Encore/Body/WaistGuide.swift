import SwiftUI
import TrainingStore

/// Leads through one waist measurement, always at the same spot. The steps follow the method of the WHO.
struct WaistGuide: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let last: Waist?

    @State private var step = 0
    @State private var first = 850
    @State private var second = 850

    private static let steps: [(title: LocalizedStringKey, text: LocalizedStringKey)] = [
        ("Find your lowest rib", "Stand relaxed and feel for the last rib at your side."),
        ("Find your hip bone", "Now the upper edge of the hip bone, on the same side."),
        ("Tape exactly in the middle", "Between both points, level all around. It touches the skin but does not press."),
        ("Breathe out, then read", "Let your arms hang and do not pull in your belly. Read at the end of a normal breath."),
        ("Measure twice", "If both values are more than 1 cm apart, measure once more."),
    ]

    private var isEntry: Bool { step == Self.steps.count - 1 }
    private var isFarApart: Bool { abs(first - second) > 10 }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                Button { step == 0 ? dismiss() : back() } label: {
                    Image(systemName: step == 0 ? "xmark" : "chevron.left").textStyle(.section).frame(
                        width: Metrics.Height.touch, height: Metrics.Height.touch)
                }
                .accessibilityLabel(Text(step == 0 ? "Cancel" : "Back"))
                StepBar(count: Self.steps.count, current: step)
                if !isEntry { Button { step = Self.steps.count - 1 } label: { Text("Skip").chip() } }
            }
            .buttonStyle(.plain)
            if !isEntry { WaistFigure(step: step).frame(maxWidth: .infinity, maxHeight: .infinity) }
            VStack(alignment: .leading, spacing: 8) {
                Text(Self.steps[step].title).textStyle(.title).accessibilityAddTraits(.isHeader)
                Text(Self.steps[step].text).textStyle(.body).foregroundStyle(Palette.quiet)
            }
            if isEntry {
                VStack(spacing: 0) {
                    entry("First time", $first)
                    Divider()
                    entry("Second time", $second)
                }
                .padding(.horizontal, 16)
                .card()
                if isFarApart { Hint(text: Text("These are far apart. Measure once more and change one of them.")) }
                Spacer(minLength: 0)
            }
            Button(isEntry ? "Save" : "Continue") { isEntry ? save() : forward() }
                .buttonStyle(.primary)
                .disabled(isEntry && isFarApart)
        }
        .foregroundStyle(Palette.ink)
        .padding(.horizontal, Metrics.screenMargin)
        .padding(.vertical, 12)
        .background(Palette.ground)
        .onAppear {
            guard let last else { return }
            // To half a centimeter, as on the buttons.
            first = (last.millimeters + 2) / 5 * 5
            second = first
        }
    }

    private func entry(_ title: LocalizedStringKey, _ value: Binding<Int>) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).textStyle(.body).foregroundStyle(Palette.quiet)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(centimeters(value.wrappedValue)).textStyle(.numberTitle).contentTransition(.numericText())
                    Text(verbatim: "cm").textStyle(.headline).foregroundStyle(Palette.quiet)
                }
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            RoundStepButton(systemImage: "minus", label: Text("Less"), isOnDark: false) {
                value.wrappedValue = max(400, value.wrappedValue - 5)
            }
            RoundStepButton(systemImage: "plus", label: Text("More"), isOnDark: false) {
                value.wrappedValue = min(2000, value.wrappedValue + 5)
            }
        }
        .padding(.vertical, 12)
    }

    private func back() { withAnimation(.snappy) { step -= 1 } }
    private func forward() { withAnimation(.snappy) { step += 1 } }

    private func save() {
        let entry = Waist(millimeters: (first + second) / 2)
        guard model.save({ try $0.save(entry) }) else { return }
        model.saved(entry)
        dismiss()
    }
}

/// "84.5"
func centimeters(_ millimeters: Int) -> String {
    (Double(millimeters) / 10).formatted(.number.precision(.fractionLength(1)).locale(AppLanguage.current.locale))
}

/// A torso with the points to find. The current one is white, the tape is yellow.
private struct WaistFigure: View {
    let step: Int

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / 230, size.height / 326)
            context.translateBy(x: size.width / 2, y: 0)
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -175, y: 36)

            context.fill(Path(ellipseIn: CGRect(x: 175, y: -4, width: 0, height: 0).insetBy(dx: -30, dy: -30)), with: .color(Palette.ink))
            var arms = Path()
            arms.move(to: CGPoint(x: 96, y: 62))
            arms.addCurve(to: CGPoint(x: 70, y: 236), control1: CGPoint(x: 84, y: 110), control2: CGPoint(x: 76, y: 150))
            arms.move(to: CGPoint(x: 254, y: 62))
            arms.addCurve(to: CGPoint(x: 280, y: 236), control1: CGPoint(x: 266, y: 110), control2: CGPoint(x: 274, y: 150))
            context.stroke(arms, with: .color(Palette.ink), style: .init(lineWidth: 27, lineCap: .round))
            context.fill(torso, with: .color(Palette.ink))

            var ribs = Path()
            ribs.move(to: CGPoint(x: 130, y: 136))
            ribs.addCurve(to: CGPoint(x: 175, y: 108), control1: CGPoint(x: 142, y: 118), control2: CGPoint(x: 158, y: 110))
            ribs.addCurve(to: CGPoint(x: 220, y: 136), control1: CGPoint(x: 192, y: 110), control2: CGPoint(x: 208, y: 118))
            mark(ribs, isCurrent: step == 0, in: context)
            var hips = Path()
            hips.move(to: CGPoint(x: 120, y: 208))
            hips.addCurve(to: CGPoint(x: 156, y: 200), control1: CGPoint(x: 126, y: 192), control2: CGPoint(x: 142, y: 188))
            hips.move(to: CGPoint(x: 230, y: 208))
            hips.addCurve(to: CGPoint(x: 194, y: 200), control1: CGPoint(x: 224, y: 192), control2: CGPoint(x: 208, y: 188))
            mark(hips, isCurrent: step == 1, in: context)

            if step >= 2 {
                var tape = Path()
                tape.move(to: CGPoint(x: 123, y: 163))
                tape.addCurve(to: CGPoint(x: 227, y: 163), control1: CGPoint(x: 150, y: 173), control2: CGPoint(x: 200, y: 173))
                context.stroke(tape, with: .color(Palette.pin), lineWidth: 13)
            }
        }
        .accessibilityHidden(true)
    }

    private nonisolated func mark(_ path: Path, isCurrent: Bool, in context: GraphicsContext) {
        context.stroke(
            path, with: .color(isCurrent ? Palette.card : Palette.darkSteel),
            style: .init(lineWidth: isCurrent ? 9 : 4, lineCap: .round))
    }

    private nonisolated var torso: Path {
        var path = Path()
        path.move(to: CGPoint(x: 112, y: 38))
        path.addCurve(to: CGPoint(x: 98, y: 70), control1: CGPoint(x: 98, y: 40), control2: CGPoint(x: 92, y: 54))
        path.addCurve(to: CGPoint(x: 123, y: 162), control1: CGPoint(x: 108, y: 100), control2: CGPoint(x: 122, y: 128))
        path.addCurve(to: CGPoint(x: 106, y: 240), control1: CGPoint(x: 124, y: 190), control2: CGPoint(x: 110, y: 210))
        path.addLine(to: CGPoint(x: 106, y: 290))
        path.addLine(to: CGPoint(x: 244, y: 290))
        path.addLine(to: CGPoint(x: 244, y: 240))
        path.addCurve(to: CGPoint(x: 227, y: 162), control1: CGPoint(x: 240, y: 210), control2: CGPoint(x: 226, y: 190))
        path.addCurve(to: CGPoint(x: 252, y: 70), control1: CGPoint(x: 228, y: 128), control2: CGPoint(x: 242, y: 100))
        path.addCurve(to: CGPoint(x: 238, y: 38), control1: CGPoint(x: 258, y: 54), control2: CGPoint(x: 252, y: 40))
        path.closeSubpath()
        return path
    }
}
