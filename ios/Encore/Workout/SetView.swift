import SwiftUI
import TrainingCore
import TrainingStore

/// One exercise during the workout. The picture shows what to set up, and everything to tap sits below it in one place
/// that never moves. A question takes the whole screen, so there is always only one thing to do.
struct SetView: View {
    @Environment(AppModel.self) private var model
    @State private var session: SetSession
    let workout: Workout
    /// Everything done in turns, this one included.
    let group: [WorkoutLog.Exercise]
    let next: WorkoutLog.Exercise?
    /// The rest after the last set of the workout, unless the user ended it.
    let rest: ClosedRange<Date>?
    let onSwap: () -> Void
    let onFinish: () -> Void

    @State private var isShowingPage = false
    @State private var isWritingNote = false
    @State private var newMachine: NewMachine?

    init(
        session: SetSession, workout: Workout, group: [WorkoutLog.Exercise], next: WorkoutLog.Exercise?, rest: ClosedRange<Date>?,
        onSwap: @escaping () -> Void, onFinish: @escaping () -> Void
    ) {
        _session = State(initialValue: session)
        self.workout = workout
        self.group = group
        self.next = next
        self.rest = rest
        self.onSwap = onSwap
        self.onFinish = onFinish
    }

    private var definition: ExerciseDefinition { session.definition }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            switch session.phase {
            case .needsMachine:
                missingMachine
            case .claimsHistory(let past):
                claimQuestion(past)
            case .checksEquipment:
                EquipmentCheck(
                    exercise: definition, machine: session.machine, gym: session.gym, suggestion: session.stackSuggestion,
                    onMissing: onSwap, onChange: session.prepareAgain)
            case .returns(let comeback):
                BreakQuestion(session: session, comeback: comeback)
            default:
                if group.count > 1 { PairBar(exercises: group, currentID: session.id) { model.focusID = $0.id } }
                if let note = model.setup.note(for: definition.id, in: workout), !isEditing {
                    NoteBar(note: note) { isWritingNote = true }
                }
                // Nothing is picked until the history was read, a moment after this appears.
                SetPicture(session: session) { isShowingPage = true }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .opacity(session.plan == nil ? 0 : 1)
                SetControls(session: session, next: next, isFree: workout.planDayID == nil, rest: rest, onFinish: onFinish)
            }
        }
        .onAppear(perform: session.prepare)
        .onChange(of: session.exercise.sets.count) { old, new in session.setsChanged(from: old, to: new) }
        .onChange(of: session.currentLoad) { session.loadChanged() }
        .onChange(of: session.draft) { model.draft = session.draft }
        .sheet(isPresented: $isShowingPage) {
            ExerciseSheet(exerciseID: definition.id, machineID: session.machine?.id).preferredColorScheme(.light)
        }
        .sheet(isPresented: $isWritingNote) { NoteSheet(exercise: definition, machine: session.machine) }
        .sheet(item: $newMachine, onDismiss: session.useNewMachine) {
            MachineEditor(gym: $0.gym, exercise: $0.exercise).preferredColorScheme(.light)
        }
        .sensoryFeedback(.selection, trigger: session.plate)
        .sensoryFeedback(.impact(weight: .light), trigger: session.exercise.sets.count)
        .sensoryFeedback(.success, trigger: session.isBest) { _, isBest in isBest }
    }

    private var isEditing: Bool { if case .edits = session.phase { true } else { false } }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text.hyphenated(definition.localizedName)
                    .textStyle(.title)
                    .lineLimit(2)
                    .minimumScaleFactor(0.55)
                    .accessibilityAddTraits(.isHeader)
                if isEditing {
                    Text(session.place(in: group)).textStyle(.body).foregroundStyle(Palette.steel)
                } else {
                    placeButton
                }
            }
            // Stack and body weight show the figure further down, where there is more room.
            if definition.usesBar || definition.equipment == .dumbbell {
                Spacer(minLength: 0)
                InfoFigure(exerciseID: definition.id, scale: 0.66) { isShowingPage = true }.frame(width: 108)
            }
        }
    }

    private var placeButton: some View {
        Button { isWritingNote = true } label: {
            HStack(spacing: 8) {
                Text(session.place(in: group)).lineLimit(1).minimumScaleFactor(0.8)
                Image(systemName: "pencil").imageScale(.small)
            }
            .textStyle(.body)
            .foregroundStyle(Palette.steel)
            // Easy to hit without moving anything apart.
            .padding(.vertical, 12)
            .contentShape(.rect)
            .padding(.vertical, -12)
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("Settings and notes"))
        .accessibilityIdentifier("place")
    }

    // MARK: - One question at a time

    private func claimQuestion(_ past: PastSession) -> some View {
        TrainingQuestion(
            title: localized("Was it this machine?"),
            detail: localized("\(session.summary(of: past.sets)) on \(past.date.shortDay)")
        ) {
            ExerciseFigure(exerciseID: definition.id, isOnDark: true, isMoving: true)
        } answers: {
            Button("No") { session.claimHistory(false) }.buttonStyle(.outlinedOnDark).frame(width: Metrics.menuWidth)
            Button("Yes") { session.claimHistory(true) }.buttonStyle(.training)
        }
    }

    private var missingMachine: some View {
        TrainingQuestion(
            title: localized("No machine for it yet"),
            detail: localized("Add it once for \(session.gym.name), then Encore remembers it. Or tap “Taken?” and do something else.")
        ) {
            ExerciseFigure(exerciseID: definition.id, isOnDark: true, isMoving: true)
        } answers: {
            if let next {
                Button("Skip") { model.focusID = next.id }.buttonStyle(.outlinedOnDark).frame(width: Metrics.menuWidth)
            }
            Button("Add machine") { newMachine = NewMachine(gym: session.gym, exercise: definition) }.buttonStyle(.training)
        }
    }
}
