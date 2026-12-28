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

/// Filters by part of the body.
struct RegionChips: View {
    @Binding var selection: BodyRegion

    var body: some View {
        ScrollViewReader { chips in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(BodyRegion.allCases, id: \.self) { region in
                        ChipButton(title: Text(region.name), isOn: region == selection) { selection = region }
                    }
                }
                .padding(.horizontal, Metrics.screenMargin)
            }
            // Otherwise "Legs" is chosen but out of sight.
            .onAppear { chips.scrollTo(selection, anchor: .center) }
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -Metrics.screenMargin)
    }
}
