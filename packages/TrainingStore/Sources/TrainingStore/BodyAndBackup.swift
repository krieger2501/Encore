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
