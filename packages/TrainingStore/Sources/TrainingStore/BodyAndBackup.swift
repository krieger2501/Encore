import Foundation
import GRDB
import TrainingCore

extension TrainingStore {
    // MARK: - Cardio

    public func save(_ entry: CardioEntry) throws {
        guard entry.minutes > 0 else { throw TrainingStoreError.invalidRange }
        try writer.write { db in try entry.save(db) }
    }

    public func delete(_ entry: CardioEntry) throws {
        _ = try writer.write { db in try entry.delete(db) }
    }

    /// Newest first.
    public func cardio(since date: Date? = nil, limit: Int = 100) throws -> [CardioEntry] {
        try writer.read { db in
            var request = CardioEntry.order(Column("endedAt").desc)
            if let date { request = request.filter(Column("endedAt") >= date) }
            return try request.limit(limit).fetchAll(db)
        }
    }

    public func lastCardio(_ kind: CardioKind? = nil) throws -> CardioEntry? {
        try writer.read { db in
            var request = CardioEntry.order(Column("endedAt").desc)
            if let kind { request = request.filter(Column("kind") == kind.rawValue) }
            return try request.fetchOne(db)
        }
    }

    // MARK: - Body weight

    /// Keeps one value per day. A second look at the scale replaces the first one.
    public func save(_ entry: BodyWeight, calendar: Calendar = .current) throws {
        guard entry.weight > .zero else { throw TrainingStoreError.invalidRange }
        let start = calendar.startOfDay(for: entry.measuredAt)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? entry.measuredAt
        try writer.write { db in
            try BodyWeight.filter(Column("measuredAt") >= start && Column("measuredAt") < end).deleteAll(db)
            try entry.save(db)
        }
    }

    public func delete(_ entry: BodyWeight) throws {
        _ = try writer.write { db in try entry.delete(db) }
    }

    /// Oldest first.
    public func bodyWeights(since date: Date? = nil) throws -> [BodyWeight] {
        try writer.read { db in
            let all = BodyWeight.order(Column("measuredAt"))
            return try (date.map { all.filter(Column("measuredAt") >= $0) } ?? all).fetchAll(db)
        }
    }

    public func latestBodyWeight() throws -> BodyWeight? {
        try writer.read { db in try BodyWeight.order(Column("measuredAt").desc).fetchOne(db) }
    }

    // MARK: - Goal for the body

    /// Ends the current goal and starts another one. `nil` only ends it.
    public func start(_ aim: Aim?, at date: Date = .now, calendar: Calendar = .current) throws {
        try writer.write { db in
            for var old in try Aim.filter(Column("endedAt") == nil).fetchAll(db) {
                if calendar.isDate(old.startedAt, inSameDayAs: date) {
                    // Changed their mind right away.
                    try old.delete(db)
                } else {
                    old.endedAt = date
                    try old.update(db)
                }
            }
            try aim?.insert(db)
        }
    }

    public func update(_ aim: Aim) throws {
        guard aim.weeks > 0, aim.cardioPerWeek >= 0 else { throw TrainingStoreError.invalidRange }
        try writer.write { db in try aim.update(db) }
    }

    public func setProtein(_ portions: Int, on date: Date = .now, calendar: Calendar = .current) throws {
        let day = ProteinDay(day: ProteinDay.key(for: date, calendar: calendar), portions: max(0, portions))
        try writer.write { db in try day.save(db) }
    }

    /// Portions by day, from this day on.
    public func protein(since date: Date, calendar: Calendar = .current) throws -> [String: Int] {
        let first = ProteinDay.key(for: date, calendar: calendar)
        return try writer.read { db in
            let days = try ProteinDay.filter(Column("day") >= first).fetchAll(db)
            return Dictionary(uniqueKeysWithValues: days.map { ($0.day, $0.portions) })
        }
    }

    // MARK: - Waist

    public func save(_ entry: Waist) throws {
        guard entry.millimeters > 0 else { throw TrainingStoreError.invalidRange }
        try writer.write { db in try entry.save(db) }
    }

    public func delete(_ entry: Waist) throws {
        _ = try writer.write { db in try entry.delete(db) }
    }

    /// Oldest first.
    public func waists() throws -> [Waist] {
        try writer.read { db in try Waist.order(Column("measuredAt")).fetchAll(db) }
    }

    // MARK: - Places

    public func save(_ place: GymPlace) throws {
        try writer.write { db in try place.save(db) }
    }

    public func forgetPlaces() throws {
        _ = try writer.write { db in try GymPlace.deleteAll(db) }
    }

    /// Places of visible gyms.
    public func places() throws -> [GymPlace] {
        try writer.read { db in
            let visible = Set(try Gym.filter(Column("archivedAt") == nil).fetchAll(db).map(\.id))
            return try GymPlace.fetchAll(db).filter { visible.contains($0.gymID) }
        }
    }

    /// The closest known gym within the radius in meters.
    public func gym(nearLatitude latitude: Double, longitude: Double, radius: Double = 150) throws -> Gym.ID? {
        try places()
            .map { (id: $0.gymID, distance: $0.distance(latitude: latitude, longitude: longitude)) }
            .filter { $0.distance <= radius }
            .min { $0.distance < $1.distance }?.id
    }

    /// When each gym was trained in last.
    public func lastVisits() throws -> [Gym.ID: Date] {
        try writer.read { db in
            let workouts = try Workout.filter(Column("finishedAt") != nil).order(Column("startedAt")).fetchAll(db)
            return Dictionary(workouts.map { ($0.gymID, $0.startedAt) }) { _, newer in newer }
        }
    }

    // MARK: - Photos of machines

    public func photo(of machineID: Machine.ID) throws -> Data? {
        try writer.read { db in
            try Data.fetchOne(db, sql: "SELECT jpeg FROM machinePhoto WHERE machineID = ?", arguments: [machineID])
        }
    }

    /// Replaces the photo, or removes it with `nil`. The machine has to be saved already.
    public func setPhoto(_ jpeg: Data?, of machineID: Machine.ID) throws {
        try writer.write { db in
            if let jpeg {
                try db.execute(
                    sql: "INSERT OR REPLACE INTO machinePhoto (machineID, jpeg) VALUES (?, ?)", arguments: [machineID, jpeg])
            } else {
                try db.execute(sql: "DELETE FROM machinePhoto WHERE machineID = ?", arguments: [machineID])
            }
        }
    }

    // MARK: - Backup

    /// Writes everything into one file.
    public func exportBackup(to url: URL) throws {
        try? FileManager.default.removeItem(at: url)
        let target = try DatabaseQueue(path: url.path)
        try writer.backup(to: target)
        try target.close()
    }

    /// Replaces everything with the content of a backup. A file that is not a backup changes nothing.
    public func restoreBackup(from url: URL) throws {
        // Work on a copy: the file may be read-only, and an old backup has to be updated first.
        let copy = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).sqlite")
        defer { try? FileManager.default.removeItem(at: copy) }
        try FileManager.default.copyItem(at: url, to: copy)
        do {
            let source = try DatabaseQueue(path: copy.path)
            let isBackup = try source.read { db in
                let isKnown = try db.tableExists("planDay") && db.tableExists("machine")
                return try isKnown && !Schema.migrator.hasBeenSuperseded(db)
            }
            guard isBackup else { throw TrainingStoreError.notABackup }
            try Schema.migrator.migrate(source)
            try source.backup(to: writer)
            try source.close()
        } catch is DatabaseError {
            throw TrainingStoreError.notABackup
        }
        try writer.write { db in try db.notifyChanges(in: .fullDatabase) }
    }
}
