import SwiftUI
import TrainingCore

/// All kinds of cardio with their picture. Comes first as long as there is no last time, later behind "Other kind".
struct CardioKinds: View {
    /// What the bar on top says, like the day of an entry.
    let bar: String
    let closeLabel: LocalizedStringKey
    /// An entry that is changed lies in the past.
    let isPast: Bool
    /// `nil` the first time, when nothing was chosen yet.
    let selection: CardioKind?
    let onPick: (CardioKind) -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            CardioBar(title: bar, icon: selection == nil ? "chevron.down" : "chevron.left", label: closeLabel, action: onClose) {}
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if isPast {
                        StepHeader(title: "What was it?")
                    } else {
                        StepHeader(title: "What are you doing today?", text: "Encore remembers it for the next time.")
                    }
                    LazyVGrid(columns: Array(repeating: GridItem(spacing: 8), count: 2), spacing: 8) {
                        ForEach(CardioKind.allCases, id: \.self) { tile($0) }
                    }
                }
                .padding(.vertical, 8)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
        }
        .padding(.horizontal, Metrics.screenMargin)
        .padding(.top, 8)
    }

    private func tile(_ kind: CardioKind) -> some View {
        Button { onPick(kind) } label: {
            VStack(alignment: .leading, spacing: 8) {
                CardioFigure(kind: kind).frame(maxWidth: .infinity).frame(height: 88)
                Text(kind.name).textStyle(.headline).lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(Palette.ink)
            .padding(12)
            .card()
            .selectionLine(kind == selection)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(kind == selection ? .isSelected : [])
        .accessibilityIdentifier("cardio-\(kind.rawValue)")
    }
}

/// The line on top of a cardio screen: the way out, what this is about, and sometimes one thing to do with it.
struct CardioBar<Trailing: View>: View {
    let title: String
    let icon: String
    let label: LocalizedStringKey
    let action: () -> Void
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 8) {
            Button(action: action) {
                Image(systemName: icon).textStyle(.section).frame(
                    width: Metrics.Height.touch, height: Metrics.Height.touch).contentShape(.rect)
            }
            .accessibilityLabel(Text(label))
            Text(title).textStyle(.body).foregroundStyle(Palette.quiet).lineLimit(1)
            Spacer(minLength: 0)
            trailing
        }
        .buttonStyle(.plain)
        .padding(.leading, -12)
    }
}

/// A person doing it. Blue shows what works, like in the picture of an exercise.
struct CardioFigure: View {
    let kind: CardioKind
    /// Tenths of a percent. Only a treadmill rises.
    var incline = 0

    /// A steeper belt would leave the picture.
    private static let steepest = 200

    var body: some View {
        if let figure = Figure.cardio[kind.rawValue] {
            let shown = kind == .treadmill ? figure.rising(by: Double(min(incline, Self.steepest)) / 1000) : figure
            FigureCanvas(figure: shown, muscles: kind.muscles, t: 0)
                .aspectRatio(figure.bounds.width / figure.bounds.height, contentMode: .fit)
                .accessibilityHidden(true)
        }
    }
}

extension CardioKind {
    /// What is blue in its picture. Only a drawing, it does not count as training for a muscle.
    fileprivate var muscles: Set<Muscle> {
        switch self {
        case .treadmill, .outdoorWalk: [.glutes, .calves]
        case .bike, .crossTrainer, .stairs: [.quads, .glutes]
        case .rowing: [.upperBack, .quads]
        case .outdoorRun: [.hamstrings, .calves]
        }
    }
}
