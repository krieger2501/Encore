import CrewKit
import SwiftUI
import TrainingStore

/// The plan of somebody in the crew, or the own one as the others see it.
struct CrewPlanView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let crew: Crew
    let member: Crew.Member
    @State private var plan: SharedPlan?
    /// From a newer version of the app, or broken on the way.
    @State private var isUnreadable = false

    private var isMine: Bool { member.id == crew.me }

    var body: some View {
        Group {
            if let plan {
                ReceivedPlanView(
                    plan: plan, title: isMine ? Text("Your shared plan") : Text("The plan of \(member.name)"),
                    onStopSharing: isMine ? { Task { if await model.crew.unsharePlan(from: crew) { dismiss() } } } : nil)
            } else {
                VStack(alignment: .leading, spacing: 16) {
                    CloseButton { dismiss() }
                    if isUnreadable {
                        Hint(text: Text("This plan comes from a newer version of Encore."))
                    } else if let failure = model.crew.failure {
                        Hint(text: Text(failure))
                    } else {
                        ProgressView().frame(maxWidth: .infinity)
                    }
                    Spacer()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Metrics.screenMargin)
                .background(Palette.ground)
            }
        }
        .task {
            guard let received = await model.crew.plan(of: member, in: crew) else { return }
            plan = SharedPlan(received)
            isUnreadable = plan == nil
        }
    }
}

/// What the button on the plan page offers: every crew, and a file for everybody else.
struct SharePlanMenu: View {
    @Environment(AppModel.self) private var model
    let plan: SharedPlan
    let file: PlanFile
    @State private var chosen: Crew?

    var body: some View {
        Menu {
            ForEach(model.crewsForPlans) { crew in
                Button { chosen = crew } label: {
                    if crew.plan(of: crew.me) == nil { Text("Share with \(crew.name)") } else { Text("Share with \(crew.name) again") }
                }
            }
            Divider()
            ShareLink(item: file, preview: SharePreview(file.name)) { Text("Send as a file") }
        } label: {
            Image(systemName: "square.and.arrow.up")
        }
        .confirmationDialog(
            "Share your plan?", isPresented: Binding { chosen != nil } set: { if !$0 { chosen = nil } }, titleVisibility: .visible,
            presenting: chosen
        ) { crew in
            Button("Share with \(crew.name)") { Task { await model.sharePlan(plan, with: crew) } }
        } message: { _ in
            plan.exercises.isEmpty
                ? Text("The crew sees days, exercises, sets and repetitions. Never your weights.")
                : Text("The crew sees days, exercises, sets and repetitions. Never your weights. Exercises you added yourself are left out.")
        }
    }
}

extension AppModel {
    /// Crews whose server knows plans.
    var crewsForPlans: [Crew] { settings.showsCrew && crew.isAvailable ? crew.crews.filter { $0.plans != nil } : [] }

    /// Afterwards the crew shows it on top of its news.
    func sharePlan(_ plan: SharedPlan, with crew: Crew) async {
        guard let plan = plan.withoutOwnExercises() else {
            failure = localized("Your plan only has exercises you added yourself. Send it as a file.")
            return
        }
        if await self.crew.share(CrewPlan(plan), with: crew) {
            (self.crew.pickedID, tab) = (crew.id, .crew)
        } else {
            failure = self.crew.failure
        }
    }
}

extension CrewPlan {
    init(_ plan: SharedPlan) {
        self.init(days: plan.days.map { day in
            Day(
                name: day.name, isRest: day.isRest, weekdays: day.weekdays,
                slots: day.slots.map {
                    Slot(
                        exerciseID: $0.exerciseID, sets: $0.sets, minReps: $0.minReps, maxReps: $0.maxReps,
                        pairsWithNext: $0.pairsWithNext)
                })
        })
    }
}

extension SharedPlan {
    /// `nil` if something in it makes no sense, like an exercise this version does not know.
    init?(_ plan: CrewPlan) {
        self.init(days: plan.days.map { day in
            Day(
                name: day.name, isRest: day.isRest, weekdays: day.weekdays,
                slots: day.slots.map {
                    Slot(
                        exerciseID: $0.exerciseID, sets: $0.sets, minReps: $0.minReps, maxReps: $0.maxReps,
                        pairsWithNext: $0.pairsWithNext)
                })
        })
        guard isValid else { return nil }
    }
}
