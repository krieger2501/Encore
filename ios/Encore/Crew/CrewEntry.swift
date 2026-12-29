import CrewKit
import SwiftUI

/// Names a new crew and picks what it does. Ends with the code for the others.
struct CrewCreator: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var myName = ""
    @State private var hasDuel = true
    @State private var hasGoal = true
    @State private var newCrew: UUID?

    var body: some View {
        if let newCrew {
            CrewInvite(crewID: newCrew) { dismiss() }
        } else {
            CrewStep(onCancel: { dismiss() }) {
                Text("New crew").textStyle(.title).accessibilityAddTraits(.isHeader)
                VStack(spacing: 12) {
                    CrewField(title: "Name of the crew", prompt: "Basement crew", text: $name)
                    CrewField(title: "Your name here", prompt: "Name", text: $myName)
                }
                VStack(alignment: .leading, spacing: 12) {
                    Text("What do you do together?").textStyle(.section).accessibilityAddTraits(.isHeader)
                    VStack(spacing: 8) {
                        CrewKindCards(hasDuel: $hasDuel, hasGoal: $hasGoal)
                    }
                    Hint(text: Text("Both together works too. You can change it later."))
                }
            } action: {
                CrewAction(title: "Start the crew", isEnabled: !name.trimmed.isEmpty && !myName.trimmed.isEmpty) {
                    guard await model.crew.create(
                        name: name.trimmed, hasDuel: hasDuel, hasGoal: hasGoal, myName: myName.trimmed)
                    else { return }
                    newCrew = model.crew.current?.id
                }
            }
            .onAppear { myName = model.crew.lastName }
        }
    }
}

/// Duel and goal can be combined, only being there is the choice without both.
struct CrewKindCards: View {
    @Binding var hasDuel: Bool
    @Binding var hasGoal: Bool

    var body: some View {
        card("Weekly duel", "Everybody against their own last time", hasDuel) { duel } action: { hasDuel.toggle() }
        card("Common goal", "Move something heavy together", hasGoal) { goal } action: { hasGoal.toggle() }
        card("Just being there", "See who trained, without points", !hasDuel && !hasGoal) { days } action: {
            (hasDuel, hasGoal) = (false, false)
        }
    }

    private func card(
        _ title: LocalizedStringKey, _ detail: LocalizedStringKey, _ isOn: Bool, @ViewBuilder picture: () -> some View,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 16) {
                picture().frame(width: 56).accessibilityHidden(true)
                TwoLineLabel(title: Text(title), detail: Text(detail)).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(16)
            .card()
            .overlay {
                RoundedRectangle(cornerRadius: Metrics.Radius.card)
                    .strokeBorder(isOn ? Palette.ink : .clear, lineWidth: Metrics.selectionLine)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var duel: some View {
        HStack(alignment: .bottom, spacing: 4) {
            PlateStack(plates: 5, height: 7, color: Palette.darkSteel)
            PlateStack(plates: 4, height: 7)
            PlateStack(plates: 2, height: 7, color: Palette.darkSteel)
        }
    }

    private var goal: some View {
        HStack(spacing: 2) {
            ForEach(0..<7, id: \.self) { square(isFull: $0 < 5).frame(height: 16) }
        }
    }

    private var days: some View {
        VStack(spacing: 4) {
            ForEach(0..<2, id: \.self) { row in
                HStack(spacing: 4) {
                    ForEach(0..<4, id: \.self) { square(isFull: [0, 1, 3, 6].contains(row * 4 + $0)).frame(height: 11) }
                }
            }
        }
    }

    private func square(isFull: Bool) -> some View {
        RoundedRectangle(cornerRadius: Metrics.Radius.plate / 2).fill(isFull ? Palette.ink : Palette.steel)
    }
}

/// The code for others, and who is there already.
struct CrewInvite: View {
    @Environment(AppModel.self) private var model
    let crewID: UUID
    let onClose: () -> Void

    var body: some View {
        if let crew = model.crew.crews.first(where: { $0.id == crewID }) {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        Button("Done", action: onClose)
                            .buttonStyle(ChipStyle())
                            .frame(maxWidth: .infinity, alignment: .trailing)
                        Text("Bring your people in")
                            .textStyle(.display)
                            .lineLimit(2)
                            .minimumScaleFactor(0.5)
                            .accessibilityAddTraits(.isHeader)
                        codeCard(crew)
                        Text("The code works for seven days and up to twelve people. A new one replaces it at any time.")
                            .textStyle(.body)
                            .foregroundStyle(Palette.quiet)
                        VStack(spacing: 8) {
                            ForEach(crew.members) { member in
                                HStack(spacing: 12) {
                                    Avatar(name: member.name, isMe: member.id == crew.me)
                                    TwoLineLabel(title: Text(member.name), detail: member.isOwner ? Text("Looks after the crew") : nil)
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                                .card()
                            }
                            ForEach(crew.members.count..<max(3, crew.members.count), id: \.self) { _ in freePlace }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(Metrics.screenMargin)
                }
                if let failure = model.crew.failure {
                    Text(failure).textStyle(.headline).padding(.horizontal, Metrics.screenMargin)
                }
                Group {
                    if let code = crew.code {
                        ShareLink(item: localized("Join my crew \(crew.name) in Encore. The code is \(code.text).")) {
                            Text("Send the invitation")
                        }
                    } else {
                        Button("Make a new code") { Task { await model.crew.renewCode(of: crew) } }
                    }
                }
                .buttonStyle(.primary)
                .padding(.horizontal, Metrics.screenMargin)
                .padding(.vertical, 12)
            }
            .background(Palette.ground)
            .foregroundStyle(Palette.ink)
        }
    }

    private func codeCard(_ crew: Crew) -> some View {
        VStack(spacing: 8) {
            Text("Code for \(crew.name)").textStyle(.caption).foregroundStyle(Palette.steel)
            Text(crew.code?.text.replacing("-", with: " ") ?? localized("Expired"))
                .textStyle(.numberLarge)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .textSelection(.enabled)
            if crew.code != nil {
                Button("Replace the code") { Task { await model.crew.renewCode(of: crew) } }
                    .textStyle(.headline)
                    .foregroundStyle(Palette.steel)
                    .frame(minHeight: Metrics.Height.touch)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 16)
        .padding(.top, 24)
        .padding(.bottom, 12)
        .background(Palette.ink, in: .rect(cornerRadius: Metrics.Radius.card))
        .foregroundStyle(Palette.card)
    }

    private var freePlace: some View {
        Text("Free place")
            .textStyle(.body)
            .foregroundStyle(Palette.quiet)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: Metrics.Height.row, alignment: .leading)
            .overlay {
                RoundedRectangle(cornerRadius: Metrics.Radius.card)
                    .strokeBorder(Palette.darkSteel, style: StrokeStyle(lineWidth: 2, dash: [6, 6]))
            }
            .accessibilityHidden(true)
    }
}

/// Asks for the code, then shows who is there and what they will see.
struct CrewJoiner: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var code = ""
    @State private var myName = ""
    @State private var invitation: Invitation?
    @FocusState private var isTyping: Bool

    var body: some View {
        CrewStep(onCancel: { dismiss() }) {
            if let invitation { overview(invitation) } else { codeEntry }
        } action: {
            if let invitation {
                CrewAction(title: "Join", isEnabled: !myName.trimmed.isEmpty) {
                    if await model.crew.join(invitation, code: code.trimmed, myName: myName.trimmed) { dismiss() }
                }
            } else {
                CrewAction(title: "Continue", isEnabled: code.trimmed.count >= 6) {
                    invitation = await model.crew.invitation(code: code.trimmed)
                }
            }
        }
        .onAppear { myName = model.crew.lastName }
    }

    @ViewBuilder
    private var codeEntry: some View {
        StepHeader(title: "What is the code?", text: "Somebody from the crew sees it under “Invite people”.")
        TextField("HANTEL 482719", text: $code)
            .textStyle(.numberTitle)
            .textInputAutocapitalization(.characters)
            .autocorrectionDisabled()
            .focused($isTyping)
            .accessibilityLabel(Text("Code"))
            .padding(16)
            .card()
            .onAppear { isTyping = true }
    }

    @ViewBuilder
    private func overview(_ invitation: Invitation) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(invitation.name).textStyle(.title).accessibilityAddTraits(.isHeader)
            let names = invitation.members.formatted(.list(type: .and).locale(AppLanguage.current.locale))
            Text("Already there: \(names)").textStyle(.body).foregroundStyle(Palette.quiet)
            HStack(spacing: 8) { ForEach(invitation.members.prefix(6), id: \.self) { Avatar(name: $0) } }
        }
        CrewField(title: "Your name here", prompt: "Name", text: $myName)
        VStack(alignment: .leading, spacing: 12) {
            Text("What the others see").textStyle(.section).accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 0) {
                let points = visible(invitation)
                ForEach(points.indices, id: \.self) { index in
                    if index > 0 { Divider() }
                    HStack(spacing: 12) {
                        Image(systemName: "checkmark").accessibilityHidden(true)
                        Text(points[index])
                    }
                    .textStyle(.headline)
                    .frame(minHeight: Metrics.Height.touch)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
        }
        VStack(alignment: .leading, spacing: 8) {
            Text("What nobody ever sees").textStyle(.section).accessibilityAddTraits(.isHeader)
            Text("Your weights and sets, your body weight, your pulse and where you are.")
                .textStyle(.body)
                .foregroundStyle(Palette.quiet)
        }
    }

    private func visible(_ invitation: Invitation) -> [LocalizedStringKey] {
        let shares = CrewShares.fitting(hasDuel: invitation.hasDuel, hasGoal: invitation.hasGoal)
        var points: [LocalizedStringKey] = []
        if shares.plates { points.append("Your plates in the weekly duel") }
        if shares.weight { points.append("Moved tonnes, only as a sum") }
        if shares.medals { points.append("Reached goals and new plates") }
        if shares.days { points.append("On which days you trained") }
        return points
    }
}

/// A full screen with a way out at the top and the main button at the bottom.
private struct CrewStep<Content: View, Action: View>: View {
    @Environment(AppModel.self) private var model
    let onCancel: () -> Void
    @ViewBuilder var content: Content
    @ViewBuilder var action: Action

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Button("Cancel", action: onCancel).buttonStyle(ChipStyle())
                    content
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Metrics.screenMargin)
            }
            .scrollDismissesKeyboard(.interactively)
            action
        }
        .background { Palette.ground.ignoresSafeArea() }
        .foregroundStyle(Palette.ink)
        .onAppear { model.crew.failure = nil }
    }
}

private struct ChipStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.chip().opacity(configuration.isPressed ? 0.7 : 1)
    }
}
