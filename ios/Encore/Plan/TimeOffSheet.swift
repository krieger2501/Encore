import SwiftUI
import TrainingStore

/// Starts time off, with or without an end.
struct TimeOffSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var hasEnd = true
    @State private var end = Calendar.current.date(byAdding: .day, value: 7, to: .now) ?? .now

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Button { dismiss() } label: { Text("Cancel").chip() }.buttonStyle(.plain)
                Text("How long will you be away?").textStyle(.title).accessibilityAddTraits(.isHeader)
                SegmentBar(options: [(false, localized("I don't know")), (true, localized("Until a date"))], selection: $hasEnd)
                if hasEnd {
                    DatePicker(selection: $end, in: tomorrow..., displayedComponents: .date) {
                        Text("Back on").textStyle(.headline)
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: Metrics.Height.row)
                    .card()
                }
                Text("Everything waits for you").textStyle(.section).accessibilityAddTraits(.isHeader)
                VStack(spacing: 0) {
                    ForEach(effects, id: \.self) { effect in
                        if effect != effects.first { Divider() }
                        HStack(spacing: 12) {
                            Image(systemName: "checkmark").textStyle(.headline).accessibilityHidden(true)
                            Text(effect).textStyle(.headline)
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 8)
                        .frame(minHeight: Metrics.Height.touch)
                    }
                }
                .padding(.horizontal, 16)
                .card()
                Text("You can come back earlier at any time.").textStyle(.body).foregroundStyle(Palette.quiet)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Metrics.screenMargin)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) {
            Button("Start time off") {
                model.startTimeOff(until: hasEnd ? end : nil)
                model.tab = .today
                dismiss()
            }
            .buttonStyle(.primary)
            .padding(.horizontal, Metrics.screenMargin)
            .padding(.vertical, 12)
            .background(Palette.ground)
        }
        .foregroundStyle(Palette.ink)
        .background(Palette.ground)
        .animation(.snappy, value: hasEnd)
    }

    private var tomorrow: Date { Calendar.current.date(byAdding: .day, value: 1, to: .now) ?? .now }

    private var effects: [String] {
        [
            model.aim == nil ? nil : localized("The weeks of your goal stand still"),
            model.crew.crews.contains(where: \.hasDuel) ? localized("The weekly duel does not wait for your plates") : nil,
            localized("Weeks in a row are not lost"),
            localized("After a week or more you start easier"),
        ].compactMap(\.self)
    }
}
