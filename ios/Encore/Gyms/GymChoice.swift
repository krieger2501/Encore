import SwiftUI
import TrainingStore

/// Where the user trains today. A tap takes the gym, the button next to it opens what stands there.
struct GymChoice: View {
    @Environment(AppModel.self) private var model
    let onPick: () -> Void
    let onNewGym: () -> Void

    @State private var visits: [UUID: Date] = [:]

    var body: some View {
<<<<<<< HEAD
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                PageTitle(title: Text("Where do you train?"))
                VStack(spacing: 8) {
                    ForEach(model.setup.gyms) { card($0) }
                    NewGymField(action: onNewGym)
=======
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
                                    .strokeBorder(Palette.line, style: .init(lineWidth: 2, dash: [6]))
                            }
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    Toggle(isOn: Binding { model.settings.detectsGym } set: { isOn in
                        model.settings.detectsGym = isOn
                        Task { await model.detectGyms(isOn) }
                    }) {
                        TwoLineLabel(
                            title: Text("Recognise the gym by itself"),
                            detail: Text("Encore learns the place at your next workout and only looks when you open the app. It stays on your iPhone."))
                    }
                    .padding(16)
                    .card()
                    .padding(.top, 12)
>>>>>>> origin/main
                }
                // With one gym there is nothing to recognise.
                if model.setup.gyms.count > 1 { detection }
            }
            .padding(Metrics.screenMargin)
        }
        .background(Palette.ground)
        .foregroundStyle(Palette.ink)
        .onAppear { visits = model.read { try $0.lastVisits() } ?? [:] }
<<<<<<< HEAD
=======
        .fullScreenCover(isPresented: $isAdding) { SetupGuide(mode: .newGym) }
>>>>>>> origin/main
    }

    private func card(_ gym: Gym) -> some View {
        let isOn = gym.id == model.currentGym?.id
        return HStack(spacing: 0) {
            Button {
                model.currentGymID = gym.id
                onPick()
            } label: {
                TwoLineLabel(title: Text(gym.name), detail: Text(detail(of: gym)))
                    .multilineTextAlignment(.leading)
                    .padding(16)
                    .frame(maxWidth: .infinity, minHeight: Metrics.Height.training, alignment: .leading)
                    .contentShape(.rect)
            }
            .accessibilityAddTraits(isOn ? .isSelected : [])
            NavigationLink(value: gym.id) {
                Text("Edit")
                    .textStyle(.headline)
                    .padding(.horizontal, 12)
                    .frame(minHeight: Metrics.Height.touch)
                    .background(Palette.ground, in: .rect(cornerRadius: Metrics.Radius.control))
                    .contentShape(.rect)
            }
            .fixedSize()
            .padding(.trailing, 16)
            .accessibilityLabel(Text("Edit \(gym.name)"))
        }
        .buttonStyle(.plain)
        .card()
        .selectionLine(isOn)
    }

    private var detection: some View {
        Toggle(isOn: Binding { model.settings.detectsGym } set: { isOn in
            model.settings.detectsGym = isOn
            Task { await model.detectGyms(isOn) }
        }) {
            TwoLineLabel(
                title: Text("Recognise the gym by itself"),
                detail: Text("Encore learns the place at your next workout and only looks when you open the app. It stays on your iPhone."))
        }
        .padding(16)
        .card()
    }

    private func detail(of gym: Gym) -> String {
        if gym.id == model.detectedGymID { return localized("You are here right now") }
        guard let visit = visits[gym.id] else { return localized("Not trained here yet") }
        let days = AppModel.days(since: visit)
        switch days {
        case ...0: return localized("Last time today")
        case 1: return localized("Last time yesterday")
        case 2...6: return localized("Last time on \(visit.formatted(.dateTime.weekday(.wide).locale(AppLanguage.current.locale)))")
        default: return localized("Last time \(days / 7) weeks ago")
        }
    }
}

/// One more gym, below everything else.
struct NewGymField: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("New gym")
                .textStyle(.headline)
                .foregroundStyle(Palette.ink)
                .frame(maxWidth: .infinity, minHeight: Metrics.Height.row)
                .overlay {
                    RoundedRectangle(cornerRadius: Metrics.Radius.card)
                        .strokeBorder(Palette.line, style: .init(lineWidth: 2, dash: [6]))
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
