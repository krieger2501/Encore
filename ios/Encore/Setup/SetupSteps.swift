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
        StepHeader(title: "How do you want to train?")
        BodyMaps(days: days).frame(height: 172)
        VStack(spacing: 8) {
            if canKeepPlan {
                choice(localized("Keep my plan"), localized("Only the gym is new"), .keep, rhythm: [])
            }
            ForEach(PlanTemplate.all) { template in
                choice(
                    localized(String.LocalizationValue(template.name)), detail(of: template), .template(template),
                    rhythm: template.days.map { !$0.slots.isEmpty })
            }
            choice(localized("My own plan"), localized("You add days and exercises yourself"), .own, rhythm: [])
        }
    }

    private func choice(_ title: String, _ detail: String, _ plan: SetupDraft.Plan, rhythm: [Bool]) -> some View {
        ChoiceCard(title: title, detail: detail, isOn: draft.plan == plan) {
            withAnimation(.snappy) { draft.plan = plan }
        } extra: {
        }
        .overlay(alignment: .trailing) {
            HStack(spacing: 4) {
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
        case PlanTemplate.fullBody.id: localized("One day on, one off")
        case PlanTemplate.pushPullLegs.id: localized("Three days on, one off")
        default: localized("Two days on, one off")
        }
    }
}

struct GymStep: View {
    @Binding var draft: SetupDraft

    var body: some View {
        StepHeader(title: "Where do you train?")
        GymRoom(isLarge: draft.presetID == GymPreset.large.id)
        VStack(spacing: 8) {
            ForEach(GymPreset.all) { preset in
                let isLarge = preset.id == GymPreset.large.id
                ChoiceCard(
                    title: isLarge ? localized("Large gym") : localized("Small gym"),
                    detail: localized("Dumbbells up to \(preset.equipment.heaviestDumbbell.formatted)"),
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
        StepHeader(title: "Which weights are there?")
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
        LazyVGrid(columns: [GridItem(spacing: 8), GridItem()], spacing: 8) {
            ForEach(Station.all.filter { $0.region == region }) { station in
                let isOn = draft.stationIDs.contains(station.id)
                Button {
                    withAnimation(.snappy) { toggle(station) }
                } label: {
                    FigureTile(
                        exerciseID: figure(for: station), title: station.localizedName, detail: detail(of: station),
                        isOn: isOn
                    )
                    .opacity(isOn ? 1 : 0.45)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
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

    private func detail(of station: Station) -> String {
        let count = station.exerciseIDs.count { plannedExercises.contains($0) }
        return count > 0 ? localized("\(count) in your plan") : ""
    }
}

struct ReadyStep: View {
    let draft: SetupDraft
    let onImport: (() -> Void)?

    var body: some View {
        StepHeader(title: "Ready when you are")
        gymCard
        if case .template(let template) = draft.plan { rhythm(of: template) }
        if let onImport { importCard(onImport) }
    }

    private func importCard(_ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                TwoLineLabel(
                    title: Text("Tracked somewhere else before?"),
                    detail: Text("Bring your history along, then the weights fit right away."))
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").textStyle(.caption).foregroundStyle(Palette.darkSteel)
            }
            .multilineTextAlignment(.leading)
            .padding(16)
            .card()
        }
        .buttonStyle(.plain)
    }

    private var gymCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(draft.trimmedGymName).textStyle(.number).lineLimit(1)
                Spacer(minLength: 8)
                StackMark(isOnDark: true).frame(width: Metrics.Height.touch, height: Metrics.Height.touch)
            }
            HStack(spacing: 8) {
                ForEach(figures, id: \.self) { ExerciseFigure(exerciseID: $0, isOnDark: true) }
            }
            HStack(alignment: .top, spacing: 12) {
                number("\(draft.stationIDs.count)", "Machines")
                number(
                    "\(draft.equipment.lightestDumbbell.number)–\(draft.equipment.heaviestDumbbell.number)",
                    "Dumbbells, kg")
                number("\(draft.equipment.plates.count)", "Plates")
            }
        }
        .padding(16)
        .background(Palette.ink, in: .rect(cornerRadius: Metrics.Radius.card))
        .foregroundStyle(Palette.card)
    }

    private var figures: [String] {
        let known = ["lat-pulldown", "leg-press", "pec-deck", "cable-tower", "chest-press", "cable-row"]
        let chosen = known.filter(draft.stationIDs.contains).prefix(3)
        let ids = chosen.compactMap { id in Station.all.first { $0.id == id }?.exerciseIDs.first }
        return ids.isEmpty ? ["dumbbell-bench-press", "barbell-squat", "hammer-curl"] : ids
    }

    private func number(_ value: String, _ title: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).textStyle(.numberMedium).lineLimit(1).minimumScaleFactor(0.6)
            Text(title).textStyle(.caption).foregroundStyle(Palette.steel)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func rhythm(of template: PlanTemplate) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(localized(String.LocalizationValue(template.name))).textStyle(.section)
            HStack(alignment: .top, spacing: 4) {
                ForEach(template.days.indices, id: \.self) { index in
                    let day = template.days[index]
                    VStack(spacing: 6) {
                        RhythmPlate(isCurrent: index == 0, isRest: day.slots.isEmpty)
                        Text(
                            index == 0
                                ? localized("Today")
                                : day.slots.isEmpty
                                    ? localized("Rest") : localized(String.LocalizationValue(day.name)))
                            .textStyle(.caption)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .foregroundStyle(index == 0 ? Palette.ink : Palette.quiet)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
