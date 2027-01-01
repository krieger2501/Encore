import CrewKit
import SwiftUI

/// What this crew sees of you, who is in it, and the way out.
struct CrewSettings: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let crewID: UUID

    @State private var isInviting = false
    @State private var isLeaving = false
    @State private var isRenamingMe = false
    @State private var isRenamingCrew = false
    @State private var newName = ""
    @State private var removed: Crew.Member?

    private var crew: Crew? { model.crew.crews.first { $0.id == crewID } }

    var body: some View {
        ScrollView {
            if let crew, let me = crew.myself, let shares = me.shares {
                VStack(alignment: .leading, spacing: 24) {
                    Text(crew.name).textStyle(.title).accessibilityAddTraits(.isHeader)
                    if let failure = model.crew.failure { Hint(text: Text(failure)) }
                    group("What others see of you") {
                        // Only what does something in this crew. The server ignores the others.
                        if crew.hasDuel {
                            toggle("Your plates", "In the weekly duel, without weights", share(\.plates, me, shares, crew))
                            Divider()
                        }
                        if crew.hasGoal {
                            toggle("Moved tonnes", "Only as a sum of the whole crew", share(\.weight, me, shares, crew))
                            Divider()
                        }
                        toggle("Goals and plates", "For example 100 workouts", share(\.medals, me, shares, crew))
                        if !crew.hasDuel {
                            Divider()
                            toggle("Training days", "On which days you were there", share(\.days, me, shares, crew))
                        }
                    }
                    if model.crew.offersNotices(crew) {
                        toggle(
                            "Notices", crew.hasDuel ? "Cheers, and the duel on Sundays" : "When somebody cheers for you.",
                            Binding { crew.notices == true } set: { isOn in
                                Task { await model.crew.setNotices(isOn, in: crew) }
                            }
                        )
                        .padding(.horizontal, 16)
                        .card()
                    }
                    if me.isOwner {
                        group("Counts for the whole crew") {
                            toggle("Weekly duel", nil, Binding { crew.hasDuel } set: { change(crew, hasDuel: $0) })
                            Divider()
                            toggle("Common goal", nil, Binding { crew.hasGoal } set: { change(crew, hasGoal: $0) })
                            Divider()
                            row(Text("Rename the crew"), nil) {
                                newName = crew.name
                                isRenamingCrew = true
                            }
                        }
                    }
                    group("People") {
                        ForEach(crew.members) { member in
                            if member.id != crew.members.first?.id { Divider() }
                            person(member, crew, canRemove: me.isOwner)
                        }
                    }
                    VStack(spacing: 8) {
                        Button("Invite people") { isInviting = true }.buttonStyle(.quiet)
                        Button("Leave the crew", role: .destructive) { isLeaving = true }
                            .buttonStyle(.danger)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Metrics.screenMargin)
                .disabled(model.crew.isWorking)
            }
        }
        .background(Palette.ground)
        .foregroundStyle(Palette.ink)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarVisibility(.visible, for: .navigationBar)
        .onAppear { model.crew.failure = nil }
        .fullScreenCover(isPresented: $isInviting) { CrewInvite(crewID: crewID) { isInviting = false } }
        .alert("Your name here", isPresented: $isRenamingMe) {
            TextField("Name", text: $newName)
            Button("Save", action: renameMe)
            Button("Cancel", role: .cancel) {}
        }
        .alert("Name of the crew", isPresented: $isRenamingCrew) {
            TextField("Name", text: $newName)
            Button("Save") { if let crew { change(crew, name: newName.trimmed) } }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Leave the crew?", isPresented: $isLeaving, titleVisibility: .visible) {
            Button("Leave the crew", role: .destructive) {
                Task { if let crew, await model.crew.leave(crew) { dismiss() } }
            }
        } message: {
            Text("Everything the crew knows about you is deleted. Your workouts stay on your iPhone.")
        }
        .confirmationDialog(
            "Remove from the crew?", isPresented: Binding { removed != nil } set: { if !$0 { removed = nil } },
            titleVisibility: .visible, presenting: removed
        ) { member in
            Button("Remove \(member.name)", role: .destructive) {
                Task { if let crew { await model.crew.remove(member, from: crew) } }
            }
        }
    }

    // MARK: - Parts

    private func group(_ title: LocalizedStringKey, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).textStyle(.section).accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) { content() }.padding(.horizontal, 16).card()
        }
    }

    private func toggle(_ title: LocalizedStringKey, _ detail: LocalizedStringKey?, _ isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) { TwoLineLabel(title: Text(title), detail: detail.map { Text($0) }) }
            .padding(.vertical, 8)
            .frame(minHeight: Metrics.Height.row)
    }

    private func row(_ title: Text, _ detail: Text?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                TwoLineLabel(title: title, detail: detail)
                Spacer(minLength: 0)
                Chevron()
            }
            .padding(.vertical, 8)
            .frame(minHeight: Metrics.Height.row)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func person(_ member: Crew.Member, _ crew: Crew, canRemove: Bool) -> some View {
        if member.id == crew.me {
            row(Text("You"), Text("Called \(member.name) here")) {
                newName = member.name
                isRenamingMe = true
            }
        } else if canRemove {
            Menu {
                Button("Remove from the crew", systemImage: "person.badge.minus", role: .destructive) { removed = member }
            } label: {
                HStack(spacing: 12) {
                    TwoLineLabel(title: Text(member.name), detail: nil)
                    Spacer(minLength: 0)
                    Image(systemName: "ellipsis").textStyle(.caption).foregroundStyle(Palette.line)
                }
                .padding(.vertical, 8)
                .frame(minHeight: Metrics.Height.row)
                .contentShape(.rect)
            }
        } else {
            TwoLineLabel(title: Text(member.name), detail: member.isOwner ? Text("Looks after the crew") : nil)
                .frame(maxWidth: .infinity, minHeight: Metrics.Height.row, alignment: .leading)
        }
    }

    // MARK: - Changes

    private func share(
        _ part: WritableKeyPath<CrewShares, Bool>, _ me: Crew.Member, _ shares: CrewShares, _ crew: Crew
    ) -> Binding<Bool> {
        Binding { shares[keyPath: part] } set: { isOn in
            var new = shares
            new[keyPath: part] = isOn
            Task { await model.crew.changeMe(in: crew, name: me.name, shares: new) }
        }
    }

    private func change(_ crew: Crew, name: String? = nil, hasDuel: Bool? = nil, hasGoal: Bool? = nil) {
        let name = name ?? crew.name
        guard !name.isEmpty else { return }
        Task {
            await model.crew.change(
                crew, name: String(name.prefix(24)), hasDuel: hasDuel ?? crew.hasDuel, hasGoal: hasGoal ?? crew.hasGoal)
        }
    }

    private func renameMe() {
        guard let crew, let shares = crew.myself?.shares, !newName.trimmed.isEmpty else { return }
        Task { await model.crew.changeMe(in: crew, name: String(newName.trimmed.prefix(24)), shares: shares) }
    }
}
