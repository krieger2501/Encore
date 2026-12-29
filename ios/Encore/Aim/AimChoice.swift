import SwiftUI
import TrainingCore

/// Leaner, hold, build or nothing at all, and what that means for training.
struct AimStep: View {
    @Environment(AppModel.self) private var model
    @Binding var phase: Phase?

    var body: some View {
        StepHeader(title: "What is your goal?")
        VStack(spacing: 8) {
            card(nil, localized("Without a goal for your body"))
            card(.leaner, localized("Lose fat, keep the strength"))
            card(.hold, localized("Stay strong without much effort"))
            card(.build, localized("More muscle, set by set"))
        }
        Text("What this means for your training").textStyle(.section).accessibilityAddTraits(.isHeader).padding(.top, 8)
        VStack(spacing: 0) {
            let effects = effects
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
    }

    private func card(_ phase: Phase?, _ detail: String) -> some View {
        AimCard(phase: phase, title: phase?.name ?? localized("Just train"), detail: detail, isOn: phase == self.phase) {
            withAnimation(.snappy) { self.phase = phase }
        }
    }

    private var effects: [String] {
        let cardio: String? = !model.showsCardio ? nil
            : phase == .leaner ? localized("Cardio twice a week") : localized("Cardio once a week for your heart")
        let own: [String] = switch phase {
        case .leaner: [localized("The weights stay heavy"), localized("The same again counts as a win")]
        case .hold: [localized("Small steps are enough"), localized("A weight that stays is a good weight")]
        case .build: [localized("More sets where a muscle gets few"), localized("Your weight may rise slowly")]
        case nil: [localized("Encore still suggests your next weight"), localized("You can choose a goal at any time")]
        }
        return phase == nil ? own : own + [cardio].compactMap(\.self)
    }
}

/// The same choice later on, from the goal page.
struct AimChoice: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var phase: Phase?

    init(current: Phase?) {
        _phase = State(initialValue: current)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Button { dismiss() } label: { Text("Cancel").chip() }.buttonStyle(.plain)
                AimStep(phase: $phase)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Metrics.screenMargin)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) {
            Button("Go with this") {
                if phase != model.aim?.phase { model.startAim(phase) }
                dismiss()
            }
            .buttonStyle(.primary)
            .padding(.horizontal, Metrics.screenMargin)
            .padding(.vertical, 12)
            .background(Palette.ground)
        }
        .foregroundStyle(Palette.ink)
        .background(Palette.ground)
    }
}
