import SwiftUI
import TrainingCore
import TrainingStore

/// What is up next. One tap starts the workout.
struct TodayView: View {
    @Environment(AppModel.self) private var model
    @State private var isAddingGym = false
    @State private var isManagingGyms = false
    @State private var isShowingSettings = false
    @State private var shortened: TrainingSetup.Day?
    @State private var isChoosingDay = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    GymChip(isManagingGyms: $isManagingGyms)
                    Spacer()
                    if let aim = model.aim, model.timeOff == nil { AimChip(aim: aim) }
                    Button { isShowingSettings = true } label: {
                        Image(systemName: "gearshape").chip()
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Settings"))
                }
                if let timeOff = model.timeOff, model.setup.activeWorkout == nil {
                    TimeOffToday(timeOff: timeOff)
                } else if model.isDoneForToday {
                    DoneToday()
                    if model.settings.showsCardio { CardioCard() }
                    if model.settings.showsProtein { ProteinCard() }
                } else if let day = model.currentDay {
                    header(for: day)
                    Button { isChoosingDay = true } label: { DayStrip(days: model.strip()) }
                        .buttonStyle(.plain)
                        .disabled(model.setup.activeWorkout != nil)
                    if !day.day.isRest, !day.slots.isEmpty { slotCard(for: day) }
                    if day.day.isRest, model.settings.showsProtein { ProteinCard() }
                    if model.settings.showsCardio { CardioCard(isRestDay: day.day.isRest) }
                    if !day.day.isRest, model.settings.showsProtein { ProteinCard() }
                    if day.day.isRest, model.settings.showsBody { WeightCard() }
                } else if model.isLoaded {
                    ContentUnavailableView(
                        "No plan yet", systemImage: "calendar",
                        description: Text("Add your first training day in the Plan tab."))
                }
            }
            .padding(Metrics.screenMargin)
        }
        .safeAreaInset(edge: .bottom) { nextStep }
        .background(Palette.ground)
        .task(id: "\(model.revision) \(model.isLoaded)") { model.refreshSuggestion() }
        .fullScreenCover(item: $shortened) { day in
            if let gym = model.currentGym { ShortWorkoutSheet(day: day, gym: gym) }
        }
        .fullScreenCover(isPresented: $isChoosingDay, onDismiss: showFreeWorkout) { DayChoiceSheet() }
        .fullScreenCover(isPresented: $isAddingGym) { SetupGuide(mode: .newGym) }
        .sheet(isPresented: $isManagingGyms) { GymsView() }
        .sheet(isPresented: $isShowingSettings) { SettingsView() }
    }

    private func header(for day: TrainingSetup.Day) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(caption).textStyle(.headline)
            Button { isChoosingDay = true } label: {
                HStack(spacing: 12) {
                    Text(day.day.isRest ? localized("Rest day") : day.day.displayName)
                        .textStyle(.display)
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)
                        .minimumScaleFactor(0.5)
                    if model.setup.activeWorkout == nil {
                        Image(systemName: "chevron.down")
                            .textStyle(.headline)
                            .frame(width: 32, height: 32)
                            .background(Palette.card, in: .circle)
                            .accessibilityHidden(true)
                    }
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(model.setup.activeWorkout != nil)
            .accessibilityAddTraits(.isHeader)
            .accessibilityHint(Text("Choose another day"))
            .accessibilityIdentifier("day")
            HStack {
                Text(detail(of: day)).textStyle(.body).foregroundStyle(Palette.quiet)
                Spacer(minLength: 0)
                if !day.slots.isEmpty, model.currentGym != nil, model.setup.activeWorkout == nil {
                    Button("Less time?") { shortened = day }
                        .buttonStyle(.textLink)
                }
            }
        }
        .foregroundStyle(Palette.ink)
    }

    /// "Tuesday, up today", or what was up instead.
    private var caption: String {
        if model.choice != nil, let due = model.dueTrainingDay, due.id != model.currentDay?.id {
            return localized("Instead of \(due.day.displayName)")
        }
        let weekday = Date.now.formatted(.dateTime.weekday(.wide).locale(AppLanguage.current.locale))
        return localized("\(weekday), up today")
    }

    private func detail(of day: TrainingSetup.Day) -> String {
        if day.day.isRest {
            guard let missed = model.missedDays.first else { return localized("Your muscles grow today.") }
            return localized("\(missed.day.displayName) is still open this week.")
        }
        return localized("\(day.slots.count) exercises, \(minutes(for: day)) min")
    }

    private func minutes(for day: TrainingSetup.Day) -> Int {
        ShortWorkout.total(ShortWorkout.blocks(of: model.exercises(in: day.slots), restInTurns: model.restInTurns))
    }

    private func slotCard(for day: TrainingSetup.Day) -> some View {
        VStack(spacing: 0) {
            ForEach(day.slots.indices, id: \.self) { index in
                let slot = day.slots[index]
                if index > 0 {
                    if day.slots[index - 1].pairsWithNext { PairDivider() } else { Divider() }
                }
                SlotRow(slot: slot, gym: model.currentGym)
            }
        }
        .padding(.horizontal, 16)
        .card()
    }

    @ViewBuilder
    private var nextStep: some View {
        Group {
            if model.setup.activeWorkout != nil {
                Button("Continue workout") { model.isTraining = true }.buttonStyle(.primary)
            } else if model.timeOff != nil {
                Button("I am back", action: model.endTimeOff).buttonStyle(.outlined)
            } else if let gym = model.currentGym {
                if model.isDoneForToday {
                    Button("Train again today") { isChoosingDay = true }.buttonStyle(.outlined)
                } else if let day = model.currentDay, !day.slots.isEmpty {
                    Button("Start workout") {
                        model.start(day, in: gym)
                    }
                    .buttonStyle(.primary)
                } else if model.currentDay?.day.isRest == true, model.dueTrainingDay != nil || !model.missedDays.isEmpty {
                    Button("Train anyway") { isChoosingDay = true }.buttonStyle(.outlined)
                }
            } else {
                Button("Set up your gym") { isAddingGym = true }.buttonStyle(.primary)
            }
        }
        .padding(.horizontal, Metrics.screenMargin)
        .padding(.vertical, 8)
        .background(Palette.ground)
    }

    /// It was started on the sheet, and two screens cannot open at once.
    private func showFreeWorkout() {
        if model.setup.activeWorkout != nil { model.isTraining = true }
    }
}

/// A rest day is a good day for the scale.
private struct WeightCard: View {
    @Environment(AppModel.self) private var model
    @State private var average: Weight?
    @State private var last: BodyWeight?
    @State private var isAdding = false

    var body: some View {
        Button { isAdding = true } label: {
            HStack(spacing: 12) {
                TwoLineLabel(
                    title: Text("Weight"), detail: Text(average == nil ? "One value every few days is enough" : "Average of the last 7 days"))
                Spacer(minLength: 0)
                if let average {
                    Text(average.oneDecimal + " " + WeightUnit.current.label).textStyle(.number)
                } else {
                    Image(systemName: "plus").textStyle(.headline)
                }
            }
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(minHeight: Metrics.Height.row)
            .card()
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("Add weight"))
        .task(id: model.revision) {
            average = model.weightTrend.average()
            last = model.read { try $0.latestBodyWeight() } ?? nil
        }
        .sheet(isPresented: $isAdding) { WeightEntry(last: last?.weight) }
    }
}

/// A machine that is about to be created.
struct NewMachine: Identifiable {
    let gym: Gym
    let exercise: ExerciseDefinition
    var id: String { "\(gym.id) \(exercise.id)" }
}

private struct GymChip: View {
    @Environment(AppModel.self) private var model
    @Binding var isManagingGyms: Bool
    @State private var isChoosing = false
    /// Two screens cannot open at once, so the second one waits for the first to close.
    @State private var wantsToManage = false

    var body: some View {
        if let gym = model.currentGym {
            Button { isChoosing = true } label: {
                HStack(spacing: 8) {
                    if gym.id == model.detectedGymID { Image(systemName: "location.fill").imageScale(.small) }
                    Text(gym.name).lineLimit(1)
                    Image(systemName: "chevron.down").imageScale(.small)
                }
                .chip()
            }
            .buttonStyle(.plain)
            .disabled(model.setup.activeWorkout != nil)
            .accessibilityLabel(Text("Gym: \(gym.name)"))
            .fullScreenCover(isPresented: $isChoosing, onDismiss: { isManagingGyms = wantsToManage }) {
                GymChoice { wantsToManage = true }
            }
            .onChange(of: isChoosing) { _, isOpen in if isOpen { wantsToManage = false } }
        }
    }
}
