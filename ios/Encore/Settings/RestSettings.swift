import SwiftUI
import TrainingCore

/// How long to rest: as the exercise needs it, or always the same.
struct RestSettings: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    private static let options = [60, 90, 120, 150, 180, 240]

    var body: some View {
        @Bindable var settings = model.settings

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                CloseButton { dismiss() }
                Text("How long do you rest?").textStyle(.title).accessibilityAddTraits(.isHeader)
                SegmentBar(
                    options: [(true, localized("Fits the exercise")), (false, localized("Always the same"))],
                    selection: $settings.restFitsExercise)
                if model.settings.restFitsExercise {
                    Text("Heavy exercises for many muscles need longer than small ones.")
                        .textStyle(.body)
                        .foregroundStyle(Palette.quiet)
                    VStack(spacing: 0) {
                        row("Squats, leg press", "Large exercises for the legs", Rest.large)
                        Divider()
                        row("Pressing, pulling", "Large exercises for the upper body", Rest.medium)
                        Divider()
                        row("Lateral raises, flys", "One movement, one muscle", Rest.small)
                        Divider()
                        row("In turns", "The partner was a rest already", Rest.inTurns)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 4)
                    .card()
                } else {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                        ForEach(Self.options, id: \.self) { seconds in
                            Button { model.settings.restSeconds = seconds } label: {
                                Text(clockLabel(seconds))
                                    .frame(maxWidth: .infinity)
                                    .chip(isOn: model.settings.restSeconds == seconds)
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(model.settings.restSeconds == seconds ? .isSelected : [])
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Only for one exercise").textStyle(.section).accessibilityAddTraits(.isHeader)
                    Text("Tap the exercise in your plan. Its own time counts there, whatever is set here.")
                        .textStyle(.body)
                        .foregroundStyle(Palette.quiet)
                }
                .padding(.top, 8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Metrics.screenMargin)
        }
        .foregroundStyle(Palette.ink)
        .background(Palette.ground)
    }

    private func row(_ title: LocalizedStringKey, _ detail: LocalizedStringKey, _ seconds: Int) -> some View {
        HStack {
            TwoLineLabel(title: Text(title), detail: Text(detail))
            Spacer(minLength: 8)
            Text(clockLabel(seconds)).textStyle(.numberMedium).monospacedDigit()
        }
        .padding(.vertical, 8)
        .frame(minHeight: Metrics.Height.row)
        .accessibilityElement(children: .combine)
    }
}
