import SwiftUI
import TrainingCore
import TrainingStore

/// The latest weights one by one. Mostly to delete one that was typed in wrong.
struct WeightValues: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let weights: [BodyWeight]

    private var latest: [BodyWeight] { weights.suffix(7).reversed() }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(latest) { entry in
                        if entry.id != latest.first?.id { Divider() }
                        row(entry)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 4)
                .card()
                .padding(Metrics.screenMargin)
            }
            .foregroundStyle(Palette.ink)
            .background(Palette.ground)
            .navigationTitle("Latest values")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { CloseItem { dismiss() } }
        }
    }

    private func row(_ entry: BodyWeight) -> some View {
        HStack(spacing: 12) {
            Text(entry.measuredAt.shortDay).textStyle(.headline)
            Spacer(minLength: 0)
            Text(entry.weight.oneDecimal + " " + WeightUnit.current.label).textStyle(.number)
            Menu {
                Button("Delete", systemImage: "trash", role: .destructive) {
                    if model.save({ try $0.delete(entry) }) { model.deleted(entry.id, isWeight: true) }
                }
            } label: {
                Image(systemName: "ellipsis").textStyle(.headline)
                    .frame(width: Metrics.iconWidth, height: Metrics.Height.touch)
                    .contentShape(.rect)
            }
            .accessibilityLabel(Text("More"))
        }
        .frame(minHeight: Metrics.Height.touch)
    }
}
