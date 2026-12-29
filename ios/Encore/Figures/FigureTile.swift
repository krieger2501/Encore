import SwiftUI
import TrainingCore

/// An exercise as a card with its picture. The chosen one has a thick line.
struct FigureTile: View {
    let exerciseID: String
    let title: String
    var detail = ""
    var isOn = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ExerciseFigure(exerciseID: exerciseID).frame(maxWidth: .infinity).frame(height: 112)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .textStyle(.headline)
                    .lineLimit(2, reservesSpace: true)
                    .minimumScaleFactor(0.8)
                    .multilineTextAlignment(.leading)
                if !detail.isEmpty {
                    Text(detail).textStyle(.caption).foregroundStyle(Palette.quiet).lineLimit(1)
                }
            }
        }
        .foregroundStyle(Palette.ink)
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .card()
        .overlay {
            RoundedRectangle(cornerRadius: Metrics.Radius.card)
                .strokeBorder(isOn ? Palette.ink : .clear, lineWidth: Metrics.selectionLine)
        }
        .contentShape(.rect)
    }
}

/// Filters by part of the body. All six are in sight.
struct RegionChips: View {
    @Binding var selection: BodyRegion

    private static let order: [BodyRegion] = [.chest, .back, .legs, .shoulders, .arms, .core]

    var body: some View {
        ChipGrid(options: Self.order.map { ($0, $0.name) }, selection: $selection)
    }
}

/// A few options in rows of three.
struct ChipGrid<Value: Hashable>: View {
    let options: [(value: Value, title: String)]
    @Binding var selection: Value

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(spacing: 6), count: 3), spacing: 6) {
            ForEach(options, id: \.value) { option in
                let isOn = option.value == selection
                Button { selection = option.value } label: {
                    Text(option.title)
                        .textStyle(.headline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 4)
                        .frame(maxWidth: .infinity, minHeight: Metrics.Height.touch)
                        .background(isOn ? Palette.ink : Palette.card, in: .rect(cornerRadius: Metrics.Radius.control))
                        .foregroundStyle(isOn ? Palette.card : Palette.ink)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }
}

/// An exercise as a line with its picture, for lists of what fits.
struct ExerciseLine: View {
    let exercise: ExerciseDefinition
    let detail: String
    /// "45 kg"
    var value = ""

    var body: some View {
        HStack(spacing: 12) {
            ExerciseFigure(exerciseID: exercise.id).frame(width: 84, height: 70)
            TwoLineLabel(title: Text(exercise.localizedName), detail: detail.isEmpty ? nil : Text(detail)).multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            if !value.isEmpty { Text(value).textStyle(.number).fixedSize() }
        }
        .foregroundStyle(Palette.ink)
        .contentShape(.rect)
    }
}

/// The same as a card that can be chosen.
struct ExerciseCard: View {
    let exercise: ExerciseDefinition
    let detail: String
    var value = ""
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ExerciseLine(exercise: exercise, detail: detail, value: value)
                .padding(.leading, 4)
                .padding(.trailing, 16)
                .padding(.vertical, 8)
                .card()
                .overlay {
                    RoundedRectangle(cornerRadius: Metrics.Radius.card)
                        .strokeBorder(isOn ? Palette.ink : .clear, lineWidth: Metrics.selectionLine)
                }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("exercise-\(exercise.id)")
    }
}

/// Opens the whole search.
struct SearchLink: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: "magnifyingglass").textStyle(.headline)
                Text("All exercises").textStyle(.headline)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").textStyle(.caption).foregroundStyle(Palette.darkSteel)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: Metrics.Height.row)
            .card()
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("all-exercises")
    }
}
