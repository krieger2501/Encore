import Foundation
import GRDB

/// The history of the database schema.
///
/// A released migration must never change. New columns and tables get their own migration and a test.
enum Schema {
    static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()

        migrator.registerMigration("1-gyms-machines-plan") { db in
            try db.create(table: "gym") { table in
                table.primaryKey("id", .blob)
                table.column("name", .text).notNull()
                table.column("createdAt", .datetime).notNull()
                table.column("archivedAt", .datetime)
            }
            try db.create(table: "machine") { table in
                table.primaryKey("id", .blob)
                table.column("gymID", .blob).notNull().indexed().references("gym", onDelete: .restrict)
                table.column("exerciseID", .text).notNull()
                table.column("name", .text).notNull()
                table.column("lightest", .integer).notNull()
                table.column("heaviest", .integer).notNull()
                table.column("step", .integer).notNull()
                table.column("addOn", .integer)
                table.column("setup", .text).notNull()
                table.column("createdAt", .datetime).notNull()
                table.column("archivedAt", .datetime)
            }
            try db.create(table: "planDay") { table in
                table.primaryKey("id", .blob)
                table.column("position", .integer).notNull()
                table.column("name", .text).notNull()
                table.column("isRest", .boolean).notNull()
            }
            try db.create(table: "planSlot") { table in
                table.primaryKey("id", .blob)
                table.column("planDayID", .blob).notNull().indexed().references("planDay", onDelete: .cascade)
                table.column("position", .integer).notNull()
                table.column("exerciseID", .text).notNull()
                table.column("sets", .integer).notNull()
                table.column("minReps", .integer).notNull()
                table.column("maxReps", .integer).notNull()
            }
        }

        migrator.registerMigration("2-equipment-workouts") { db in
            try db.alter(table: "gym") { table in
                // Written out on purpose: a migration must not change when the defaults in the code do.
                table.add(column: "equipment", .text).notNull().defaults(
                    to: """
                        {"bar":20000,"ezBar":10000,"plates":[25000,20000,15000,10000,5000,2500,1250],\
                        "lightestDumbbell":2000,"heaviestDumbbell":50000,"dumbbellStep":2000}
                        """)
            }
            try db.create(table: "workout") { table in
                table.primaryKey("id", .blob)
                table.column("gymID", .blob).notNull().references("gym", onDelete: .restrict)
                table.column("planDayID", .blob)
                table.column("name", .text).notNull()
                table.column("startedAt", .datetime).notNull()
                table.column("finishedAt", .datetime).indexed()
            }
            try db.create(table: "workoutSlot") { table in
                table.primaryKey("id", .blob)
                table.column("workoutID", .blob).notNull().indexed().references("workout", onDelete: .cascade)
                table.column("position", .integer).notNull()
                table.column("exerciseID", .text).notNull()
                table.column("machineID", .blob).references("machine", onDelete: .restrict)
                table.column("sets", .integer).notNull()
                table.column("minReps", .integer).notNull()
                table.column("maxReps", .integer).notNull()
            }
            try db.create(table: "setEntry") { table in
                table.primaryKey("id", .blob)
                table.column("workoutSlotID", .blob).notNull().indexed().references("workoutSlot", onDelete: .cascade)
                table.column("exerciseID", .text).notNull()
                table.column("machineID", .blob).references("machine", onDelete: .restrict)
                table.column("load", .integer).notNull()
                table.column("reps", .integer).notNull()
                table.column("completedAt", .datetime).notNull()
            }
            try db.create(index: "setEntry_history", on: "setEntry", columns: ["exerciseID", "machineID", "completedAt"])
        }

        migrator.registerMigration("3-import") { db in
            try db.alter(table: "workout") { table in
                table.add(column: "importID", .blob)
            }
        }

        migrator.registerMigration("4-cardio") { db in
            try db.create(table: "cardioEntry") { table in
                table.primaryKey("id", .blob)
                table.column("kind", .text).notNull()
                table.column("minutes", .integer).notNull()
                table.column("speed", .integer)
                table.column("incline", .integer)
                table.column("feeling", .text).notNull()
                table.column("endedAt", .datetime).notNull().indexed()
            }
        }

        migrator.registerMigration("5-body-weight") { db in
            try db.create(table: "bodyWeight") { table in
                table.primaryKey("id", .blob)
                table.column("weight", .integer).notNull()
                table.column("measuredAt", .datetime).notNull().indexed()
            }
        }

        migrator.registerMigration("6-machine-photos") { db in
            // A table of its own, so lists of machines never load pictures.
            try db.create(table: "machinePhoto") { table in
                table.primaryKey("machineID", .blob).references("machine", onDelete: .cascade)
                table.column("jpeg", .blob).notNull()
            }
        }

        migrator.registerMigration("7-places-pulse-waist") { db in
            try db.create(table: "gymPlace") { table in
                table.primaryKey("gymID", .blob).references("gym", onDelete: .cascade)
                table.column("latitude", .double).notNull()
                table.column("longitude", .double).notNull()
            }
            try db.alter(table: "cardioEntry") { table in
                table.add(column: "pulse", .integer)
            }
            try db.create(table: "waist") { table in
                table.primaryKey("id", .blob)
                table.column("millimeters", .integer).notNull()
                table.column("measuredAt", .datetime).notNull().indexed()
            }
        }

        migrator.registerMigration("8-pairs-imports-intervals") { db in
            for table in ["planSlot", "workoutSlot"] {
                try db.alter(table: table) { table in
                    table.add(column: "pairsWithNext", .boolean).notNull().defaults(to: false)
                }
            }
            try db.alter(table: "bodyWeight") { table in
                table.add(column: "importID", .blob)
            }
            try db.alter(table: "cardioEntry") { table in
                table.add(column: "intervals", .text)
            }
        }

        migrator.registerMigration("9-goals") { db in
            try db.create(table: "goal") { table in
                table.primaryKey("id", .blob)
                table.column("exerciseID", .text).notNull().indexed()
                table.column("machineID", .blob).references("machine", onDelete: .cascade)
                table.column("load", .integer).notNull()
                table.column("reps", .integer).notNull()
                table.column("startStrength", .double).notNull()
                table.column("createdAt", .datetime).notNull()
                table.column("reachedAt", .datetime)
            }
        }

        migrator.registerMigration("10-rest-effort-extras") { db in
            try db.alter(table: "planSlot") { table in
                table.add(column: "restSeconds", .integer)
            }
            try db.alter(table: "workoutSlot") { table in
                table.add(column: "restSeconds", .integer)
                table.add(column: "effort", .text)
                table.add(column: "isExtra", .boolean).notNull().defaults(to: false)
            }
        }

        migrator.registerMigration("11-aims-protein") { db in
            try db.create(table: "aim") { table in
                table.primaryKey("id", .blob)
                table.column("phase", .text).notNull()
                table.column("startedAt", .datetime).notNull()
                table.column("weeks", .integer).notNull()
                table.column("cardioPerWeek", .integer).notNull()
                table.column("endedAt", .datetime)
            }
            try db.create(table: "proteinDay") { table in
                table.primaryKey("day", .text)
                table.column("portions", .integer).notNull()
            }
        }

        migrator.registerMigration("12-days-time-off-checks") { db in
            try db.alter(table: "workout") { table in
                table.add(column: "keepsDue", .boolean).notNull().defaults(to: false)
            }
            try db.alter(table: "planDay") { table in
                table.add(column: "weekdays", .integer).notNull().defaults(to: 0)
            }
            try db.create(table: "timeOff") { table in
                table.primaryKey("id", .blob)
                table.column("startedAt", .datetime).notNull()
                table.column("until", .datetime)
                table.column("endedAt", .datetime)
            }
            for table in ["machine", "gym"] {
                try db.alter(table: table) { table in
                    table.add(column: "checkedAt", .datetime)
                }
                // Whoever has it already knows it.
                try db.execute(literal: "UPDATE \(sql: table) SET checkedAt = createdAt")
            }
        }

        migrator.registerMigration("13-loads-own-exercises-notes") { db in
            try db.alter(table: "machine") { table in
                table.add(column: "loads", .text)
                table.add(column: "unit", .text).notNull().defaults(to: "kg")
                table.add(column: "usesPlates", .boolean).notNull().defaults(to: false)
                table.add(column: "sides", .integer).notNull().defaults(to: 2)
                table.add(column: "emptyWeight", .integer).notNull().defaults(to: 0)
            }
            try db.create(table: "ownExercise") { table in
                table.primaryKey("id", .text)
                table.column("name", .text).notNull()
                table.column("equipment", .text).notNull()
                table.column("direct", .text).notNull()
                table.column("indirect", .text).notNull()
                table.column("isTimed", .boolean).notNull()
                table.column("isOneSided", .boolean).notNull()
                table.column("figure", .text).notNull()
                table.column("createdAt", .datetime).notNull()
                table.column("archivedAt", .datetime)
            }
            try db.create(table: "exerciseNote") { table in
                table.primaryKey("exerciseID", .text)
                table.column("text", .text).notNull()
                table.column("isOnce", .boolean).notNull()
                table.column("writtenAt", .datetime).notNull()
            }
        }

        migrator.registerMigration("14-plan-targets") { db in
            try db.create(table: "planTarget") { table in
                table.primaryKey("startedAt", .datetime)
                table.column("perWeek", .integer).notNull()
            }
        }

        migrator.registerMigration("15-plans") { db in
            try db.create(table: "plan") { table in
                table.primaryKey("id", .blob)
                table.column("name", .text).notNull()
                table.column("createdAt", .datetime).notNull()
                table.column("isActive", .boolean).notNull()
                table.column("startedAt", .datetime)
                table.column("leftAt", .datetime)
                table.column("plannedAt", .datetime)
            }
            try db.alter(table: "planDay") { table in
                table.add(column: "planID", .blob).references("plan", onDelete: .cascade)
            }
            try db.create(index: "planDay_planID", on: "planDay", columns: ["planID"])
            // So far there was only one.
            guard try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM planDay") ?? 0 > 0 else { return }
            let id = UUID()
            try db.execute(
                sql: "INSERT INTO plan (id, name, createdAt, isActive) VALUES (?, '', ?, 1)", arguments: [id, Date.now])
            try db.execute(sql: "UPDATE planDay SET planID = ?", arguments: [id])
        }

        migrator.registerMigration("16-imports") { db in
            try db.create(table: "dataImport") { table in
                table.autoIncrementedPrimaryKey("position")
                table.column("importID", .blob).notNull().unique()
            }
            // Nobody noted the order of the ones with nothing but body weights, so they count as the oldest.
            try db.execute(
                sql: """
                    INSERT INTO dataImport (importID) SELECT DISTINCT importID FROM bodyWeight WHERE importID IS NOT NULL
                    AND importID NOT IN (SELECT importID FROM workout WHERE importID IS NOT NULL)
                    """)
            try db.execute(
                sql: """
                    INSERT INTO dataImport (importID) SELECT importID FROM workout WHERE importID IS NOT NULL
                    GROUP BY importID ORDER BY MAX(rowid)
                    """)
        }

        migrator.registerMigration("17-missing-bars") { db in
            // The Smith machine was saved as machines that were removed, one per exercise. Now every bar is part of the equipment.
            let removed = """
                FROM machine WHERE archivedAt IS NOT NULL
                AND exerciseID IN ('smith-squat', 'smith-bench-press', 'smith-incline-press', 'smith-shoulder-press')
                """
            try db.execute(
                sql: "UPDATE gym SET equipment = json_set(equipment, '$.missing', json('[\"smith\"]')) WHERE id IN (SELECT gymID \(removed))")
            try db.execute(
                sql: """
                    DELETE \(removed) AND id NOT IN (SELECT machineID FROM setEntry WHERE machineID IS NOT NULL)
                    AND id NOT IN (SELECT machineID FROM workoutSlot WHERE machineID IS NOT NULL)
                    """)
        }

        return migrator
    }
}
