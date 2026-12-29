/// Reads the export file of one other training app.
///
/// To support another app, add a type that conforms to this protocol and list it in `HistoryConnectors.all`.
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
    public static let all: [any HistoryConnector] = [AlphaProgressionConnector(), HevyConnector(), StrongConnector()]

    public static func matching(_ text: String) -> (any HistoryConnector)? {
        all.first { $0.recognizes(text) }
    }
}
