import CrewKit
import SwiftUI
import TrainingCore

/// The crew tab: an invitation to start one, or everything about the picked crew.
struct CrewView: View {
    fileprivate enum Page: Hashable {
        case settings(UUID)
        case gym(Crew.Gym, crew: UUID)
    }

    @Environment(AppModel.self) private var model
    @State private var isCreating = false
    @State private var isJoining = false
    @State private var result: Crew?

    var body: some View {
        NavigationStack {
            Group {
                if let crew = model.crew.current {
                    CrewPage(crew: crew, onCreate: { isCreating = true }, onJoin: { isJoining = true })
                } else {
                    CrewWelcome(onCreate: { isCreating = true }, onJoin: { isJoining = true })
                }
            }
            .background(Palette.ground)
            .toolbarVisibility(.hidden, for: .navigationBar)
            .navigationDestination(for: Page.self) { page in
                switch page {
                case .settings(let id): CrewSettings(crewID: id)
                case .gym(let gym, let id): SharedGymView(gym: gym, crewID: id)
                }
            }
        }
        .task(id: model.crew.current?.id) {
            model.crew.failure = nil
            showResult()
            await model.crew.sync()
            showResult()
        }
        .onChange(of: model.crew.invitedCode, initial: true) { _, code in
            guard code != nil else { return }
            (isCreating, result) = (false, nil)
            isJoining = true
        }
        .fullScreenCover(isPresented: $isCreating) { CrewCreator() }
        .fullScreenCover(isPresented: $isJoining) { CrewJoiner() }
        .fullScreenCover(item: $result) { crew in
            CrewWeekResult(crew: crew) { result = nil }
        }
    }

    private func showResult() {
        guard let crew = model.crew.current, model.crew.hasNewResult(crew), !isCreating, !isJoining,
            model.crew.invitedCode == nil
        else { return }
        model.crew.markWeekSeen(crew.id)
        result = crew
    }
}

/// What a crew is, for people without one.
private struct CrewWelcome: View {
    let onCreate: () -> Void
    let onJoin: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Together it is more fun")
                        .textStyle(.display)
                        .lineLimit(3)
                        .minimumScaleFactor(0.6)
                        .accessibilityAddTraits(.isHeader)
                    Text("A crew is your people, not a network. Only those with the code get in.")
                        .textStyle(.body)
                        .foregroundStyle(Palette.quiet)
                }
                CrewBar().padding(.horizontal, -Metrics.screenMargin)
                VStack(alignment: .leading, spacing: 16) {
                    point(3, "A weekly duel against yourself", "Even somebody who just started can win")
                    point(2, "Share machines", "One sets up the gym, everybody has it")
                    point(1, "You decide per crew", "Weights and body data always stay with you")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Metrics.screenMargin)
        }
        .foregroundStyle(Palette.ink)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 8) {
                Button("Start a crew", action: onCreate).buttonStyle(.primary)
                Button("I have a code", action: onJoin).buttonStyle(.outlined)
            }
            .padding(.horizontal, Metrics.screenMargin)
            .padding(.vertical, 12)
            .background(Palette.ground)
        }
    }

    private func point(_ plates: Int, _ title: LocalizedStringKey, _ detail: LocalizedStringKey) -> some View {
        HStack(spacing: 16) {
            PlateStack(plates: plates, height: 8).frame(width: 34)
            TwoLineLabel(title: Text(title), detail: Text(detail))
        }
        .accessibilityElement(children: .combine)
    }
}

/// A bar that everybody has put a plate on. The yellow one is the place that is free.
private struct CrewBar: View {
    var body: some View {
        HStack(spacing: 4) {
            Spacer().frame(width: 44)
            RoundedRectangle(cornerRadius: Metrics.Radius.plate).fill(Palette.ink).frame(width: 12, height: 46)
            plate(Palette.ink, 132)
            plate(Palette.card, 108)
            plate(Palette.card, 84)
            plate(Palette.pin, 96)
            Spacer(minLength: 0)
        }
        .frame(height: 140)
        .background { Rectangle().fill(Palette.ink).frame(height: 12) }
        .accessibilityHidden(true)
    }

    private func plate(_ color: Color, _ height: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: Metrics.Radius.plate * 2)
        return shape.fill(color)
            .overlay { shape.strokeBorder(Palette.ink, lineWidth: Metrics.selectionLine) }
            .frame(width: 40, height: height)
    }
}

// MARK: - One crew

private struct CrewPage: View {
    @Environment(AppModel.self) private var model
    let crew: Crew
    let onCreate: () -> Void
    let onJoin: () -> Void
    @State private var isInviting = false
    @State private var isExplaining = false
    @State private var shownPlan: Crew.Member?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                switcher
                if let failure = model.crew.failure {
                    Hint(text: Text(failure))
                } else if model.crew.isOffline {
                    Hint(text: Text("No connection. This is how it was last time."))
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text(headline).textStyle(.title).accessibilityAddTraits(.isHeader)
                    if crew.myself?.shares == .fitting(hasDuel: false, hasGoal: false) {
                        Text("This crew only sees on which days you trained.").textStyle(.body).foregroundStyle(Palette.quiet)
                    }
                }
                if crew.members.count == 1 {
                    Button("Invite people") { isInviting = true }.buttonStyle(.primary)
                } else if crew.hasDuel {
                    duel
                } else if !crew.hasGoal || crew.members.contains(where: { $0.days != nil }) {
                    CrewDays(crew: crew)
                }
                if crew.hasGoal { CrewGoalCard(crew: crew) }
                if model.crew.asksAboutNotices(crew) { NoticeQuestion(crew: crew) }
                if !news.isEmpty { newsSection }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Metrics.screenMargin)
        }
        .foregroundStyle(Palette.ink)
        .refreshable { await model.crew.sync() }
        .fullScreenCover(isPresented: $isInviting) { CrewInvite(crewID: crew.id) { isInviting = false } }
        .sheet(isPresented: $isExplaining) { CrewDuelRules() }
        .sheet(item: $shownPlan) { CrewPlanView(crew: crew, member: $0) }
    }

    /// The columns and the line below them open the rules. The columns can scroll, so they are not part of the button.
    private var duel: some View {
        VStack(alignment: .leading, spacing: 12) {
            CrewDuel(crew: crew).contentShape(.rect).onTapGesture(perform: explain)
            Button(action: explain) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        if model.crew.showsDuelHint { Text("Every planned workout brings plates.") }
                        Text(verbatim: [timeLeft, platesLeft].compactMap(\.self).joined(separator: " ")).foregroundStyle(Palette.quiet)
                    }
                    .textStyle(.body)
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    InfoMark()
                }
                .frame(minHeight: Metrics.Height.touch)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("How plates work"))
            .accessibilityIdentifier("duel-rules")
        }
        .onAppear { model.crew.markDuelSeen() }
    }

    private func explain() {
        isExplaining = true
        model.crew.markDuelRulesRead()
    }

    private var switcher: some View {
        HStack(spacing: 8) {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(model.crew.crews) { other in
                        ChipButton(title: Text(other.name), isOn: other.id == crew.id) { model.crew.pickedID = other.id }
                    }
                    Menu {
                        Button("Start a crew", systemImage: "plus", action: onCreate)
                        Button("I have a code", systemImage: "number", action: onJoin)
                    } label: {
                        Image(systemName: "plus").chip()
                    }
                    .accessibilityLabel(Text("New crew"))
                }
            }
            .scrollIndicators(.hidden)
            NavigationLink(value: CrewView.Page.settings(crew.id)) {
                Image(systemName: "slider.horizontal.3").chip()
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Crew settings"))
        }
    }

    // MARK: - Texts

    private var headline: LocalizedStringKey {
        if crew.members.count == 1 { return "You are the first one here" }
        guard crew.hasDuel else {
            if crew.hasGoal { return "\(tonnesLabel(Double(crew.kilograms))) moved together" }
            let active = crew.members.count { $0.days?.isEmpty == false }
            return active == 0 ? "Nobody has trained this week yet" : "\(active) of \(crew.members.count) were active this week"
        }
        let ranking = crew.ranking().filter { !$0.isAway }
        guard ranking.count > 1 else { return "The week is wide open" }
        let (first, second) = (ranking[0].plates ?? 0, ranking[1].plates ?? 0)
        if first == 0 { return "The week is wide open" }
        if first == second { return "Neck and neck at the top" }
        return ranking[0].id == crew.me ? "You are \(first - second) plates ahead" : "\(ranking[0].name) is \(first - second) plates ahead"
    }

    private var timeLeft: String {
        let calendar = Calendar.crew
        let passed = calendar.dateComponents([.day], from: calendar.monday(of: .now), to: calendar.startOfDay(for: .now)).day ?? 0
        return passed >= 6 ? localized("Today is the last day.") : localized("\(6 - passed) days left.")
    }

    /// What I can still get this week, whatever the plan looks like.
    private var platesLeft: String? {
        guard let me = crew.members.first(where: { $0.id == crew.me }), !me.isAway else { return nil }
        let left = CrewScore.plates - (me.plates ?? 0)
        return left > 0 ? localized("\(left) plates are still open for you.") : localized("You have all of yours.")
    }

    // MARK: - News

    /// Only what this version of the app can put into words.
    private var news: [Crew.Event] {
        crew.events.filter { event in crew.members.contains { $0.id == event.member } && title(of: event) != nil }
    }

    private var newsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("News").textStyle(.section).accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(news.prefix(8)) { event in
                    if event.id != news.first?.id { Divider() }
                    row(event)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .card()
        }
    }

    private func row(_ event: Crew.Event) -> some View {
        HStack(spacing: 12) {
            switch event.kind {
            case "medal": Disc(value: "\(event.value ?? 0)", isEarned: true, size: 44)
            case "goal": DoneDisc()
            default: Avatar(name: name(of: event), isMe: event.member == crew.me)
            }
            TwoLineLabel(title: Text(title(of: event) ?? ""), detail: Text(detail(of: event)))
            Spacer(minLength: 0)
            if event.kind == "plan" {
                Button { shownPlan = crew.members.first { $0.id == event.member } } label: { Text("Look").smallAction() }
                    .accessibilityIdentifier("crew-plan")
            } else if event.member != crew.me {
                if let gym = gym(of: event) {
                    NavigationLink(value: CrewView.Page.gym(gym, crew: crew.id)) { Text("Look").smallAction() }
                } else {
                    Button { Task { await model.crew.cheer(event, in: crew) } } label: {
                        Text(event.cheered ? "Cheered" : "Cheer").smallAction(isOn: event.cheered)
                    }
                    .sensoryFeedback(.impact, trigger: event.cheered)
                }
            }
        }
        .buttonStyle(.plain)
        .padding(.vertical, 12)
    }

    private func name(of event: Crew.Event) -> String {
        crew.members.first { $0.id == event.member }?.name ?? ""
    }

    private func gym(of event: Crew.Event) -> Crew.Gym? {
        event.kind == "gym" ? crew.gyms.first { $0.id.uuidString.lowercased() == event.subject?.lowercased() } : nil
    }

    private func title(of event: Crew.Event) -> String? {
        let isMe = event.member == crew.me
        let name = name(of: event)
        switch event.kind {
        case "joined": return isMe ? localized("You are in") : localized("\(name) is in")
        case "goal": return isMe ? localized("You reached a goal") : localized("\(name) reached a goal")
        case "gym":
            guard gym(of: event) != nil else { return nil }
            return isMe ? localized("You share a gym") : localized("\(name) shares a gym")
        case "plan":
            guard crew.plan(of: event.member) != nil else { return nil }
            return isMe ? localized("You share your plan") : localized("\(name) shares a plan")
        case "medal":
            let value = event.value ?? 0
            switch event.subject {
            case "workouts": return isMe ? localized("You have \(value) workouts") : localized("\(name) has \(value) workouts")
            case "weeksInARow":
                return isMe ? localized("You kept going for \(value) weeks") : localized("\(name) kept going for \(value) weeks")
            case "tonnes": return isMe ? localized("You moved \(value) tonnes") : localized("\(name) moved \(value) tonnes")
            default: return nil
            }
        default: return nil
        }
    }

    private func detail(of event: Crew.Event) -> String {
        if event.member == crew.me, event.cheers > 0 { return localized("\(event.cheers) people cheer for you") }
        if let gym = gym(of: event) { return "\(gym.name), \(localized("\(gym.machineCount) machines"))" }
        let day = switch AppModel.days(since: event.at) {
        case 0: localized("Today")
        case 1: localized("Yesterday")
        default: event.at.shortDay
        }
        if event.kind == "plan", let plan = crew.plan(of: event.member) {
            return "\(localized("\(plan.trainings) trainings")), \(day.lowercasedFirst)"
        }
        guard event.kind == "goal", let exercise = event.subject else { return day }
        return "\(exerciseName(exercise)), \(day.lowercasedFirst)"
    }
}
