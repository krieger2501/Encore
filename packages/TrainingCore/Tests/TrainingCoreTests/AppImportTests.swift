import Testing

@testable import TrainingCore

private func read(_ text: String, as id: String) throws -> ImportedHistory {
    let connector = try #require(HistoryConnectors.matching(text))
    #expect(connector.id == id)
    return try connector.read(text)
}

struct CSVTableTests {
    @Test func readsQuotesLineBreaksAndDoubledQuotes() {
        let text = "\u{FEFF}Name,Notes,End\r\n\"A, B\",\"one\r\ntwo \"\"three\"\"\",x\r\n\r\nC,5\" wide,\r\n"
        let rows = Array(CSVTable(text))
        #expect(rows.map(\.number) == [2, 5])
        #expect(rows[0]["name"] == "A, B")
        #expect(rows[0]["notes"] == "one\r\ntwo \"three\"")
        #expect(rows[1]["notes"] == "5\" wide")
        #expect(rows[1]["end"] == nil && rows[1]["missing"] == nil)
        #expect(rows[1].text == "C,5\" wide,")
    }

    @Test func findsTheSeparatorAndBrokenRows() {
        let rows = Array(CSVTable("a;b\n1,5;2\n1;2;3\n1\n1;2;;"))
        #expect(rows[0]["a"] == "1,5" && rows[0]["b"] == "2")
        #expect(rows.map(\.isBroken) == [false, true, true, false])
        #expect(Array(CSVTable("")).isEmpty)
    }

    @Test(arguments: [
        "28 Mar 2025, 17:29", "28. März 2025, 17:29", "Mar 28, 2025, 5:29 PM", "2025-03-28 17:29:11", "28 March 2025 17:29",
    ])
    func readsDates(_ text: String) {
        #expect(LocalTimestamp(exported: text)?.description == "2025-03-28 17:29")
    }

    @Test func refusesOtherDates() {
        #expect(LocalTimestamp(exported: "28 Dez 2025, 12:05 AM")?.description == "2025-12-28 00:05")
        for text in ["", "28 Foo 2025, 17:29", "28 Mar 2025", "2025-13-28 17:29", "28 Mar 2025, 25:00"] {
            #expect(LocalTimestamp(exported: text) == nil, "\(text)")
        }
    }

    @Test func splitsNameAndEquipment() {
        #expect(ExerciseKey(title: "Made Up - Wide (Cable)") == .init(name: "Made Up - Wide", equipment: "Cable"))
        #expect(ExerciseKey(title: "Made Up") == .init(name: "Made Up", equipment: ""))
        #expect(ExerciseKey(title: "Two (A) (B)") == .init(name: "Two (A)", equipment: "B"))
    }
}

struct HevyTests {
    private static let header = """
        "title","start_time","end_time","description","exercise_title","superset_id","exercise_notes","set_index",\
        "set_type","weight_kg","reps","distance_km","duration_seconds","rpe"
        """
    private static let sample = header + "\n" + """
        "Sample B","5 Mai 2025, 18:00","5 Mai 2025, 19:05","","Bench Press (Barbell)",,"slow, ""really""\nslow",0,"warmup",20,10,,,
        "Sample B","5 Mai 2025, 18:00","5 Mai 2025, 19:05","","Bench Press (Barbell)",,"",1,"normal",62.5,8,,,8.5
        "Sample B","5 Mai 2025, 18:00","5 Mai 2025, 19:05","","Bench Press (Barbell)",,"",2,"failure",62.5,6,,,
        "Sample B","5 Mai 2025, 18:00","5 Mai 2025, 19:05","","Bench Press (Barbell)",,"",3,"dropset",40,9,,,
        "Sample B","5 Mai 2025, 18:00","5 Mai 2025, 19:05","","Pull Up",0,"",0,"normal",,7,,,
        "Sample B","5 Mai 2025, 18:00","5 Mai 2025, 19:05","","Pull Up (Assisted)",0,"",0,"normal",15,9,,,
        "Sample B","5 Mai 2025, 18:00","5 Mai 2025, 19:05","","Pull Up (Weighted)",,"",0,"normal",5,4,,,
        "Sample B","5 Mai 2025, 18:00","5 Mai 2025, 19:05","","Plank",,"",0,"normal",,,,45,
        "Sample B","5 Mai 2025, 18:00","5 Mai 2025, 19:05","","Running",,"",0,"normal",,,3.2,1200,
        "Sample B","5 Mai 2025, 18:00","5 Mai 2025, 19:05","","Yoga",,"",0,"normal",,,,600,
        "Sample A","2 Mai 2025, 23:30","3 Mai 2025, 0:15","","Leg Press (Machine)",,"",0,"normal",100,12,,,
        "Sample A","2 Mai 2025, 23:30","3 Mai 2025, 0:15","","Leg Press (Machine)",,"",0,"normal",110,10,,,
        "Only cardio","1 Mai 2025, 9:00","1 Mai 2025, 9:30","","Cycling",,"",0,"normal",,,10,1800,
        """

    private let history: ImportedHistory

    init() throws {
        history = try read(Self.sample, as: "hevy")
    }

    @Test func readsWorkoutsOldestFirstWithoutCardio() {
        #expect(history.unreadLines.isEmpty)
        #expect(history.workouts.map(\.title) == ["Sample A", "Sample B"])
        #expect(history.workouts.map(\.durationInMinutes) == [45, 65])
        #expect(history.workouts[1].exercises.map(\.key.name) == ["Bench Press", "Pull Up", "Pull Up", "Pull Up", "Plank"])
    }

    @Test func leavesOutWarmUpsAndCountsDropSets() {
        let press = history.workouts[1].exercises[0]
        #expect(press.key.equipment == "Barbell")
        #expect(press.sets == [
            .lifted(SetRecord(load: .kilograms(62.5), reps: 8, reserve: 1.5)),
            .lifted(SetRecord(load: .kilograms(62.5), reps: 6)),
            .lifted(SetRecord(load: .kilograms(40), reps: 9)),
        ])
        #expect(press.dropSets == 1 && press.superset == nil)
    }

    @Test func keepsBodyWeightHelpAndTime() {
        let exercises = history.workouts[1].exercises
        #expect(exercises[1].sets == [.bodyWeight(SetRecord(load: .zero, reps: 7))])
        #expect(exercises[2].sets == [.bodyWeight(SetRecord(load: .kilograms(-15), reps: 9))])
        #expect(exercises[3].sets == [.bodyWeight(SetRecord(load: .kilograms(5), reps: 4))])
        #expect(exercises[4].sets == [.timed(seconds: 45)])
        #expect(exercises.map(\.superset) == [nil, 0, 0, nil, nil])
    }

    @Test func startsAgainWhenTheSameExerciseComesTwice() {
        #expect(history.workouts[0].exercises.map(\.sets.count) == [1, 1])
    }

    @Test func readsPounds() throws {
        let text = """
            title,start_time,end_time,exercise_title,superset_id,set_index,set_type,weight_lbs,reps,distance_miles,duration_seconds
            Sample,"2 May 2025, 8:00","2 May 2025, 9:00",Chest Press (Machine),,0,normal,100,8,,
            """
        let history = try read(text, as: "hevy")
        #expect(history.workouts[0].exercises[0].sets == [
            .lifted(SetRecord(load: WeightUnit.pounds.weight(100), reps: 8))
        ])
        #expect(GymSuggester().assignments(for: history.workouts).map { $0?.clue } == [.pounds])
    }

    @Test func reportsLinesItDoesNotUnderstand() throws {
        let rows = [
            #"S,"2 May 2025, 8:00",,,Squat (Barbell),,,0,normal,heavy,8,,,"#,
            #"S,someday,,,Squat (Barbell),,,0,normal,80,8,,,"#,
            #"S,"2 May 2025, 8:00",,,Farmers Walk,,,0,normal,30,,0.04,,"#,
            #"S,"2 May 2025, 8:00",,,Squat (Barbell),,,0,normal,80,8,,,"#,
            "cut off",
        ]
        let history = try read(([Self.header] + rows).joined(separator: "\n"), as: "hevy")
        #expect(history.unreadLines.map(\.number) == [2, 3, 4, 6])
        #expect(history.unreadLines.last?.text == "cut off")
        #expect(history.workouts.flatMap(\.exercises).flatMap(\.sets).count == 1)
    }
}

struct StrongTests {
    @Test func usesThePreferredUnitWithoutOneInTheFile() throws {
        let text = """
            Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps,Distance,Seconds
            2025-05-02 08:00:11,Sample,45m,"Squat (Barbell)",1,135,5,0,0
            """
        for unit in WeightUnit.allCases {
            let history = try #require(HistoryConnectors.matching(text, unit: unit)).read(text)
            #expect(history.workouts.first?.exercises.first?.sets.first?.record?.load == unit.weight(135))
        }
    }

    @Test func readsCommasAndPlainSeconds() throws {
        let text = """
            Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,Notes,Workout Notes,RPE
            2025-05-02 08:00:11,"Sample, A",1h 5m,"Squat (Barbell)",W,20.0,5,0,0.0,"","",
            2025-05-02 08:00:11,"Sample, A",1h 5m,"Squat (Barbell)",1,82.5,5,0,0.0,"","",9
            2025-05-02 08:00:11,"Sample, A",1h 5m,"Squat (Barbell)",Rest Timer,0,0,0,120.0,"","",
            2025-05-02 08:00:11,"Sample, A",1h 5m,"Squat (Barbell)",F,82.5,4.0,0,0.0,"","",
            2025-05-02 08:00:11,"Sample, A",1h 5m,"Squat (Barbell)",D,60.0,8,0,0.0,"","",
            2025-05-02 08:00:11,"Sample, A",1h 5m,"Squat (Barbell)",Note,0,0,0,0,"made up","",
            2025-05-02 08:00:11,"Sample, A",1h 5m,"Chest Dip",1,0,9,0,0.0,"","",
            2025-05-02 08:00:11,"Sample, A",1h 5m,"Pull Up (Assisted)",1,25,9,0,0.0,"","",
            2025-05-02 08:00:11,"Sample, A",1h 5m,"Side Plank",1,0,0,0,30.0,"","",
            2025-05-02 08:00:11,"Sample, A",1h 5m,"Running",1,0,0,5,1500.0,"","",
            2025-05-04 08:00:11,Sample B,2700,"Squat (Barbell)",1,85,5,0,0,"","",
            2025-05-04 08:00:11,Sample B,2700,"Squat (Barbell)",?,85,5,0,0,"","",
            """
        let history = try read(text, as: "strong")
        #expect(history.unreadLines.map(\.number) == [13])
        #expect(history.workouts.map(\.title) == ["Sample, A", "Sample B"])
        #expect(history.workouts.map(\.durationInMinutes) == [65, 45])
        let exercises = history.workouts[0].exercises
        #expect(exercises.map(\.key.name) == ["Squat", "Chest Dip", "Pull Up", "Side Plank"])
        #expect(exercises[0].sets == [
            .lifted(SetRecord(load: .kilograms(82.5), reps: 5, reserve: 1)),
            .lifted(SetRecord(load: .kilograms(82.5), reps: 4)),
            .lifted(SetRecord(load: .kilograms(60), reps: 8)),
        ])
        #expect(exercises[0].dropSets == 1)
        #expect(exercises[1].sets == [.bodyWeight(SetRecord(load: .zero, reps: 9))])
        #expect(exercises[2].sets == [.bodyWeight(SetRecord(load: .kilograms(-25), reps: 9))])
        #expect(exercises[3].sets == [.timed(seconds: 30)])
    }

    @Test func readsSemicolonsAndUnits() throws {
        let text = """
            "Date";"Workout Name";"Exercise Name";"Set Order";"Weight";"Weight Unit";"Reps";"RPE";"Distance";"Seconds";"Workout Duration"
            "2025-05-02 08:00:00";"Sample";"Shrug (Dumbbell)";"1";"50";"lbs";"12";"";"";"";"48m"
            "2025-05-02 08:00:00";"Sample";"Shrug (Dumbbell)";"2";"22,5";"kg";"12";"";"";"";"48m"
            """
        let history = try read(text, as: "strong")
        #expect(history.unreadLines.isEmpty)
        #expect(history.workouts[0].durationInMinutes == 48)
        #expect(history.workouts[0].exercises[0].sets.compactMap(\.record?.load) == [
            WeightUnit.pounds.weight(50), .kilograms(22.5),
        ])
    }

    @Test func readsTheUnitInTheHeader() throws {
        let text = """
            Workout #;Date;Workout Name;Duration (sec);Exercise Name;Set Order;Weight (lbs);Reps;RPE;Distance (meters);Seconds
            1;2025-05-02 08:00:00;Sample;3600;Leg Press;1;200;10;;;
            """
        let workout = try #require(try read(text, as: "strong").workouts.first)
        #expect(workout.durationInMinutes == 60)
        #expect(workout.exercises[0].sets == [.lifted(SetRecord(load: WeightUnit.pounds.weight(200), reps: 10))])
    }
}

struct EnglishNameTests {
    @Test func everyNameLeadsToOneExercise() {
        var seen: Set<ExerciseKey> = []
        for (id, titles) in ExerciseMapper.hevyAndStrong {
            #expect(ExerciseCatalog.isBuiltIn(id), "\(id)")
            for title in titles {
                let key = ExerciseKey(title: title)
                #expect(seen.insert(ExerciseMapper.plain(key)).inserted, "\(title) is listed twice")
                #expect(ExerciseMapper().definition(for: key)?.id == id, "\(title)")
            }
        }
    }

    @Test func caseAndHyphensDoNotCount() {
        func id(_ title: String) -> String? { ExerciseMapper().definition(for: .init(title: title))?.id }
        #expect(id("Lat Pulldown (Cable)") == "lat-pulldown-wide")
        #expect(id("Romanian Deadlift (Dumbbell)") == "dumbbell-romanian-deadlift")
        #expect(id("Step-up") == "step-up" && id("Farmer's Walk") == "farmers-walk")
        #expect(id("Bench Press") == nil && id("Seated Row (Machine)") == nil)
    }

    @Test func englishEquipmentPointsToAGym() {
        func workout(_ day: Int, _ exercises: [(String, Double)]) -> ImportedWorkout {
            ImportedWorkout(
                title: "", start: .init(year: 2026, month: 3, day: day, hour: 18, minute: 0), durationInMinutes: 60,
                exercises: exercises.map { title, load in
                    ImportedExercise(
                        key: .init(title: title), targetReps: nil, superset: nil, dropSets: 0,
                        sets: [.lifted(SetRecord(load: .kilograms(load), reps: 8))])
                })
        }
        let machines = [("Leg Press (Machine)", 80.0), ("Face Pull (Cable)", 35.0)]
        let result = GymSuggester().assignments(for: [
            workout(1, [("Shrug (Dumbbell)", 16)] + machines), workout(2, machines),
        ])
        #expect(result == [
            .init(clue: .twoKilogramSteps, confidence: .directClue),
            .init(clue: .twoKilogramSteps, confidence: .sharedMachineLoads),
        ])
    }
}
