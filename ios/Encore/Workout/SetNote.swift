import SwiftUI

/// The one line for now, always in the same place and of the same height.
struct SetNote<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: 12) { content }
            .lineLimit(1)
            .padding(.leading, 16)
            .padding(.trailing, 8)
            .frame(maxWidth: .infinity, minHeight: Metrics.Height.note)
            .background(Palette.card, in: .rect(cornerRadius: Metrics.Radius.group))
    }
}

/// What it was last time, what it should be today, and what is new about it.
struct GoalNote: View {
    struct Goal: Equatable {
        /// "40 × 10"
        var last: String
        /// "45 × 7"
        var today: String
        /// "+5 kg"
        var gain: String
        var reason: String
    }

    let goal: Goal
    /// Takes the suggestion back after another weight was chosen.
    let onReset: (() -> Void)?

    var body: some View {
        SetNote {
            Button { onReset?() } label: {
                HStack(spacing: 12) {
                    value(Text("Last time"), goal.last).foregroundStyle(Palette.quiet)
                    Image(systemName: "chevron.right").textStyle(.caption).foregroundStyle(Palette.quiet).accessibilityHidden(true)
                    value(Text("Today"), goal.today)
                    Spacer(minLength: 0)
                    VStack(alignment: .trailing, spacing: 0) {
                        Text(goal.gain).textStyle(.headline)
                        Text(goal.reason).textStyle(.caption).foregroundStyle(Palette.quiet)
                    }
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

    private func value(_ title: Text, _ number: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            title.textStyle(.caption)
            Text(number).textStyle(.number)
        }
        .layoutPriority(1)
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
    let next: String
    let onMore: () -> Void

    var body: some View {
        SetNote {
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
