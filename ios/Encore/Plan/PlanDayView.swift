import SwiftUI
import TrainingCore
import TrainingStore

/// The exercises of one training day. Two done in turns hang together.
struct PlanDayView: View {
    @Environment(AppModel.self) private var model
    let dayID: UUID

    @State private var name = ""
    @State private var isRenaming = false
    @State private var isAddingExercise = false
    @State private var editedSlot: PlanSlot?

    private var day: TrainingSetup.Day? {
        model.setup.days.first { $0.id == dayID }
    }

    private var slots: [PlanSlot] { day?.slots ?? [] }

    var body: some View {
        List {
            Group {
                if !slots.isEmpty {
                    Text("\(slots.count) exercises, about \(minutes) min").textStyle(.body).foregroundStyle(Palette.quiet).padding(.bottom, 8)
                }
                ForEach(slots) { slot in
                    Button { editedSlot = slot } label: { row(slot) }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("slot-\(slot.exerciseID)")
                }
                .onMove(perform: move)
                .onDelete(perform: delete)
                buttons
                if slots.count > 1 { Hint(text: Text("Press and hold an exercise to move it.")).padding(.top, 12) }
            }
            .listRowInsets(EdgeInsets(top: 0, leading: Metrics.screenMargin, bottom: 0, trailing: Metrics.screenMargin))
            .listRowBackground(Rectangle().fill(.clear))
            .listRowSeparator(.hidden)
            VStack(alignment: .leading, spacing: 8) {
                Text("In your week").textStyle(.section).accessibilityAddTraits(.isHeader)
                PlanBalance(dayID: dayID).padding(.horizontal, 16).card()
            }
            .listRowInsets(EdgeInsets(top: 24, leading: Metrics.screenMargin, bottom: 24, trailing: Metrics.screenMargin))
            .listRowBackground(Rectangle().fill(.clear))
            .listRowSeparator(.hidden)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Palette.ground)
        .foregroundStyle(Palette.ink)
        .navigationTitle(day?.day.displayName ?? "")
        .toolbar {
            Button("Rename") {
                name = day?.day.name ?? ""
                isRenaming = true
            }
        }
        .alert("Rename training", isPresented: $isRenaming) {
            TextField("Name", text: $name)
            Button("Cancel", role: .cancel) {}
            Button("Save", action: rename)
        }
        .sheet(isPresented: $isAddingExercise) {
            ExercisePicker(
                title: "Find an exercise", action: localized("Add to \(day?.day.displayName ?? "")"), near: slots.last?.exercise?.region
            ) { exercise in
                model.save { try $0.add(PlanSlot(planDayID: dayID, exerciseID: exercise.id)) }
            }
        }
        .sheet(item: $editedSlot) { slot in
            SlotEditor(slot: slot, dayName: day?.day.displayName ?? "", next: neighbour(of: slot, 1), previous: neighbour(of: slot, -1))
        }
    }

    // MARK: - Rows

    private func row(_ slot: PlanSlot) -> some View {
        let isSecond = neighbour(of: slot, -1)?.pairsWithNext == true
        let isFirst = slot.pairsWithNext && neighbour(of: slot, 1) != nil
        let (top, bottom) = (isSecond ? Metrics.Radius.plate : Metrics.Radius.card, isFirst ? Metrics.Radius.plate : Metrics.Radius.card)
        return HStack(spacing: 12) {
            ExerciseFigure(exerciseID: slot.exerciseID).frame(width: 84, height: 70)
            TwoLineLabel(title: Text(slot.name), detail: Text(detail(of: slot, isBeforePartner: isFirst))).multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").textStyle(.caption).foregroundStyle(Palette.darkSteel)
        }
        .padding(.leading, 4)
        .padding(.trailing, 16)
        .padding(.vertical, 8)
        .background(
            Palette.card,
            in: .rect(topLeadingRadius: top, bottomLeadingRadius: bottom, bottomTrailingRadius: bottom, topTrailingRadius: top))
        .overlay(alignment: .topTrailing) {
            if isSecond {
                Text("In turns")
                    .textStyle(.dayStrong)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    .background(Palette.pin, in: .capsule)
                    .padding(.horizontal, 24)
                    .offset(y: -13)
            }
        }
        .padding(.top, isSecond ? 1 : 4)
        .padding(.bottom, isFirst ? 1 : 4)
        .contentShape(.rect)
    }

    /// "2 × 8–12, rest 1:30"
    private func detail(of slot: PlanSlot, isBeforePartner: Bool) -> String {
        if isBeforePartner { return localized("\(slot.target), no rest") }
        let isInTurns = neighbour(of: slot, -1)?.pairsWithNext == true
        return localized("\(slot.target), rest \(clockLabel(model.rest(of: slot.exerciseID, own: slot.restSeconds, isInTurns: isInTurns)))")
    }

    private var buttons: some View {
        HStack(spacing: 8) {
            Button { isAddingExercise = true } label: { Label("Exercise", systemImage: "plus") }.accessibilityIdentifier("add-exercise")
            if slots.count > 1 {
                Menu {
                    ForEach(slots.dropLast()) { slot in
                        if let next = neighbour(of: slot, 1) {
                            Button { pair(slot) } label: {
                                let names = Text(verbatim: "\(slot.name) + \(next.name)")
                                if slot.pairsWithNext { Label { names } icon: { Image(systemName: "checkmark") } } else { names }
                            }
                        }
                    }
                } label: {
                    Text("In turns …")
                }
                .accessibilityIdentifier("pairs")
            }
        }
        .buttonStyle(.outlined)
        .padding(.top, 12)
    }

    // MARK: - Changes

    private var minutes: Int {
        let exercises = model.exercises(in: slots)
        return ShortWorkout.total(ShortWorkout.blocks(of: exercises, restInTurns: model.restInTurns))
    }

    private func neighbour(of slot: PlanSlot, _ offset: Int) -> PlanSlot? {
        guard let index = slots.firstIndex(where: { $0.id == slot.id }), slots.indices.contains(index + offset) else { return nil }
        return slots[index + offset]
    }

    private func pair(_ slot: PlanSlot) {
        var slot = slot
        slot.pairsWithNext.toggle()
        model.save { try $0.update(slot) }
    }

    private func rename() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var day = day?.day, !trimmed.isEmpty, trimmed != day.name else { return }
        day.name = trimmed
        model.save { try $0.update(day) }
    }

    private func move(from source: IndexSet, to destination: Int) {
        var slots = slots
        slots.move(fromOffsets: source, toOffset: destination)
        model.save { try $0.reorder(slots) }
    }

    private func delete(at offsets: IndexSet) {
        let slots = slots
        model.save { store in try offsets.forEach { try store.delete(slots[$0]) } }
    }
}
