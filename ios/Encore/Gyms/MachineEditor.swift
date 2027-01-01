import SwiftUI
import TrainingCore
import TrainingStore

/// Name, weights and personal setup of one machine.
struct MachineEditor: View {
    enum Page: Hashable {
        case kind, stack, plates
    }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var machine: Machine
    @State private var path: [Page] = []
    @State private var isConfirmingRemoval = false
    @State private var photo: Data?
    @State private var savedPhoto: Data?
    @State private var isAdding = false
    @FocusState private var isTyping: Bool
    private let isNew: Bool
    /// Only where nothing else leads to a second one.
    private let offersAnother: Bool

    init(gym: Gym, exercise: ExerciseDefinition) {
        let unit = WeightUnit.current
        let isMetric = unit == .kilograms
        // A cable tower is for all of its exercises, not only for this one.
        let station = Station.station(for: exercise.id).flatMap { $0.exerciseIDs.count > 1 ? $0 : nil }
        var machine = Machine(
            gymID: gym.id, exerciseID: exercise.id, name: station?.localizedName ?? exercise.localizedName,
            lightest: unit.weight(isMetric ? 5 : 10), heaviest: unit.weight(isMetric ? 100 : 200),
            step: unit.weight(isMetric ? 5 : 10), usesPlates: exercise.usesPlates)
        machine.unit = unit
        self.init(machine, isNew: true, offersAnother: false)
    }

    init(machine: Machine, offersAnother: Bool = false) {
        self.init(machine, isNew: false, offersAnother: offersAnother)
    }

    private init(_ machine: Machine, isNew: Bool, offersAnother: Bool) {
        self.isNew = isNew
        self.offersAnother = offersAnother
        _machine = State(initialValue: machine)
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    StepHeader(title: isNew ? "New machine" : "Machine")
                    card
                    lines
                    if model.settings.showsCrew, !model.crew.crews.isEmpty {
                        Hint(text: Text("If you share this gym, your crew only sees the name and what is on the plates."))
                    }
                    if offersAnother, station != nil { OneMoreButton(title: "One more of this kind") { isAdding = true } }
                    if !isNew {
                        Button("Remove machine", role: .destructive) { isConfirmingRemoval = true }
                            .buttonStyle(.danger)
                    }
                }
                .foregroundStyle(Palette.ink)
                .padding(Metrics.screenMargin)
            }
            .background(Palette.ground)
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) {
                Button("Save machine", action: save)
                    .buttonStyle(.primary)
                    .disabled(!isValid)
                    .padding(.horizontal, Metrics.screenMargin)
                    .padding(.vertical, 12)
                    .background(Palette.ground)
            }
            .navigationTitle(gym?.name ?? "")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseItem(kind: .cancel) { dismiss() }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { isTyping = false }
                }
            }
            .navigationDestination(for: Page.self) { page in
                Group {
                    switch page {
                    case .kind: LoadKindPage(usesPlates: machine.usesPlates, onPick: pick)
                    case .stack: StackEditor(machine: machine, suggestion: model.stackSuggestion(for: machine)) { use($0) }
                    case .plates: PlateLoadPage(machine: $machine, gym: gym) { path = [] }
                    }
                }
                .navigationTitle(exerciseName(machine.exerciseID))
                .navigationBarTitleDisplayMode(.inline)
            }
            .task {
                guard !isNew else { return }
                savedPhoto = model.read { try $0.photo(of: machine.id) } ?? nil
                photo = savedPhoto
            }
            .sheet(isPresented: $isAdding) { if let gym, let station { NewVariant(like: station, gym: gym) } }
            .confirmationDialog("Remove this machine?", isPresented: $isConfirmingRemoval, titleVisibility: .visible) {
                Button("Remove machine", role: .destructive) {
                    if model.save({ try $0.archive([machine] + siblings) }) { dismiss() }
                }
            }
        }
    }

    /// The machine as a card, like the ones the crew sees.
    private var card: some View {
        VStack(alignment: .leading, spacing: 12) {
            MachinePicture(photo: photo, exerciseID: machine.exerciseID, isMoving: true)
                .frame(maxWidth: .infinity)
                .frame(height: photo == nil ? 168 : 220)
            TwoLineLabel(
                title: Text(machine.name.isEmpty ? exerciseName(machine.exerciseID) : machine.name),
                detail: .hyphenated(exerciseName(machine.exerciseID)))
        }
        .padding(16)
        .featureCard()
    }

    private var lines: some View {
        VStack(spacing: 0) {
            SettingLine(title: "Name") { field("Name", $machine.name) }
            Divider()
            NavigationLink(value: Page.kind) {
                SettingLine(title: "Weight", isLink: true) { Text(summary) }
            }
            .accessibilityIdentifier("machine-weight")
            Divider()
            PhotoMenu(photo: $photo)
            if !machine.usesPlates {
                Divider()
                Menu {
                    Picker("Extra weight", selection: $machine.addOn) {
                        Text("None").tag(Weight?.none)
                        ForEach(addOns, id: \.self) { Text($0.formatted(in: machine.unit)).tag(Weight?.some($0)) }
                    }
                } label: {
                    SettingLine(title: "Extra weight", isLink: true) {
                        Text(machine.addOn?.formatted(in: machine.unit) ?? localized("None"))
                    }
                }
            }
            Divider()
            SettingLine(title: "My setup") { field("Seat 4, narrow grip", $machine.setup) }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
        .card()
    }

    private func field(_ prompt: LocalizedStringKey, _ text: Binding<String>) -> some View {
        TextField(text: text, prompt: Text(prompt).foregroundStyle(Palette.quiet)) { Text(prompt) }.focused($isTyping)
    }

    /// "Stack, 5 to 100 kg"
    private var summary: String {
        if machine.usesPlates { return localized("Plates") }
        return localized("Stack, \(machine.lightest.number(in: machine.unit)) to \(machine.heaviest.formatted(in: machine.unit))")
    }

    /// Small weights that fit between two plates.
    private var addOns: [Weight] {
        let usual = (machine.unit == .kilograms ? [1, 1.25, 2, 2.5, 3, 5] : [2.5, 5, 7.5]).map(machine.unit.weight)
        return Set(usual + [machine.addOn].compactMap(\.self)).sorted()
    }

    private var gym: Gym? { model.setup.gyms.first { $0.id == machine.gymID } }

    private var station: Station? { .station(for: machine.exerciseID) }

    private var edited: Machine {
        var edited = machine
        edited.name = machine.name.trimmingCharacters(in: .whitespacesAndNewlines)
        edited.setup = machine.setup.trimmingCharacters(in: .whitespacesAndNewlines)
        edited.checkedAt = .now
        return edited
    }

    private var isValid: Bool {
        !edited.name.isEmpty && edited.hasValidLoads
    }

    /// Other exercises at the same cable tower or bench. They have the same plates, so they always change together. A second
    /// tower is a device of its own.
    private var siblings: [Machine] {
        guard !isNew else {
            guard let gym, let station = Station.station(for: machine.exerciseID) else { return [] }
            return station.machines(in: gym).filter { $0.exerciseID != machine.exerciseID }
        }
        return model.setup.device(of: machine)?.machines.filter { $0.id != machine.id } ?? []
    }

    private func pick(usesPlates: Bool) {
        machine.usesPlates = usesPlates
        path.append(usesPlates ? .plates : .stack)
    }

    private func use(_ pattern: StackPattern) {
        guard let loads = pattern.loads else { return }
        if pattern.unit != machine.unit { machine.addOn = nil }
        machine.unit = pattern.unit
        machine.use(stack: loads)
        path = []
    }

    private func save() {
        var changed = edited
        let others = siblings
        changed.name = model.setup.freeName(
            changed.name, for: changed.exerciseID, in: changed.gymID, except: Set([changed.id] + others.map(\.id)))
        let isSaved = model.save { [changed] store in
            try store.save(changed)
            if photo != savedPhoto { try store.setPhoto(photo, of: changed.id) }
            for var other in others {
                other.useWeights(of: changed)
                other.name = changed.name
                try store.save(other)
            }
        }
        if isSaved { dismiss() }
    }
}

/// A pin in a stack, or plates. Everything on a bar has its own exercises.
private struct LoadKindPage: View {
    let usesPlates: Bool
    let onPick: (Bool) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                StepHeader(title: "How does the weight get on it?")
                choice(localized("Stack"), localized("A pin in a pile of plates"), usesPlates: false) {
                    StackMark().frame(width: 72, height: 66)
                }
                choice(localized("Plates"), localized("You put them on yourself, like on a barbell"), usesPlates: true) { PlatesMark() }
                Hint(text: Text("A bar on rails? The Smith machine has its own exercises, look for “Smith”."))
            }
            .padding(Metrics.screenMargin)
        }
        .background(Palette.ground)
    }

    private func choice(
        _ title: String, _ detail: String, usesPlates: Bool, @ViewBuilder picture: () -> some View
    ) -> some View {
        let isOn = usesPlates == self.usesPlates
        return Button { onPick(usesPlates) } label: {
            HStack(spacing: 16) {
                picture().frame(width: 88, height: 88)
                TwoLineLabel(title: Text(title), detail: Text(detail)).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Chevron()
            }
            .padding(16)
            .card()
            .selectionLine(isOn)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier(usesPlates ? "kind-plates" : "kind-stack")
    }
}

/// Plates on a sleeve.
struct PlatesMark: View {
    var body: some View {
        HStack(spacing: 4) {
            bar(6, 56, Palette.line)
            bar(14, 80, Palette.ink)
            bar(12, 68, Palette.ink)
            bar(10, 48, Palette.ink)
            Rectangle().fill(Palette.line).frame(width: 20, height: 10)
        }
        .accessibilityHidden(true)
    }

    private func bar(_ width: CGFloat, _ height: CGFloat, _ color: Color) -> some View {
        RoundedRectangle(cornerRadius: Metrics.Radius.plate).fill(color).frame(width: width, height: height)
    }
}

/// Where the plates go, and whether the machine itself counts.
private struct PlateLoadPage: View {
    @Binding var machine: Machine
    let gym: Gym?
    let onDone: () -> Void
    @State private var isShowingBars = false

    private var equipment: GymEquipment { gym?.equipment ?? .init() }
    private var unit: WeightUnit { equipment.unit }
    private var step: Weight { unit.weight(unit == .kilograms ? 2.5 : 5) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                StepHeader(title: "Where do the plates go?")
                SegmentBar(options: [(1, localized("One side")), (2, localized("Two sides"))], selection: $machine.sides)
                example
                VStack(alignment: .leading, spacing: 12) {
                    TwoLineLabel(
                        title: Text("Weight without plates"), detail: Text("Does not count as long as this is 0. It is often written on the machine."))
                    ValueStepper(
                        value: machine.emptyWeight.formatted(in: unit), lessLabel: Text("Lighter"), moreLabel: Text("Heavier"), width: 160,
                        onLess: { machine.emptyWeight = max(.zero, machine.emptyWeight - step) },
                        onMore: { machine.emptyWeight = min(.kilograms(200), unit.exact(machine.emptyWeight + step)) }
                    )
                    .frame(maxWidth: .infinity)
                }
                .padding(16)
                .card()
                if let gym {
                    Button { isShowingBars = true } label: {
                        HStack {
                            TwoLineLabel(
                                title: Text("Plates in \(gym.name)"),
                                detail: Text(
                                    "\(equipment.plates.min()?.number(in: unit) ?? "") to \(equipment.plates.max()?.formatted(in: unit) ?? "")"))
                            Spacer(minLength: 0)
                            Chevron()
                        }
                        .padding(16)
                        .card()
                    }
                    .buttonStyle(.plain)
                    .sheet(isPresented: $isShowingBars) { BarsEditor(gym: gym) }
                }
            }
            .foregroundStyle(Palette.ink)
            .padding(Metrics.screenMargin)
        }
        .background(Palette.ground)
        .safeAreaInset(edge: .bottom) {
            Button("That fits", action: onDone)
                .buttonStyle(.primary)
                .padding(.horizontal, Metrics.screenMargin)
                .padding(.vertical, 12)
                .background(Palette.ground)
        }
    }

    /// What a set will look like, so nobody has to wonder whether one side or both count.
    private var example: some View {
        let sizes = equipment.plates.filter { $0 <= unit.weight(unit == .kilograms ? 20 : 45) }
        let plates = Array(sizes.prefix(3).enumerated().filter { $0.offset != 1 || sizes.count < 3 }.map(\.element).prefix(2))
        let total = machine.emptyWeight + plates.reduce(.zero, +) * machine.sides
        let sum = plates.map { $0.number(in: unit) }.joined(separator: " + ")
        return VStack(spacing: 8) {
            HStack(spacing: 4) {
                if machine.sides == 2 { side(plates.reversed()) }
                Rectangle().fill(Palette.track).frame(width: machine.sides == 2 ? 88 : 48, height: 18)
                side(plates)
            }
            .frame(height: 124)
            .accessibilityHidden(true)
            Text(
                machine.sides == 2
                    ? "\(sum) each side = \(unit.exact(total).formatted(in: unit))" : "\(sum) = \(unit.exact(total).formatted(in: unit))"
            )
            .textStyle(.numberTitle)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            Text("That's how it is written on your sets").textStyle(.caption).foregroundStyle(Palette.quiet)
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .featureCard()
    }

    private func side(_ plates: some Sequence<Weight>) -> some View {
        HStack(spacing: 4) {
            ForEach(Array(plates.enumerated()), id: \.offset) { _, plate in
                RoundedRectangle(cornerRadius: Metrics.Radius.plate)
                    .fill(Palette.plate)
                    .frame(width: 20, height: 57 + 63 * plate.kilograms / (equipment.plates.max()?.kilograms ?? 25))
            }
        }
    }
}
