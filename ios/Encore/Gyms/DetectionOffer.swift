import SwiftUI
import TrainingStore

/// Asked once, when there is a second gym. With only one there is nothing to recognise.
struct DetectionOffer: View {
    @Environment(AppModel.self) private var model
    let onDone: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                StepHeader(
                    title: "Should Encore recognise your gym?",
                    text: "When you open the app, the gym you are in is selected. Your location stays on your iPhone.")
                gyms
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Metrics.screenMargin)
            .padding(.top, 24)
        }
        .safeAreaInset(edge: .bottom) { answers }
        .background(Palette.ground)
        .foregroundStyle(Palette.ink)
        .onAppear { model.settings.wasOfferedDetection = true }
    }

    private var gyms: some View {
        VStack(spacing: 0) {
            ForEach(model.setup.gyms) { gym in
                if gym.id != model.setup.gyms.first?.id { Divider() }
                HStack(spacing: 12) {
                    TwoLineLabel(title: Text(gym.name), detail: Text("Learns the place at your next workout"))
                    Spacer(minLength: 0)
                    Image(systemName: "location.fill").textStyle(.headline).foregroundStyle(Palette.quiet).accessibilityHidden(true)
                }
                .padding(.vertical, 8)
                .frame(minHeight: Metrics.Height.training)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, 16)
        .featureCard()
    }

    private var answers: some View {
        VStack(spacing: 4) {
            Button("I choose myself", action: onDone).buttonStyle(.textLink)
            Button("Recognise gym") {
                // iOS asks for permission on top of whatever comes next.
                Task { await model.detectGyms(true) }
                onDone()
            }
            .buttonStyle(.primary)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, Metrics.screenMargin)
        .padding(.vertical, 12)
        .background(Palette.ground)
    }
}
