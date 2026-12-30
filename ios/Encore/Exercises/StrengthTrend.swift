import Charts
import SwiftUI
import TrainingCore

/// How the strength in one exercise develops over all machines.
struct StrengthTrend: View {
    let progress: ExerciseProgress

    var body: some View {
        @Bindable var progress = progress

        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(headline).textStyle(.section).accessibilityAddTraits(.isHeader)
                Text(progress.machines.count > 1 ? "All \(progress.machines.count) machines together" : "Estimated from your best set")
                    .textStyle(.body)
                    .foregroundStyle(Palette.quiet)
            }
            .padding(.top, 8)
            chart
            SegmentBar(options: ExerciseProgress.Period.allCases.map { ($0, $0.name) }, selection: $progress.period)
            if progress.machines.count > 1 { machineCard }
        }
    }

    private var headline: LocalizedStringKey {
        guard progress.points.count > 2, let first = progress.points.first, let last = progress.points.last else { return "Too early for a trend" }
        let format = Date.FormatStyle.dateTime.locale(AppLanguage.current.locale)
        let isThisYear = Calendar.current.isDate(first.date, equalTo: .now, toGranularity: .year)
        let since = first.date.formatted(isThisYear ? format.month(.wide) : format.month(.wide).year())
        let change = Int(last.change.rounded())
        if change >= 1 { return "\(change) % stronger since \(since)" }
        if change <= -1 { return "\(-change) % below \(since)" }
        return "As strong as in \(since)"
    }

    private var chart: some View {
        Chart {
            ForEach(progress.points) { point in
                LineMark(x: .value("Date", point.date), y: .value("Change", point.change))
                    .foregroundStyle(Palette.ink)
                    .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            }
            // More marks than this only hide the line.
            if progress.points.count <= 24 {
                ForEach(progress.points.dropLast()) { point in
                    PointMark(x: .value("Date", point.date), y: .value("Change", point.change))
                        .symbol { MachineMark(index: index(of: point.machineID)).background(Palette.ground) }
                }
            }
            if let last = progress.points.last {
                PointMark(x: .value("Date", last.date), y: .value("Change", last.change))
                    .symbol {
                        Circle().fill(Palette.pin).stroke(Palette.ink, lineWidth: 3).frame(width: 16, height: 16)
                    }
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { value in
                AxisGridLine().foregroundStyle(Palette.steel)
                AxisValueLabel {
                    if let change = value.as(Double.self) {
                        Text("\(Int(change)) %").textStyle(.caption).foregroundStyle(Palette.quiet)
                    }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: axisDates) { value in
                AxisValueLabel(anchor: .top) {
                    if let date = value.as(Date.self) {
                        Text(date.formatted(axisFormat.locale(AppLanguage.current.locale)))
                            .textStyle(.caption)
                            .foregroundStyle(Palette.quiet)
                    }
                }
            }
        }
        .chartXScale(range: .plotDimension(padding: 10))
        .frame(height: Metrics.chartHeight)
        .accessibilityLabel(Text(headline))
    }

    private var months: Int {
        guard let first = progress.points.first?.date, let last = progress.points.last?.date else { return 0 }
        return Calendar.current.dateComponents([.month], from: first, to: last).month ?? 0
    }

    /// Starts of months or years, about four of them, so no label shows up twice.
    private var axisDates: AxisMarkValues {
        switch months {
        case 0: .automatic(desiredCount: 3)
        case 1..<5: .stride(by: .month)
        case 5..<18: .stride(by: .month, count: 3)
        default: .stride(by: .year)
        }
    }

    private var axisFormat: Date.FormatStyle {
        switch months {
        case 0: .dateTime.day().month(.abbreviated)
        case 1..<18: .dateTime.month(.abbreviated)
        default: .dateTime.year()
        }
    }

    private var machineCard: some View {
        VStack(spacing: 0) {
            ForEach(Array(progress.machines.enumerated()), id: \.offset) { index, machine in
                if index > 0 { Divider() }
                HStack(spacing: 12) {
                    MachineMark(index: index)
                    TwoLineLabel(title: Text(machine.name), detail: Text(machine.gym))
                    Spacer(minLength: 0)
                    Text(machine.best).textStyle(.number).fixedSize()
                }
                .padding(.vertical, 8)
                .frame(minHeight: Metrics.Height.row)
            }
        }
        .padding(.horizontal, 16)
        .card()
    }

    private func index(of machineID: UUID?) -> Int {
        progress.machines.firstIndex { $0.id == machineID } ?? 0
    }
}
