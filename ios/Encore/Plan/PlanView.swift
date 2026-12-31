import SwiftUI
import TrainingStore

/// Which training comes when: one after the other, or on fixed weekdays.
struct PlanView: View {
    @Environment(AppModel.self) private var model
    @State private var isTakingTimeOff = false
    @State private var isOpeningPlan = false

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
                        Section { days(model.setup.days.filter { !$0.day.isRest }) } header: { SectionTitle("Your trainings").listHeader() }
                    } else {
                        Section {
                            days(model.setup.days)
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
                        Button(action: takeTimeOff) {
                            TwoLineLabel(
                                title: model.timeOff == nil ? Text("Take time off") : Text("I am back"),
                                detail: model.timeOff == nil ? Text("Holiday, ill, or no time") : Text("Ends your time off"))
                        }
                        Button { isOpeningPlan = true } label: {
                            TwoLineLabel(title: Text("Open a plan"), detail: Text("A file from a friend"))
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
                ToolbarItem(placement: .primaryAction) { EditToggle() }
            }
            .fileImporter(isPresented: $isOpeningPlan, allowedContentTypes: [.encorePlan, .json]) { result in
                if case .success(let url) = result { model.openPlan(at: url) }
            }
            .fullScreenCover(isPresented: $isTakingTimeOff) { TimeOffSheet() }
            .navigationDestination(for: UUID.self) { PlanDayView(dayID: $0) }
        }
    }

    private func takeTimeOff() {
        if model.timeOff == nil { isTakingTimeOff = true } else { model.endTimeOff() }
    }

    private func days(_ days: [TrainingSetup.Day]) -> some View {
        ForEach(days) { day in
            if day.day.isRest {
                row(for: day)
            } else {
                NavigationLink(value: day.id) { row(for: day) }
            }
        }
        .onMove { move(days, from: $0, to: $1) }
        .onDelete { offsets in
            model.save { store in try offsets.forEach { try store.delete(days[$0].day) } }
        }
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

    /// With fixed weekdays the rest days are not on the screen. They stay where they are, at the end.
    private func move(_ days: [TrainingSetup.Day], from source: IndexSet, to destination: Int) {
        var shown = days.map(\.day)
        shown.move(fromOffsets: source, toOffset: destination)
        let hidden = model.setup.days.map(\.day).filter { day in !shown.contains { $0.id == day.id } }
        model.save { try $0.reorder(shown + hidden) }
    }
}

/// One weekday and what is trained on it.
private struct WeekdayRow: View {
    @Environment(AppModel.self) private var model
    let weekday: Int

    var body: some View {
        let day = model.setup.day(on: weekday)
        let isToday = weekday == AppModel.weekday(of: .now)
        Menu {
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
        } label: {
            HStack(spacing: 12) {
                Text(shortName).textStyle(.headline).frame(width: Metrics.iconWidth + 8, alignment: .leading)
                DayPlate(look: day == nil ? .rest : isToday && !model.isDoneForToday ? .today : .training).frame(width: 34)
                TwoLineLabel(
                    title: Text(day?.day.displayName ?? localized("Free")),
                    detail: day.map { Text(isToday ? "\($0.slots.count) exercises, today" : "\($0.slots.count) exercises") })
                Spacer(minLength: 0)
                Image(systemName: "chevron.up.chevron.down").textStyle(.caption).foregroundStyle(Palette.line)
            }
            .foregroundStyle(Palette.ink)
            .contentShape(.rect)
        }
        .accessibilityLabel(Text(verbatim: "\(name(.wide)): \(day?.day.displayName ?? localized("Free"))"))
        .accessibilityIdentifier("weekday-\(weekday)")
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
