import SwiftUI
import TrainingCore
import TrainingStore

/// The exercises of one training day.
struct PlanDayView: View {
    @Environment(AppModel.self) private var model
    let dayID: UUID

    @State private var name = ""
    @State private var isAddingExercise = false
    @State private var editedSlot: PlanSlot?

    private var day: TrainingSetup.Day? {
        model.setup.days.first { $0.id == dayID }
    }

    var body: some View {
        List {
            Section("Name") {
                TextField("Name", text: $name)
                    .textStyle(.headline)
                    .submitLabel(.done)
                    .onSubmit(rename)
            }
            Section("Exercises") {
                ForEach(day?.slots ?? []) { slot in
                    Button {
                        editedSlot = slot
                    } label: {
                        HStack {
                            ExerciseFigure(exerciseID: slot.exerciseID).frame(width: 60, height: 52)
                            VStack(alignment: .leading, spacing: 2) {
                                TwoLineLabel(title: Text(slot.name), detail: slot.exercise.map { Text($0.equipment.name) })
                                if slot.pairsWithNext, let next = next(after: slot) {
                                    PairLabel(text: Text("In turns with \(next.name)")).foregroundStyle(Palette.quiet)
                                }
                            }
                            Spacer()
                            Text(slot.target).textStyle(.number).foregroundStyle(Palette.ink).fixedSize()
                        }
                    }
                }
                .onMove(perform: move)
                .onDelete(perform: delete)
                Button("Add exercise", systemImage: "plus") { isAddingExercise = true }
                    .textStyle(.headline)
            }
            Section("In your week") { PlanBalance(dayID: dayID) }
        }
        .groundedList()
        .navigationTitle(day?.day.name ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { EditToggle() }
        .onAppear { name = day?.day.name ?? "" }
        .onDisappear(perform: rename)
        .sheet(isPresented: $isAddingExercise) {
            ExercisePicker(title: "Add exercise", near: day?.slots.last?.exercise?.region) { exercise in
                model.save { try $0.add(PlanSlot(planDayID: dayID, exerciseID: exercise.id)) }
            }
        }
        .sheet(item: $editedSlot) { SlotEditor(slot: $0, next: next(after: $0)) }
    }

    private func next(after slot: PlanSlot) -> PlanSlot? {
        guard let slots = day?.slots, let index = slots.firstIndex(where: { $0.id == slot.id }) else { return nil }
        return index + 1 < slots.count ? slots[index + 1] : nil
    }

    private func rename() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var day = day?.day, !trimmed.isEmpty, trimmed != day.name else { return }
        day.name = trimmed
        model.save { try $0.update(day) }
    }

    private func move(from source: IndexSet, to destination: Int) {
        guard var slots = day?.slots else { return }
        slots.move(fromOffsets: source, toOffset: destination)
        model.save { try $0.reorder(slots) }
    }

    private func delete(at offsets: IndexSet) {
        guard let slots = day?.slots else { return }
        model.save { store in try offsets.forEach { try store.delete(slots[$0]) } }
    }
}
