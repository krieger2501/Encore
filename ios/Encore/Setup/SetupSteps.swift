import SwiftUI
import TrainingCore

/// The promise of the app: one plate more than last time.
struct WelcomeStep: View {
    @Environment(AppModel.self) private var model
    @State private var level = 2

    var body: some View {
        @Bindable var model = model

        VStack(alignment: .leading, spacing: 16) {
            BigStack(level: level)
                .frame(maxHeight: .infinity, alignment: .top)
                .onTapGesture { withAnimation(.snappy) { level = level == 7 ? 1 : level + 1 } }
                .task {
                    try? await Task.sleep(for: .seconds(0.7))
                    withAnimation(.spring(duration: 0.6, bounce: 0.4)) { level = 3 }
                }
            Text("One more.")
                .textStyle(.display)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
                .accessibilityAddTraits(.isHeader)
            Text("Encore remembers every machine in every gym and tells you what comes next.")
                .textStyle(.body)
                .foregroundStyle(Palette.steel)
            SegmentBar(
                options: AppLanguage.allCases.map { ($0, $0.name) }, selection: $model.language, isOnDark: true
            )
            .padding(.top, 4)
        }
    }
}

/// A full-size weight stack with the pin at one of its plates.
private struct BigStack: View {
    let level: Int

    var body: some View {
        VStack(spacing: 6) {
            ForEach(0..<8, id: \.self) { index in
                Text("\((index + 1) * 5)")
                    .textStyle(.number)
                    .frame(maxWidth: .infinity, minHeight: 20, maxHeight: 42)
                    .background(
                        index <= level ? Palette.steel : Palette.raised, in: .rect(cornerRadius: Metrics.Radius.plate))
                    .foregroundStyle(index <= level ? Palette.ink : Palette.darkSteel)
                    .overlay(alignment: .trailing) {
                        if index == level {
                            HStack(spacing: -2) {
                                Rectangle().fill(Palette.pin).frame(width: 60, height: 12)
                                Circle().fill(Palette.pin).frame(width: 28, height: 28)
                            }
                            .offset(x: 62)
                            .transition(.move(edge: .trailing).combined(with: .opacity))
                        }
                    }
            }
        }
        .padding(.trailing, Metrics.pinRoom)
        .accessibilityHidden(true)
    }
}

struct PlanStep: View {
    @Binding var draft: SetupDraft
    let canKeepPlan: Bool
    /// Days of the saved plan, for the picture when it stays.
    let savedDays: [(name: String, exerciseIDs: [String])]

    var body: some View {
        StepHeader(title: "How often do you want to train?")
        SegmentBar(
            options: [2, 3, 4, 5].map { ($0, localized("\($0) times")) },
            selection: Binding { draft.timesPerWeek } set: { times in withAnimation(.snappy) { draft.train(times) } }
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Times a week"))
        BodyMaps(days: days).frame(height: 172)
        VStack(spacing: 8) {
            if canKeepPlan {
                choice(localized("Keep my plan"), localized("Only the gym is new"), .keep, rhythm: [])
            }
            ForEach(PlanTemplate.all) { template in
                choice(
                    localized(String.LocalizationValue(template.name)), detail(of: template), .template(template),
                    rhythm: template.days.map { !$0.slots.isEmpty }, fits: template.id == SetupDraft.template(for: draft.timesPerWeek).id)
            }
            choice(localized("My own plan"), localized("You add days and exercises yourself"), .own, rhythm: [])
        }
    }

    private func choice(_ title: String, _ detail: String, _ plan: SetupDraft.Plan, rhythm: [Bool], fits: Bool = false) -> some View {
        ChoiceCard(title: title, detail: detail, isOn: draft.plan == plan) {
            withAnimation(.snappy) { draft.plan = plan }
        } extra: {
        }
        .overlay(alignment: .trailing) {
            HStack(spacing: 4) {
                if fits {
                    Text("Fits well")
                        .textStyle(.dayStrong)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Palette.pin, in: .rect(cornerRadius: Metrics.Radius.plate))
                        .padding(.trailing, 4)
                }
                ForEach(rhythm.indices, id: \.self) { index in
                    RoundedRectangle(cornerRadius: Metrics.Radius.plate)
                        .fill(rhythm[index] ? Palette.ink : Palette.steel)
                        .frame(width: 14, height: 14)
                }
            }
            .padding(.trailing, 16)
            .accessibilityHidden(true)
        }
    }

    private var days: [(name: String, exerciseIDs: [String])] {
        switch draft.plan {
        case .template(let template):
            template.days.filter { !$0.slots.isEmpty }.map {
                (localized(String.LocalizationValue($0.name)), $0.slots.map(\.exerciseID))
            }
        case .keep: savedDays
        case .own: []
        }
    }

    private func detail(of template: PlanTemplate) -> String {
        switch template.id {
        case PlanTemplate.fullBody.id: localized("Everything, every other day")
        case PlanTemplate.pushPullLegs.id: localized("Push, pull, legs")
        default: localized("Upper body, then arms and legs")
        }
    }
}

struct GymStep: View {
    @Binding var draft: SetupDraft

    var body: some View {
        StepHeader(title: "Where do you train?")
        GymRoom(isLarge: draft.presetID == GymPreset.large.id).frame(height: 132).frame(maxWidth: .infinity)
        VStack(spacing: 8) {
            ForEach(GymPreset.all) { preset in
                let isLarge = preset.id == GymPreset.large.id
                ChoiceCard(
                    title: isLarge ? localized("Large gym") : localized("Small gym"),
                    detail: localized("Dumbbells up to \(SetupDraft.equipment(of: preset).heaviestDumbbell.formatted)"),
                    isOn: draft.presetID == preset.id
                ) {
                    withAnimation(.snappy) { draft.use(preset) }
                } extra: {
                }
                .overlay(alignment: .trailing) {
                    VStack(alignment: .trailing, spacing: 0) {
                        Text("\(preset.stationIDs.count)").textStyle(.numberMedium)
                        Text("Machines").textStyle(.caption).foregroundStyle(Palette.quiet)
                    }
                    .padding(.trailing, 16)
                    .accessibilityHidden(true)
                }
            }
        }
        VStack(alignment: .leading, spacing: 8) {
            Text("What is it called?").textStyle(.headline)
            TextField("Name of the gym", text: $draft.gymName)
                .textStyle(.headline)
                .submitLabel(.done)
                .padding(.horizontal, 16)
                .frame(minHeight: Metrics.Height.row)
                .card()
        }
    }
}

struct WeightsStep: View {
    @Binding var draft: SetupDraft

    var body: some View {
        StepHeader(title: "Which dumbbells are there?")
        FreeWeights(equipment: $draft.equipment)
    }
}

struct MachinesStep: View {
    @Binding var draft: SetupDraft
    let plannedExercises: Set<String>
    @State private var region = BodyRegion.chest

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            StepHeader(title: "What is there?", text: "Tap what is missing.")
            Spacer(minLength: 0)
            Text("\(draft.stationIDs.count)").textStyle(.numberTitle).contentTransition(.numericText())
                .accessibilityLabel(Text("\(draft.stationIDs.count) machines"))
        }
        RegionChips(selection: $region)
        LazyVGrid(columns: Array(repeating: GridItem(spacing: 8), count: 3), spacing: 8) {
            ForEach(Station.all.filter { $0.region == region }) { station in
                let isOn = draft.stationIDs.contains(station.id)
                Button {
                    withAnimation(.snappy) { toggle(station) }
                } label: {
                    tile(station, isOn: isOn)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }

    private func tile(_ station: Station, isOn: Bool) -> some View {
        VStack(spacing: 2) {
            ExerciseFigure(exerciseID: figure(for: station)).frame(maxWidth: .infinity).frame(height: 76)
            Text(station.localizedName)
                .textStyle(.dayStrong)
                .lineLimit(2, reservesSpace: true)
                .minimumScaleFactor(0.8)
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(Palette.ink)
        .opacity(isOn ? 1 : 0.45)
        .padding(6)
        .frame(maxWidth: .infinity)
        .background(isOn ? Palette.card : .clear, in: .rect(cornerRadius: Metrics.Radius.group))
        .overlay {
            RoundedRectangle(cornerRadius: Metrics.Radius.group)
                .strokeBorder(isOn ? Palette.ink : .clear, lineWidth: Metrics.selectionLine)
        }
        .contentShape(.rect)
    }

    /// An exercise from the plan if there is one, so the picture is familiar.
    private func figure(for station: Station) -> String {
        station.exerciseIDs.first(where: plannedExercises.contains) ?? station.exerciseIDs[0]
    }

    private func toggle(_ station: Station) {
        if draft.stationIDs.contains(station.id) {
            draft.stationIDs.remove(station.id)
        } else {
            draft.stationIDs.insert(station.id)
        }
    }
}

/// Something that can also wait.
struct SetupLink: View {
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                TwoLineLabel(title: Text(title), detail: Text(detail)).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").textStyle(.caption).foregroundStyle(Palette.darkSteel)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(minHeight: Metrics.Height.row)
            .card()
        }
        .buttonStyle(.plain)
    }
}
