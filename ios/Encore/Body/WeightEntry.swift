import SwiftUI
import TrainingCore
import TrainingStore

/// Types in the body weight of today or another day.
struct WeightEntry: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let last: Weight?

    @State private var text = ""
    @State private var date = Date.now
    @FocusState private var isTyping: Bool

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    TextField(last?.oneDecimal ?? "0", text: $text)
                        .textStyle(.numberHeroSmall)
                        .keyboardType(.decimalPad)
                        .focused($isTyping)
                        .accessibilityLabel(Text("Weight in kilograms"))
                    Text("kg").textStyle(.section).foregroundStyle(Palette.quiet)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .card()
                DatePicker("Day", selection: $date, in: ...Date.now, displayedComponents: .date)
                    .textStyle(.headline)
                Spacer(minLength: 0)
                Button("Save") {
                    guard let weight else { return }
                    let entry = BodyWeight(weight: weight, measuredAt: date)
                    guard model.save({ try $0.save(entry) }) else { return }
                    model.saved(entry)
                    dismiss()
                }
                .buttonStyle(.primary)
                .disabled(weight == nil)
            }
            .padding(Metrics.screenMargin)
            .background(Palette.ground)
            .navigationTitle("Weight")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .onAppear { isTyping = true }
        .presentationDetents([.large])
    }

    /// Accepts comma and dot. Anything outside of 30 to 300 kg is a typo.
    private var weight: Weight? {
        guard let value = Double(text.replacing(",", with: ".")), (30...300).contains(value) else { return nil }
        return .kilograms((value * 10).rounded() / 10)
    }
}
