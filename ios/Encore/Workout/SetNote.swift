import SwiftUI

/// The one line for now, always in the same place and of the same height.
struct SetNote<Content: View>: View {
    /// How much of it is filled from the left, for time that runs out.
    var filled = 0.0
    /// White is the moment to go on.
    var isBright = false
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: 12) { content }
            .lineLimit(1)
            .padding(.leading, 16)
            .padding(.trailing, 8)
            .frame(maxWidth: .infinity, minHeight: Metrics.Height.note)
            .background {
                GeometryReader { space in
                    Palette.rest.frame(width: space.size.width * filled)
                }
                .background(isBright ? Palette.ink : Palette.card)
                .clipShape(.rect(cornerRadius: Metrics.Radius.group))
            }
    }
}

/// The rest is over. It says so once more than the button, because nobody looks at a clock between two sets.
struct GoNote: View {
    /// "Go, set 2"
    let title: String
    let goal: GoalNote.Goal?
    /// Without a goal
    let detail: String
    let onReset: (() -> Void)?

    var body: some View {
        SetNote(isBright: true) {
            Button { onReset?() } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(title).textStyle(.section)
                        Text(goal.map(\.before) ?? detail).textStyle(.caption).foregroundStyle(Palette.onInkQuiet)
                    }
                    Spacer(minLength: 0)
                    if let goal { Change(goal: goal, quiet: Palette.onInkQuiet) }
                }
                .minimumScaleFactor(0.7)
                .padding(.trailing, 8)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .foregroundStyle(Palette.onInk)
            .allowsHitTesting(onReset != nil)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("go")
        }
    }
}

/// What it was last time and what is new today. What to do today is not repeated here, it stands in the strip and in large
/// numbers below.
struct GoalNote: View {
    struct Goal: Equatable {
        /// "40 × 10"
        var last: String
        /// "+5 kg", or nothing if it is the same again
        var gain: String
        /// Only if the gain does not speak for itself
        var reason = ""

        /// "Last time 40 × 10", or "Like last time" when nothing changes
        var before: String { gain.isEmpty ? localized("Like last time") : localized("Last time \(last)") }
    }

    let goal: Goal
    /// Takes the suggestion back after another weight was chosen.
    let onReset: (() -> Void)?

    var body: some View {
        SetNote {
            Button { onReset?() } label: {
                HStack(spacing: 12) {
                    if goal.gain.isEmpty {
                        Text(goal.before).textStyle(.headline)
                    } else {
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Last time").textStyle(.caption)
                            Text(goal.last).textStyle(.number)
                        }
                        .foregroundStyle(Palette.quiet)
                        .layoutPriority(1)
                    }
                    Spacer(minLength: 0)
                    Change(goal: goal, quiet: Palette.quiet)
                }
                .minimumScaleFactor(0.7)
                .padding(.trailing, 8)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .allowsHitTesting(onReset != nil)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("goal")
        }
    }
}

/// "+5 kg, new step" at the end of the line.
private struct Change: View {
    let goal: GoalNote.Goal
    let quiet: Color

    var body: some View {
        if !goal.gain.isEmpty {
            VStack(alignment: .trailing, spacing: 0) {
                Text(goal.gain).textStyle(.section)
                if !goal.reason.isEmpty { Text(goal.reason).textStyle(.caption).foregroundStyle(quiet) }
            }
        }
    }
}

/// Two lines and maybe a button.
struct TextNote: View {
    let title: String
    let detail: String
    var action: String?
    var onAction: () -> Void = {}

    var body: some View {
        SetNote {
            VStack(alignment: .leading, spacing: 0) {
                Text(title).textStyle(.headline)
                Text(detail).textStyle(.caption).foregroundStyle(Palette.quiet)
            }
            .minimumScaleFactor(0.7)
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            if let action { NoteButton(title: action, action: onAction) }
        }
    }
}

/// Time left until the next set.
struct RestNote: View {
    let title: String
    let seconds: Int
    /// What is left of it, between 0 and 1
    let share: Double
    let next: String
    let onMore: () -> Void

    var body: some View {
        SetNote(filled: share) {
            VStack(alignment: .leading, spacing: 0) {
                Text(title).textStyle(.headline)
                Text(next).textStyle(.caption).foregroundStyle(Palette.quiet).lineLimit(1)
            }
            .minimumScaleFactor(0.8)
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            Text(clockLabel(seconds)).textStyle(.numberTitle).monospacedDigit().layoutPriority(1)
            NoteButton(title: localized("+30 s"), action: onMore)
                .accessibilityLabel(Text("Rest 30 seconds longer"))
        }
    }
}

private struct NoteButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .textStyle(.headline)
                .padding(.horizontal, 12)
                .frame(minHeight: Metrics.Height.touch)
                .background(Palette.ground, in: .rect(cornerRadius: Metrics.Radius.control))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .fixedSize()
    }
}
