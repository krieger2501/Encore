import SwiftUI
import TrainingCore

/// One small body per kind of training day. Blue is what gets trained.
struct BodyMaps: View {
    let days: [(name: String, exerciseIDs: [String])]

    private struct Map: Identifiable {
        let name: String
        let exerciseIDs: [String]
        var id: String { name }
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: maps.count > 4 ? 8 : 24) {
            if maps.isEmpty {
                map(Map(name: "", exerciseIDs: []))
            } else {
                ForEach(maps) { map($0) }
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }

    private func map(_ map: Map) -> some View {
        VStack(spacing: 8) {
            DayFigure(exerciseIDs: map.exerciseIDs)
            if !map.name.isEmpty { Text(map.name).textStyle(.caption).lineLimit(1).minimumScaleFactor(0.7) }
        }
    }

    /// Days that train the same are shown once: "Torso A" and "Torso B" become "Torso".
    private var maps: [Map] {
        var maps: [Map] = []
        for day in days {
            var name = day.name
            for suffix in [" A", " B", " C"] where name.hasSuffix(suffix) { name.removeLast(2) }
            guard !maps.contains(where: { $0.name == name }) else { continue }
            maps.append(Map(name: name, exerciseIDs: day.exerciseIDs))
        }
        return Array(maps.prefix(5))
    }
}

/// The body from the side that shows more of the day. Blue is what its exercises are for, so crunches on a leg day only color
/// the belly.
struct DayFigure: View {
    let exerciseIDs: [String]

    var body: some View {
        let day = DayMuscles(exerciseIDs.compactMap { ExerciseCatalog.definition(id: $0) })
        MuscleFigure(work: work(of: day), isBack: day.isSeenFromBehind)
    }

    private func work(of day: DayMuscles) -> [Muscle: MuscleWork] {
        var work = Dictionary(uniqueKeysWithValues: day.trained.map { ($0, MuscleWork.enough) })
        // The figure has one plate for the front of the shoulder and its side.
        if day.trained.contains(.sideDelts) { work[.frontDelts] = .enough }
        return work
    }
}
