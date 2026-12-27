import Charts
import SwiftUI
import TrainingCore
import TrainingStore

/// Body weight without the daily noise, and whether strength keeps up.
struct BodySection: View {
    @Environment(AppModel.self) private var model
    @State private var weights: [BodyWeight] = []
    @State private var strength: (held: Int, total: Int) = (0, 0)
    @State private var waists: [Waist] = []
    @State private var isAdding = false
    @State private var isMeasuring = false
    @State private var isReady = false

    private var trend: BodyWeightTrend {
        BodyWeightTrend(weights.map { .init(daysAgo: AppModel.days(since: $0.measuredAt), weight: $0.weight) })
    }

    var body: some View {
        let trend = trend
        VStack(alignment: .leading, spacing: 16) {
            if isReady {
                VStack(alignment: .leading, spacing: 8) {
                    Text(headline(trend)).textStyle(.title).accessibilityAddTraits(.isHeader)
                    Text(advice(trend)).textStyle(.body).foregroundStyle(Palette.quiet)
                }
                if !weights.isEmpty { weightCard(trend) }
                if strength.total > 0 { strengthCard }
                if model.showsWaist { waistCard }
                Button("Add weight") { isAdding = true }.buttonStyle(.quiet)
                if !weights.isEmpty { values }
                Hint(text: Text(model.usesHealth ? "Only on this iPhone and in Apple Health." : "Only on this iPhone."))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .task(id: model.revision) { load() }
        .task { await model.readWeights() }
        .fullScreenCover(isPresented: $isMeasuring) { WaistGuide(last: waists.last) }
        .sheet(isPresented: $isAdding) { WeightEntry(last: weights.last?.weight) }
    }

    private func headline(_ trend: BodyWeightTrend) -> LocalizedStringKey {
        if weights.isEmpty { return "How is your weight going?" }
        return switch trend.verdict(for: model.phase) {
        case .tooEarly: "Too early for a trend"
        case .onTrack: "Right on track"
        case .tooLow: model.phase == .leaner ? "A bit fast" : "Trending down"
        case .tooHigh: model.phase == .leaner ? "Holding steady" : "Trending up"
        }
    }

    private func advice(_ trend: BodyWeightTrend) -> LocalizedStringKey {
        if weights.isEmpty { return "One value every few days is enough. Encore looks at the average, not at single days." }
        return switch (trend.verdict(for: model.phase), model.phase) {
        case (.tooEarly, _): "After about ten days with a few values you see where it goes."
        case (.onTrack, .leaner): "Slow enough to keep your strength."
        case (.onTrack, .hold): "Your weight stays where it is."
        case (.onTrack, .build): "Slow enough to gain mostly muscle."
        case (.tooLow, .leaner): "Slower is easier on your strength. You can eat a little more."
        case (.tooLow, _): "For this goal you can eat a little more."
        case (.tooHigh, .leaner): "That is fine for a while. For this goal it may go down slowly."
        case (.tooHigh, _): "For this goal it may go up more slowly."
        }
    }

    private func weightCard(_ trend: BodyWeightTrend) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Average of the last 7 days").textStyle(.body).foregroundStyle(Palette.quiet)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text((trend.average() ?? weights[weights.count - 1].weight).oneDecimal).textStyle(.numberLarge)
                        Text("kg").textStyle(.section).foregroundStyle(Palette.quiet)
                    }
                }
                Spacer(minLength: 0)
                if let change = trend.changePerWeek {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("per week").textStyle(.caption).foregroundStyle(Palette.quiet)
                        Text((change > .zero ? "+" : "") + change.oneDecimal + " kg").textStyle(.number)
                    }
                }
            }
            if weights.count > 1 {
                WeightChart(weights: weights, trend: trend, phase: model.phase)
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: Metrics.Radius.plate).fill(Palette.target).frame(width: 24, height: 12)
                    Text("Range for this goal").textStyle(.caption).foregroundStyle(Palette.quiet)
                }
            }
            PhaseBar()
        }
        .padding(16)
        .card()
    }

    private var strengthCard: some View {
        HStack(spacing: 12) {
            TwoLineLabel(title: Text("Strength held"), detail: Text("Exercises of the last three weeks"))
            Spacer(minLength: 0)
            Text("\(strength.held) of \(strength.total)").textStyle(.numberMedium)
        }
        .padding(16)
        .card()
        .accessibilityElement(children: .combine)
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
                        Text(entry.weight.oneDecimal + " kg").textStyle(.number)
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
        isReady = true
    }
}

/// Leaner, hold or build.
private struct PhaseBar: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        SegmentBar(options: Phase.allCases.map { ($0, $0.name) }, selection: $model.phase)
    }
}

private struct WeightChart: View {
    let weights: [BodyWeight]
    let trend: BodyWeightTrend
    let phase: Phase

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
            if let start = points.last(where: { AppModel.days(since: $0.date) >= BodyWeightTrend.window }) ?? points.first {
                band(from: start)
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
        .chartYScale(domain: .automatic(includesZero: false))
        .chartXScale(range: .plotDimension(padding: 8))
        .weightAxes()
        .frame(height: Metrics.chartHeight)
        .accessibilityHidden(true)
    }

    /// Where the average should run, starting four weeks ago.
    @ChartContentBuilder
    private func band(from start: Point) -> some ChartContent {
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
