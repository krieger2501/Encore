/// Reads the export file of one other training app.
///
/// To support another app, add a type that conforms to this protocol and list it in `HistoryConnectors.all(unit:)`.
public protocol HistoryConnector: Sendable {
    /// Stable identifier, stored with the imported workouts.
    var id: String { get }
    var displayName: String { get }

    /// Quick check on the start of a file, used to pick the connector automatically.
    func recognizes(_ text: String) -> Bool
    func read(_ text: String) throws(ImportError) -> ImportedHistory
}

public enum ImportError: Error, Equatable {
    /// The file does not come from this app, or it is a different kind of export.
    case unknownFormat
}

public enum HistoryConnectors {
    /// - Parameter unit: What weights are in if the file does not say it.
    public static func all(unit: WeightUnit = .kilograms) -> [any HistoryConnector] {
        [AlphaProgressionConnector(), HevyConnector(), StrongConnector(unit: unit)]
    }

    public static func matching(_ text: String, unit: WeightUnit = .kilograms) -> (any HistoryConnector)? {
        all(unit: unit).first { $0.recognizes(text) }
    }
}
