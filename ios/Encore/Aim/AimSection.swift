import Charts
import SwiftUI
import TrainingCore
import TrainingStore

/// The goal for the body: how it is going, and everything that belongs to it. Without a goal, only the weight.
struct AimSection: View {
    @Environment(AppModel.self) private var model
    @State private var weights: [BodyWeight] = []
    @State private var strength: (held: Int, total: Int) = (0, 0)
    @State private var waists: [Waist] = []
    @State private var goals: [Goal] = []
    @State private var isAdding = false
    @State private var isMeasuring = false
    @State private var isChoosing = false
    @State private var isLookingBack = false
    @State private var isReady = false

    private var trend: BodyWeightTrend {
        BodyWeightTrend(weights.map { .init(daysAgo: AppModel.days(since: $0.measuredAt), weight: $0.weight) })
    }

    /// What was switched on when the page opened. A switch further down must not move the page under the finger.
    @State private var shown = (protein: false, energy: false)

    var body: some View {
        @Bindable var model = model
        let trend = trend

        VStack(alignment: .leading, spacing: 16) {
            if isReady {
                if let aim = model.aim {
                    header(aim, trend)
                    if model.isReviewDue {
                        reviewCard(aim)
                    } else if let suggestion = model.suggestion {
                        SuggestionCard(suggestion: suggestion)
                    }
                    rows(aim, trend)
                    if !goals.isEmpty { plates }
                } else {
                    StepHeader(title: "What should change?", text: "Leaner, hold or build. With a goal, Encore can tell whether your weight and your strength go the right way.")
                    Button("Choose a goal") { isChoosing = true }.buttonStyle(.primary)
                }
                Text("Your weight").textStyle(.section).accessibilityAddTraits(.isHeader).padding(.top, 8)
                if weights.isEmpty {
                    Text("One value every few days is enough. Encore looks at the average, not at single days.")
                        .textStyle(.body)
                        .foregroundStyle(Palette.quiet)
                } else {
                    weightCard(trend)
                }
                Button("Add weight") { isAdding = true }.buttonStyle(.quiet)
                if model.showsWaist { waistCard }
                if !weights.isEmpty { values }
                extras
                Hint(text: Text(model.usesHealth ? "Only on this iPhone and in Apple Health." : "Only on this iPhone."))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .task(id: model.revision) { load() }
        .onAppear { shown = (model.showsProtein, model.showsEnergy) }
        .task {
            await model.readWeights()
            await model.readEaten()
        }
        .onChange(of: model.showsEnergy) { _, isOn in
            // Food needs its own permission. iOS only asks for what is new.
            if isOn, model.usesHealth { Task { await model.connectHealth() } }
        }
        .fullScreenCover(isPresented: $isMeasuring) { WaistGuide(last: waists.last) }
        .fullScreenCover(isPresented: $isChoosing) { AimChoice(current: model.aim?.phase) }
        .fullScreenCover(isPresented: $isLookingBack) { if let aim = model.aim { AimReview(aim: aim) } }
        .sheet(isPresented: $isAdding) { WeightEntry(last: weights.last?.weight) }
    }

    // MARK: - The goal

    private func header(_ aim: Aim, _ trend: BodyWeightTrend) -> some View {
        let week = min(model.week(of: aim), aim.weeks)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                Text("\(aim.phase.name), week \(week) of \(aim.weeks)")
                    .textStyle(.caption)
                    .foregroundStyle(Palette.quiet)
                    .frame(minHeight: Metrics.Height.touch)
                Spacer(minLength: 0)
                Button { isChoosing = true } label: { Text("Change").chip() }.buttonStyle(.plain)
            }
            Text(headline(aim, trend)).textStyle(.title).accessibilityAddTraits(.isHeader)
            HStack(spacing: 4) {
                ForEach(1...aim.weeks, id: \.self) { index in
                    RoundedRectangle(cornerRadius: Metrics.Radius.plate)
                        .fill(index == week ? Palette.pin : index < week ? Palette.ink : Palette.steel)
                }
            }
            .frame(height: 34)
            .accessibilityHidden(true)
            HStack {
                Text(aim.startedAt.shortDay)
                Spacer(minLength: 0)
                Text("Look back on \(model.reviewDate(of: aim).shortDay)")
            }
            .textStyle(.caption)
            .foregroundStyle(Palette.quiet)
        }
    }

    private func headline(_ aim: Aim, _ trend: BodyWeightTrend) -> LocalizedStringKey {
        let isStrong = strength.total == 0 || Double(strength.held) >= 0.7 * Double(strength.total)
        return switch (model.verdict(trend, for: aim), aim.phase) {
        case (.tooEarly, _): "Too early for a trend"
        case (.onTrack, .leaner): isStrong ? "Lighter, and the strength stays" : "Lighter, but a bit weaker"
        case (.onTrack, .hold): isStrong ? "Everything stays where it is" : "Your weight holds, your strength less"
        case (.onTrack, .build): isStrong ? "Growing at the right pace" : "Heavier, but not stronger yet"
        case (.tooLow, .leaner): "A bit fast"
        case (.tooLow, _): "Trending down"
        case (.tooHigh, .leaner): "Holding steady"
        case (.tooHigh, _): "Trending up"
        }
    }

    private func rows(_ aim: Aim, _ trend: BodyWeightTrend) -> some View {
        VStack(spacing: 0) {
            row("Strength", "Held or better", strength.total > 0 ? localized("\(strength.held) of \(strength.total)") : "–")
            Divider()
            row(
                "Weight", pace(aim, trend),
                trend.since(daysAgo: AppModel.days(since: aim.startedAt)).changePerWeek.map { ($0 > .zero ? "+" : "") + $0.oneDecimal + " " + WeightUnit.current.label } ?? "–")
            if shown.energy {
                Divider()
                NavigationLink(value: EnergyPage.Link()) { energyRow(trend) }.buttonStyle(.plain)
            }
            if model.showsCardio {
                Divider()
                row("Cardio", "In this week", localized("\(model.cardioThisWeek) of \(aim.cardioPerWeek)"))
            }
            if shown.protein {
                let days = model.proteinDays
                Divider()
                row("Protein", "Days with every portion", localized("\(days.full) of \(days.total)"))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
        .card()
    }

    private func energyRow(_ trend: BodyWeightTrend) -> some View {
        let estimate = EnergyEstimate(trend)
        let detail: LocalizedStringKey = switch estimate {
        case nil: "From three weeks of weight on"
        case let estimate? where estimate.range.contains(0): "About what you need"
        case let estimate?: estimate.middle < 0 ? "Less than you need" : "More than you need"
        }
        return HStack(spacing: 8) {
            row("Energy", detail, estimate.map { "≈ \(abs($0.middle)) kcal" } ?? "–")
            Image(systemName: "chevron.right").textStyle(.caption).foregroundStyle(Palette.darkSteel)
        }
        .contentShape(.rect)
    }

    private func row(_ title: LocalizedStringKey, _ detail: LocalizedStringKey, _ value: String) -> some View {
        HStack(spacing: 12) {
            TwoLineLabel(title: Text(title), detail: Text(detail)).multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Text(value).textStyle(.number).fixedSize()
        }
        .padding(.vertical, 8)
        .frame(minHeight: Metrics.Height.row)
        .accessibilityElement(children: .combine)
    }

    private func pace(_ aim: Aim, _ trend: BodyWeightTrend) -> LocalizedStringKey {
        let phase = aim.phase
        return switch model.verdict(trend, for: aim) {
        case .tooEarly: "After about ten days with a few values"
        case .onTrack: "Per week, right in range"
        case .tooLow: phase == .leaner ? "Per week, faster than planned" : "Per week, below the range"
        case .tooHigh: phase == .leaner ? "Per week, slower than planned" : "Per week, above the range"
        }
    }

    private func reviewCard(_ aim: Aim) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("\(aim.weeks) weeks are over").textStyle(.section)
            Text("See what they brought, and choose what comes next.").textStyle(.body)
            Button("Look back") { isLookingBack = true }.buttonStyle(.primary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    /// Loads to reach on the way, from the history of an exercise.
    private var plates: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Plates on the way").textStyle(.section).accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: Array(repeating: GridItem(spacing: 8), count: 2), spacing: 8) {
                ForEach(goals) { goal in
                    NavigationLink(value: ExercisePage(exerciseID: goal.exerciseID)) {
                        HStack(spacing: 12) {
                            Disc(value: goal.load.number, isEarned: false, size: 56)
                            Text("\(WeightUnit.current.label) \(exerciseName(goal.exerciseID))")
                                .textStyle(.caption)
                                .foregroundStyle(Palette.quiet)
                                .multilineTextAlignment(.leading)
                                .lineLimit(3)
                            Spacer(minLength: 0)
                        }
                        .padding(12)
                        .frame(maxHeight: .infinity)
                        .card()
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var extras: some View {
        @Bindable var model = model
        return VStack(alignment: .leading, spacing: 8) {
            Text("If you want more").textStyle(.section).accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                Toggle(isOn: $model.showsProtein) {
                    TwoLineLabel(title: Text("Protein"), detail: Text("One tap per portion on the Today tab"))
                }
                .padding(.vertical, 8)
                .frame(minHeight: Metrics.Height.row)
                Divider()
                Toggle(isOn: $model.showsEnergy) {
                    TwoLineLabel(title: Text("Energy"), detail: Text("Estimated from your weight, without writing down food"))
                }
                .padding(.vertical, 8)
                .frame(minHeight: Metrics.Height.row)
            }
            .padding(.horizontal, 16)
            .card()
        }
        .padding(.top, 8)
    }

    // MARK: - Weight and waist

    private func weightCard(_ trend: BodyWeightTrend) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Average of the last 7 days").textStyle(.body).foregroundStyle(Palette.quiet)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text((trend.average() ?? weights[weights.count - 1].weight).oneDecimal).textStyle(.numberLarge)
                        Text(verbatim: WeightUnit.current.label).textStyle(.section).foregroundStyle(Palette.quiet)
                    }
                }
                Spacer(minLength: 0)
                if let change = trend.changePerWeek {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("per week").textStyle(.caption).foregroundStyle(Palette.quiet)
                        Text((change > .zero ? "+" : "") + change.oneDecimal + " " + WeightUnit.current.label).textStyle(.number)
                    }
                }
            }
            if weights.count > 1 {
                WeightChart(weights: weights, trend: trend, phase: model.aim?.phase)
                if model.aim != nil {
                    HStack(spacing: 8) {
                        RoundedRectangle(cornerRadius: Metrics.Radius.plate).fill(Palette.target).frame(width: 24, height: 12)
                        Text("Range for this goal").textStyle(.caption).foregroundStyle(Palette.quiet)
                    }
                }
            }
        }
        .padding(16)
        .card()
    }

    private var waistCard: some View {
        Button { isMeasuring = true } label: {
            HStack(spacing: 12) {
                TwoLineLabel(title: Text("Waist"), detail: waistDetail).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if let last = waists.last {
                    Text(centimeters(last.millimeters) + " cm").textStyle(.number)
                } else {
                    Image(systemName: "plus").textStyle(.headline)
                }
            }
            .foregroundStyle(Palette.ink)
            .padding(16)
            .card()
        }
        .buttonStyle(.plain)
    }

    private var waistDetail: Text {
        guard let last = waists.last else { return Text("Shows progress when your weight stands still") }
        guard let first = waists.first, first.id != last.id else { return Text("Measured \(last.measuredAt.shortDay)") }
        let change = last.millimeters - first.millimeters
        let sign = change > 0 ? "+" : change < 0 ? "−" : "±"
        return Text("\(sign)\(centimeters(abs(change))) cm since \(first.measuredAt.shortDay)")
    }

    private var values: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Latest values").textStyle(.section).accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                let latest = Array(weights.suffix(7).reversed())
                ForEach(latest) { entry in
                    if entry.id != latest.first?.id { Divider() }
                    HStack(spacing: 12) {
                        Text(entry.measuredAt.shortDay).textStyle(.headline)
                        Spacer(minLength: 0)
                        Text(entry.weight.oneDecimal + " " + WeightUnit.current.label).textStyle(.number)
                        Menu {
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                if model.save({ try $0.delete(entry) }) { model.deleted(entry.id, isWeight: true) }
                            }
                        } label: {
                            Image(systemName: "ellipsis").textStyle(.headline)
                                .frame(width: Metrics.iconWidth, height: Metrics.Height.touch)
                                .contentShape(.rect)
                        }
                        .accessibilityLabel(Text("More"))
                    }
                    .frame(minHeight: Metrics.Height.touch)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .card()
        }
    }

    private func load() {
        weights = model.read { try $0.bodyWeights() } ?? []
        strength = model.strengthHeld()
        waists = model.read { try $0.waists() } ?? []
        goals = (model.read { try $0.goals() } ?? []).filter { $0.reachedAt == nil }.prefix(4).map(\.self)
        model.refreshSuggestion()
        isReady = true
    }
}

private struct WeightChart: View {
    let weights: [BodyWeight]
    let trend: BodyWeightTrend
    let phase: Phase?

    private struct Point: Identifiable {
        let id: UUID
        let date: Date
        let weight: Double
        let average: Double
    }

    /// The last twelve weeks. Older values would flatten the line.
    private var points: [Point] {
        weights.compactMap { entry in
            let daysAgo = AppModel.days(since: entry.measuredAt)
            guard daysAgo < 84, let average = trend.average(daysAgo: daysAgo) else { return nil }
            return Point(id: entry.id, date: entry.measuredAt, weight: entry.weight.kilograms, average: average.kilograms)
        }
    }

    var body: some View {
        let points = points
        Chart {
            if let phase, let start = points.last(where: { AppModel.days(since: $0.date) >= BodyWeightTrend.window }) ?? points.first {
                band(from: start, phase)
            }
            ForEach(points) { point in
                PointMark(x: .value("Date", point.date), y: .value("Weight", point.weight))
                    .symbolSize(30)
                    .foregroundStyle(Palette.darkSteel)
                LineMark(x: .value("Date", point.date), y: .value("Average", point.average))
                    .foregroundStyle(Palette.ink)
                    .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            }
        }
        .chartYScale(domain: domain(of: points))
        .chartXScale(range: .plotDimension(padding: 8))
        .chartPlotStyle { $0.clipped() }
        .weightAxes()
        .frame(height: Metrics.chartHeight)
        .accessibilityHidden(true)
    }

    /// Close around the values. Round numbers would leave most of the space empty.
    private func domain(of points: [Point]) -> ClosedRange<Double> {
        let values = points.flatMap { [$0.weight, $0.average] }
        guard let low = values.min(), let high = values.max() else { return 0...1 }
        let room = max(0.5, (high - low) * 0.2)
        return (low - room)...(high + room)
    }

    /// Where the average should run, starting four weeks ago.
    @ChartContentBuilder
    private func band(from start: Point, _ phase: Phase) -> some ChartContent {
        let weeks = max(0.5, Double(AppModel.days(since: start.date)) / 7)
        let range = phase.weeklyChange
        ForEach([0, weeks], id: \.self) { week in
            AreaMark(
                x: .value("Date", start.date.addingTimeInterval(week * 7 * 86_400)),
                yStart: .value("Low", start.average * (1 + range.lowerBound * week)),
                yEnd: .value("High", start.average * (1 + range.upperBound * week)))
                .foregroundStyle(Palette.target)
        }
    }
}

extension View {
    fileprivate func weightAxes() -> some View {
        chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 3)) { value in
                AxisValueLabel(anchor: .top) {
                    if let date = value.as(Date.self) {
                        Text(date.formatted(.dateTime.day().month(.abbreviated).locale(AppLanguage.current.locale)))
                            .textStyle(.caption)
                            .foregroundStyle(Palette.quiet)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { value in
                AxisGridLine().foregroundStyle(Palette.ground)
                AxisValueLabel {
                    if let weight = value.as(Double.self) {
                        Text(Weight.kilograms(weight).number).textStyle(.caption).foregroundStyle(Palette.quiet)
                    }
                }
            }
        }
    }
}

extension Phase {
    var name: String {
        switch self {
        case .leaner: localized("Leaner")
        case .hold: localized("Hold")
        case .build: localized("Build")
        }
    }
}

extension Weight {
    /// "81.4", always with one decimal
    var oneDecimal: String {
        let text = abs(kilograms).formatted(.number.precision(.fractionLength(1)).locale(AppLanguage.current.locale))
        return grams < 0 ? "−" + text : text
    }
}
