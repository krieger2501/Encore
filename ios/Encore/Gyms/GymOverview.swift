import SwiftUI
import TrainingCore
import TrainingStore

/// Every kind of machine on one page. What the gym has is solid, a tap opens its versions.
struct GymOverview: View {
    @Environment(AppModel.self) private var model
    let gym: Gym

    @State private var openedKind: MachineKind?
    @State private var isPicking = false
    @State private var pickedExercise: ExerciseDefinition?
    @State private var newMachine: NewMachine?
    @State private var editedMachine: Machine?
    @State private var isShowingSmith = false

    var body: some View {
        let devices = model.setup.devices(in: gym.id)
        let count = model.setup.stationCount(in: gym.id)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .firstTextBaseline) {
                    StepHeader(title: "All machines", text: "Outlined is what your gym has. Tap anything to change it.")
                    Spacer(minLength: 0)
                    Text("\(count)").textStyle(.numberTitle).contentTransition(.numericText())
                        .accessibilityLabel(Text("\(count) machines"))
                }
                LazyVGrid(columns: Array(repeating: GridItem(spacing: 8), count: 4), spacing: 8) {
                    ForEach(MachineKind.all) { kind in
                        let count = devices.count { device in kind.variants.contains { $0.station == device.station } }
                        Button { openedKind = kind } label: {
                            KindTile(exerciseID: kind.figure(in: devices), title: kind.localizedName, count: count)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("kind-of-\(kind.id)")
                        if kind.id == "squat" { smithMachine }
                    }
                    ForEach(devices.filter { $0.station == nil }) { device in
                        Button { editedMachine = device.machine } label: {
                            KindTile(exerciseID: device.machine.exerciseID, title: device.name, count: 1)
                        }
                        .buttonStyle(.plain)
                    }
                    somethingElse
                }
            }
            .foregroundStyle(Palette.ink)
            .padding(Metrics.screenMargin)
        }
        .background(Palette.ground)
        .navigationTitle(gym.name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $openedKind) { KindSheet(kind: $0, gym: gym) }
        .sheet(isPresented: $isShowingSmith) { SmithSheet(gym: gym) }
        .sheet(isPresented: $isPicking, onDismiss: openEditor) {
            ExercisePicker(title: "What is it for?", action: localized("Continue"), onlyMachines: true) { pickedExercise = $0 }
        }
        .sheet(item: $newMachine) { MachineEditor(gym: $0.gym, exercise: $0.exercise) }
        .sheet(item: $editedMachine) { MachineEditor(machine: $0) }
    }

    /// It has exercises of its own and only its bar has a weight, so it is no kind. People look for it here anyway.
    private var smithMachine: some View {
        Button { isShowingSmith = true } label: {
            KindTile(exerciseID: "smith-squat", title: localized("Smith machine"), count: model.setup.hasSmithMachine(in: gym.id) ? 1 : 0)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("kind-of-smith")
    }

    private var somethingElse: some View {
        Button { isPicking = true } label: {
            VStack(spacing: 8) {
                Image(systemName: "plus").textStyle(.section)
                Text("Something else").textStyle(.dayStrong).multilineTextAlignment(.center).minimumScaleFactor(0.8)
            }
            .padding(6)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay {
                RoundedRectangle(cornerRadius: Metrics.Radius.group)
                    .strokeBorder(Palette.line, style: .init(lineWidth: 2, dash: [6]))
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("add-machine")
    }

    /// The editor can only open after the picker is gone.
    private func openEditor() {
        guard let exercise = pickedExercise else { return }
        pickedExercise = nil
        newMachine = NewMachine(gym: gym, exercise: exercise)
    }
}

/// A kind of machine. Solid if there is one, faded if not.
struct KindTile: View {
    let exerciseID: String
    let title: String
    let count: Int

    var body: some View {
        let isHere = count > 0
        VStack(spacing: 4) {
            ExerciseFigure(exerciseID: exerciseID).frame(maxWidth: .infinity).frame(height: 54).opacity(isHere ? 1 : 0.4)
            ZStack(alignment: .top) {
                // Every tile has room for two lines, so a row stays even.
                Text(verbatim: " \n ").hidden()
                ViewThatFits(in: .horizontal) {
                    Text(title).lineLimit(1)
                    Text(verbatim: Hyphenation.divided(title)).lineLimit(2).minimumScaleFactor(0.7)
                }
            }
            .textStyle(.dayStrong)
            .multilineTextAlignment(.center)
            .foregroundStyle(isHere ? Palette.ink : Palette.quiet)
        }
        .padding(6)
        .frame(maxWidth: .infinity)
        .background(isHere ? Palette.card : .clear, in: .rect(cornerRadius: Metrics.Radius.group))
        .selectionLine(isHere, radius: Metrics.Radius.group)
        .overlay(alignment: .topTrailing) {
            if count > 1 { Badge(text: Text("\(count)")).padding(4) }
        }
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityValue(isHere ? Text("\(count) here") : Text("Not here"))
        .accessibilityAddTraits(isHere ? [.isButton, .isSelected] : .isButton)
    }
}

extension MachineKind {
    var localizedName: String { localized(String.LocalizationValue(name)) }

    /// The version that this gym has, so the picture is familiar.
    func figure(in devices: [Device]) -> String {
        figure { station in devices.contains { $0.station == station } }
    }

    func figure(has: (Station) -> Bool) -> String {
        (variants.map(\.station).first(where: has) ?? variants[0].station).exerciseIDs[0]
    }
}

extension MachineKind.Variant {
    var localizedName: String { localized(String.LocalizationValue(name)) }
}
