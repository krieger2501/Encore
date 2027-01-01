import SwiftUI
import TrainingStore

/// The active plan, and from there every other one.
struct PlanView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model

        NavigationStack(path: $model.planPath) {
            PlanPage(plan: model.setup.plan)
                .navigationDestination(for: UUID.self) { id in
                    if let plan = model.setup.plans.first(where: { $0.id == id }) { PlanPage(plan: plan) } else { PlanDayView(dayID: id) }
                }
        }
    }
}

/// Which training comes when: one after the other, or on fixed weekdays. Every plan looks the same, and one that waits has a
/// button to switch to it.
private struct PlanPage: View {
    @Environment(AppModel.self) private var model
    /// `nil` before the first day of the first plan.
    let plan: TrainingSetup.Plan?
    @State private var isTakingTimeOff = false
    @State private var isChoosingPlan = false
    @State private var isSwitching = false
    @State private var isRenaming = false
    @State private var isDeleting = false
    @State private var name = ""

    private var days: [TrainingSetup.Day] { plan?.days ?? [] }
    private var hasFixedDays: Bool { plan?.hasFixedDays == true }
    private var isActive: Bool { plan?.plan.isActive != false }
    private var others: [TrainingSetup.Plan] { model.setup.plans.filter { !$0.plan.isActive } }

    var body: some View {
        List {
            Group {
                Section {} header: {
                    VStack(alignment: .leading, spacing: 16) {
                        title
                        if isActive, let next = model.setup.nextPlan { PlannedChange(next: next) }
                        SegmentBar(
                            options: [(false, localized("In order")), (true, localized("Fixed days"))],
                            selection: Binding { hasFixedDays } set: { useFixedDays($0) }
                        )
                        .disabled(days.allSatisfy(\.day.isRest))
                    }
                    .listHeader()
                }
                if let plan, hasFixedDays {
                    Section {
                        ForEach(0..<7, id: \.self) { WeekdayRow(plan: plan, weekday: $0) }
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
                    if !hasFixedDays {
                        Button("Add rest day", systemImage: "moon") {
                            model.save { try $0.add(PlanDay(planID: plan?.id, name: "", isRest: true)) }
                        }
                    }
                }
                .textStyle(.headline)
                if isActive { aroundTheActivePlan } else { deletion }
            }
            .listRowBackground(Palette.card)
        }
        .groundedList()
        // A change is chosen from the end of the page, and its answer stands on top.
        .id([plan?.id, isActive ? model.setup.nextPlan?.id : nil])
        .navigationTitle("Plan")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(removing: .title)
        .toolbar {
            if let plan, plan.hasExercises {
                ToolbarItem(placement: isActive ? .topBarLeading : .primaryAction) { SharePlanButton(planID: plan.id) }
            }
            // The week itself is changed with its arrows.
            if !hasFixedDays || !withoutWeekday.isEmpty {
                ToolbarItem(placement: .primaryAction) { EditToggle() }
            }
        }
        .safeAreaInset(edge: .bottom) {
            // Without an exercise there is nothing to switch to.
            if !isActive, plan?.hasExercises == true {
                Button("Switch to this plan") { isSwitching = true }
                    .buttonStyle(.primary)
                    .padding(.horizontal, Metrics.screenMargin)
                    .padding(.vertical, 12)
                    .background(Palette.ground)
            }
        }
        .fullScreenCover(isPresented: $isChoosingPlan) { ReadyPlanSheet() }
        .fullScreenCover(isPresented: $isTakingTimeOff) { TimeOffSheet() }
        .sheet(isPresented: $isSwitching) { if let plan { PlanChangeSheet(plan: plan) } }
        .alert("Rename plan", isPresented: $isRenaming) {
            TextField("Name", text: $name)
            Button("Cancel", role: .cancel) {}
            Button("Save", action: rename)
        }
    }

    // MARK: - Around the days

    /// Names only matter once there are several plans.
    @ViewBuilder
    private var title: some View {
        if let plan, model.setup.plans.count > 1 {
            Button {
                name = plan.displayName
                isRenaming = true
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 12) {
                        Text(plan.displayName).textStyle(.title).lineLimit(2).minimumScaleFactor(0.6)
                        Image(systemName: "pencil").textStyle(.headline)
                    }
                    Text(plan.summary).textStyle(.body).foregroundStyle(Palette.quiet)
                }
                .multilineTextAlignment(.leading)
                .foregroundStyle(Palette.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .accessibilityHint(Text("Rename"))
            .accessibilityIdentifier("plan-name")
        } else {
            PageTitle(title: Text(plan?.summary ?? localized("No plan yet")))
        }
    }

    @ViewBuilder
    private var aroundTheActivePlan: some View {
        if plan?.hasExercises == true {
            Section { PlanBalance() } header: { SectionTitle("Does everything get its turn?").listHeader() }
        }
        if !others.isEmpty {
            Section {
                ForEach(others) { other in
                    NavigationLink(value: other.id) { TwoLineLabel(title: Text(other.displayName), detail: Text(other.summary)) }
                        .accessibilityIdentifier("plan-\(other.displayName)")
                }
                takeAnother
            } header: {
                SectionTitle("More plans").listHeader()
            }
        }
        Section {
            if others.isEmpty { takeAnother }
            Button(action: takeTimeOff) {
                TwoLineLabel(
                    title: model.timeOff == nil ? Text("Take time off") : Text("I am back"),
                    detail: model.timeOff == nil ? Text("Holiday, ill, or no time") : Text("Ends your time off"))
            }
        }
    }

    private var takeAnother: some View {
        Button { isChoosingPlan = true } label: {
            TwoLineLabel(title: Text("Take another plan"), detail: Text("From us, from a friend or your own"))
        }
        .accessibilityIdentifier("another-plan")
    }

    private var deletion: some View {
        Section {
            Button("Delete plan", role: .destructive) { isDeleting = true }
                .textStyle(.headline)
                .foregroundStyle(Palette.danger)
                .confirmationDialog("Delete \(plan?.displayName ?? "")?", isPresented: $isDeleting, titleVisibility: .visible) {
                    Button("Delete plan", role: .destructive, action: deletePlan)
                } message: {
                    Text("Your workouts and weights stay.")
                }
        }
    }

    private func takeTimeOff() {
        if model.timeOff == nil { isTakingTimeOff = true } else { model.endTimeOff() }
    }

    private func rename() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let plan, !trimmed.isEmpty, trimmed != plan.displayName else { return }
        model.save { try $0.rename(plan.id, to: trimmed) }
    }

    private func deletePlan() {
        guard let plan else { return }
        model.planPath = []
        model.save { try $0.deletePlan(plan.id) }
    }

    // MARK: - Days

    /// All days in their order, rest days included.
    private var rhythm: some View {
        ForEach(days) { day in
            if day.day.isRest {
                row(for: day)
            } else {
                NavigationLink(value: day.id) { row(for: day) }
            }
        }
        .onMove(perform: move)
        .onDelete { delete($0, of: days) }
    }

    /// With fixed days: trainings that are not in the week.
    private var withoutWeekday: [TrainingSetup.Day] { days.filter { !$0.day.isRest && $0.day.weekdays == 0 } }

    private func useFixedDays(_ isOn: Bool) {
        if isActive { model.useFixedDays(isOn) } else if let plan { model.save { try $0.useFixedDays(isOn, in: plan.id) } }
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
        let number = days.count { !$0.day.isRest } + 1
        let day = PlanDay(planID: plan?.id, name: localized("Day \(number)"))
        if model.save({ try $0.add(day) }) { model.planPath.append(day.id) }
    }

    private func move(from source: IndexSet, to destination: Int) {
        var days = days.map(\.day)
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
    let plan: TrainingSetup.Plan
    let weekday: Int

    private var isToday: Bool { plan.plan.isActive && weekday == AppModel.weekday(of: .now) }

    var body: some View {
        let day = plan.day(on: weekday)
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
        HStack(spacing: 12) {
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
        ForEach(plan.days.filter { !$0.day.isRest }) { option in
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
        Button("Free") { assign(nil) }.disabled(day == nil || plan.perWeek == 1)
    }

    private func assign(_ day: TrainingSetup.Day?) {
        // What is moved now was not missed before.
        if plan.plan.isActive { model.fixedDaysSince = Calendar.current.startOfDay(for: .now) }
        model.save { try $0.assign(day?.day, to: weekday, in: plan.id) }
    }

    private var shortName: String { String(name(.abbreviated).prefix(AppLanguage.current == .german ? 2 : 3)) }

    private func name(_ width: Date.FormatStyle.Symbol.Weekday) -> String {
        let calendar = Calendar.current
        let date = calendar.date(byAdding: .day, value: weekday - AppModel.weekday(of: .now), to: .now) ?? .now
        return date.formatted(.dateTime.weekday(width).locale(AppLanguage.current.locale))
    }
}
