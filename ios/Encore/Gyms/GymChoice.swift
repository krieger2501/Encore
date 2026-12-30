import SwiftUI
import TrainingStore

/// Where the user trains today.
struct GymChoice: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let onManage: () -> Void

    @State private var pickedID: UUID?
    @State private var visits: [UUID: Date] = [:]
    @State private var isAdding = false

    var body: some View {
        @Bindable var settings = model.settings

        VStack(alignment: .leading, spacing: 16) {
            HStack {
                CloseButton(kind: .cancel) { dismiss() }
                Spacer(minLength: 0)
                Button {
                    dismiss()
                    onManage()
                } label: {
                    Text("Gyms and machines").chip()
                }
            }
            .buttonStyle(.plain)
            Text("Where do you train?").textStyle(.title).accessibilityAddTraits(.isHeader)
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(model.setup.gyms) { card($0) }
                    Button { isAdding = true } label: {
                        Text("New gym")
                            .textStyle(.headline)
                            .frame(maxWidth: .infinity, minHeight: Metrics.Height.row)
                            .overlay {
                                RoundedRectangle(cornerRadius: Metrics.Radius.card)
                                    .strokeBorder(Palette.darkSteel, style: .init(lineWidth: 2, dash: [6]))
                            }
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    Toggle(isOn: $settings.detectsGym) {
                        TwoLineLabel(
                            title: Text("Recognise the gym by itself"),
                            detail: Text("Encore learns the place at your next workout and only looks when you open the app. It stays on your iPhone."))
                    }
                    .padding(16)
                    .card()
                    .padding(.top, 12)
                }
            }
            .scrollIndicators(.hidden)
            Button("Train here") {
                model.currentGymID = pickedID ?? model.currentGym?.id
                dismiss()
            }
            .buttonStyle(.primary)
        }
        .foregroundStyle(Palette.ink)
        .padding(.horizontal, Metrics.screenMargin)
        .padding(.vertical, 12)
        .background(Palette.ground)
        .onAppear { visits = model.read { try $0.lastVisits() } ?? [:] }
        .onChange(of: model.settings.detectsGym) { _, isOn in
            if isOn {
                Task { await model.turnOnDetection() }
            } else {
                model.detectedGymID = nil
                model.save { try $0.forgetPlaces() }
            }
        }
        .fullScreenCover(isPresented: $isAdding) { SetupGuide(mode: .newGym) }
    }

    private func card(_ gym: Gym) -> some View {
        ChoiceCard(title: gym.name, detail: detail(of: gym), isOn: gym.id == (pickedID ?? model.currentGym?.id)) {
            pickedID = gym.id
        } extra: {
        }
        .overlay(alignment: .trailing) {
            VStack(alignment: .trailing, spacing: 0) {
                Text("\(model.setup.stationCount(in: gym.id))").textStyle(.numberMedium)
                Text("Machines").textStyle(.caption).foregroundStyle(Palette.quiet)
            }
            .padding(.trailing, 16)
            .accessibilityHidden(true)
        }
    }

    private func detail(of gym: Gym) -> String {
        if gym.id == model.detectedGymID { return localized("You are here right now") }
        guard let visit = visits[gym.id] else { return localized("Not trained here yet") }
        let ago = visit.formatted(.relative(presentation: .named).locale(AppLanguage.current.locale))
        return localized("Last time: \(ago)")
    }
}
