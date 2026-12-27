import Charts
import SwiftUI
import TrainingCore
import TrainingStore

/// How strength develops in one exercise, across all machines.
struct TrendSection: View {
    private struct Point: Identifiable {
        let id: Int
        let date: Date
        /// Percent compared with the first session shown.
        let change: Double
        let machineID: UUID?
    }

    private struct MachineRow: Identifiable {
        let id: UUID?
        let name: String
        let gym: String
        let best: String
    }

    private enum Period: Int, CaseIterable {
        case quarter = 3, year = 12, all = 0

        var name: String {
            switch self {
            case .quarter: localized("3 months")
            case .year: localized("1 year")
            case .all: localized("All")
            }
        }
    }

    @Environment(AppModel.self) private var model
    let onImport: () -> Void
    @State private var exerciseIDs: [String] = []
    @State private var picked: String?
    @State private var period = Period.quarter
    @State private var points: [Point] = []
    @State private var machines: [MachineRow] = []
    @State private var isReady = false

    private var exerciseID: String? {
        picked.flatMap { exerciseIDs.contains($0) ? $0 : nil } ?? exerciseIDs.first
    }

    var body: some View {
        // Not a `Group`: an empty one would never appear and therefore never load.
        VStack(alignment: .leading, spacing: 0) {
            if isReady, let exerciseID {
                VStack(alignment: .leading, spacing: 16) {
                    exerciseMenu(exerciseID)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(headline).textStyle(.title).accessibilityAddTraits(.isHeader)
                        Text(machines.count > 1 ? "All \(machines.count) machines together" : "Estimated from your best set")
                            .textStyle(.body)
                            .foregroundStyle(Palette.quiet)
                    }
                    if points.count > 1 { chart }
                    SegmentBar(options: Period.allCases.map { ($0, $0.name) }, selection: $period)
                    machineCard
                }
            } else if isReady {
                EmptyHistory(onImport: onImport)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .task(id: "\(model.revision) \(picked ?? "") \(period.rawValue)") { load() }
    }

    private func exerciseMenu(_ current: String) -> some View {
        Menu {
            Picker("Exercise", selection: Binding { current } set: { picked = $0 }) {
                ForEach(exerciseIDs, id: \.self) { Text(exerciseName($0)).tag($0) }
            }
        } label: {
            HStack(spacing: 8) {
                Text(exerciseName(current)).lineLimit(1)
                Image(systemName: "chevron.down").imageScale(.small)
            }
            .chip()
        }
    }

    private var headline: LocalizedStringKey {
        guard points.count > 2, let first = points.first, let last = points.last else { return "Too early for a trend" }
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
            ForEach(points) { point in
                LineMark(x: .value("Date", point.date), y: .value("Change", point.change))
                    .foregroundStyle(Palette.ink)
                    .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            }
            // More marks than this only hide the line.
            if points.count <= 24 {
                ForEach(points.dropLast()) { point in
                    PointMark(x: .value("Date", point.date), y: .value("Change", point.change))
                        .symbol { MachineMark(index: index(of: point.machineID)).background(Palette.ground) }
                }
            }
            if let last = points.last {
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
        guard let first = points.first?.date, let last = points.last?.date else { return 0 }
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
            ForEach(Array(machines.enumerated()), id: \.offset) { index, machine in
                if index > 0 { Divider() }
                HStack(spacing: 12) {
                    MachineMark(index: index)
                    TwoLineLabel(title: Text(machine.name), detail: Text(machine.gym))
                    Spacer(minLength: 0)
                    Text(machine.best).textStyle(.number).fixedSize()
                }
                .frame(minHeight: Metrics.Height.row)
            }
        }
        .padding(.horizontal, 16)
        .card()
    }

    private func index(of machineID: UUID?) -> Int {
        machines.firstIndex { $0.id == machineID } ?? 0
    }

    private func load() {
        exerciseIDs = model.read { try $0.trainedExerciseIDs() } ?? []
        defer { isReady = true }
        guard let exerciseID else {
            (points, machines) = ([], [])
            return
        }
        var sessions = model.read { try $0.sessions(of: exerciseID) } ?? []
        if period != .all, let start = Calendar.current.date(byAdding: .month, value: -period.rawValue, to: .now) {
            let recent = sessions.filter { $0.date >= start }
            // A long pause should not end in an empty chart.
            if recent.count > 1 { sessions = recent }
        }
        points = zip(sessions, model.strengthIndex(of: exerciseID, in: sessions)).enumerated().map { index, pair in
            Point(id: index, date: pair.0.date, change: (pair.1 - 1) * 100, machineID: pair.0.machineID)
        }
        machines = rows(for: sessions, exerciseID)
    }

    /// Machines of the shown sessions, last used first, each with its best set.
    private func rows(for sessions: [ExerciseSession], _ exerciseID: String) -> [MachineRow] {
        let known = model.read { try $0.everyMachine() } ?? []
        let gyms = model.read { try $0.everyGym() } ?? []
        let exercise = ExerciseCatalog.definition(id: exerciseID)
        var seen: [UUID?] = []
        for session in sessions.reversed() where !seen.contains(session.machineID) { seen.append(session.machineID) }
        return seen.map { machineID in
            let sets = sessions.filter { $0.machineID == machineID }.flatMap(\.sets)
            let best = sets.max { ($0.load, $0.reps) < ($1.load, $1.reps) }
            let machine = known.first { $0.id == machineID }
            let isOpen = machine == nil && exercise?.needsMachine != false
            return MachineRow(
                id: machineID,
                name: machine?.name ?? (isOpen ? localized("Machine not assigned") : exercise?.equipment.name ?? ""),
                gym: gyms.first { $0.id == machine?.gymID }?.name ?? (isOpen ? localized("From the import") : localized("In every gym")),
                best: best.map { "\($0.load.formatted) × \($0.reps)" } ?? "")
        }
    }
}
