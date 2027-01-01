import SwiftUI
import TrainingCore
import TrainingStore
import UniformTypeIdentifiers

extension UTType {
    /// Declared in `Encore-Info.plist`, so a tap on such a file opens Encore.
    nonisolated static let encorePlan = UTType(exportedAs: "com.krieger2501.encore.plan")
}

/// The plan as a file. It is only written when somebody really sends it.
struct PlanFile: Transferable {
    let plan: SharedPlan
    let name: String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .encorePlan) { try $0.plan.data() }
            .suggestedFileName { "\($0.name).encoreplan" }
    }
}

/// Sends the plan over any app, without a server. With a crew it can go there as well.
struct SharePlanButton: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let plan = model.read({ try $0.sharedPlan() }) ?? nil {
            let file = PlanFile(plan: plan, name: localized("Training plan"))
            Group {
                if model.crewsForPlans.isEmpty {
                    ShareLink(item: file, preview: SharePreview(file.name)) { Image(systemName: "square.and.arrow.up") }
                } else {
                    SharePlanMenu(plan: plan, file: file)
                }
            }
            .accessibilityLabel(Text("Share the plan"))
            .accessibilityIdentifier("share-plan")
        }
    }
}

extension AppModel {
    /// Shows a plan before it replaces anything.
    func openPlan(at url: URL) {
        // Two screens cannot open at once. A running workout just waits.
        isTraining = false
        if let plan = readPlan(at: url) { receivedPlan = plan } else { failure = Self.notAPlan }
    }

    static var notAPlan: String { localized("This file is not a plan from Encore, or it comes from a newer version.") }

    /// `nil` if the file is something else.
    func readPlan(at url: URL) -> ReceivedPlan? {
        let hasAccess = url.startAccessingSecurityScopedResource()
        defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }
        do {
            // Only files, and none that is far too large for a plan.
            guard url.isFileURL, try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0 < 1_000_000 else {
                throw TrainingStoreError.notAPlan
            }
            return ReceivedPlan(plan: try SharedPlan(from: Data(contentsOf: url)))
        } catch {
            return nil
        }
    }
}

struct ReceivedPlan: Identifiable {
    let id = UUID()
    let plan: SharedPlan
}

/// A plan from somebody else: what is in it, and what happens to the own one.
struct ReceivedPlanView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let plan: SharedPlan
    /// Closes what it was opened from as well.
    var onUse: (() -> Void)?
    var title = Text("A plan for you")
    /// Set for the own plan in a crew: it can only be taken back.
    var onStopSharing: (() -> Void)?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                CloseButton(kind: onStopSharing == nil ? .cancel : .done) { dismiss() }
                PageTitle(title: title, detail: Text(summary))
                VStack(spacing: 8) {
                    ForEach(Array(plan.days.enumerated().filter { !$0.element.isRest }), id: \.offset) { _, day in card(day) }
                }
                if onStopSharing == nil, model.setup.days.contains(where: { !$0.slots.isEmpty }) {
                    ReplacesPlanNote(detail: Text("Your history, gyms and machines stay. The file has no weights in it."))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Metrics.screenMargin)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) {
            Group {
                if let onStopSharing {
                    Button("Stop sharing", role: .destructive, action: onStopSharing).buttonStyle(.danger)
                } else {
                    Button("Use this plan") {
                        if model.save({ try $0.use(plan) }) {
                            model.planReplaced()
                            if let onUse { onUse() } else { dismiss() }
                        }
                    }
                    .buttonStyle(.primary)
                }
            }
            .padding(.horizontal, Metrics.screenMargin)
            .padding(.vertical, 12)
            .background(Palette.ground)
        }
        .foregroundStyle(Palette.ink)
        .background(Palette.ground)
    }

    private var summary: String {
        let training = plan.days.filter { !$0.isRest }
        return localized("\(training.count) trainings with \(training.reduce(0) { $0 + $1.slots.count }) exercises")
    }

    private func card(_ day: SharedPlan.Day) -> some View {
        HStack(spacing: 12) {
            DayFigure(exerciseIDs: day.slots.map(\.exerciseID))
                .frame(height: Metrics.Height.stepper)
            TwoLineLabel(title: Text(PlanDay(name: day.name).displayName), detail: Text(names(in: day)))
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .card()
        .accessibilityElement(children: .combine)
    }

    /// An exercise that only the sender has is not in the catalog yet.
    private func names(in day: SharedPlan.Day) -> String {
        day.slots.map { slot in plan.exercises.first { $0.id == slot.exerciseID }?.name ?? exerciseName(slot.exerciseID) }
            .formatted(.list(type: .and).locale(AppLanguage.current.locale))
    }
}
