import SwiftUI

/// One question during a workout. It takes the place of the exercise, so its answers are the only thing to tap.
struct TrainingQuestion<Picture: View, Link: View, Answers: View>: View {
    let title: String
    let detail: String
    @ViewBuilder let picture: Picture
    /// A way out that is neither yes nor no.
    @ViewBuilder let link: Link
    /// One or two buttons, the likely answer last.
    @ViewBuilder let answers: Answers

    init(
        title: String, detail: String, @ViewBuilder picture: () -> Picture, @ViewBuilder link: () -> Link = { EmptyView() },
        @ViewBuilder answers: () -> Answers
    ) {
        (self.title, self.detail) = (title, detail)
        self.picture = picture()
        self.link = link()
        self.answers = answers()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            picture.frame(maxWidth: .infinity, maxHeight: .infinity).padding(.vertical, 12)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).textStyle(.section).accessibilityAddTraits(.isHeader)
                Text(detail).textStyle(.body).foregroundStyle(Palette.quiet)
                link
            }
            .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) { answers }
        }
    }
}

/// The small "i" on something that explains itself after a tap.
struct InfoMark: View {
    var body: some View {
        Image(systemName: "info")
            .textStyle(.caption)
            .foregroundStyle(Palette.ink)
            .frame(width: Metrics.iconWidth, height: Metrics.iconWidth)
            .background(Palette.card, in: .circle)
            .accessibilityHidden(true)
    }
}

/// A figure that opens the page of its exercise. The small "i" says so.
struct InfoFigure: View {
    /// Room for the figure next to a stack or plates. In it, the person has the same size on every machine.
    static let size = CGSize(width: 176, height: 152)
    static let compactSize = CGSize(width: 124, height: 106)

    let exerciseID: String
    /// Without it the figure fills its room.
    var scale: CGFloat? = 1.075
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ExerciseFigure(exerciseID: exerciseID, isMoving: true, scale: scale)
                .overlay(alignment: .bottomTrailing) {
                    InfoMark()
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("How to do it"))
        .accessibilityIdentifier("figure")
    }
}
