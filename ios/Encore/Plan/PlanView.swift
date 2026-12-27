import SwiftUI
import TrainingStore

/// The rhythm: which day follows which.
struct PlanView: View {
    @Environment(AppModel.self) private var model
    @State private var path: [UUID] = []

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Text(headline)
                    .textStyle(.title)
                    .foregroundStyle(Palette.ink)
                    .listRowBackground(Palette.ground)
                    .listRowInsets(EdgeInsets())
                    .accessibilityAddTraits(.isHeader)
                Section {
                    ForEach(model.setup.days) { day in
                        if day.day.isRest {
                            row(for: day)
                        } else {
                            NavigationLink(value: day.id) { row(for: day) }
                        }
                    }
                    .onMove(perform: move)
                    .onDelete(perform: delete)
                } footer: {
                    Hint(text: Text("After the last day, the rhythm starts over."))
                }
                Section {
                    Button("Add training day", systemImage: "plus", action: addTrainingDay)
                    Button("Add rest day", systemImage: "moon") {
                        model.save { try $0.add(PlanDay(name: "", isRest: true)) }
                    }
                }
                .textStyle(.headline)
            }
            .groundedList()
            .navigationTitle("Plan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { EditToggle() }
            .navigationDestination(for: UUID.self) { PlanDayView(dayID: $0) }
        }
    }

    /// "Two days on, one off" if the rhythm is even, otherwise the number of training days.
    private var headline: LocalizedStringKey {
        let isRest = model.setup.days.map(\.day.isRest)
        guard !isRest.isEmpty else { return "No plan yet" }
        let training = isRest.count { !$0 }
        // Every group of training days has to end with exactly one rest day.
        let groups = isRest.split(separator: true, omittingEmptySubsequences: false).dropLast().map(\.count)
        guard isRest.last == true, let size = groups.first, size > 0, groups.allSatisfy({ $0 == size }) else {
            return "\(training) training days"
        }
        switch size {
        case 1: return "One day on, one off"
        case 2: return "Two days on, one off"
        case 3: return "Three days on, one off"
        default: return "\(training) training days"
        }
    }

    private func row(for day: TrainingSetup.Day) -> some View {
        HStack(spacing: 12) {
            RhythmPlate(isCurrent: day.id == model.currentDay?.id, isRest: day.day.isRest).frame(width: 34)
            TwoLineLabel(
                title: Text(day.day.displayName),
                detail: day.day.isRest ? nil : Text("\(day.slots.count) exercises"))
        }
    }

    private func addTrainingDay() {
        let number = model.setup.days.count { !$0.day.isRest } + 1
        let day = PlanDay(name: localized("Day \(number)"))
        if model.save({ try $0.add(day) }) { path.append(day.id) }
    }

    private func move(from source: IndexSet, to destination: Int) {
        var days = model.setup.days.map(\.day)
        days.move(fromOffsets: source, toOffset: destination)
        model.save { try $0.reorder(days) }
    }

    private func delete(at offsets: IndexSet) {
        let days = offsets.map { model.setup.days[$0].day }
        model.save { store in try days.forEach(store.delete) }
    }
}
