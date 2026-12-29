import SwiftUI
import TrainingCore
import TrainingStore

/// Another training day for today, and what happens to the one that was up.
struct DayChoiceSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var pickedID: UUID?
    @State private var keepsDue = true
    @State private var isFree = false

    var body: some View {
        if isFree, let gym = model.currentGym {
            FreeStart(gym: gym, onCancel: { isFree = false }, onStart: { dismiss() })
        } else {
            choice
        }
    }

    private var choice: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Button { dismiss() } label: { Text("Cancel").chip() }.buttonStyle(.plain)
                Text("What do you train today?").textStyle(.title).accessibilityAddTraits(.isHeader)
                VStack(spacing: 8) {
                    ForEach(days) { card($0) }
                    if model.currentGym != nil { freeCard }
                }
                if let picked {
                    if let skipped {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("And \(skipped.day.displayName)?").textStyle(.section).accessibilityAddTraits(.isHeader)
                            SegmentBar(
                                options: [(true, localized("Comes afterwards")), (false, localized("Leave it out"))], selection: $keepsDue)
                        }
                    }
                    DayStrip(days: model.strip(with: DayChoice(dayID: picked.id, keepsDue: keepsDue)))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Metrics.screenMargin)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) {
            if let picked {
                Button("\(picked.day.displayName) today") { choose(picked) }
                    .buttonStyle(.primary)
                    .padding(.horizontal, Metrics.screenMargin)
                    .padding(.vertical, 12)
                    .background(Palette.ground)
            }
        }
        .foregroundStyle(Palette.ink)
        .background(Palette.ground)
        .onAppear {
            pickedID = model.choice?.dayID ?? model.missedDays.first?.id ?? model.dueTrainingDay?.id ?? days.first?.id
            keepsDue = model.choice?.keepsDue ?? true
        }
    }

    /// What is up comes first, the others follow as in the plan.
    private var days: [TrainingSetup.Day] {
        let training = model.setup.days.filter { !$0.slots.isEmpty }
        guard let due = model.dueTrainingDay, let index = training.firstIndex(where: { $0.id == due.id }) else { return training }
        return Array(training[index...] + training[..<index])
    }

    private var picked: TrainingSetup.Day? { days.first { $0.id == pickedID } }

    /// The day that the choice pushes away. With fixed weekdays every day has its own place, so nothing moves.
    private var skipped: TrainingSetup.Day? {
        guard !model.setup.hasFixedDays, let due = model.dueTrainingDay, due.id != pickedID else { return nil }
        return due
    }

    private func card(_ day: TrainingSetup.Day) -> some View {
        let isOn = day.id == pickedID
        return Button { withAnimation(.snappy) { pickedID = day.id } } label: {
            HStack(spacing: 12) {
                BodyMap(parts: BodyPart.parts(of: day.slots.map(\.exerciseID)))
                    .aspectRatio(80 / 134, contentMode: .fit)
                    .frame(height: Metrics.Height.stepper)
                TwoLineLabel(title: Text(day.day.displayName), detail: Text(detail(of: day)))
                Spacer(minLength: 0)
                if let tag = tag(of: day) {
                    Text(tag)
                        .textStyle(.dayStrong)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Palette.pin, in: .rect(cornerRadius: Metrics.Radius.plate))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
            .overlay {
                RoundedRectangle(cornerRadius: Metrics.Radius.card)
                    .strokeBorder(isOn ? Palette.ink : .clear, lineWidth: Metrics.selectionLine)
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("choose-\(day.day.name)")
    }

    private var freeCard: some View {
        Button { isFree = true } label: {
            HStack {
                TwoLineLabel(title: Text("Free workout"), detail: Text("You add the exercises on the way"))
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").textStyle(.caption).foregroundStyle(Palette.darkSteel)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .overlay {
                RoundedRectangle(cornerRadius: Metrics.Radius.card)
                    .strokeBorder(Palette.darkSteel, style: .init(lineWidth: 2, dash: [6]))
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("free-workout")
    }

    private func detail(of day: TrainingSetup.Day) -> String {
        guard let date = model.lastTrained(day) else { return localized("\(day.slots.count) exercises") }
        let days = AppModel.days(since: date)
        return days == 0 ? localized("Done today") : days == 1 ? localized("Last time yesterday") : localized("Last time \(days) days ago")
    }

    private func tag(of day: TrainingSetup.Day) -> String? {
        if model.missedDays.contains(where: { $0.id == day.id }) { return localized("Still open") }
        guard day.id == model.dueTrainingDay?.id else { return nil }
        return model.dueDay?.id == day.id && !model.hasTrainedToday ? localized("Up today") : localized("Up next")
    }

    private func choose(_ day: TrainingSetup.Day) {
        let isDue = day.id == model.dueDay?.id && !model.hasTrainedToday
        model.dayChoice = isDue ? nil : DayChoice(dayID: day.id, keepsDue: skipped != nil && keepsDue)
        dismiss()
    }
}
