/// Holidays, illness, or simply no time. What counts is a time without any training, not how long one machine waited.
public enum TrainingBreak {
    public static let longInDays = 10

    public static func isLong(days: Int) -> Bool { days >= longInDays }

    /// After a long break the first session starts one step lighter, unless the user wants to go on as before.
    public static func restartLoad(after lastLoad: Weight, on ladder: LoadLadder) -> Weight {
        ladder.previous(before: lastLoad) ?? lastLoad
    }
}
