import SwiftUI
import TrainingStore

/// Which training comes when: one after the other, or on fixed weekdays.
struct PlanView: View {
    @Environment(AppModel.self) private var model
    @State private var isTakingTimeOff = false
    @State private var isChoosingPlan = false

    var body: some View {
        @Bindable var model = model

        NavigationStack(path: $model.planPath) {
            List {
                Group {
                    Section {} header: {
                        VStack(alignment: .leading, spacing: 16) {
                            PageTitle(title: Text(headline))
                            SegmentBar(
                                options: [(false, localized("In order")), (true, localized("Fixed days"))],
                                selection: Binding { model.setup.hasFixedDays } set: { model.useFixedDays($0) }
                            )
                            .disabled(model.setup.days.allSatisfy(\.day.isRest))
                        }
                        .listHeader()
                    }
                    if model.setup.hasFixedDays {
                        Section {
                            ForEach(0..<7, id: \.self) { WeekdayRow(weekday: $0) }
                        } footer: {
                            Hint(text: Text("Missed one? It stays open this week, and you can catch up whenever you like."))
                        }
                        if !withoutWeekday.isEmpty {
                            Section {
                                ForEach(withoutWeekday) { day in NavigationLink(value: day.id) { row(for: day) } }
                                    .onDelete { delete($0, of: withoutWeekday) }
                            } header: {
                                SectionTitle("No day yet").padding(.top, 12).listHeader()
                            } footer: {
                                Hint(text: Text("Tap a free day above to put it there."))
                            }
                        }
                    } else {
                        Section {
                            rhythm
                        } footer: {
                            Hint(text: Text("Missed one? Nothing is lost, everything moves along by a day."))
                        }
                    }
                    Section {
                        Button("Add training day", systemImage: "plus", action: addTrainingDay)
                        if !model.setup.hasFixedDays {
                            Button("Add rest day", systemImage: "moon") {
                                model.save { try $0.add(PlanDay(name: "", isRest: true)) }
                            }
                        }
                    }
                    .textStyle(.headline)
                    if model.setup.days.contains(where: { !$0.slots.isEmpty }) {
                        Section { PlanBalance() } header: { SectionTitle("Does everything get its turn?").listHeader() }
                    }
                    Section {
                        Button { isChoosingPlan = true } label: {
                            TwoLineLabel(title: Text("Take another plan"), detail: Text("From us or from a friend"))
                        }
                        .accessibilityIdentifier("another-plan")
                        Button(action: takeTimeOff) {
                            TwoLineLabel(
                                title: model.timeOff == nil ? Text("Take time off") : Text("I am back"),
                                detail: model.timeOff == nil ? Text("Holiday, ill, or no time") : Text("Ends your time off"))
                        }
                    }
                }
                .listRowBackground(Palette.card)
            }
            .groundedList()
            .navigationTitle("Plan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(removing: .title)
            .toolbar {
                if model.setup.days.contains(where: { !$0.slots.isEmpty }) {
                    ToolbarItem(placement: .topBarLeading) { SharePlanButton() }
                }
                // The week itself is changed with its arrows.
                if !model.setup.hasFixedDays || !withoutWeekday.isEmpty {
                    ToolbarItem(placement: .primaryAction) { EditToggle() }
                }
            }
            .fullScreenCover(isPresented: $isChoosingPlan) { ReadyPlanSheet() }
            .fullScreenCover(isPresented: $isTakingTimeOff) { TimeOffSheet() }
            .navigationDestination(for: UUID.self) { PlanDayView(dayID: $0) }
        }
    }

    private func takeTimeOff() {
        if model.timeOff == nil { isTakingTimeOff = true } else { model.endTimeOff() }
    }

    /// All days in their order, rest days included.
    private var rhythm: some View {
        ForEach(model.setup.days) { day in
            if day.day.isRest {
                row(for: day)
            } else {
                NavigationLink(value: day.id) { row(for: day) }
            }
        }
        .onMove(perform: move)
        .onDelete { delete($0, of: model.setup.days) }
    }

    /// With fixed days: trainings that are not in the week.
    private var withoutWeekday: [TrainingSetup.Day] {
        model.setup.days.filter { !$0.day.isRest && $0.day.weekdays == 0 }
    }

    /// "Two days on, one off" if the rhythm is even, otherwise the number of training days.
    private var headline: LocalizedStringKey {
        let isRest = model.setup.days.map(\.day.isRest)
        guard !isRest.isEmpty else { return "No plan yet" }
        let training = isRest.count { !$0 }
        if model.setup.hasFixedDays { return "\(model.plannedPerWeek) days a week" }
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
            DayPlate(look: isToday(day) ? .today : day.day.isRest ? .rest : .training).frame(width: 34)
            TwoLineLabel(
                title: Text(day.day.displayName),
                detail: day.day.isRest ? nil : Text(detail(of: day)))
        }
    }

    private func isToday(_ day: TrainingSetup.Day) -> Bool {
        day.id == model.currentDay?.id && !model.isDoneForToday && model.timeOff == nil
    }

    private func detail(of day: TrainingSetup.Day) -> String {
        if day.slots.isEmpty { return localized("No exercise yet") }
        return isToday(day) ? localized("\(day.slots.count) exercises, up today") : localized("\(day.slots.count) exercises")
    }

    private func addTrainingDay() {
        let number = model.setup.days.count { !$0.day.isRest } + 1
        let day = PlanDay(name: localized("Day \(number)"))
        if model.save({ try $0.add(day) }) { model.planPath.append(day.id) }
    }

    private func move(from source: IndexSet, to destination: Int) {
        var days = model.setup.days.map(\.day)
        days.move(fromOffsets: source, toOffset: destination)
        model.save { try $0.reorder(days) }
    }

    private func delete(_ offsets: IndexSet, of days: [TrainingSetup.Day]) {
        model.save { store in try offsets.forEach { try store.delete(days[$0].day) } }
    }
}

/// One weekday and what is trained on it. A tap opens the training, the arrows put another one there.
private struct WeekdayRow: View {
    @Environment(AppModel.self) private var model
    let weekday: Int

    var body: some View {
        let day = model.setup.day(on: weekday)
        HStack(spacing: 0) {
            if let day {
                Button { model.planPath.append(day.id) } label: { content(day) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: "\(name(.wide)): \(day.day.displayName)"))
                    .accessibilityValue(Text("\(day.slots.count) exercises"))
                    .accessibilityIdentifier("weekday-\(weekday)")
                Menu { options(day) } label: { arrows }
                    .accessibilityLabel(Text("Change \(name(.wide))"))
                    .accessibilityIdentifier("change-weekday-\(weekday)")
            } else {
                Menu { options(nil) } label: {
                    HStack(spacing: 0) {
                        content(nil)
                        arrows
                    }
                }
                .accessibilityLabel(Text(verbatim: "\(name(.wide)): \(localized("Free"))"))
                .accessibilityIdentifier("weekday-\(weekday)")
            }
        }
        .foregroundStyle(Palette.ink)
    }

    private func content(_ day: TrainingSetup.Day?) -> some View {
        let isToday = weekday == AppModel.weekday(of: .now)
        return HStack(spacing: 12) {
            Text(shortName).textStyle(.headline).frame(width: Metrics.iconWidth + 8, alignment: .leading)
            DayPlate(look: day == nil ? .rest : isToday && !model.isDoneForToday ? .today : .training).frame(width: 34)
            TwoLineLabel(
                title: Text(day?.day.displayName ?? localized("Free")),
                detail: day.map { Text(isToday ? "\($0.slots.count) exercises, today" : "\($0.slots.count) exercises") })
            Spacer(minLength: 0)
        }
        .contentShape(.rect)
    }

    private var arrows: some View {
        Image(systemName: "chevron.up.chevron.down")
            .textStyle(.caption)
            .foregroundStyle(Palette.line)
            .frame(width: Metrics.Height.touch, height: Metrics.Height.touch, alignment: .trailing)
            .contentShape(.rect)
    }

    @ViewBuilder
    private func options(_ day: TrainingSetup.Day?) -> some View {
        ForEach(model.setup.days.filter { !$0.day.isRest }) { option in
            Button { assign(option) } label: {
                if option.id == day?.id {
                    Label(option.day.displayName, systemImage: "checkmark")
                } else {
                    Text(option.day.displayName)
                }
            }
        }
        Divider()
        // The last one stays, otherwise there would be no fixed days any more.
        Button("Free") { assign(nil) }.disabled(day == nil || model.plannedPerWeek == 1)
    }

    private func assign(_ day: TrainingSetup.Day?) {
        // What is moved now was not missed before.
        model.fixedDaysSince = Calendar.current.startOfDay(for: .now)
        model.save { try $0.assign(day?.day, to: weekday) }
    }

    private var shortName: String { String(name(.abbreviated).prefix(AppLanguage.current == .german ? 2 : 3)) }

    private func name(_ width: Date.FormatStyle.Symbol.Weekday) -> String {
        let calendar = Calendar.current
        let date = calendar.date(byAdding: .day, value: weekday - AppModel.weekday(of: .now), to: .now) ?? .now
        return date.formatted(.dateTime.weekday(width).locale(AppLanguage.current.locale))
    }
}
